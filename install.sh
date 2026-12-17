#!/usr/bin/env bash
#
# HETFS Arch-Hyprland Installer
#
# Repository: https://github.com/hetfs/Arch-hyprland
# Minimum Bash: 4.4
#
# Usage:
#   ./install.sh
#   ./install.sh --preset presets/default.conf
#   ./install.sh --preset presets/minimal.conf
#   ./install.sh --preset presets/gaming.conf
#   ./install.sh --help
#
# Presets are configuration data. They are never sourced.
#
# System update policy:
#   - Never run pacman -Syu automatically.
#   - Never run standalone pacman -Sy.
#   - Never request full upgrades through an AUR helper.
#   - Users retain control over system-wide maintenance.
#

set -Eeuo pipefail
IFS=$' \t\n'
umask 077

# ============================================================
# Constants and paths
# ============================================================

readonly MIN_BASH_MAJOR=4
readonly MIN_BASH_MINOR=4

readonly SCRIPT_DIR="$(
    cd -- "$(dirname -- "${BASH_SOURCE[0]}")" &&
        pwd -P
)"

readonly SCRIPT_DIRECTORY="${SCRIPT_DIR}/install-scripts"
readonly PRESET_DIR="${SCRIPT_DIR}/presets"
readonly LOG_DIR="${SCRIPT_DIR}/Install-Logs"
readonly ASSETS_DIR="${SCRIPT_DIR}/assets"

LOG=""
PRESET_FILE=""

# ============================================================
# Runtime state
# ============================================================

declare -a options=()
declare -a active_services=()
declare -a checklist_args=()

declare -A preset_values=()

aur_helper=""

gtk_themes="OFF"
bluetooth="OFF"
thunar="OFF"
quickshell="OFF"
sddm="OFF"
sddm_theme="OFF"
xdph="OFF"
zsh="OFF"
pokemon="OFF"
rog="OFF"
dots="OFF"
input_group="OFF"
nvidia="OFF"
nouveau="OFF"

nvidia_detected=false
input_group_needed=false
sddm_available=true
sddm_install_skipped=false

system_update_status="unknown"
system_update_details=""

# ============================================================
# Terminal colors
# ============================================================

OK=""
ERROR=""
NOTE=""
INFO=""
WARN=""
CAT=""

MAGENTA=""
YELLOW=""
GREEN=""
BLUE=""
SKY_BLUE=""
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
    WARN="${yellow}[WARN]${reset}"
    CAT="${cyan}[ACTION]${reset}"

    MAGENTA="$magenta"
    YELLOW="$yellow"
    GREEN="$green"
    BLUE="$blue"
    SKY_BLUE="$cyan"
    RESET="$reset"
}

# ============================================================
# Logging
# ============================================================

strip_ansi() {
    sed -E $'s/\x1B\\[[0-9;]*[[:alpha:]]//g'
}

log_message() {
    local message="${1:-}"
    local timestamp
    local plain

    timestamp="$(date '+%Y-%m-%d %H:%M:%S')"
    plain="$(printf '%s' "$message" | strip_ansi)"

    if [[ -n "$LOG" && -f "$LOG" && ! -L "$LOG" ]]; then
        printf '%s - %s\n' "$timestamp" "$plain" >> "$LOG"
    fi

    printf '%s - %s\n' "$timestamp" "$message"
}

initialize_logging() {
    local lock_file="${LOG_DIR}/.installer.lock"

    if [[ -L "$LOG_DIR" ]]; then
        printf '[ERROR] Log directory must not be a symbolic link.\n' >&2
        return 1
    fi

    mkdir -p -- "$LOG_DIR"

    if [[ ! -d "$LOG_DIR" || -L "$LOG_DIR" ]]; then
        printf '[ERROR] Invalid log directory.\n' >&2
        return 1
    fi

    if [[ -L "$lock_file" ]]; then
        printf '[ERROR] Installer lock must not be a symbolic link.\n' >&2
        return 1
    fi

    if [[ -e "$lock_file" && ! -f "$lock_file" ]]; then
        printf '[ERROR] Installer lock is not a regular file.\n' >&2
        return 1
    fi

    # Acquire the lock before creating the session log.
    exec 9>>"$lock_file"

    if ! flock -n 9; then
        printf '[ERROR] Another HETFS installer instance is running.\n' >&2
        return 1
    fi

    chmod 600 "$lock_file"

    LOG="${LOG_DIR}/01-Hyprland-Install-Scripts-$(date +%Y%m%d-%H%M%S)-${BASHPID}.log"

    if [[ -L "$LOG" ]]; then
        printf '[ERROR] Session log must not be a symbolic link.\n' >&2
        return 1
    fi

    if [[ -e "$LOG" && ! -f "$LOG" ]]; then
        printf '[ERROR] Session log path is not a regular file.\n' >&2
        return 1
    fi

    : > "$LOG"
    chmod 600 "$LOG"

    # Best-effort log rotation.
    find "$LOG_DIR" \
        -maxdepth 1 \
        -type f \
        -name '*.log' \
        -mtime +30 \
        -delete 2>/dev/null || true
}

