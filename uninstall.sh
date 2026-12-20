#!/usr/bin/env bash
#
# HETFS Arch-Hyprland Selective Uninstaller
#
# Remove selected packages and HETFS-managed user configuration.
# Configuration directories are backed up by default.
#
# Scope:
#   - Remove explicitly selected packages from the allowlist.
#   - Back up or purge explicitly selected HETFS-managed config directories.
#   - Do not roll back system-wide NVIDIA, bootloader, display-manager,
#     audio, GTK theme, icon, or cursor configuration.
#   - Do not remove external Hyprland-Dots configuration.
#
# Requirements:
#   - Bash 4.4+
#   - Arch Linux
#   - pacman
#   - sudo (only when removing packages)
#   - whiptail (interactive mode)
#
# Usage:
#   ./uninstall.sh
#   ./uninstall.sh --list
#   ./uninstall.sh --packages waybar,rofi-wayland
#   ./uninstall.sh --packages "waybar rofi-wayland" --dry-run
#   ./uninstall.sh --directories Thunar,xfce4
#   ./uninstall.sh --directories Thunar --purge
#   ./uninstall.sh --yes --packages waybar --directories Thunar
#
# Exit codes:
#   0 - Success, no changes, or user cancellation.
#   1 - Environment, preflight, or operation failure.
#   2 - Invalid command-line usage.

set -Eeuo pipefail
IFS=$' \t\n'
umask 077

# ---------------------------------------------------------------------------
# Constants
# ---------------------------------------------------------------------------

readonly SCRIPT_NAME="${0##*/}"
readonly MIN_BASH_MAJOR=4
readonly MIN_BASH_MINOR=4

# Package candidates from the HETFS Hyprland package collections and
# explicitly supported desktop utilities.
#
# This is an operator-controlled removal allowlist, not proof that every
# package was installed by this repository. Only selected installed packages
# are passed to pacman.
readonly -a AVAILABLE_PACKAGES=(
    bc
    bottom
    brightnessctl
    bluez
    bluez-utils
    blueman
    cava
    cliphist
    curl
    ffmpegthumbnailer
    fastfetch
    gvfs
    gvfs-mtp
    grim
    hypridle
    hyprland
    hyprlock
    hyprpolkitagent
    hyprcursor
    hyprgraphics
    hyprlang
    hyprutils
    hyprwayland-scanner
    hyprland-protocols
    hyprland-qt-support
    hyprland-qtutils
    imagemagick
    inxi
    jq
    kvantum
    libspng
    loupe
    mousepad
    mpv
    mpv-mpris
    network-manager-applet
    neovim
    noto-fonts
    noto-fonts-emoji
    nvtop
    nwg-displays
    nwg-look
    pamixer
    pavucontrol
    playerctl
    python-requests
    python-pyquery
    qalculate-gtk
    qt5ct
    qt6ct
    qt6-svg
    quickshell
    rofi-wayland
    slurp
    swappy
    swaync
    swww
    thunar
    thunar-archive-plugin
    thunar-volman
    tumbler
    wallust
    waybar
    wezterm
    wl-clipboard
    wlogout
    xarchiver
    xdg-desktop-portal-gtk
    xdg-desktop-portal-hyprland
    xdg-user-dirs
    xdg-utils
    yad
    yt-dlp
    unzip
    wget
    zsh
)

# These are the directories provisioned by the repository's Thunar module.
#
# Hyprland-Dots and other user-managed configuration are intentionally
# excluded. Do not add a directory here unless an HETFS module owns it.
readonly -a AVAILABLE_DIRECTORIES=(
    gtk-3.0
    Thunar
    xfce4
)

# ---------------------------------------------------------------------------
# Runtime state
# ---------------------------------------------------------------------------

DRY_RUN=false
ASSUME_YES=false
PURGE=false
LIST_ONLY=false
INTERACTIVE_SELECTION=false

LOG_FILE=""
BACKUP_DIR=""

CONFIG_ROOT=""
BACKUP_ROOT=""
STATE_ROOT=""

