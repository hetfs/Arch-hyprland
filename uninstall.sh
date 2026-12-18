#!/usr/bin/env bash
#
# HETFS Arch-Hyprland
# Selective Uninstaller
#
# Responsibility:
# - Remove user-selected Arch Linux packages.
# - Remove user-selected HETFS configuration directories.
# - Preserve all unselected packages and configuration files.
# - Report successful and failed removal operations.
#
# Safety:
# - Must run as a regular user.
# - Requires explicit confirmation before removal.
# - Never removes the entire ~/.config directory.
# - Refuses symbolic-link configuration targets.
# - Does not automatically remove orphaned packages.
# - Does not perform system upgrades.
#
# Requirements:
# - Bash 4.4+
# - Arch Linux
# - pacman
# - sudo
# - whiptail
#
# Usage:
#   ./uninstall.sh
#   ./uninstall.sh --help
#

set -Eeuo pipefail
IFS=$' \t\n'
umask 077

# ============================================================
# Constants
# ============================================================

readonly MIN_BASH_MAJOR=4
readonly MIN_BASH_MINOR=4

readonly CONFIG_DIR="${HOME:-}/.config"
readonly LOG_DIR="${HOME:-}/.hyprland-uninstall-logs"

readonly -a AVAILABLE_PACKAGES=(
    bottom
    brightnessctl
    cava
    cliphist
    fastfetch
    ffmpegthumbnailer
    grim
    imagemagick
    wezterm
    neovim
    kvantum
    mousepad
    mpv
    mpv-mpris
    network-manager-applet
    nvtop
    nwg-displays
    nwg-look
    pamixer
    pokemon-colorscripts-git
    pavucontrol
    playerctl
    pyprland
    qalculate-gtk
    qt5ct
    qt6ct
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
    wl-clipboard
    wlogout
    xdg-desktop-portal-hyprland
    yad
    yt-dlp
    xarchiver
    hypridle
    hyprlock
    hyprpolkitagent
    hyprland
)

readonly -a AVAILABLE_DIRECTORIES=(
    hypr
    waybar
    wezterm
    nvim
    rofi
    swaync
    thunar
    fastfetch
    swww
    kitty
)

# ============================================================
# Runtime state
# ============================================================

LOG_FILE=""

declare -a SELECTED_PACKAGES=()
declare -a SELECTED_DIRECTORIES=()

packages_removed=0
packages_skipped=0
package_errors=0

directories_removed=0
directories_skipped=0
directory_errors=0

# ============================================================
# Terminal colors
# ============================================================

OK=""
ERROR=""
NOTE=""
INFO=""
WARN=""
ACTION=""
MAGENTA=""
YELLOW=""
CYAN=""
RESET=""

initialize_colors() {
    [[ -t 1 ]] || return 0
    [[ -n "${TERM:-}" && "$TERM" != "dumb" ]] || return 0

    command -v tput >/dev/null 2>&1 || return 0

    local colors
    local green red yellow blue cyan magenta reset

    colors="$(tput colors 2>/dev/null)" || return 0

    [[ "$colors" =~ ^[0-9]+$ ]] || return 0
    (( colors >= 8 )) || return 0

    green="$(tput setaf 2 2>/dev/null)" || return 0
    red="$(tput setaf 1 2>/dev/null)" || return 0
    yellow="$(tput setaf 3 2>/dev/null)" || return 0
    blue="$(tput setaf 4 2>/dev/null)" || return 0
    cyan="$(tput setaf 6 2>/dev/null)" || return 0
    magenta="$(tput setaf 5 2>/dev/null)" || return 0
    reset="$(tput sgr0 2>/dev/null)" || return 0

    OK="${green}[OK]${reset}"
    ERROR="${red}[ERROR]${reset}"
    NOTE="${yellow}[NOTE]${reset}"
    INFO="${blue}[INFO]${reset}"
    WARN="${red}[WARN]${reset}"
    ACTION="${cyan}[ACTION]${reset}"

    MAGENTA="$magenta"
    YELLOW="$yellow"
    CYAN="$cyan"
    RESET="$reset"
}

# ============================================================
# Output and logging
# ============================================================