blank() {
    local count="${1:-1}"
    local i

    for (( i = 0; i < count; i++ )); do
        printf '\n'
    done
}

clear_screen() {
    if [[ -t 1 && -n "${TERM:-}" && "$TERM" != "dumb" ]]; then
        clear 2>/dev/null || true
    fi
}

# ============================================================
# Error handling
# ============================================================

handle_error() {
    local rc=$?
    local line="${BASH_LINENO[0]:-$LINENO}"
    local failed_command="${BASH_COMMAND:-unknown}"

    trap - ERR

    printf '\n[FATAL] Command failed with exit code %s at line %s.\n' \
        "$rc" "$line" >&2

    printf '[FATAL] Command: %s\n' "$failed_command" >&2

    if [[ -n "$LOG" && -f "$LOG" && ! -L "$LOG" ]]; then
        log_message "${ERROR} Installation aborted at line ${line}. Exit code: ${rc}" || true
        log_message "${NOTE} Check the installation log: ${LOG}" || true
    fi

    exit "$rc"
}

handle_exit() {
    local rc=$?

    trap - EXIT

    if (( rc != 0 )) && [[ -n "$LOG" && -f "$LOG" && ! -L "$LOG" ]]; then
        log_message "${ERROR} Installer exited with status ${rc}." || true
    fi

    exit "$rc"
}

trap handle_error ERR
trap handle_exit EXIT

# ============================================================
# Runtime validation
# ============================================================

check_bash_version() {
    if (( BASH_VERSINFO[0] < MIN_BASH_MAJOR )) ||
       (( BASH_VERSINFO[0] == MIN_BASH_MAJOR &&
          BASH_VERSINFO[1] < MIN_BASH_MINOR )); then

        printf '[ERROR] Bash >= %s.%s is required. Found: %s\n' \
            "$MIN_BASH_MAJOR" "$MIN_BASH_MINOR" "$BASH_VERSION" >&2
        exit 1
    fi
}

check_root() {
    if (( EUID == 0 )); then
        printf '[ERROR] Do not execute this installer as root.\n' >&2
        printf 'Run it using your regular user account.\n' >&2
        exit 1
    fi
}

check_arch() {
    if [[ ! -f /etc/arch-release ]]; then
        if [[ ! -r /etc/os-release ]] ||
           ! grep -Eq '^ID="?arch"?$' /etc/os-release; then
            printf '[ERROR] This installer supports Arch Linux only.\n' >&2
            exit 1
        fi
    fi

    command -v pacman >/dev/null 2>&1 || {
        printf '[ERROR] pacman is required.\n' >&2
        exit 1
    }
}

check_required_commands() {
    local -a required_commands=(
        awk
        chmod
        cp
        date
        find
        flock
        grep
        id
        mkdir
        pacman
        realpath
        sed
        tee
        touch
    )

    local command_name

    for command_name in "${required_commands[@]}"; do
        if ! command -v "$command_name" >/dev/null 2>&1; then
            printf '[ERROR] Required command not found: %s\n' \
                "$command_name" >&2
            return 1
        fi
    done
}

check_interactive_terminal() {
    if [[ ! -t 0 || ! -t 1 ]]; then
        printf '[ERROR] This installer requires an interactive terminal.\n' >&2
        return 1
    fi

    if [[ -z "${TERM:-}" || "$TERM" == "dumb" ]]; then
        printf '[ERROR] A usable terminal type is required.\n' >&2
        return 1
    fi
}

check_sudo() {
    command -v sudo >/dev/null 2>&1 || {
        log_message "${ERROR} sudo is required."
        return 1
    }

    log_message "${NOTE} Validating sudo permissions..."

    if ! sudo -v; then
        log_message "${ERROR} Sudo authentication failed."
        return 1
    fi
}

check_pulseaudio() {
    if pacman -Qq pulseaudio >/dev/null 2>&1; then
        log_message "${ERROR} PulseAudio is installed."
        log_message "${NOTE} Resolve the PulseAudio/PipeWire conflict before continuing."
        return 1
    fi
}

# ============================================================
# Logged command execution
# ============================================================

