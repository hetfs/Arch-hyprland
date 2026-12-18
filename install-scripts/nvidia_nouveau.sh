#!/usr/bin/env bash
#
# HETFS Arch-Hyprland Installer
# Blacklist the nouveau driver
#
# Responsibilities:
#   - Refuse to blacklist nouveau unless the NVIDIA kernel modules exist for
#     every installed kernel (otherwise the machine could boot with no GPU driver).
#   - Write /etc/modprobe.d/hetfs-nouveau.conf with only the lines that are
#     not already in effect anywhere in the modprobe configuration.
#   - Rebuild the initramfs, because nouveau can be loaded from it at early boot.
#
# Safety:
#   - Idempotent; never edits shared files such as blacklist.conf.
#   - Run nvidia.sh first (the parent installer already orders it that way).
#
# Usage:
#   ./nvidia_nouveau.sh [--dry-run] [--force] [--help]
#
# Exit codes: 0 success | 1 failure or refused | 2 usage error

set -Eeuo pipefail

# ============================================================
# Configuration
# ============================================================

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
readonly SCRIPT_DIR
REPO_ROOT="$(cd -- "$SCRIPT_DIR/.." && pwd -P)"
readonly REPO_ROOT

readonly LOG_DIR="${HYPRLAND_INSTALL_LOG_DIR:-$REPO_ROOT/Install-Logs}"
LOG="$LOG_DIR/install-$(date +%d-%H%M%S)_nouveau.log"
readonly LOG

readonly DROPIN="/etc/modprobe.d/hetfs-nouveau.conf"

DRY_RUN=false
FORCE=false
declare -a KERNEL_VERSIONS=()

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

trap 'log ERROR "Unexpected failure (exit $?) at line $LINENO: $BASH_COMMAND"' ERR
trap 'log WARN "Interrupted."; exit 130' INT TERM

run_logged() {
    if [[ $DRY_RUN == true ]]; then
        log INFO "[dry-run] $*"
        return 0
    fi

    log INFO "Running: $*"
    "$@" 2>&1 | tee -a "$LOG"
}

# ============================================================
# Arguments
# ============================================================

usage() {
    cat <<EOF
Usage: ${0##*/} [OPTIONS]

  --dry-run   Show what would change without modifying the system
  --force     Blacklist nouveau even if NVIDIA modules were not found
              (can leave the system without a GPU driver)
  -h, --help  Show this help
EOF
}

parse_arguments() {
    while (( $# > 0 )); do
        case "$1" in
            --dry-run) DRY_RUN=true; shift ;;
            --force)   FORCE=true; shift ;;
            -h|--help) usage; exit 0 ;;
            *)         usage >&2; log ERROR "Unknown option: $1"; exit 2 ;;
        esac
    done
}

# ============================================================
# Pure helper (unit-testable)
# ============================================================

# Given the output of `modprobe -c`, print the lines that are still needed.
#   blacklist nouveau          stops alias-based autoloading
#   install nouveau /bin/true  stops loading even as a dependency
missing_nouveau_lines() {
    local config="$1"

    if ! grep -qE '^blacklist[[:space:]]+nouveau$' <<<"$config"; then
        printf 'blacklist nouveau\n'
    fi

    if ! grep -qE '^install[[:space:]]+nouveau[[:space:]]+/bin/(true|false)$' <<<"$config"; then
        printf 'install nouveau /bin/true\n'
    fi
}

# ============================================================
# Steps
# ============================================================

check_environment() {
    if (( EUID == 0 )); then
        die "Run this script as a regular user, not root."
    fi

    command -v pacman >/dev/null 2>&1 || die "pacman not found."
    command -v modprobe >/dev/null 2>&1 || die "modprobe not found."
    command -v sudo >/dev/null 2>&1 || die "sudo not found."

    if [[ $DRY_RUN != true ]]; then
        sudo -v || die "sudo authentication failed."
    fi
}

collect_kernels() {
    local pkgbase_file kver base

    for pkgbase_file in /usr/lib/modules/*/pkgbase; do
        [[ -r $pkgbase_file ]] || continue

        kver="${pkgbase_file%/pkgbase}"
        kver="${kver##*/}"
        base=""
        read -r base <"$pkgbase_file" || true

        [[ -n $base ]] || continue

        # Skip module directories left behind by removed kernels.
        if pacman -Q "$base" &>/dev/null; then
            KERNEL_VERSIONS+=("$kver")
        fi
    done

    if (( ${#KERNEL_VERSIONS[@]} == 0 )); then
        die "No installed kernel found under /usr/lib/modules."
    fi
}

# Blacklisting nouveau without a replacement driver means no GPU driver at all.
require_replacement_driver() {
    local kver
    local -a missing=()

    for kver in "${KERNEL_VERSIONS[@]}"; do
        if ! modinfo -k "$kver" nvidia_drm &>/dev/null; then
            missing+=("$kver")
        fi
    done

    if (( ${#missing[@]} == 0 )); then
        log OK "NVIDIA kernel modules found for all installed kernels."
        return 0
    fi

    log ERROR "NVIDIA kernel modules are missing for: ${missing[*]}"

    if [[ $FORCE == true ]]; then
        log WARN "--force given: continuing anyway."
        return 0
    fi

    if [[ $DRY_RUN == true ]]; then
        log WARN "[dry-run] a real run would stop here. Run nvidia.sh first."
        return 0
    fi

    log ERROR "Refusing to blacklist nouveau: the system could boot without a GPU driver."
    log ERROR "Install the NVIDIA driver first (nvidia.sh), or use --force."
    die "NVIDIA driver not available."
}

configure_nouveau() {
    local config lines

    config="$(modprobe -c 2>/dev/null || true)"
    lines="$(missing_nouveau_lines "$config")"

    if [[ -z $lines ]]; then
        log INFO "nouveau is already fully blacklisted; nothing to do."
        return 1
    fi

    log INFO "Blacklisting nouveau via $DROPIN"

    if [[ $DRY_RUN == true ]]; then
        log INFO "[dry-run] would write:"
        printf '    %s\n' "$lines" >&2
        return 0
    fi

    printf '%s\n' "$lines" | sudo tee "$DROPIN" >/dev/null
    sudo chmod 0644 -- "$DROPIN"
    log OK "Wrote $DROPIN"
}

rebuild_initramfs() {
    if ! command -v mkinitcpio >/dev/null 2>&1; then
        log WARN "mkinitcpio not found. Regenerate your initramfs manually before rebooting."
        return 0
    fi

    run_logged sudo mkinitcpio -P ||
        die "mkinitcpio failed. Do NOT reboot until this is fixed (see $LOG)."
}

main() {
    local changed=0

    parse_arguments "$@"

    mkdir -p -- "$LOG_DIR"
    log INFO "Log file: $LOG"

    if [[ $DRY_RUN == true ]]; then
        log WARN "Dry-run mode: the system will not be modified."
    fi

    check_environment
    collect_kernels
    require_replacement_driver

    # configure_nouveau returns 1 when there was nothing to change.
    if configure_nouveau; then
        changed=1
    fi

    if (( changed == 1 )); then
        rebuild_initramfs

        if grep -q '^nouveau ' /proc/modules 2>/dev/null; then
            log WARN "nouveau is loaded right now; it stays loaded until you reboot."
        fi

        log OK "nouveau blacklisted. A REBOOT is required."
    fi
}

# Run only when executed, so the helper can be sourced for testing.
if [[ ${BASH_SOURCE[0]} == "$0" ]]; then
    main "$@"
fi