declare -a SELECTED_PACKAGES=()
declare -a SELECTED_DIRECTORIES=()
declare -a INSTALLED_TARGETS=()
declare -a PACKAGE_PLAN=()

declare -i packages_removed=0
declare -i packages_skipped=0
declare -i package_errors=0
declare -i directories_backed_up=0
declare -i directories_purged=0
declare -i directories_skipped=0
declare -i directory_errors=0

# ---------------------------------------------------------------------------
# Output and logging
# ---------------------------------------------------------------------------

log() {
    local level="$1"
    shift

    local line
    line="$(date '+%Y-%m-%d %H:%M:%S') [${level}] $*"

    printf '%s\n' "$line"

    if [[ -n "$LOG_FILE" ]]; then
        if ! printf '%s\n' "$line" >>"$LOG_FILE"; then
            printf '[ERROR] Unable to write to log: %s\n' "$LOG_FILE" >&2
            return 1
        fi
    fi
}

info() {
    log INFO "$@"
}

success() {
    log OK "$@"
}

warning() {
    log WARN "$@"
}

error() {
    log ERROR "$@" >&2
}

usage() {
    cat <<EOF_USAGE
${SCRIPT_NAME} - HETFS Arch-Hyprland selective uninstaller

Usage:
  ${SCRIPT_NAME} [OPTIONS]

Options:
  -h, --help                  Show this help.
      --list                  List selectable packages and directories.
      --packages LIST         Comma- or space-separated package names.
      --directories LIST      Comma- or space-separated config directories.
      --dry-run               Preview actions without changing the system.
      --purge                 Permanently delete selected config directories.
      --yes, -y               Skip confirmation. Requires explicit selections.

Configuration:
  Default: move selected directories into a unique backup directory:
  <XDG_CONFIG_HOME>/.hetfs-uninstall-backups/<timestamp>-<random>/

  XDG_CONFIG_HOME defaults to ~/.config.

Packages:
  Selected installed packages are removed in one pacman -Rns transaction.
  Review the removal plan carefully. Pacman may also remove dependencies.
  No orphan cleanup or full system upgrade is performed.

Safety:
  - Run as a regular user, not root.
  - Only allowlisted package and directory names are accepted.
  - Configuration targets that are symbolic links are refused.
  - Dry-run creates no logs, backups, temporary files, or system changes.
  - Hyprland-Dots and system-wide configuration are outside this script's scope.
EOF_USAGE
}

list_options() {
    printf 'Selectable packages:\n'
    printf '  %s\n' "${AVAILABLE_PACKAGES[@]}"

    printf '\nHETFS-managed configuration directories:\n'
    printf '  %s\n' "${AVAILABLE_DIRECTORIES[@]}"
}

# ---------------------------------------------------------------------------
# General helpers
# ---------------------------------------------------------------------------

contains() {
    local needle="$1"
    shift

    local item

    for item in "$@"; do
        [[ "$item" == "$needle" ]] && return 0
    done

    return 1
}

parse_list() {
    local raw="$1"
    local destination_name="$2"

    local -n destination="$destination_name"

    local token
    local -a values=()

    destination=()

    # Use a local IFS so global shell parsing behavior is not changed.
    local IFS=', '
    read -r -a values <<<"$raw"

    for token in "${values[@]}"; do
        [[ -n "$token" ]] || continue

        if ! contains "$token" "${destination[@]}"; then
            destination+=("$token")
        fi
    done
}

validate_selection() {
    local selection_name="$1"
    shift

    local -n selection="$selection_name"

    local item

    for item in "${selection[@]}"; do
        if ! contains "$item" "$@"; then
            error "Unsupported ${selection_name} entry: ${item}"
            return 1
        fi
    done

    return 0
}

# ---------------------------------------------------------------------------
# Argument parsing
# ---------------------------------------------------------------------------