run_logged() {
    local rc

    if (( $# == 0 )); then
        log_message "${ERROR} run_logged requires a command."
        return 2
    fi

    if "$@" 2>&1 | tee -a "$LOG"; then
        return 0
    else
        rc=$?
        log_message "${ERROR} Command failed with exit code ${rc}: $*"
        return "$rc"
    fi
}

# ============================================================
# System update policy
# ============================================================

check_system_updates() {
    local output=""
    local rc=0

    system_update_status="unknown"
    system_update_details=""

    if ! command -v checkupdates >/dev/null 2>&1; then
        log_message "${WARN} checkupdates is unavailable."
        log_message "${NOTE} System update status cannot be verified."
        return 0
    fi

    log_message "${INFO} Checking for available Arch Linux updates..."

    if output="$(checkupdates 2>&1)"; then
        rc=0
    else
        rc=$?
    fi

    case "$rc" in
        0)
            if [[ -n "$output" ]]; then
                system_update_status="pending"
                system_update_details="$output"
                log_message "${WARN} Available system updates were detected."
            else
                system_update_status="current"
                log_message "${OK} No pending updates were reported."
            fi
            ;;
        2)
            system_update_status="current"
            log_message "${OK} No pending updates were reported."
            ;;
        *)
            system_update_status="unknown"
            log_message "${WARN} Unable to determine system update status."
            log_message "${NOTE} checkupdates exited with status ${rc}."
            ;;
    esac

    return 0
}

confirm_system_update_status() {
    local details=""

    case "$system_update_status" in
        pending)
            details="$(
                printf '%s\n' "$system_update_details" |
                    sed -n '1,10p'
            )"

            whiptail --title "System Updates Available" \
                --msgbox \
                "Pending system updates were detected.\n\n${details}\n\nFor a predictable installation, update your system first:\n\nsudo pacman -Syu\n\nHETFS Arch-Hyprland will not perform this update automatically." \
                20 85

            if ! whiptail --title "Continue Installation?" \
                --yesno \
                "Continue without performing a full system upgrade?" \
                12 75; then
                log_message "${INFO} User cancelled because updates are pending."
                exit 0
            fi

            log_message "${WARN} User chose to continue with pending updates."
            ;;
        current)
            whiptail --title "System Update Check" \
                --msgbox \
                "No pending system updates were reported by checkupdates.\n\nRemember to maintain your Arch Linux system regularly." \
                11 70
            ;;
        *)
            whiptail --title "System Update Status Unknown" \
                --msgbox \
                "The installer could not verify your system update status.\n\nIf you have not updated your system recently, consider running:\n\nsudo pacman -Syu\n\nThe installer will not perform a full system upgrade automatically." \
                14 75

            if ! whiptail --title "Continue Installation?" \
                --yesno \
                "Continue even though the system update status could not be verified?" \
                12 75; then
                log_message "${INFO} User cancelled because update status was unknown."
                exit 0
            fi

            log_message "${WARN} User chose to continue without verified update status."
            ;;
    esac
}

# ============================================================
# Required utilities
# ============================================================

install_required_package() {
    local package="$1"
    local executable="$2"

    if command -v "$executable" >/dev/null 2>&1; then
        log_message "${OK} ${executable} is already available."
        return 0
    fi

    log_message "${NOTE} Installing ${package}..."

    run_logged sudo pacman -S --needed --noconfirm "$package" || return 1

    if ! command -v "$executable" >/dev/null 2>&1; then
        log_message "${ERROR} Could not verify ${executable} after installation."
        return 1
    fi

    log_message "${OK} Installed and verified ${package}."
}

# ============================================================
# Preset configuration
# ============================================================

is_valid_preset_key() {
    case "${1:-}" in
        gtk_themes|bluetooth|thunar|quickshell|sddm|sddm_theme|\
        xdph|zsh|pokemon|rog|dots|input_group|nvidia|nouveau)
            return 0
            ;;
        *)
            return 1
            ;;
    esac
}

resolve_preset_path() {
    local preset="${1:-}"
    local candidate
    local resolved_path

    case "$preset" in
        presets/default.conf)
            candidate="${PRESET_DIR}/default.conf"
            ;;
        presets/minimal.conf)
            candidate="${PRESET_DIR}/minimal.conf"
            ;;
        presets/gaming.conf)
            candidate="${PRESET_DIR}/gaming.conf"
            ;;
        "${PRESET_DIR}/default.conf"|\
        "${PRESET_DIR}/minimal.conf"|\
        "${PRESET_DIR}/gaming.conf")
            candidate="$preset"
            ;;
        *)
            log_message "${ERROR} Preset path is not permitted: ${preset}"
            return 1
            ;;
    esac

    if [[ -L "$PRESET_DIR" || ! -d "$PRESET_DIR" ]]; then
        log_message "${ERROR} Invalid preset directory."
        return 1
    fi

    if [[ -L "$candidate" || ! -f "$candidate" ]]; then
        log_message "${ERROR} Preset must be a regular file: ${candidate}"
        return 1
    fi

    if [[ ! -r "$candidate" ]]; then
        log_message "${ERROR} Preset is not readable: ${candidate}"
        return 1
    fi

    if ! resolved_path="$(realpath -e -- "$candidate")"; then
        log_message "${ERROR} Unable to resolve preset path."
        return 1
    fi

    case "$resolved_path" in
        "${PRESET_DIR}/default.conf"|\
        "${PRESET_DIR}/minimal.conf"|\
        "${PRESET_DIR}/gaming.conf")
            printf '%s\n' "$resolved_path"
            ;;
        *)
            log_message "${ERROR} Resolved preset path is not permitted."
            return 1
            ;;
    esac
}

