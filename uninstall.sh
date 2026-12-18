#!/usr/bin/env bash
#
# HETFS Arch-Hyprland Selective Uninstaller
#
# Remove selected packages and user configuration directories installed or
# managed by this repository. Configuration is backed up by default.
# System-wide NVIDIA, bootloader, display-manager, audio and theme rollback is
# intentionally outside this script's scope.
#
# Requirements: Bash 4.4+, Arch Linux, pacman, sudo, whiptail (interactive).
#
# Usage:
#   ./uninstall.sh
#   ./uninstall.sh --list
#   ./uninstall.sh --packages waybar,rofi-wayland --directories waybar,rofi
#   ./uninstall.sh --packages waybar --dry-run
#   ./uninstall.sh --directories hypr --purge
#   ./uninstall.sh --yes --packages waybar --directories waybar
#
# Exit codes: 0 success | 1 operation/preflight failure | 2 usage error

set -Eeuo pipefail
IFS=$'\n\t'
umask 077

readonly SCRIPT_NAME="${0##*/}"
readonly MIN_BASH_MAJOR=4
readonly MIN_BASH_MINOR=4

readonly -a AVAILABLE_PACKAGES=(
    bottom brightnessctl cava cliphist fastfetch ffmpegthumbnailer grim
    imagemagick wezterm neovim kvantum mousepad mpv mpv-mpris
    network-manager-applet nvtop nwg-displays nwg-look pamixer
    pokemon-colorscripts-git pavucontrol playerctl pyprland qalculate-gtk
    qt5ct qt6ct quickshell rofi-wayland slurp swappy swaync swww thunar
    thunar-archive-plugin thunar-volman tumbler wallust waybar wl-clipboard
    wlogout xdg-desktop-portal-hyprland yad yt-dlp xarchiver hypridle
    hyprlock hyprpolkitagent hyprland
)

readonly -a AVAILABLE_DIRECTORIES=(
    hypr waybar wezterm nvim rofi swaync thunar fastfetch swww kitty
)

DRY_RUN=false
ASSUME_YES=false
PURGE=false
LIST_ONLY=false
LOG_FILE=""
BACKUP_DIR=""

CONFIG_ROOT=""
BACKUP_ROOT=""

declare -a SELECTED_PACKAGES=()
declare -a SELECTED_DIRECTORIES=()
declare -a INSTALLED_TARGETS=()
declare -a PACKAGE_PLAN=()

declare -i packages_removed=0 packages_skipped=0 package_errors=0
declare -i directories_backed_up=0 directories_purged=0

declare -i directories_skipped=0 directory_errors=0

# ---------------------------------------------------------------------------
# Output and logging
# ---------------------------------------------------------------------------

log() {
    local level="$1"
    shift
    local line
    line="$(date '+%Y-%m-%d %H:%M:%S') [$level] $*"
    printf '%s\n' "$line"
    if [[ -n "$LOG_FILE" ]]; then
        printf '%s\n' "$line" >>"$LOG_FILE"
    fi
}

info()    { log INFO "$*"; }
success() { log OK "$*"; }
warning() { log WARN "$*"; }
error()   { log ERROR "$*" >&2; }

usage() {
    cat <<EOF_USAGE
$SCRIPT_NAME - HETFS Arch-Hyprland selective uninstaller

Usage:
  $SCRIPT_NAME [OPTIONS]

Options:
  -h, --help                 Show this help.
      --list                 List selectable packages and directories.
      --packages LIST        Comma- or space-separated package names.
      --directories LIST     Comma- or space-separated config directory names.
      --dry-run              Preview actions without changing the filesystem.
      --purge                Permanently delete selected config directories.
      --yes                  Skip confirmation prompts. Requires explicit selections.

Default directory behavior:
  Selected directories are moved to a unique backup under:
  ~/.config-backups/hetfs-uninstall-<timestamp>-<random>/

Package removal:
  Selected installed packages are removed in one pacman -Rns transaction.
  Review the pacman removal plan before confirming. Dependencies selected by
  pacman may also be removed. No orphan cleanup or system upgrade is run.

Safety:
  - Run as a regular user, not root.
  - Only names in the built-in allowlists are accepted.
  - Symbolic-link config roots and targets are rejected.
  - Dry-run does not create logs, backups, or temporary files.
  - System-wide configuration is not modified by this script.
EOF_USAGE
}

list_options() {
    printf 'Packages:\n'
    printf '  %s\n' "${AVAILABLE_PACKAGES[@]}"
    printf '\nConfiguration directories:\n'
    printf '  %s\n' "${AVAILABLE_DIRECTORIES[@]}"
}

