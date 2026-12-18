#!/usr/bin/env bash
#
# HETFS Arch-Hyprland Installer
# NVIDIA driver and Wayland configuration
#
# Responsibilities:
#   - Detect the NVIDIA GPU generation and refuse unsupported hardware.
#   - Install the open kernel-module driver (nvidia-open-dkms), kernel headers
#     for every installed kernel, and the user-space NVIDIA/VA-API packages.
#   - Verify the kernel modules exist for every installed kernel.
#   - Configure DRM modeset/fbdev (modprobe + early module loading).
#   - Rebuild the initramfs (mkinitcpio) only when configuration changed.
#   - Add kernel parameters for the ACTIVE bootloader (GRUB or systemd-boot).
#
# Safety:
#   - Idempotent: re-running changes nothing that is already configured.
#   - Never edits /etc/mkinitcpio.conf; uses a drop-in file instead.
#   - Backs up every bootloader file once (*.hetfs.bak) before editing it.
#   - Does not remove the user's hyprland-git or any other Hyprland build.
#
# Background (Arch, driver 590+): Pascal (GTX 10xx), Maxwell, Volta and older
# are no longer supported by the official packages. Those GPUs need the AUR
# legacy driver (nvidia-580xx-dkms) or nouveau and are NOT handled here.
#
# Usage:
#   ./nvidia.sh [--dry-run] [--skip-bootloader] [--help]
#
# Exit codes: 0 success | 1 failure or unsupported hardware | 2 usage error

set -Eeuo pipefail

# ============================================================
# Configuration
# ============================================================

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
readonly SCRIPT_DIR
REPO_ROOT="$(cd -- "$SCRIPT_DIR/.." && pwd -P)"
readonly REPO_ROOT

readonly LOG_DIR="${HYPRLAND_INSTALL_LOG_DIR:-$REPO_ROOT/Install-Logs}"
LOG="$LOG_DIR/install-$(date +%d-%H%M%S)_nvidia.log"
readonly LOG

readonly -a NVIDIA_PACKAGES=(
    nvidia-utils
    nvidia-settings
    libva
    libva-nvidia-driver
)
readonly DRIVER_PACKAGE="nvidia-open-dkms"
readonly LEGACY_DRIVER_PACKAGE="nvidia-580xx-dkms"
readonly -a OBSOLETE_PACKAGES=(
    hyprland-nvidia
    hyprland-nvidia-git
    hyprland-nvidia-hidpi-git
)

readonly NVIDIA_MODULES="nvidia nvidia_modeset nvidia_uvm nvidia_drm"
readonly MODPROBE_FILE="/etc/modprobe.d/hetfs-nvidia.conf"
readonly MKINITCPIO_DROPIN="/etc/mkinitcpio.conf.d/hetfs-nvidia.conf"
readonly -a CMDLINE_KEYS=(nvidia-drm.modeset nvidia-drm.fbdev)

DRY_RUN=false
SKIP_BOOTLOADER=false
INITRAMFS_DIRTY=false
DRIVER_PROVIDER=""

declare -a GPU_SUPPORTED=() GPU_LEGACY=() GPU_UNKNOWN=()
declare -a KERNEL_PKGBASES=() KERNEL_VERSIONS=() TEMP_FILES=()

# ============================================================
# Logging
# ============================================================

C_RED="" C_GREEN="" C_YELLOW="" C_BLUE="" C_RESET=""
if [[ -t 2 ]] && command -v tput >/dev/null 2>&1 && (( $(tput colors 2>/dev/null || echo 0) >= 8 )); then
    C_RED="$(tput setaf 1)"; C_GREEN="$(tput setaf 2)"; C_YELLOW="$(tput setaf 3)"
    C_BLUE="$(tput setaf 4)"; C_RESET="$(tput sgr0)"
fi