load_preset() {
    local preset="${1:-}"
    local absolute_path
    local line
    local key
    local value
    local line_number=0

    local -A parsed_values=()

    if ! absolute_path="$(resolve_preset_path "$preset")"; then
        return 1
    fi

    log_message "${INFO} Loading preset: ${absolute_path}"

    while IFS= read -r line || [[ -n "$line" ]]; do
        (( line_number += 1 ))

        # Accept Windows CRLF files.
        line="${line%$'\r'}"

        [[ "$line" =~ ^[[:space:]]*$ ]] && continue
        [[ "$line" =~ ^[[:space:]]*# ]] && continue

        if [[ ! "$line" =~ ^([a-z_]+)[[:space:]]*=[[:space:]]*(ON|OFF)[[:space:]]*$ ]]; then
            log_message "${ERROR} Invalid preset syntax at line ${line_number}."
            return 1
        fi

        key="${BASH_REMATCH[1]}"
        value="${BASH_REMATCH[2]}"

        if ! is_valid_preset_key "$key"; then
            log_message "${ERROR} Unsupported preset option: ${key}"
            return 1
        fi

        if [[ -v "parsed_values[$key]" ]]; then
            log_message "${ERROR} Duplicate preset option '${key}' at line ${line_number}."
            return 1
        fi

        parsed_values["$key"]="$value"
    done < "$absolute_path"

    # Apply only after the entire file passes validation.
    for key in "${!parsed_values[@]}"; do
        printf -v "$key" '%s' "${parsed_values[$key]}"
    done

    preset_values=()
    for key in "${!parsed_values[@]}"; do
        preset_values["$key"]="${parsed_values[$key]}"
    done

    log_message "${OK} Preset loaded successfully."

    return 0
}

# ============================================================
# Display manager detection
# ============================================================

check_display_managers_running() {
    local -a services=(
        display-manager.service
        gdm.service
        lightdm.service
        lxdm.service
        greetd.service
        ly.service
    )

    local service

    active_services=()

    command -v systemctl >/dev/null 2>&1 || return 1

    for service in "${services[@]}"; do
        if systemctl is-active --quiet "$service" 2>/dev/null; then
            active_services+=("$service")
        fi
    done

    (( ${#active_services[@]} > 0 ))
}

# ============================================================
# Hardware detection
# ============================================================

detect_nvidia() {
    local devices

    command -v lspci >/dev/null 2>&1 || return 1

    devices="$(lspci -nn 2>/dev/null)" || return 1

    grep -qiE '\[10de:[[:xdigit:]]{4}\]' <<< "$devices"
}

detect_input_group() {
    local groups

    groups="$(id -nG)" || return 1

    [[ " ${groups} " == *" input "* ]]
}

apply_hardware_constraints() {
    if [[ "$nvidia_detected" != true ]]; then
        if [[ "$nvidia" == ON || "$nouveau" == ON ]]; then
            log_message "${WARN} NVIDIA options disabled because no NVIDIA GPU was detected."
        fi

        nvidia="OFF"
        nouveau="OFF"
    fi

    if [[ "$input_group_needed" != true ]]; then
        if [[ "$input_group" == ON ]]; then
            log_message "${WARN} input_group disabled because the user is already in that group."
        fi

        input_group="OFF"
    fi

    if [[ "$sddm_available" != true ]]; then
        if [[ "$sddm" == ON || "$sddm_theme" == ON ]]; then
            log_message "${WARN} SDDM options disabled because another display manager is active."
        fi

        sddm="OFF"
        sddm_theme="OFF"
    fi
}

# ============================================================
# Whiptail helpers
# ============================================================

whiptail_checklist() {
    local output

    if ! output=$("$@" 3>&1 1>&2 2>&3); then
        return 1
    fi

    printf '%s' "$output"
}

parse_selection() {
    local raw="${1:-}"

    raw="${raw//\"/}"
    options=()

    [[ -n "${raw//[[:space:]]/}" ]] || return 1

    read -r -a options <<< "$raw"

    (( ${#options[@]} > 0 ))
}

has_option() {
    local needle="${1:-}"
    local option

    for option in "${options[@]}"; do
        [[ "$option" == "$needle" ]] && return 0
    done

    return 1
}

show_message() {
    whiptail --title "$1" \
        --msgbox "$2" \
        "${3:-10}" "${4:-60}"
}

# ============================================================
# AUR helper resolution
# ============================================================

resolve_aur_helper() {
    local selection

    if command -v paru >/dev/null 2>&1; then
        aur_helper="paru"
        log_message "${OK} Existing AUR helper detected: paru"
        return 0
    fi

    if command -v yay >/dev/null 2>&1; then
        aur_helper="yay"
        log_message "${OK} Existing AUR helper detected: yay"
        return 0
    fi

    log_message "${NOTE} No supported AUR helper detected."

    if ! selection=$(
        whiptail --title "AUR Helper Required" \
            --menu "Select exactly one AUR helper." \
            12 65 2 \
            yay "Install yay" \
            paru "Install paru" \
            3>&1 1>&2 2>&3
    ); then
        log_message "${INFO} AUR helper selection cancelled."
        exit 0
    fi

    case "$selection" in
        yay|paru)
            aur_helper="$selection"
            ;;
        *)
            log_message "${ERROR} Invalid AUR helper selection."
            return 1
            ;;
    esac

    log_message "${INFO} Selected AUR helper: ${aur_helper}"
}

# ============================================================
# Installation script validation
# ============================================================

require_script() {
    local script="${1:-}"
    local path="${SCRIPT_DIRECTORY}/${script}"

    if [[ -L "$path" || ! -f "$path" ]]; then
        log_message "${ERROR} Invalid or missing installation script: ${path}"
        return 1
    fi

    if [[ ! -r "$path" ]]; then
        log_message "${ERROR} Installation script is not readable: ${path}"
        return 1
    fi
}

validate_script_files() {
    local -a required_scripts=(
        00-base.sh
        pacman.sh
        01-hypr-pkgs.sh
        pipewire.sh
        fonts.sh
        hyprland.sh
        02-Final-Check.sh
    )

    local script
    local option

    if [[ -L "$SCRIPT_DIRECTORY" || ! -d "$SCRIPT_DIRECTORY" ]]; then
        log_message "${ERROR} Invalid installation script directory."
        return 1
    fi

    case "$aur_helper" in
        yay)
            required_scripts+=(yay.sh)
            ;;
        paru)
            required_scripts+=(paru.sh)
            ;;
        *)
            log_message "${ERROR} No valid AUR helper selected."
            return 1
            ;;
    esac

    for option in "${options[@]}"; do
        case "$option" in
            sddm)       required_scripts+=(sddm.sh) ;;
            nvidia)     required_scripts+=(nvidia.sh) ;;
            nouveau)    required_scripts+=(nvidia_nouveau.sh) ;;
            gtk_themes) required_scripts+=(gtk_themes.sh) ;;
            input_group) required_scripts+=(InputGroup.sh) ;;
            quickshell) required_scripts+=(quickshell.sh) ;;
            xdph)       required_scripts+=(xdph.sh) ;;
            bluetooth)  required_scripts+=(bluetooth.sh) ;;
            thunar)     required_scripts+=(thunar.sh thunar_default.sh) ;;
            sddm_theme) required_scripts+=(sddm_theme.sh) ;;
            zsh)        required_scripts+=(zsh.sh) ;;
            pokemon)    required_scripts+=(zsh_pokemon.sh) ;;
            rog)        required_scripts+=(rog.sh) ;;
            dots)       required_scripts+=(dotfiles-main.sh) ;;
            *)
                log_message "${ERROR} Unsupported installation option: ${option}"
                return 1
                ;;
        esac
    done

    for script in "${required_scripts[@]}"; do
        require_script "$script" || return 1
    done

    log_message "${OK} All required installation scripts are available."
}