# ---------------------------------------------------------------------------
# Argument parsing and selection validation
# ---------------------------------------------------------------------------

contains() {
    local needle="$1" item
    shift
    for item in "$@"; do
        [[ "$item" == "$needle" ]] && return 0
    done
    return 1
}

parse_csv() {
    local raw="$1" output_name="$2" token
    local -n output="$output_name"
    local normalized="${raw//,/ }"
    local -a values=()
    output=()
    read -r -a values <<<"$normalized"
    for token in "${values[@]}"; do
        [[ -n "$token" ]] || continue
        if ! contains "$token" "${output[@]}"; then
            output+=("$token")
        fi
    done
}

validate_selection() {
    local kind="$1" item
    shift
    local -n selection="$kind"
    local -a allowed=("$@")
    for item in "${selection[@]}"; do
        if ! contains "$item" "${allowed[@]}"; then
            error "Unsupported $kind entry: $item"
            return 1
        fi
    done
}

parse_arguments() {
    local packages_arg="" directories_arg=""
    local packages_set=false directories_set=false

    while (($#)); do
        case "$1" in
            -h|--help) usage; exit 0 ;;
            --list) LIST_ONLY=true; shift ;;
            --dry-run) DRY_RUN=true; shift ;;
            --purge) PURGE=true; shift ;;
            --yes|-y) ASSUME_YES=true; shift ;;
            --packages)
                (($# >= 2)) || { error "--packages requires a value."; return 2; }
                packages_arg="$2"; packages_set=true; shift 2 ;;
            --directories)
                (($# >= 2)) || { error "--directories requires a value."; return 2; }
                directories_arg="$2"; directories_set=true; shift 2 ;;
            --)
                shift
                (($# == 0)) || { error "Unexpected positional arguments."; return 2; }
                ;;
            *) error "Unknown option: $1"; usage >&2; return 2 ;;
        esac
    done

    if [[ "$LIST_ONLY" == true ]]; then
        [[ "$DRY_RUN" == false && "$PURGE" == false && "$ASSUME_YES" == false &&
           "$packages_set" == false && "$directories_set" == false ]] || {
            error "--list cannot be combined with other options."; return 2;
        }
        list_options
        exit 0
    fi

    if [[ "$packages_set" == true ]]; then
        parse_csv "$packages_arg" SELECTED_PACKAGES
    fi
    if [[ "$directories_set" == true ]]; then
        parse_csv "$directories_arg" SELECTED_DIRECTORIES
    fi

    if [[ "$ASSUME_YES" == true && "$packages_set" == false && "$directories_set" == false ]]; then
        error "--yes requires explicit --packages and/or --directories selections."
        return 2
    fi

    validate_selection SELECTED_PACKAGES "${AVAILABLE_PACKAGES[@]}" || return 2
    validate_selection SELECTED_DIRECTORIES "${AVAILABLE_DIRECTORIES[@]}" || return 2

    # If no explicit selections were supplied, use the interactive workflow.
    if [[ "$packages_set" == false && "$directories_set" == false && "$ASSUME_YES" == false ]]; then
        INTERACTIVE_SELECTION=true
    else
        INTERACTIVE_SELECTION=false
    fi
}

INTERACTIVE_SELECTION=false

# ---------------------------------------------------------------------------
# Environment and path validation
# ---------------------------------------------------------------------------

check_environment() {
    if (( BASH_VERSINFO[0] < MIN_BASH_MAJOR )) ||
       (( BASH_VERSINFO[0] == MIN_BASH_MAJOR && BASH_VERSINFO[1] < MIN_BASH_MINOR )); then
        error "Bash ${MIN_BASH_MAJOR}.${MIN_BASH_MINOR} or newer is required."
        return 1
    fi
    if (( EUID == 0 )); then
        error "Do not run this uninstaller as root. Run it as your regular user."
        return 1
    fi
    if [[ -z "${HOME:-}" || "$HOME" != /* || ! -d "$HOME" ]]; then
        error "HOME is unset or invalid."
        return 1
    fi
    if [[ ! -f /etc/arch-release ]]; then
        error "This uninstaller supports Arch Linux only."
        return 1
    fi

    local cmd
    for cmd in pacman date realpath mkdir mktemp mv rm tee; do
        command -v "$cmd" >/dev/null 2>&1 || { error "Required command not found: $cmd"; return 1; }
    done
    if [[ "$DRY_RUN" == false ]]; then
        command -v sudo >/dev/null 2>&1 || { error "Required command not found: sudo"; return 1; }
    fi

    local home_real
    home_real="$(realpath -e -- "$HOME")" || { error "Cannot resolve HOME."; return 1; }
    [[ "$home_real" != / ]] || { error "Refusing HOME=/ for safety."; return 1; }

    CONFIG_ROOT="$home_real/.config"
    BACKUP_ROOT="$home_real/.config-backups"

    if [[ -L "$CONFIG_ROOT" ]]; then
        error "Refusing symbolic-link config root: $CONFIG_ROOT"
        return 1
    fi
    if [[ -e "$CONFIG_ROOT" && ! -d "$CONFIG_ROOT" ]]; then
        error "Config root exists but is not a directory: $CONFIG_ROOT"
        return 1
    fi
    if [[ -L "$BACKUP_ROOT" ]]; then
        error "Refusing symbolic-link backup root: $BACKUP_ROOT"
        return 1
    fi
    if [[ -e "$BACKUP_ROOT" && ! -d "$BACKUP_ROOT" ]]; then
        error "Backup root exists but is not a directory: $BACKUP_ROOT"
        return 1
    fi
}

initialize_logging() {
    local log_dir="$HOME/.hyprland-uninstall-logs"
    [[ ! -L "$log_dir" ]] || { error "Log directory is a symbolic link: $log_dir"; return 1; }
    mkdir -p -- "$log_dir" || { error "Cannot create log directory."; return 1; }
    [[ -d "$log_dir" && ! -L "$log_dir" ]] || { error "Invalid log directory."; return 1; }
    LOG_FILE="$(mktemp "$log_dir/uninstall-$(date +%Y%m%d-%H%M%S)-XXXXXX.log")" || {
        error "Cannot create log file."; return 1;
    }
    chmod 0600 -- "$LOG_FILE" || { error "Cannot secure log file."; return 1; }
    info "Uninstaller started. Log: $LOG_FILE"
}

# ---------------------------------------------------------------------------
# Interactive selection
# ---------------------------------------------------------------------------

select_with_whiptail() {
    local kind="$1" title="$2" prompt="$3" height="$4" width="$5" list_height="$6"
    shift 6
    local -n destination="$kind"
    local -a choices=() selected=()
    local item result rc

    command -v whiptail >/dev/null 2>&1 || { error "whiptail is required for interactive selection."; return 1; }
    for item in "$@"; do choices+=("$item" "$item" OFF); done

    if result="$(whiptail --title "$title" --separate-output --checklist "$prompt" \
        "$height" "$width" "$list_height" "${choices[@]}" 3>&1 1>&2 2>&3)"; then
        :
    else
        rc=$?
        (( rc == 1 || rc == 255 )) && return 2
        error "Selection dialog failed."
        return 1
    fi

    destination=()
    if [[ -n "$result" ]]; then
        mapfile -t selected <<<"$result"
        for item in "${selected[@]}"; do
            contains "$item" "$@" || { error "Invalid selection returned by whiptail: $item"; return 1; }
            destination+=("$item")
        done
    fi
}

interactive_select() {
    local rc
    if select_with_whiptail SELECTED_PACKAGES "Select packages" \
        "Select installed packages to remove." 35 90 25 "${AVAILABLE_PACKAGES[@]}"; then
        :
    else
        rc=$?
        (( rc == 2 )) && { info "Package selection cancelled."; return 2; }
        return 1
    fi

    if select_with_whiptail SELECTED_DIRECTORIES "Select configuration" \
        "Select directories under ~/.config. They are backed up unless --purge is used." \
        20 80 15 "${AVAILABLE_DIRECTORIES[@]}"; then
        :
    else
        rc=$?
        (( rc == 2 )) && { info "Directory selection cancelled."; return 2; }
        return 1
    fi
}

# ---------------------------------------------------------------------------
# Package planning and removal
# ---------------------------------------------------------------------------

collect_installed_targets() {
    local package
    INSTALLED_TARGETS=()
    for package in "${SELECTED_PACKAGES[@]}"; do
        if pacman -Qq -- "$package" >/dev/null 2>&1; then
            INSTALLED_TARGETS+=("$package")
        else
            ((packages_skipped += 1))
            info "Package is not installed; skipping: $package"
        fi
    done
}

plan_package_removal() {
    local output package
    PACKAGE_PLAN=()
    ((${#INSTALLED_TARGETS[@]})) || return 0

    if ! output="$(pacman -Rns -p --print-format '%n' -- "${INSTALLED_TARGETS[@]}")"; then
        error "pacman could not calculate the removal transaction. No packages were removed."
        return 1
    fi

    while IFS= read -r package; do
        [[ -n "$package" ]] || continue
        contains "$package" "${PACKAGE_PLAN[@]}" || PACKAGE_PLAN+=("$package")
    done <<<"$output"

    if ((${#PACKAGE_PLAN[@]} == 0)); then
        error "pacman returned an empty removal plan for installed targets."
        return 1
    fi
}

show_plan() {
    printf '\nPackage removal plan (%d package(s)):\n' "${#PACKAGE_PLAN[@]}"
    if ((${#PACKAGE_PLAN[@]})); then
        printf '  %s\n' "${PACKAGE_PLAN[@]}"
    else
        printf '  (none)\n'
    fi

    printf '\nConfiguration directories:\n'
    if ((${#SELECTED_DIRECTORIES[@]})); then
        local item target
        for item in "${SELECTED_DIRECTORIES[@]}"; do
            target="$CONFIG_ROOT/$item"
            if [[ -L "$target" ]]; then
                printf '  %s [REFUSED: symbolic link]\n' "$target"
            elif [[ -d "$target" ]]; then
                if [[ "$PURGE" == true ]]; then
                    printf '  %s [PERMANENT DELETE]\n' "$target"
                else
                    printf '  %s [BACKUP AND REMOVE FROM CONFIG]\n' "$target"
                fi
            else
                printf '  %s [NOT PRESENT]\n' "$target"
            fi
        done
    else
        printf '  (none)\n'
    fi
    printf '\n'
}

confirm_plan() {
    local answer
    if [[ "$ASSUME_YES" == true || "$DRY_RUN" == true ]]; then return 0; fi

    if [[ -t 0 && -t 1 ]] && command -v whiptail >/dev/null 2>&1; then
        whiptail --title "Confirm uninstallation" --yesno \
            "Review the package and configuration plan in the terminal.\n\nContinue?" 12 72
        return $?
    fi

    read -r -p "Continue with these operations? [y/N] " answer || return 1
    [[ "$answer" =~ ^([yY]|[yY][eE][sS])$ ]]
}

remove_packages() {
    ((${#INSTALLED_TARGETS[@]})) || return 0
    if [[ "$DRY_RUN" == true ]]; then
        info "[dry-run] Would run: sudo pacman -Rns --noconfirm -- ${INSTALLED_TARGETS[*]}"
        return 0
    fi

    info "Removing selected packages in one pacman transaction."
    if sudo pacman -Rns --noconfirm -- "${INSTALLED_TARGETS[@]}"; then
        local package
        for package in "${INSTALLED_TARGETS[@]}"; do
            if pacman -Qq -- "$package" >/dev/null 2>&1; then
                error "Package remains installed after transaction: $package"
                ((package_errors += 1))
            else
                success "Removed package: $package"
                ((packages_removed += 1))
            fi
        done
    else
        error "pacman reported a transaction failure. Checking actual package state."
        local package
        for package in "${INSTALLED_TARGETS[@]}"; do
            if pacman -Qq -- "$package" >/dev/null 2>&1; then
                error "Still installed: $package"
                ((package_errors += 1))
            else
                warning "No longer installed despite transaction error: $package"
                ((packages_removed += 1))
            fi
        done
    fi
}

# ---------------------------------------------------------------------------
# Configuration backup / purge
# ---------------------------------------------------------------------------

prepare_backup_directory() {
    [[ "$PURGE" == true ]] && return 0
    ((${#SELECTED_DIRECTORIES[@]})) || return 0
    [[ "$DRY_RUN" == true ]] && return 0

    if [[ -L "$BACKUP_ROOT" ]]; then
        error "Refusing symbolic-link backup root: $BACKUP_ROOT"
        return 1
    fi
    mkdir -p -m 0700 -- "$BACKUP_ROOT" || { error "Cannot create backup root."; return 1; }
    [[ -d "$BACKUP_ROOT" && ! -L "$BACKUP_ROOT" ]] || { error "Invalid backup root."; return 1; }

    BACKUP_DIR="$(mktemp -d "$BACKUP_ROOT/hetfs-uninstall-$(date +%Y%m%d-%H%M%S)-XXXXXX")" || {
        error "Cannot create unique backup directory."; return 1;
    }
    chmod 0700 -- "$BACKUP_DIR" || { error "Cannot secure backup directory."; return 1; }
    info "Configuration backup directory: $BACKUP_DIR"
}

remove_directories() {
    local name target destination
    for name in "${SELECTED_DIRECTORIES[@]}"; do
        # The allowlist is checked again immediately before path construction.
        if ! contains "$name" "${AVAILABLE_DIRECTORIES[@]}"; then
            error "Refusing unapproved configuration directory: $name"
            ((directory_errors += 1))
            continue
        fi

        target="$CONFIG_ROOT/$name"
        if [[ -L "$target" ]]; then
            error "Refusing symbolic-link target: $target"
            ((directory_errors += 1))
            continue
        fi
        if [[ ! -e "$target" ]]; then
            ((directories_skipped += 1))
            info "Configuration directory not present: $target"
            continue
        fi
        if [[ ! -d "$target" ]]; then
            error "Target is not a directory: $target"
            ((directory_errors += 1))
            continue
        fi

        if [[ "$DRY_RUN" == true ]]; then
            if [[ "$PURGE" == true ]]; then
                info "[dry-run] Would permanently delete: $target"
            else
                info "[dry-run] Would move $target into $BACKUP_ROOT/"
            fi
            continue
        fi

        if [[ "$PURGE" == true ]]; then
            warning "Permanently deleting configuration directory: $target"
            if rm -rf --one-file-system -- "$target" && [[ ! -e "$target" && ! -L "$target" ]]; then
                ((directories_purged += 1))
                success "Purged: $target"
            else
                error "Failed to purge: $target"
                ((directory_errors += 1))
            fi
        else
            destination="$BACKUP_DIR/$name"
            if [[ -e "$destination" || -L "$destination" ]]; then
                error "Backup destination already exists; refusing overwrite: $destination"
                ((directory_errors += 1))
                continue
            fi
            if mv -T -- "$target" "$destination"; then
                ((directories_backed_up += 1))
                success "Backed up: $target -> $destination"
            else
                error "Failed to back up: $target"
                ((directory_errors += 1))
            fi
        fi
    done
}

# ---------------------------------------------------------------------------
# Summary and entry point
# ---------------------------------------------------------------------------

show_summary() {
    local total_errors=$((package_errors + directory_errors))
    printf '\nUninstallation summary\n'
    if [[ "$DRY_RUN" == true ]]; then
        printf '  Packages planned:       %d\n' "${#PACKAGE_PLAN[@]}"
        printf '  Directories selected:   %d\n' "${#SELECTED_DIRECTORIES[@]}"
        printf '  Changes performed:      0 (dry-run)\n'
    else
        printf '  Packages removed:       %d\n' "$packages_removed"
        printf '  Directories backed up:  %d\n' "$directories_backed_up"
        printf '  Directories purged:     %d\n' "$directories_purged"
    fi
    printf '  Packages not installed: %d\n' "$packages_skipped"
    printf '  Package errors:         %d\n' "$package_errors"
    printf '  Directories skipped:    %d\n' "$directories_skipped"
    printf '  Directory errors:       %d\n' "$directory_errors"
    if [[ -n "$BACKUP_DIR" ]]; then printf '  Backup location:        %s\n' "$BACKUP_DIR"; fi
    if [[ -n "$LOG_FILE" ]]; then printf '  Log file:               %s\n' "$LOG_FILE"; fi
    if (( total_errors > 0 )); then
        error "Uninstallation completed with errors."
        return 1
    fi
    if [[ "$DRY_RUN" == true ]]; then
        success "Dry-run completed. No changes were made."
    else
        success "Selected operations completed."
    fi
}

main() {
    local rc
    parse_arguments "$@" || return $?
    check_environment || return 1

    if [[ "$DRY_RUN" == false ]]; then
        initialize_logging || return 1
    else
        info "Dry-run enabled: no log, backup, or system changes will be created."
    fi

    if [[ "$INTERACTIVE_SELECTION" == true ]]; then
        interactive_select || {
            rc=$?
            (( rc == 2 )) && { info "No changes made."; return 0; }
            return 1
        }
    fi

    if ((${#SELECTED_PACKAGES[@]} == 0 && ${#SELECTED_DIRECTORIES[@]} == 0)); then
        info "No packages or configuration directories selected."
        return 0
    fi

    if ((${#SELECTED_PACKAGES[@]})); then
        collect_installed_targets
        plan_package_removal || return 1
    fi

    show_plan
    if ! confirm_plan; then
        info "Confirmation declined. No changes made."
        return 0
    fi

    if [[ "$DRY_RUN" == false && ${#INSTALLED_TARGETS[@]} -gt 0 ]]; then
        sudo -v || { error "Sudo authentication failed."; return 1; }
    fi

    prepare_backup_directory || return 1
    remove_packages
    remove_directories
    show_summary
}

main "$@"