log_message() {
    local message="${1:-}"
    local timestamp

    timestamp="$(date '+%Y-%m-%d %H:%M:%S')"

    printf '%s - %s\n' "$timestamp" "$message"

    if [[ -n "$LOG_FILE" ]]; then
        # Keep terminal color escape sequences out of the log.
        local plain_message="$message"
        plain_message="${plain_message//$'\033'"\["[0-9\;]*m/}"

        printf '%s - %s\n' "$timestamp" "$plain_message" >> "$LOG_FILE"
    fi
}

log_command() {
    local rc

    if "$@" 2>&1 | tee -a "$LOG_FILE"; then
        return 0
    else
        rc=$?
        log_message "${ERROR} Command failed with exit code ${rc}: $*"
        return "$rc"
    fi
}

# ============================================================
# Banner
# ============================================================

print_banner() {
    if [[ -t 1 && -n "${TERM:-}" && "$TERM" != "dumb" ]]; then
        clear 2>/dev/null || true
    fi

    printf '\n\n'

    printf '%s\n' \
        "${MAGENTA}╔═════════════════════════════════════════════════════════╗${RESET}" \
        "${MAGENTA}║                                                         ║${RESET}" \
        "${MAGENTA}║              ARCH - HYPRLAND UNINSTALLER                ║${RESET}" \
        "${MAGENTA}║                                                         ║${RESET}" \
        "${MAGENTA}║         Selective package and configuration removal    ║${RESET}" \
        "${MAGENTA}║                                                         ║${RESET}" \
        "${MAGENTA}╚═════════════════════════════════════════════════════════╝${RESET}"

    printf '\n'
}

# ============================================================
# Help
# ============================================================

show_help() {
    cat <<EOF
HETFS Arch-Hyprland Uninstaller

Usage:
  ./uninstall.sh
  ./uninstall.sh --help

Options:
  -h, --help    Display this help message.

Features:
  - Select packages for removal.
  - Select configuration directories for removal.
  - Review selections before removal.
  - Create a timestamped operation log.
  - Report successful and failed operations.

Current desktop tools:
  bottom       System resource monitor
  wezterm      Terminal emulator
  neovim       Text editor

Package removal:
  Uses pacman -Rns for each selected package.

Configuration removal:
  Removes selected directories from:
  $CONFIG_DIR

Safety:
  - Run as a regular user, not root.
  - Symbolic-link configuration targets are rejected.
  - Unselected packages and directories are preserved.
  - Orphaned packages are not removed automatically.
  - No system upgrades are performed.
EOF
}

# ============================================================
# Runtime validation
# ============================================================

check_bash_version() {
    if (( BASH_VERSINFO[0] < MIN_BASH_MAJOR )) ||
       (( BASH_VERSINFO[0] == MIN_BASH_MAJOR &&
          BASH_VERSINFO[1] < MIN_BASH_MINOR )); then

        printf 'Error: Bash %s.%s or newer is required.\n' \
            "$MIN_BASH_MAJOR" "$MIN_BASH_MINOR" >&2

        printf 'Detected: %s\n' "$BASH_VERSION" >&2
        return 1
    fi
}

check_environment() {
    if (( EUID == 0 )); then
        printf '%s Do not run this uninstaller as root.\n' "$ERROR" >&2
        printf 'Run it using your regular user account.\n' >&2
        return 1
    fi

    if [[ -z "${HOME:-}" || ! -d "$HOME" || "$HOME" != /* ]]; then
        printf '%s HOME is unset or invalid.\n' "$ERROR" >&2
        return 1
    fi

    if [[ ! -f /etc/arch-release ]]; then
        printf '%s This uninstaller supports Arch Linux only.\n' "$ERROR" >&2
        return 1
    fi

    local -a required_commands=(
        pacman
        sudo
        whiptail
        date
        mkdir
        mktemp
        chmod
        rm
        tee
    )

    local command_name

    for command_name in "${required_commands[@]}"; do
        if ! command -v "$command_name" >/dev/null 2>&1; then
            printf '%s Required command not found: %s\n' \
                "$ERROR" "$command_name" >&2
            return 1
        fi
    done
}

# ============================================================
# Logging initialization
# ============================================================

initialize_logging() {
    if [[ -L "$LOG_DIR" ]]; then
        printf '%s Log directory must not be a symbolic link.\n' \
            "$ERROR" >&2
        return 1
    fi

    if ! mkdir -p -- "$LOG_DIR"; then
        printf '%s Could not create log directory.\n' "$ERROR" >&2
        return 1
    fi

    if [[ ! -d "$LOG_DIR" || -L "$LOG_DIR" ]]; then
        printf '%s Invalid log directory.\n' "$ERROR" >&2
        return 1
    fi

    LOG_FILE="$(
        mktemp "${LOG_DIR}/uninstall-$(date +%Y%m%d-%H%M%S)-XXXXXX.log"
    )" || {
        printf '%s Could not create uninstall log.\n' "$ERROR" >&2
        return 1
    }

    if ! chmod 600 "$LOG_FILE"; then
        printf '%s Could not secure the uninstall log.\n' "$ERROR" >&2
        return 1
    fi

    log_message "HETFS Arch-Hyprland uninstaller started."
    log_message "Log file: $LOG_FILE"
}

# ============================================================
# Selection validation
# ============================================================

is_available_package() {
    local candidate="${1:-}"
    local package

    for package in "${AVAILABLE_PACKAGES[@]}"; do
        [[ "$candidate" == "$package" ]] && return 0
    done

    return 1
}

is_available_directory() {
    local candidate="${1:-}"
    local directory

    for directory in "${AVAILABLE_DIRECTORIES[@]}"; do
        [[ "$candidate" == "$directory" ]] && return 0
    done

    return 1
}

# ============================================================
# Package selection
# ============================================================

select_packages() {
    local -a choices=()
    local package_choices
    local rc
    local package

    for package in "${AVAILABLE_PACKAGES[@]}"; do
        choices+=("$package" "$package" "OFF")
    done

    log_message "Displaying package selection."

    if package_choices="$(
        whiptail \
            --title "Select Packages to Uninstall" \
            --separate-output \
            --checklist \
            "Select packages to remove. Use Space to toggle and Tab to navigate." \
            35 90 25 \
            "${choices[@]}" \
            3>&1 1>&2 2>&3
    )"; then
        :
    else
        rc=$?

        if (( rc == 1 || rc == 255 )); then
            log_message "Package selection cancelled."
            return 0
        fi

        log_message "${ERROR} Package selection dialog failed."
        return 1
    fi

    SELECTED_PACKAGES=()

    if [[ -n "$package_choices" ]]; then
        mapfile -t SELECTED_PACKAGES <<< "$package_choices"
    fi

    local -a validated=()

    for package in "${SELECTED_PACKAGES[@]}"; do
        if ! is_available_package "$package"; then
            log_message "${ERROR} Invalid package selection: $package"
            return 1
        fi

        validated+=("$package")
    done

    SELECTED_PACKAGES=("${validated[@]}")

    log_message "Selected packages: ${#SELECTED_PACKAGES[@]}"
}

# ============================================================
# Configuration directory selection
# ============================================================

select_directories() {
    local -a choices=()
    local directory_choices
    local rc
    local directory

    for directory in "${AVAILABLE_DIRECTORIES[@]}"; do
        choices+=("$directory" "$directory configuration" "OFF")
    done

    log_message "Displaying configuration directory selection."

    if directory_choices="$(
        whiptail \
            --title "Select Configuration Directories" \
            --separate-output \
            --checklist \
            "Select directories to remove from ~/.config." \
            20 80 15 \
            "${choices[@]}" \
            3>&1 1>&2 2>&3
    )"; then
        :
    else
        rc=$?

        if (( rc == 1 || rc == 255 )); then
            log_message "Configuration directory selection cancelled."
            return 0
        fi

        log_message "${ERROR} Configuration selection dialog failed."
        return 1
    fi

    SELECTED_DIRECTORIES=()

    if [[ -n "$directory_choices" ]]; then
        mapfile -t SELECTED_DIRECTORIES <<< "$directory_choices"
    fi

    local -a validated=()

    for directory in "${SELECTED_DIRECTORIES[@]}"; do
        if ! is_available_directory "$directory"; then
            log_message "${ERROR} Invalid directory selection: $directory"
            return 1
        fi

        validated+=("$directory")
    done

    SELECTED_DIRECTORIES=("${validated[@]}")

    log_message "Selected configuration directories: ${#SELECTED_DIRECTORIES[@]}"
}

# ============================================================
# Selection summary
# ============================================================

confirm_selections() {
    local package_count="${#SELECTED_PACKAGES[@]}"
    local directory_count="${#SELECTED_DIRECTORIES[@]}"
    local package_summary=""
    local directory_summary=""
    local item

    if (( package_count == 0 && directory_count == 0 )); then
        log_message "No packages or configuration directories selected."
        return 2
    fi

    for item in "${SELECTED_PACKAGES[@]}"; do
        package_summary+="${item}\n"
    done

    for item in "${SELECTED_DIRECTORIES[@]}"; do
        directory_summary+="${item}\n"
    done

    local message="The following removal operations are selected:\n\n"

    message+="PACKAGES (${package_count}):\n"
    message+="${package_summary:-None\n}"
    message+="\nCONFIGURATION DIRECTORIES (${directory_count}):\n"
    message+="${directory_summary:-None\n}"
    message+="\nPackage removal uses pacman -Rns."
    message+="\nConfiguration removal affects only selected directories."
    message+="\n\nThis operation cannot be automatically reversed."
    message+="\n\nDo you want to proceed?"

    whiptail \
        --title "Final Uninstallation Confirmation" \
        --yesno "$message" \
        25 85
}

# ============================================================
# Sudo validation
# ============================================================

validate_sudo() {
    if ((${#SELECTED_PACKAGES[@]} == 0)); then
        return 0
    fi

    log_message "Validating sudo permissions."

    if ! sudo -v; then
        log_message "${ERROR} Sudo authentication failed."
        return 1
    fi
}

# ============================================================
# Package removal
# ============================================================

remove_packages() {
    local package

    for package in "${SELECTED_PACKAGES[@]}"; do
        if ! is_available_package "$package"; then
            log_message "${ERROR} Refusing invalid package name: $package"
            ((package_errors += 1))
            continue
        fi

        if ! pacman -Qq -- "$package" >/dev/null 2>&1; then
            log_message "${INFO} Package not installed; skipping: $package"
            ((packages_skipped += 1))
            continue
        fi

        log_message "${ACTION} Removing package: $package"

        if log_command sudo pacman -Rns --noconfirm "$package"; then
            if pacman -Qq -- "$package" >/dev/null 2>&1; then
                log_message "${ERROR} Package remains installed: $package"
                ((package_errors += 1))
            else
                log_message "${OK} Successfully removed: $package"
                ((packages_removed += 1))
            fi
        else
            log_message "${ERROR} Failed to remove: $package"
            ((package_errors += 1))
        fi
    done
}

# ============================================================
# Configuration directory validation
# ============================================================

validate_config_root() {
    if [[ -L "$CONFIG_DIR" ]]; then
        log_message "${ERROR} Refusing to operate on a symbolic-link .config directory."
        return 1
    fi

    if [[ -e "$CONFIG_DIR" && ! -d "$CONFIG_DIR" ]]; then
        log_message "${ERROR} .config exists but is not a directory."
        return 1
    fi

    return 0
}

# ============================================================
# Configuration directory removal
# ============================================================

remove_directories() {
    local directory
    local target

    validate_config_root || {
        directory_errors=$((directory_errors + ${#SELECTED_DIRECTORIES[@]}))
        return 1
    }

    for directory in "${SELECTED_DIRECTORIES[@]}"; do
        if ! is_available_directory "$directory"; then
            log_message "${ERROR} Refusing invalid directory name: $directory"
            ((directory_errors += 1))
            continue
        fi

        target="${CONFIG_DIR}/${directory}"

        if [[ -L "$target" ]]; then
            log_message "${ERROR} Refusing symbolic-link target: $target"
            ((directory_errors += 1))
            continue
        fi

        if [[ ! -e "$target" ]]; then
            log_message "${INFO} Configuration directory not found; skipping: $target"
            ((directories_skipped += 1))
            continue
        fi

        if [[ ! -d "$target" ]]; then
            log_message "${ERROR} Target is not a directory: $target"
            ((directory_errors += 1))
            continue
        fi

        log_message "${ACTION} Removing configuration directory: $target"

        if rm -rf -- "$target"; then
            if [[ -e "$target" || -L "$target" ]]; then
                log_message "${ERROR} Directory remains after removal: $target"
                ((directory_errors += 1))
            else
                log_message "${OK} Successfully removed: $target"
                ((directories_removed += 1))
            fi
        else
            log_message "${ERROR} Failed to remove: $target"
            ((directory_errors += 1))
        fi
    done
}

# ============================================================
# Final report
# ============================================================

show_summary() {
    local total_errors=$((package_errors + directory_errors))

    printf '\n'
    log_message "Uninstallation summary"
    log_message "Packages removed: $packages_removed"
    log_message "Packages skipped: $packages_skipped"
    log_message "Package errors: $package_errors"
    log_message "Directories removed: $directories_removed"
    log_message "Directories skipped: $directories_skipped"
    log_message "Directory errors: $directory_errors"

    printf '\n'

    printf '%s\n' \
        "${MAGENTA}╔═════════════════════════════════════════════════════════╗${RESET}" \
        "${MAGENTA}║                  UNINSTALLATION SUMMARY                 ║${RESET}" \
        "${MAGENTA}╚═════════════════════════════════════════════════════════╝${RESET}"

    printf '\n'
    printf '%s Packages removed: %s\n' "$OK" "$packages_removed"
    printf '%s Packages skipped: %s\n' "$INFO" "$packages_skipped"
    printf '%s Package errors: %s\n' "$ERROR" "$package_errors"

    printf '\n'
    printf '%s Directories removed: %s\n' "$OK" "$directories_removed"
    printf '%s Directories skipped: %s\n' "$INFO" "$directories_skipped"
    printf '%s Directory errors: %s\n' "$ERROR" "$directory_errors"

    printf '\n'
    printf '%s Log file: %s\n' "$INFO" "$LOG_FILE"

    if (( total_errors > 0 )); then
        printf '\n'
        log_message "${WARN} Uninstallation completed with errors."
        return 1
    fi

    printf '\n'
    log_message "${OK} All selected removal operations completed."

    printf '\n'
    printf '%s Selected components have been processed.\n' "$INFO"
    printf '%s Review remaining packages before considering orphan cleanup.\n' "$NOTE"
    printf '%s A reboot may be required after removing system components.\n' "$NOTE"

    return 0
}

# ============================================================
# Main
# ============================================================

main() {
    local confirmation_status

    if (( $# > 0 )); then
        case "$1" in
            -h|--help)
                if (( $# > 1 )); then
                    printf 'Error: --help does not accept additional arguments.\n' >&2
                    return 2
                fi

                show_help
                return 0
                ;;
            *)
                printf 'Error: Unknown argument: %s\n' "$1" >&2
                printf 'Use --help for usage information.\n' >&2
                return 2
                ;;
        esac
    fi

    check_bash_version || return 1
    initialize_colors

    check_environment || return 1
    initialize_logging || return 1

    print_banner

    log_message "Checking uninstaller dependencies."

    if ! whiptail --title "Arch-Hyprland Uninstaller" --yesno \
        "This uninstaller allows you to selectively remove packages and configuration directories.\n\nPackage removal uses pacman -Rns.\n\nOnly the configuration directories you select under ~/.config will be removed.\n\nSystem-wide components may depend on some of these packages.\n\nDo you want to continue?" \
        18 80; then

        log_message "${INFO} Uninstallation cancelled."
        return 0
    fi

    select_packages || return 1
    select_directories || return 1

    if confirm_selections; then
        confirmation_status=0
    else
        confirmation_status=$?
    fi

    case "$confirmation_status" in
        0)
            ;;
        1|255)
            log_message "${INFO} Final confirmation declined. No removal performed."
            return 0
            ;;
        2)
            log_message "${INFO} No removal operations selected."
            return 0
            ;;
        *)
            log_message "${ERROR} Final confirmation dialog failed."
            return 1
            ;;
    esac

    validate_sudo || return 1

    printf '\n'
    log_message "${INFO} Starting package removal."

    remove_packages

    if ((${#SELECTED_DIRECTORIES[@]} > 0)); then
        printf '\n'
        log_message "${INFO} Starting configuration directory removal."

        remove_directories || true
    fi

    show_summary
}

main "$@"