# ============================================================
# Sub-script execution
# ============================================================

execute_script() {
    local script="${1:-}"
    local script_path="${SCRIPT_DIRECTORY}/${script}"
    local rc

    if [[ -L "$script_path" || ! -f "$script_path" || ! -r "$script_path" ]]; then
        log_message "${ERROR} Invalid or missing script: ${script_path}"
        return 1
    fi

    log_message "${INFO} Executing: ${script}"

    # The parent captures child output and owns the log.
    # LOG is deliberately not exported to child processes.
    if HETFS_AUR_HELPER="$aur_helper" \
        bash "$script_path" 2>&1 | tee -a "$LOG"; then
        log_message "${OK} Completed: ${script}"
        return 0
    else
        rc=$?
        log_message "${ERROR} Execution failed: ${script} (exit ${rc})"
        return "$rc"
    fi
}

# ============================================================
# Selection validation
# ============================================================

validate_option_dependencies() {
    if has_option sddm_theme && ! has_option sddm; then
        show_message "Invalid Selection" \
            "The SDDM theme requires the SDDM installation option." \
            10 65
        return 1
    fi

    if has_option nouveau && ! has_option nvidia; then
        show_message "Invalid Selection" \
            "The Nouveau blacklist option requires NVIDIA configuration." \
            10 65
        return 1
    fi

    if has_option pokemon && ! has_option zsh; then
        show_message "Invalid Selection" \
            "Pokemon color scripts require the Zsh installation option." \
            10 65
        return 1
    fi

    return 0
}