parse_arguments() {
    local packages_arg=""
    local directories_arg=""

    local packages_set=false
    local directories_set=false

    while (($#)); do
        case "$1" in
            -h|--help)
                usage
                exit 0
                ;;

            --list)
                LIST_ONLY=true
                shift
                ;;

            --dry-run)
                DRY_RUN=true
                shift
                ;;

            --purge)
                PURGE=true
                shift
                ;;

            --yes|-y)
                ASSUME_YES=true
                shift
                ;;

            --packages)
                if (($# < 2)); then
                    error "--packages requires a value."
                    return 2
                fi

                if [[ "$packages_set" == true ]]; then
                    error "--packages may only be specified once."
                    return 2
                fi

                packages_arg="$2"
                packages_set=true
                shift 2
                ;;

            --directories)
                if (($# < 2)); then
                    error "--directories requires a value."
                    return 2
                fi

                if [[ "$directories_set" == true ]]; then
                    error "--directories may only be specified once."
                    return 2
                fi

                directories_arg="$2"
                directories_set=true
                shift 2
                ;;

            --)
                shift

                if (($#)); then
                    error "Unexpected positional arguments."
                    return 2
                fi
                ;;

            *)
                error "Unknown option: $1"
                usage >&2
                return 2
                ;;
        esac
    done

    if [[ "$LIST_ONLY" == true ]]; then
        if [[ "$DRY_RUN" == true ||
              "$PURGE" == true ||
              "$ASSUME_YES" == true ||
              "$packages_set" == true ||
              "$directories_set" == true ]]; then
            error "--list cannot be combined with other options."
            return 2
        fi

        list_options
        exit 0
    fi

    if [[ "$packages_set" == true ]]; then
        parse_list "$packages_arg" SELECTED_PACKAGES

        if ((${#SELECTED_PACKAGES[@]} == 0)); then
            error "--packages did not contain any package names."
            return 2
        fi
    fi

    if [[ "$directories_set" == true ]]; then
        parse_list "$directories_arg" SELECTED_DIRECTORIES

        if ((${#SELECTED_DIRECTORIES[@]} == 0)); then
            error "--directories did not contain any directory names."
            return 2
        fi
    fi

    if [[ "$ASSUME_YES" == true &&
          "$packages_set" == false &&
          "$directories_set" == false ]]; then
        error "--yes requires explicit --packages and/or --directories."
        return 2
    fi

    validate_selection SELECTED_PACKAGES \
        "${AVAILABLE_PACKAGES[@]}" || return 2

    validate_selection SELECTED_DIRECTORIES \
        "${AVAILABLE_DIRECTORIES[@]}" || return 2

    if [[ "$packages_set" == false &&
          "$directories_set" == false &&
          "$ASSUME_YES" == false ]]; then
        INTERACTIVE_SELECTION=true
    fi

    return 0
}

# ---------------------------------------------------------------------------
# Environment and path validation
# ---------------------------------------------------------------------------

check_bash_version() {
    if (( BASH_VERSINFO[0] < MIN_BASH_MAJOR )) ||
       (( BASH_VERSINFO[0] == MIN_BASH_MAJOR &&
          BASH_VERSINFO[1] < MIN_BASH_MINOR )); then
        error "Bash ${MIN_BASH_MAJOR}.${MIN_BASH_MINOR} or newer is required."
        return 1
    fi
}

check_arch_linux() {
    if [[ -f /etc/arch-release ]]; then
        return 0
    fi

    if [[ -r /etc/os-release ]] &&
       grep -Eq '^ID="?arch"?$' /etc/os-release; then
        return 0
    fi

    error "This uninstaller supports Arch Linux only."
    return 1
}

resolve_config_root() {
    local configured_root="${XDG_CONFIG_HOME:-${HOME}/.config}"

    if [[ "$configured_root" != /* ]]; then
        error "XDG_CONFIG_HOME must be an absolute path."
        return 1
    fi

    if [[ -e "$configured_root" ]]; then
        if [[ ! -d "$configured_root" ]]; then
            error "Configuration root is not a directory: $configured_root"
            return 1
        fi

        CONFIG_ROOT="$(realpath -e -- "$configured_root")" || {
            error "Unable to resolve configuration root."
            return 1
        }
    else
        CONFIG_ROOT="$(realpath -m -- "$configured_root")" || {
            error "Unable to normalize configuration root."
            return 1
        }
    fi

    if [[ "$CONFIG_ROOT" == "/" ]]; then
        error "Refusing to use the filesystem root as the configuration root."
        return 1
    fi

    # Keep backups on the same filesystem as the selected configuration
    # directories. This avoids cross-filesystem move behavior.
    BACKUP_ROOT="${CONFIG_ROOT}/.hetfs-uninstall-backups"

    return 0
}

check_environment() {
    check_bash_version || return 1

    if (( EUID == 0 )); then
        error "Do not run this uninstaller as root."
        error "Run it using your regular user account."
        return 1
    fi

    if [[ -z "${HOME:-}" ||
          "$HOME" != /* ||
          ! -d "$HOME" ]]; then
        error "HOME is unset or invalid."
        return 1
    fi

    check_arch_linux || return 1

    local command_name

    for command_name in pacman date realpath mkdir mktemp mv rm chmod; do
        if ! command -v "$command_name" >/dev/null 2>&1; then
            error "Required command not found: $command_name"
            return 1
        fi
    done

    if [[ "$DRY_RUN" == false &&
          ${#SELECTED_PACKAGES[@]} -gt 0 ]]; then
        if ! command -v sudo >/dev/null 2>&1; then
            error "sudo is required to remove packages."
            return 1
        fi
    fi

    resolve_config_root || return 1

    STATE_ROOT="${XDG_STATE_HOME:-${HOME}/.local/state}"

    if [[ "$STATE_ROOT" != /* ]]; then
        error "XDG_STATE_HOME must be an absolute path."
        return 1
    fi

    return 0
}

# ---------------------------------------------------------------------------
# Logging
# ---------------------------------------------------------------------------

initialize_logging() {
    local log_directory="${STATE_ROOT}/hetfs/uninstaller"

    if [[ -L "$STATE_ROOT" ]]; then
        error "Refusing symbolic-link state directory: $STATE_ROOT"
        return 1
    fi

    if [[ -e "$STATE_ROOT" && ! -d "$STATE_ROOT" ]]; then
        error "State path exists but is not a directory: $STATE_ROOT"
        return 1
    fi

    if [[ -L "${STATE_ROOT}/hetfs" ]]; then
        error "Refusing symbolic-link HETFS state directory."
        return 1
    fi

    if [[ -L "$log_directory" ]]; then
        error "Refusing symbolic-link log directory: $log_directory"
        return 1
    fi

    if ! mkdir -p -m 0700 -- "$log_directory"; then
        error "Cannot create log directory: $log_directory"
        return 1
    fi

    [[ -d "$log_directory" && ! -L "$log_directory" ]] || {
        error "Invalid log directory: $log_directory"
        return 1
    }

    LOG_FILE="$(
        mktemp "${log_directory}/uninstall-$(date +%Y%m%d-%H%M%S)-XXXXXX.log"
    )" || {
        error "Cannot create the log file."
        return 1
    }

    chmod 0600 -- "$LOG_FILE" || {
        error "Cannot secure the log file."
        return 1
    }

    info "Uninstaller started."
    info "Log file: $LOG_FILE"
    info "Configuration root: $CONFIG_ROOT"
}

# ---------------------------------------------------------------------------
# Interactive selection
# ---------------------------------------------------------------------------

select_with_whiptail() {
    local destination_name="$1"
    local title="$2"
    local prompt="$3"
    local height="$4"
    local width="$5"
    local list_height="$6"

    shift 6

    local -n destination="$destination_name"

    local item
    local result
    local rc

    local -a choices=()
    local -a selected=()

    if ! command -v whiptail >/dev/null 2>&1; then
        error "whiptail is required for interactive selection."
        return 1
    fi

    for item in "$@"; do
        choices+=("$item" "$item" OFF)
    done

    if result="$(
        whiptail \
            --title "$title" \
            --separate-output \
            --checklist "$prompt" \
            "$height" "$width" "$list_height" \
            "${choices[@]}" \
            3>&1 1>&2 2>&3
    )"; then
        :
    else
        rc=$?

        if (( rc == 1 || rc == 255 )); then
            return 2
        fi

        error "The selection dialog failed."
        return 1
    fi

    destination=()

    if [[ -n "$result" ]]; then
        mapfile -t selected <<<"$result"

        for item in "${selected[@]}"; do
            if ! contains "$item" "$@"; then
                error "Invalid selection returned by whiptail: $item"
                return 1
            fi

            destination+=("$item")
        done
    fi

    return 0
}

interactive_select() {
    local rc

    if select_with_whiptail \
        SELECTED_PACKAGES \
        "Select packages" \
        "Select installed packages to remove." \
        35 90 25 \
        "${AVAILABLE_PACKAGES[@]}"; then
        :
    else
        rc=$?

        if (( rc == 2 )); then
            info "Package selection cancelled."
            return 2
        fi

        return 1
    fi

    if select_with_whiptail \
        SELECTED_DIRECTORIES \
        "Select configuration" \
        "Select HETFS-managed directories under ${CONFIG_ROOT}. They are backed up unless --purge is used." \
        20 85 12 \
        "${AVAILABLE_DIRECTORIES[@]}"; then
        :
    else
        rc=$?

        if (( rc == 2 )); then
            info "Configuration selection cancelled."
            return 2
        fi

        return 1
    fi

    return 0
}

# ---------------------------------------------------------------------------
# Package state and planning
# ---------------------------------------------------------------------------

# Return values:
#   0 - Installed.
#   1 - Not installed.
#   2 - Package query failed.
package_state() {
    local package="$1"
    local rc

    if pacman -Qq -- "$package" >/dev/null 2>&1; then
        return 0
    else
        rc=$?
    fi

    if (( rc == 1 )); then
        return 1
    fi

    error "Unable to query package state: $package (pacman status $rc)"
    return 2
}

collect_installed_targets() {
    local package
    local rc

    INSTALLED_TARGETS=()

    for package in "${SELECTED_PACKAGES[@]}"; do
        if package_state "$package"; then
            INSTALLED_TARGETS+=("$package")
        else
            rc=$?

            if (( rc == 1 )); then
                ((packages_skipped += 1))
                info "Package is not installed; skipping: $package"
            else
                ((package_errors += 1))
                return 1
            fi
        fi
    done

    return 0
}

plan_package_removal() {
    local output
    local package

    PACKAGE_PLAN=()

    ((${#INSTALLED_TARGETS[@]})) || return 0

    if ! output="$(
        pacman -Rns \
            --print \
            --print-format '%n' \
            -- "${INSTALLED_TARGETS[@]}"
    )"; then
        error "pacman could not calculate the removal transaction."
        error "No packages have been removed."
        return 1
    fi

    while IFS= read -r package; do
        [[ -n "$package" ]] || continue

        if ! contains "$package" "${PACKAGE_PLAN[@]}"; then
            PACKAGE_PLAN+=("$package")
        fi
    done <<<"$output"

    if ((${#PACKAGE_PLAN[@]} == 0)); then
        error "pacman returned an empty removal plan for installed targets."
        return 1
    fi

    return 0
}

# ---------------------------------------------------------------------------
# Plan display and confirmation
# ---------------------------------------------------------------------------

show_plan() {
    local item
    local target

    printf '\nPackage removal plan (%d package(s)):\n' \
        "${#PACKAGE_PLAN[@]}"

    if ((${#PACKAGE_PLAN[@]})); then
        printf '  %s\n' "${PACKAGE_PLAN[@]}"
    else
        printf '  (none)\n'
    fi

    printf '\nConfiguration directories:\n'

    if ((${#SELECTED_DIRECTORIES[@]})); then
        for item in "${SELECTED_DIRECTORIES[@]}"; do
            target="${CONFIG_ROOT}/${item}"

            if [[ -L "$target" ]]; then
                printf '  %s [REFUSED: symbolic link]\n' "$target"
            elif [[ -d "$target" ]]; then
                if [[ "$PURGE" == true ]]; then
                    printf '  %s [PERMANENT DELETE]\n' "$target"
                else
                    printf '  %s [BACKUP AND REMOVE]\n' "$target"
                fi
            elif [[ -e "$target" ]]; then
                printf '  %s [REFUSED: NOT A DIRECTORY]\n' "$target"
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

    if [[ "$ASSUME_YES" == true ||
          "$DRY_RUN" == true ]]; then
        return 0
    fi

    if [[ -t 0 && -t 1 ]] &&
       command -v whiptail >/dev/null 2>&1; then
        whiptail \
            --title "Confirm uninstallation" \
            --yesno \
            "Review the package and configuration plan in the terminal.\n\nContinue?" \
            12 72
        return $?
    fi

    if [[ ! -t 0 ]]; then
        error "Confirmation requires a terminal. Use --yes with explicit selections."
        return 1
    fi

    if ! read -r -p "Continue with these operations? [y/N] " answer; then
        return 1
    fi

    [[ "$answer" =~ ^([yY]|[yY][eE][sS])$ ]]
}

# ---------------------------------------------------------------------------
# Package removal
# ---------------------------------------------------------------------------

remove_packages() {
    local package
    local rc

    ((${#INSTALLED_TARGETS[@]})) || return 0

    if [[ "$DRY_RUN" == true ]]; then
        info "[dry-run] Would run: sudo pacman -Rns --noconfirm -- ${INSTALLED_TARGETS[*]}"
        return 0
    fi

    info "Removing selected packages in one pacman transaction."

    if sudo pacman -Rns --noconfirm -- "${INSTALLED_TARGETS[@]}"; then
        :
    else
        rc=$?
        error "pacman reported a transaction failure (status $rc)."
        error "Checking the actual state of the selected packages."
    fi

    for package in "${INSTALLED_TARGETS[@]}"; do
        if package_state "$package"; then
            error "Package remains installed: $package"
            ((package_errors += 1))
        else
            rc=$?

            if (( rc == 1 )); then
                ((packages_removed += 1))
                success "Package is no longer installed: $package"
            else
                error "Unable to verify package state: $package"
                ((package_errors += 1))
            fi
        fi
    done

    return 0
}

# ---------------------------------------------------------------------------
# Configuration backup and purge
# ---------------------------------------------------------------------------

prepare_backup_directory() {
    [[ "$PURGE" == true ]] && return 0
    ((${#SELECTED_DIRECTORIES[@]})) || return 0

    if [[ "$DRY_RUN" == true ]]; then
        return 0
    fi

    if [[ ! -d "$CONFIG_ROOT" ]]; then
        error "Configuration root does not exist: $CONFIG_ROOT"
        return 1
    fi

    if [[ -L "$BACKUP_ROOT" ]]; then
        error "Refusing symbolic-link backup root: $BACKUP_ROOT"
        return 1
    fi

    if [[ -e "$BACKUP_ROOT" && ! -d "$BACKUP_ROOT" ]]; then
        error "Backup path exists but is not a directory: $BACKUP_ROOT"
        return 1
    fi

    if ! mkdir -p -m 0700 -- "$BACKUP_ROOT"; then
        error "Cannot create backup root: $BACKUP_ROOT"
        return 1
    fi

    [[ -d "$BACKUP_ROOT" && ! -L "$BACKUP_ROOT" ]] || {
        error "Invalid backup root: $BACKUP_ROOT"
        return 1
    }

    if ! chmod 0700 -- "$BACKUP_ROOT"; then
        error "Cannot secure backup root: $BACKUP_ROOT"
        return 1
    fi

    BACKUP_DIR="$(
        mktemp -d "${BACKUP_ROOT}/$(date +%Y%m%d-%H%M%S)-XXXXXX"
    )" || {
        error "Cannot create a unique backup directory."
        return 1
    }

    chmod 0700 -- "$BACKUP_DIR" || {
        error "Cannot secure backup directory: $BACKUP_DIR"
        return 1
    }

    info "Configuration backup directory: $BACKUP_DIR"
    return 0
}

remove_directories() {
    local name
    local target
    local destination

    for name in "${SELECTED_DIRECTORIES[@]}"; do
        # Revalidate the allowlist immediately before constructing a path.
        if ! contains "$name" "${AVAILABLE_DIRECTORIES[@]}"; then
            error "Refusing unapproved configuration directory: $name"
            ((directory_errors += 1))
            continue
        fi

        target="${CONFIG_ROOT}/${name}"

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

            if rm -rf --one-file-system -- "$target" &&
               [[ ! -e "$target" && ! -L "$target" ]]; then
                ((directories_purged += 1))
                success "Purged: $target"
            else
                error "Failed to purge: $target"
                ((directory_errors += 1))
            fi

            continue
        fi

        destination="${BACKUP_DIR}/${name}"

        if [[ -e "$destination" || -L "$destination" ]]; then
            error "Backup destination already exists: $destination"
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
    done

    return 0
}

# ---------------------------------------------------------------------------
# Summary
# ---------------------------------------------------------------------------

show_summary() {
    local total_errors=$((package_errors + directory_errors))

    printf '\nUninstallation summary\n'
    printf '%s\n' '----------------------'

    if [[ "$DRY_RUN" == true ]]; then
        printf '  Packages in removal plan: %d\n' "${#PACKAGE_PLAN[@]}"
        printf '  Directories selected:     %d\n' "${#SELECTED_DIRECTORIES[@]}"
        printf '  Changes performed:        0 (dry-run)\n'
    else
        printf '  Packages removed:         %d\n' "$packages_removed"
        printf '  Directories backed up:    %d\n' "$directories_backed_up"
        printf '  Directories purged:       %d\n' "$directories_purged"
    fi

    printf '  Packages not installed:   %d\n' "$packages_skipped"
    printf '  Package errors:           %d\n' "$package_errors"
    printf '  Directories skipped:      %d\n' "$directories_skipped"
    printf '  Directory errors:         %d\n' "$directory_errors"

    if [[ -n "$BACKUP_DIR" ]]; then
        printf '  Backup location:          %s\n' "$BACKUP_DIR"
    fi

    if [[ -n "$LOG_FILE" ]]; then
        printf '  Log file:                 %s\n' "$LOG_FILE"
    fi

    if (( total_errors > 0 )); then
        error "Uninstallation completed with errors."
        return 1
    fi

    if [[ "$DRY_RUN" == true ]]; then
        success "Dry-run completed. No changes were made."
    else
        success "Selected operations completed."
    fi

    return 0
}

# ---------------------------------------------------------------------------
# Entry point
# ---------------------------------------------------------------------------

main() {
    local rc

    parse_arguments "$@" || return $?

    check_environment || return 1

    if [[ "$INTERACTIVE_SELECTION" == true ]]; then
        if interactive_select; then
            :
        else
            rc=$?

            if (( rc == 2 )); then
                info "Selection cancelled. No changes made."
                return 0
            fi

            return 1
        fi
    fi

    if ((${#SELECTED_PACKAGES[@]} == 0 &&
         ${#SELECTED_DIRECTORIES[@]} == 0)); then
        info "No packages or configuration directories selected."
        return 0
    fi

    # Validate package state and calculate the complete pacman plan before
    # asking for confirmation or changing any files.
    if ((${#SELECTED_PACKAGES[@]})); then
        collect_installed_targets || return 1
        plan_package_removal || return 1
    fi

    show_plan

    if ! confirm_plan; then
        info "Confirmation declined. No changes made."
        return 0
    fi

    if [[ "$DRY_RUN" == false &&
          ${#INSTALLED_TARGETS[@]} -gt 0 ]]; then
        if ! sudo -v; then
            error "Sudo authentication failed. No operations were performed."
            return 1
        fi
    fi

    if [[ "$DRY_RUN" == false ]]; then
        initialize_logging || return 1
    else
        info "Dry-run enabled. No logs, backups, or system changes will be created."
    fi

    prepare_backup_directory || return 1

    remove_packages || return 1
    remove_directories || return 1

    show_summary
}

main "$@"