log() {
    local level="$1" color
    shift

    case "$level" in
        OK)    color="$C_GREEN" ;;
        ERROR) color="$C_RED" ;;
        WARN)  color="$C_YELLOW" ;;
        *)     color="$C_BLUE" ;;
    esac

    { printf '%s [%s] %s\n' "$(date '+%F %T')" "$level" "$*" >>"$LOG"; } 2>/dev/null || true
    printf '%s[%s]%s %s\n' "$color" "$level" "$C_RESET" "$*" >&2
}

die() {
    log ERROR "$*"
    exit 1
}

cleanup() {
    local file

    # The shell keeps the original exit status; this must not fail itself.
    for file in "${TEMP_FILES[@]}"; do
        rm -f -- "$file"
    done

    return 0
}

trap cleanup EXIT
trap 'log ERROR "Unexpected failure (exit $?) at line $LINENO: $BASH_COMMAND"' ERR
trap 'log WARN "Interrupted."; exit 130' INT TERM

# Run a command, mirroring its output into the log. Honors --dry-run.
run_logged() {
    if [[ $DRY_RUN == true ]]; then
        log INFO "[dry-run] $*"
        return 0
    fi

    log INFO "Running: $*"
    "$@" 2>&1 | tee -a "$LOG"
}

# Write a root-owned file (mode 0644). Honors --dry-run.
write_root_file() {
    local path="$1" content="$2"

    if [[ $DRY_RUN == true ]]; then
        log INFO "[dry-run] would write $path:"
        printf '    %s\n' "$content" >&2
        return 0
    fi

    sudo mkdir -p -- "$(dirname -- "$path")"
    printf '%s\n' "$content" | sudo tee "$path" >/dev/null
    sudo chmod 0644 -- "$path"
    log OK "Wrote $path"
}

# ============================================================
# Arguments
# ============================================================

usage() {
    cat <<EOF
Usage: ${0##*/} [OPTIONS]

  --dry-run          Show what would change without modifying the system
  --skip-bootloader  Do not edit GRUB / systemd-boot kernel parameters
  -h, --help         Show this help
EOF
}

parse_arguments() {
    while (( $# > 0 )); do
        case "$1" in
            --dry-run)         DRY_RUN=true; shift ;;
            --skip-bootloader) SKIP_BOOTLOADER=true; shift ;;
            -h|--help)         usage; exit 0 ;;
            *)                 usage >&2; log ERROR "Unknown option: $1"; exit 2 ;;
        esac
    done
}

# ============================================================
# Pure helpers (no system access; unit-testable)
# ============================================================