# ============================================================
# Installation options
# ============================================================

build_checklist() {
    checklist_args=(
        whiptail
        --title "Select Installation Options"
        --checklist
        "Choose the components you want to install or configure."
        28 90 20
    )

    if [[ "$nvidia_detected" == true ]]; then
        checklist_args+=(
            nvidia "Configure NVIDIA GPU?" "$nvidia"
            nouveau "Blacklist Nouveau?" "$nouveau"
        )
    fi

    if [[ "$input_group_needed" == true ]]; then
        checklist_args+=(
            input_group "Add user to input group?" "$input_group"
        )
    fi

    if [[ "$sddm_available" == true ]]; then
        checklist_args+=(
            sddm "Install and configure SDDM?" "$sddm"
            sddm_theme "Install additional SDDM theme?" "$sddm_theme"
        )
    fi

    checklist_args+=(
        gtk_themes "Install GTK themes?" "$gtk_themes"
        bluetooth "Configure Bluetooth?" "$bluetooth"
        thunar "Install Thunar file manager?" "$thunar"
        quickshell "Install Quickshell?" "$quickshell"
        xdph "Install Hyprland desktop portal?" "$xdph"
        zsh "Install Zsh and Oh My Zsh?" "$zsh"
        pokemon "Install Pokemon color scripts?" "$pokemon"
        rog "Install ASUS ROG packages?" "$rog"
        dots "Install HETFS Hyprland dotfiles?" "$dots"
    )
}

select_options() {
    local selected_raw
    local option
    local confirmation

    build_checklist

    while true; do
        if ! selected_raw=$(whiptail_checklist "${checklist_args[@]}"); then
            log_message "${INFO} Installation option selection cancelled."
            exit 0
        fi

        if ! parse_selection "$selected_raw"; then
            show_message "Warning" \
                "Select at least one installation option." \
                10 60
            continue
        fi

        if ! validate_option_dependencies; then
            continue
        fi

        if ! has_option dots; then
            if ! whiptail --title "HETFS Hyprland Dotfiles" \
                --yesno \
                "You have not selected the HETFS Hyprland dotfiles.\n\nContinue without them?" \
                12 75; then
                continue
            fi

            log_message "${WARN} Continuing without HETFS dotfiles."
        fi

        confirmation="You have selected:\n\n"

        for option in "${options[@]}"; do
            confirmation+=" - ${option}\n"
        done

        confirmation+="\nContinue with these choices?"

        if whiptail --title "Confirm Installation" \
            --yesno "$confirmation" 25 75; then
            log_message "${OK} Installation choices confirmed."
            break
        fi

        log_message "${INFO} Returning to installation options."
    done
}

# ============================================================
# Optional feature execution
# ============================================================

install_selected_options() {
    local option
    local active_list

    for option in "${options[@]}"; do
        case "$option" in
            sddm)
                if check_display_managers_running; then
                    active_list="$(printf '%s\n' "${active_services[@]}")"

                    show_message "Display Manager Conflict" \
                        "Another display manager is active:\n\n${active_list}\n\nSkipping SDDM and its theme." \
                        14 75

                    sddm_install_skipped=true
                    log_message "${WARN} SDDM installation skipped."
                else
                    log_message "${INFO} Installing SDDM..."
                    execute_script sddm.sh
                fi
                ;;
            nvidia)
                log_message "${INFO} Configuring NVIDIA..."
                execute_script nvidia.sh
                ;;
            nouveau)
                log_message "${INFO} Configuring Nouveau blacklist..."
                execute_script nvidia_nouveau.sh
                ;;
            gtk_themes)
                log_message "${INFO} Installing GTK themes..."
                execute_script gtk_themes.sh
                ;;
            input_group)
                log_message "${INFO} Configuring input group..."
                execute_script InputGroup.sh
                ;;
            quickshell)
                log_message "${INFO} Installing Quickshell..."
                execute_script quickshell.sh
                ;;
            xdph)
                log_message "${INFO} Installing XDG Desktop Portal..."
                execute_script xdph.sh
                ;;
            bluetooth)
                log_message "${INFO} Configuring Bluetooth..."
                execute_script bluetooth.sh
                ;;
            thunar)
                log_message "${INFO} Installing Thunar..."
                execute_script thunar.sh
                execute_script thunar_default.sh
                ;;
            sddm_theme)
                if [[ "$sddm_install_skipped" == true ]]; then
                    log_message "${WARN} SDDM theme skipped because SDDM installation was skipped."
                else
                    log_message "${INFO} Installing SDDM theme..."
                    execute_script sddm_theme.sh
                fi
                ;;
            zsh)
                log_message "${INFO} Installing Zsh..."
                execute_script zsh.sh
                ;;
            pokemon)
                log_message "${INFO} Installing Pokemon color scripts..."
                execute_script zsh_pokemon.sh
                ;;
            rog)
                log_message "${INFO} Installing ASUS ROG packages..."
                execute_script rog.sh
                ;;
            dots)
                log_message "${INFO} Installing HETFS dotfiles..."
                execute_script dotfiles-main.sh
                ;;
            *)
                log_message "${ERROR} Unexpected installation option: ${option}"
                return 1
                ;;
        esac
    done

    return 0
}

# ============================================================
# Fastfetch assets
# ============================================================

install_fastfetch_assets() {
    local source="${ASSETS_DIR}/fastfetch"
    local config_root="${HOME}/.config"
    local destination="${config_root}/fastfetch"

    if [[ ! -e "$source" && ! -L "$source" ]]; then
        log_message "${WARN} Fastfetch assets are absent. Skipping asset installation."
        return 0
    fi

    if [[ -L "$source" || ! -d "$source" ]]; then
        log_message "${ERROR} Fastfetch asset source is not a regular directory."
        return 1
    fi

    if [[ -L "$config_root" ]]; then
        log_message "${ERROR} User configuration directory must not be a symbolic link."
        return 1
    fi

    if [[ -L "$destination" ]]; then
        log_message "${ERROR} Fastfetch destination must not be a symbolic link."
        return 1
    fi

    if [[ -e "$destination" && ! -d "$destination" ]]; then
        log_message "${ERROR} Fastfetch destination is not a directory."
        return 1
    fi

    log_message "${INFO} Installing missing Fastfetch assets..."

    mkdir -p -- "$destination"

    # Never overwrite existing user files.
    cp -an -- "${source}/." "$destination/"

    log_message "${OK} Fastfetch assets processed."

    return 0
}

# ============================================================
# Usage
# ============================================================

usage() {
    cat <<'EOF'
HETFS Arch-Hyprland Installer

Usage:
  ./install.sh [OPTIONS]

Options:
  --preset FILE   Load defaults from an approved repository preset.
  --help, -h      Display this help message.

Examples:
  ./install.sh
  ./install.sh --preset presets/default.conf
  ./install.sh --preset presets/minimal.conf
  ./install.sh --preset presets/gaming.conf

Approved presets:
  presets/default.conf
  presets/minimal.conf
  presets/gaming.conf

Preset files support only KEY=ON and KEY=OFF assignments.
Preset files must be regular files in the repository presets directory.
Symbolic-link presets are not permitted.

System update policy:
  The installer does not perform full system upgrades.
  Run 'sudo pacman -Syu' yourself when appropriate.
  The installer may check update status if checkupdates is available.

All installation choices remain interactive.
EOF
}

# ============================================================
# Main
# ============================================================