trim() {
    local value="$1"

    value="${value#"${value%%[![:space:]]*}"}"
    value="${value%"${value##*[![:space:]]}"}"
    printf '%s' "$value"
}

# Append the missing NVIDIA DRM parameters to a kernel command line.
# Existing values (even modeset=0) are respected, never overridden.
# "nvidia_drm" and "nvidia-drm" are the same parameter to the kernel.
append_cmdline_params() {
    local params normalized key added=""

    params="$(trim "$1")"
    normalized=" ${params//$'\t'/ } "
    normalized="${normalized//_/-}"

    for key in "${CMDLINE_KEYS[@]}"; do
        if [[ $normalized != *" $key="* ]]; then
            added+=" $key=1"
        fi
    done

    trim "${params}${added}"
}

# Print the updated /etc/default/grub content.
# Returns 3 if nothing to change, 4 if the file cannot be edited safely.
compute_grub_update() {
    local file="$1" line value quote inner new_inner
    local -a lines=()

    mapfile -t lines < <(grep -E '^GRUB_CMDLINE_LINUX_DEFAULT=' "$file" || true)
    (( ${#lines[@]} == 1 )) || return 4

    line="${lines[0]}"
    value="${line#GRUB_CMDLINE_LINUX_DEFAULT=}"
    quote="${value:0:1}"

    if [[ $quote != '"' && $quote != "'" ]] || (( ${#value} < 2 )) || [[ ${value: -1} != "$quote" ]]; then
        return 4
    fi

    inner="${value:1:${#value}-2}"
    new_inner="$(append_cmdline_params "$inner")"

    if [[ $new_inner == "$(trim "$inner")" ]]; then
        return 3
    fi

    NEWLINE="GRUB_CMDLINE_LINUX_DEFAULT=${quote}${new_inner}${quote}" awk '
        /^GRUB_CMDLINE_LINUX_DEFAULT=/ && !done { print ENVIRON["NEWLINE"]; done = 1; next }
        { print }
    ' "$file"
}

# Print the updated systemd-boot entry content.
# Returns 3 if nothing to change, 4 if the entry has no options line.
compute_entry_update() {
    local content="$1" options_line params new_params

    options_line="$(grep -m1 -E '^options[[:space:]]' <<<"$content" || true)"
    [[ -n $options_line ]] || return 4

    params="$(trim "${options_line#options}")"
    new_params="$(append_cmdline_params "$params")"
    [[ $new_params != "$params" ]] || return 3

    NEWLINE="options $new_params" awk '
        /^options[ \t]/ && !done { print ENVIRON["NEWLINE"]; done = 1; next }
        { print }
    ' <<<"$content"
}

# Classify one `lspci -nn` line: prints "supported", "legacy" or "unknown".
# Open kernel modules (driver 590+) support Turing (TU) and newer only.
classify_gpu() {
    local name="${1#*]: }" prefix

    if [[ $name =~ NVIDIA[[:space:]]Corporation[[:space:]]([A-Z]+)[0-9]+ ]]; then
        prefix="${BASH_REMATCH[1]}"

        case "$prefix" in
            TU|GA|AD|GB|GH)             printf 'supported' ;;
            GM|GP|GV|GK|GF|G|NV|C|MCP)  printf 'legacy' ;;
            *)                          printf 'unknown' ;;
        esac
    else
        printf 'unknown'
    fi
}

# ============================================================
# Preflight
# ============================================================

check_environment() {
    if (( EUID == 0 )); then
        die "Run this script as a regular user, not root."
    fi

    command -v pacman >/dev/null 2>&1 || die "pacman not found."
    command -v lspci >/dev/null 2>&1 || die "lspci not found (install pciutils)."
    command -v sudo >/dev/null 2>&1 || die "sudo not found."

    if [[ $DRY_RUN != true ]]; then
        log INFO "Requesting sudo access..."
        sudo -v || die "sudo authentication failed."
    fi
}

detect_gpus() {
    local line kind

    while IFS= read -r line; do
        case "$line" in
            *"VGA compatible"*|*"3D controller"*|*"Display controller"*) ;;
            *) continue ;;
        esac

        kind="$(classify_gpu "$line")"
        log INFO "NVIDIA GPU (${kind}): ${line#*]: }"

        case "$kind" in
            supported) GPU_SUPPORTED+=("$line") ;;
            legacy)    GPU_LEGACY+=("$line") ;;
            *)         GPU_UNKNOWN+=("$line") ;;
        esac
    done < <(lspci -nn -d 10de: 2>/dev/null || true)

    local total=$(( ${#GPU_SUPPORTED[@]} + ${#GPU_LEGACY[@]} + ${#GPU_UNKNOWN[@]} ))

    if (( total == 0 )); then
        die "No NVIDIA display device detected."
    fi

    if (( ${#GPU_UNKNOWN[@]} > 0 )); then
        log WARN "GPU generation could not be identified from the PCI database."
        log WARN "Assuming a recent GPU (older cards are all present in the database)."
    fi
}

find_driver_provider() {
    local candidate

    for candidate in nvidia-open-dkms nvidia-580xx-dkms nvidia-open nvidia-open-lts nvidia nvidia-lts; do
        if pacman -Q "$candidate" &>/dev/null; then
            DRIVER_PROVIDER="$candidate"
            return 0
        fi
    done

    return 0
}

check_support() {
    local usable=$(( ${#GPU_SUPPORTED[@]} + ${#GPU_UNKNOWN[@]} ))

    if pacman -Q nvidia-dkms &>/dev/null && ! pacman -Q nvidia-open-dkms &>/dev/null; then
        die "The old 'nvidia-dkms' package is installed. Run a full upgrade first ('sudo pacman -Syu'); Arch replaced it with nvidia-open-dkms."
    fi

    find_driver_provider

    if (( usable == 0 )) && [[ $DRIVER_PROVIDER != "$LEGACY_DRIVER_PACKAGE" ]]; then
        log ERROR "Only NVIDIA GPUs older than Turing were found (Maxwell/Pascal/Volta or older)."
        log ERROR "The official driver (590+) no longer supports them."
        log ERROR "Options: install '$LEGACY_DRIVER_PACKAGE' from the AUR yourself, or use nouveau."
        die "Unsupported NVIDIA hardware."
    fi

    if (( ${#GPU_LEGACY[@]} > 0 )); then
        log WARN "An additional pre-Turing NVIDIA GPU is present and will not be driven by the official driver."
    fi
}

# ============================================================
# Kernels and packages
# ============================================================

collect_kernels() {
    local pkgbase_file kver base
    local -A seen=()

    for pkgbase_file in /usr/lib/modules/*/pkgbase; do
        [[ -r $pkgbase_file ]] || continue

        kver="${pkgbase_file%/pkgbase}"
        kver="${kver##*/}"
        base=""
        read -r base <"$pkgbase_file" || true

        [[ -n $base ]] || continue

        # Skip module directories left behind by removed kernels.
        if ! pacman -Q "$base" &>/dev/null; then
            continue
        fi

        KERNEL_VERSIONS+=("$kver")

        if [[ -z ${seen[$base]+x} ]]; then
            seen[$base]=1
            KERNEL_PKGBASES+=("$base")
        fi
    done

    if (( ${#KERNEL_VERSIONS[@]} == 0 )); then
        die "No installed kernel found under /usr/lib/modules."
    fi

    log INFO "Kernels: ${KERNEL_PKGBASES[*]}"
}

remove_obsolete_packages() {
    local package

    for package in "${OBSOLETE_PACKAGES[@]}"; do
        if ! pacman -Q "$package" &>/dev/null; then
            continue
        fi

        log WARN "Removing obsolete package: $package"

        if ! run_logged sudo pacman -R --noconfirm -- "$package"; then
            log WARN "Could not remove $package (dependents?). Remove it manually."
        fi
    done
}

install_packages() {
    local base headers
    local -a packages=()

    if [[ $DRIVER_PROVIDER == "$LEGACY_DRIVER_PACKAGE" ]]; then
        log WARN "Legacy driver '$LEGACY_DRIVER_PACKAGE' is installed; leaving the driver stack untouched."
        return 0
    fi

    if [[ -z $DRIVER_PROVIDER || $DRIVER_PROVIDER == *-dkms ]]; then
        for base in "${KERNEL_PKGBASES[@]}"; do
            headers="${base}-headers"

            if pacman -Q "$headers" &>/dev/null || pacman -Si "$headers" &>/dev/null; then
                packages+=("$headers")
            else
                log WARN "No headers package '$headers' found; DKMS cannot build for '$base'."
            fi
        done
    fi

    if [[ -z $DRIVER_PROVIDER ]]; then
        packages+=("$DRIVER_PACKAGE")
    else
        log INFO "Kernel module package already installed: $DRIVER_PROVIDER"
    fi

    packages+=("${NVIDIA_PACKAGES[@]}")

    log INFO "Installing: ${packages[*]}"
    run_logged sudo pacman -S --needed --noconfirm -- "${packages[@]}" ||
        die "Package installation failed."
}

verify_modules() {
    local kver failed=0

    if [[ $DRY_RUN == true ]]; then
        return 0
    fi

    for kver in "${KERNEL_VERSIONS[@]}"; do
        if modinfo -k "$kver" nvidia_drm &>/dev/null; then
            log OK "NVIDIA kernel modules present for $kver"
        else
            log ERROR "NVIDIA kernel modules are missing for kernel $kver"
            failed=1
        fi
    done

    if (( failed != 0 )); then
        log ERROR "Check the DKMS build log under /var/lib/dkms/nvidia/*/build/make.log"
        die "NVIDIA modules were not built for every installed kernel."
    fi
}

# ============================================================
# Initramfs and modprobe
# ============================================================

configure_modprobe() {
    if grep -rqsE 'options[[:space:]]+nvidia[-_]drm[[:space:]]+.*modeset=1' /etc/modprobe.d; then
        log INFO "nvidia_drm modeset is already configured in /etc/modprobe.d."
        return 0
    fi

    write_root_file "$MODPROBE_FILE" "options nvidia_drm modeset=1 fbdev=1"
    INITRAMFS_DIRTY=true
}

configure_mkinitcpio() {
    if ! command -v mkinitcpio >/dev/null 2>&1; then
        log WARN "mkinitcpio not found. Load $NVIDIA_MODULES early in your initramfs generator manually."
        return 0
    fi

    if grep -qsE '^[^#]*\bnvidia_drm\b' /etc/mkinitcpio.conf /etc/mkinitcpio.conf.d/*.conf; then
        log INFO "NVIDIA modules are already configured for early loading."
        return 0
    fi

    if ! grep -qs 'mkinitcpio.conf.d' "$(command -v mkinitcpio)"; then
        log WARN "This mkinitcpio does not support drop-ins. Add to MODULES in /etc/mkinitcpio.conf manually: $NVIDIA_MODULES"
        return 0
    fi

    write_root_file "$MKINITCPIO_DROPIN" "MODULES+=($NVIDIA_MODULES)"
    INITRAMFS_DIRTY=true
}

rebuild_initramfs() {
    if [[ $INITRAMFS_DIRTY != true ]]; then
        log INFO "Initramfs configuration unchanged; skipping rebuild."
        return 0
    fi

    if ! command -v mkinitcpio >/dev/null 2>&1; then
        log WARN "Regenerate your initramfs manually before rebooting."
        return 0
    fi

    run_logged sudo mkinitcpio -P ||
        die "mkinitcpio failed. Do NOT reboot until this is fixed (see $LOG)."
}

# ============================================================
# Bootloader
# ============================================================

detect_bootloader() {
    local info="/sys/firmware/efi/efivars/LoaderInfo-4a67b082-0a4c-41cf-b6c7-440b29bb8c4f"
    local content=""

    if [[ -r $info ]]; then
        content="$(tr -d '\0' <"$info" 2>/dev/null || true)"
    fi

    if [[ $content == *systemd-boot* ]]; then
        printf 'systemd-boot'
    elif [[ -f /etc/default/grub && -f /boot/grub/grub.cfg ]] && command -v grub-mkconfig >/dev/null 2>&1; then
        printf 'grub'
    else
        printf 'unknown'
    fi
}

backup_once() {
    local file="$1"

    if sudo test -e "$file.hetfs.bak"; then
        return 0
    fi

    sudo cp -p -- "$file" "$file.hetfs.bak"
    log INFO "Backup created: $file.hetfs.bak"
}

configure_grub() {
    local file="/etc/default/grub" updated tmp rc=0

    updated="$(compute_grub_update "$file")" || rc=$?

    case "$rc" in
        0) ;;
        3) log INFO "GRUB already has the NVIDIA kernel parameters."; return 0 ;;
        *)
            log WARN "Cannot safely edit GRUB_CMDLINE_LINUX_DEFAULT automatically."
            print_manual_cmdline
            return 0
            ;;
    esac

    if [[ $DRY_RUN == true ]]; then
        log INFO "[dry-run] would update GRUB_CMDLINE_LINUX_DEFAULT and run grub-mkconfig"
        return 0
    fi

    tmp="$(mktemp)"
    TEMP_FILES+=("$tmp")
    printf '%s\n' "$updated" >"$tmp"

    # /etc/default/grub is sourced by shell; never install a file that does not parse.
    bash -n "$tmp" || die "Generated GRUB configuration is invalid; nothing was changed."

    backup_once "$file"
    sudo install -m 0644 -o root -g root -- "$tmp" "$file"
    log OK "Updated $file"

    if ! run_logged sudo grub-mkconfig -o /boot/grub/grub.cfg; then
        sudo cp -p -- "$file.hetfs.bak" "$file"
        die "grub-mkconfig failed; /etc/default/grub was restored from backup."
    fi
}

configure_systemd_boot() {
    local boot_path entries_dir entry content updated rc changed=0
    local -a entries=()

    if [[ $DRY_RUN == true ]]; then
        log INFO "[dry-run] would add NVIDIA parameters to systemd-boot entries"
        return 0
    fi

    boot_path="$(sudo bootctl --print-boot-path 2>/dev/null || true)"
    boot_path="${boot_path:-/boot}"
    entries_dir="$boot_path/loader/entries"

    mapfile -d '' -t entries < <(sudo find "$entries_dir" -maxdepth 1 -type f -name '*.conf' -print0 2>/dev/null || true)

    if (( ${#entries[@]} == 0 )); then
        log WARN "No systemd-boot entries found in $entries_dir (unified kernel image?)."
        print_manual_cmdline
        return 0
    fi

    for entry in "${entries[@]}"; do
        if ! content="$(sudo cat -- "$entry")"; then
            log WARN "Cannot read $entry; skipping."
            continue
        fi

        rc=0
        updated="$(compute_entry_update "$content")" || rc=$?

        case "$rc" in
            0) ;;
            3) log INFO "Already configured: ${entry##*/}"; continue ;;
            *) log WARN "No 'options' line in ${entry##*/}; skipping."; continue ;;
        esac

        backup_once "$entry"
        printf '%s\n' "$updated" | sudo tee "$entry" >/dev/null
        log OK "Updated ${entry##*/}"
        changed=1
    done

    if (( changed == 0 )); then
        log INFO "systemd-boot entries need no changes."
    fi
}

print_manual_cmdline() {
    log WARN "Add these kernel parameters in your bootloader configuration:"
    log WARN "  nvidia-drm.modeset=1 nvidia-drm.fbdev=1"
}

configure_bootloader() {
    local bootloader

    if [[ $SKIP_BOOTLOADER == true ]]; then
        log INFO "Skipping bootloader configuration (--skip-bootloader)."
        return 0
    fi

    bootloader="$(detect_bootloader)"
    log INFO "Active bootloader: $bootloader"

    case "$bootloader" in
        grub)         configure_grub ;;
        systemd-boot) configure_systemd_boot ;;
        *)
            log WARN "Could not determine the active bootloader."
            print_manual_cmdline
            ;;
    esac
}

# ============================================================
# Main
# ============================================================

main() {
    parse_arguments "$@"

    mkdir -p -- "$LOG_DIR"
    log INFO "Log file: $LOG"

    if [[ $DRY_RUN == true ]]; then
        log WARN "Dry-run mode: the system will not be modified."
    fi

    check_environment
    detect_gpus
    check_support
    collect_kernels
    remove_obsolete_packages
    install_packages
    verify_modules
    configure_modprobe
    configure_mkinitcpio
    rebuild_initramfs
    configure_bootloader

    log OK "NVIDIA configuration finished. A REBOOT is required."
}

# Run only when executed, so the helpers can be sourced for testing.
if [[ ${BASH_SOURCE[0]} == "$0" ]]; then
    main "$@"
fi