main() {
    local preset_seen=false
    local active_list
    local answer

    check_bash_version

    # --------------------------------------------------------
    # Argument parsing
    # --------------------------------------------------------

    while (( $# > 0 )); do
        case "$1" in
            --preset)
                if [[ "$preset_seen" == true ]]; then
                    printf '[ERROR] --preset may only be specified once.\n' >&2
                    exit 2
                fi

                if (( $# < 2 )) || [[ -z "$2" ]]; then
                    printf '[ERROR] --preset requires a file argument.\n' >&2
                    exit 2
                fi

                PRESET_FILE="$2"
                preset_seen=true
                shift 2
                ;;
            --help|-h)
                usage
                exit 0
                ;;
            *)
                printf '[ERROR] Unknown argument: %s\n\n' "$1" >&2
                usage
                exit 2
                ;;
        esac
    done

    # --------------------------------------------------------
    # Preflight
    # --------------------------------------------------------

    check_root
    check_arch
    check_required_commands

    initialize_colors
    initialize_logging

    log_message "${INFO} Starting HETFS Arch-Hyprland installer."

    check_interactive_terminal
    check_sudo
    check_pulseaudio

    install_required_package libnewt whiptail
    install_required_package pciutils lspci

    # --------------------------------------------------------
    # System update status
    # --------------------------------------------------------

    check_system_updates

    # --------------------------------------------------------
    # Welcome
    # --------------------------------------------------------

    clear_screen
    blank 2

    printf '%s\n' \
        "${MAGENTA}=======================================================${RESET}" \
        "${MAGENTA}             ARCH - HYPRLAND INSTALL SCRIPT${RESET}" \
        "${MAGENTA}=======================================================${RESET}"

    blank

    whiptail --title "ARCH - HYPRLAND INSTALL SCRIPT" \
        --msgbox \
        "Welcome to HETFS Arch-Hyprland!\n\nThis installer installs and configures Hyprland and selected components.\n\nIt does not perform full system upgrades.\n\nOn virtual machines, enable 3D acceleration where available." \
        15 75

    confirm_system_update_status

    if ! whiptail --title "Proceed with Installation?" \
        --yesno \
        "Would you like to proceed with the HETFS Arch-Hyprland installation?" \
        9 65; then
        log_message "${INFO} User cancelled installation."
        exit 0
    fi

    log_message "${OK} HETFS Arch-Hyprland installation confirmed."

    # --------------------------------------------------------
    # Load preset
    # --------------------------------------------------------

    if [[ -n "$PRESET_FILE" ]]; then
        if ! load_preset "$PRESET_FILE"; then
            log_message "${ERROR} Preset validation failed."
            exit 1
        fi
    fi

    # --------------------------------------------------------
    # Resolve AUR helper
    # --------------------------------------------------------

    resolve_aur_helper

    # --------------------------------------------------------
    # Detect display managers
    # --------------------------------------------------------

    if check_display_managers_running; then
        sddm_available=false
        active_list="$(printf '%s\n' "${active_services[@]}")"

        show_message "Active Display Manager Detected" \
            "The following display managers are active:\n\n${active_list}\n\nStop and disable them before installing SDDM." \
            20 80
    fi

    # --------------------------------------------------------
    # Hardware detection
    # --------------------------------------------------------

    if detect_nvidia; then
        nvidia_detected=true

        show_message "NVIDIA GPU Detected" \
            "An NVIDIA GPU was detected.\n\nYou can select NVIDIA configuration from the installation options." \
            12 65
    fi

    if ! detect_input_group; then
        input_group_needed=true

        show_message "Input Group" \
            "Your user is not currently in the input group.\n\nYou can select the input group configuration option." \
            12 65
    fi

    apply_hardware_constraints

    # --------------------------------------------------------
    # Select installation options
    # --------------------------------------------------------

    select_options

    # --------------------------------------------------------
    # Validate scripts before installation
    # --------------------------------------------------------

    validate_script_files

    # --------------------------------------------------------
    # Core installation
    # --------------------------------------------------------

    blank

    log_message "${INFO} Starting core installation..."

    execute_script 00-base.sh
    execute_script pacman.sh

    case "$aur_helper" in
        yay)
            execute_script yay.sh
            ;;
        paru)
            execute_script paru.sh
            ;;
        *)
            log_message "${ERROR} Unsupported AUR helper: ${aur_helper}"
            return 1
            ;;
    esac

    execute_script 01-hypr-pkgs.sh
    execute_script pipewire.sh
    execute_script fonts.sh
    execute_script hyprland.sh

    # --------------------------------------------------------
    # Optional features
    # --------------------------------------------------------

    install_selected_options

    # --------------------------------------------------------
    # Assets
    # --------------------------------------------------------

    install_fastfetch_assets

    # --------------------------------------------------------
    # Final verification
    # --------------------------------------------------------

    clear_screen

    execute_script 02-Final-Check.sh

    blank

    # --------------------------------------------------------
    # Final status
    # --------------------------------------------------------

    if pacman -Qq hyprland >/dev/null 2>&1 ||
       pacman -Qq hyprland-git >/dev/null 2>&1; then

        log_message "${OK} Hyprland installation detected."

        printf '\n%s Hyprland is installed.\n' "$OK"
        printf '\n%s Rebooting is recommended before using your new environment.\n' "$NOTE"

        blank

        while true; do
            printf '%s Would you like to reboot now? (y/n): ' "$CAT"

            if ! read -r answer; then
                log_message "${WARN} Input ended. Reboot skipped."
                break
            fi

            answer="${answer,,}"

            case "$answer" in
                y|yes)
                    log_message "${INFO} Reboot requested."

                    if ! systemctl reboot; then
                        log_message "${ERROR} Reboot request failed."
                        return 1
                    fi

                    break
                    ;;
                n|no)
                    log_message "${INFO} Reboot skipped."

                    if detect_nvidia; then
                        log_message "${WARN} NVIDIA configuration may require a reboot."
                    fi

                    break
                    ;;
                *)
                    printf '%s Please enter y or n.\n' "$WARN"
                    ;;
            esac
        done

        blank

        printf '%sThank you for using %sHETFS Arch-Hyprland%s.\n' \
            "$SKY_BLUE" "$MAGENTA" "$RESET"
    else
        log_message "${ERROR} Hyprland installation could not be verified."
        log_message "${NOTE} Review the installation log: ${LOG}"
        return 1
    fi

    blank 2

    log_message "${OK} Installer completed."
}

# ============================================================
# Entrypoint
# ============================================================
main "$@"
