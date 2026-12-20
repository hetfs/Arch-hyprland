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
#   ./install.sh --dry-run --yes --preset presets/minimal.conf --aur-helper yay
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
# Module contract (install-scripts/*.sh):
#   - Invoked as: bash install-scripts/<name>.sh [--dry-run]
#   - Working directory is the repository root; umask is 022.
#   - Environment: HETFS_AUR_HELPER, HETFS_LOG_DIR,
#     HETFS_NONINTERACTIVE (0|1).
#   - The lock file descriptor is closed; stdout/stderr are captured by this
#     script into the session log, so modules must not use dialogs or prompts.
#   - Exit status: 0 success, non-zero failure.
#
# Dotfiles ownership:
#   - Arch-Hyprland owns system installation and deployment integration.
#   - User-level HETFS dotfiles are optionally deployed by hetfs/archdotfiles.
#   - The dots option is OFF unless explicitly enabled.
#   - When dots is OFF, Arch-Hyprland may install its bundled Fastfetch
#     fallback, but only when no existing Fastfetch configuration is present.
#   - Existing user configuration is never overwritten by the fallback.
#
# Dry-run contract:
#   - The only permitted filesystem change is the logging infrastructure
#     (log directory, lock file, and session log). Log rotation is disabled.
#   - System update checks (checkupdates) are skipped during dry-run.
#   - AUR helper resolution still applies: in non-interactive mode, pass
#     --aur-helper when no helper is installed.
#   - Modules listed in DRY_RUN_MODULES are executed with --dry-run and
#     must not modify the system when it is given. Their safety must be
#     independently tested; listing them here is not a guarantee.
#   - Modules NOT listed in DRY_RUN_MODULES are skipped and reported, not
#     executed.
#
# HETFS_LOG_DIR must resolve to a directory owned by the invoking user.
# Do not point it at a shared or world-writable location.
#
# Exit status: 0 success | 1 failure | 2 usage error |
#              3 finished, but one or more optional modules failed
#

set -Eeuo pipefail
IFS=$' \t\n'
umask 022

# ============================================================
# Constants and paths
# ============================================================

readonly MIN_BASH_MAJOR=4
readonly MIN_BASH_MINOR=4

SCRIPT_DIR="$(
    cd -- "$(dirname -- "${BASH_SOURCE[0]}")" &&
        pwd -P
)"
readonly SCRIPT_DIR

readonly SCRIPT_DIRECTORY="${SCRIPT_DIR}/install-scripts"
readonly PRESET_DIR="${SCRIPT_DIR}/presets"
readonly LOG_DIR="${HETFS_LOG_DIR:-${SCRIPT_DIR}/Install-Logs}"
readonly ASSETS_DIR="${SCRIPT_DIR}/assets"

readonly -a APPROVED_PRESETS=(default.conf minimal.conf gaming.conf)

# Single registry for installable options. Order is execution order.
# Some options depend on earlier ones:
#   - nvidia before nouveau
#   - sddm before sddm_theme
#   - zsh before pokemon
# Do not reorder without updating install_selected_options().
readonly -a OPTION_KEYS=(
    nvidia nouveau input_group sddm sddm_theme gtk_themes bluetooth
    thunar quickshell xdph zsh pokemon rog dots
)

declare -A OPTION_SCRIPTS=(
    [nvidia]="nvidia.sh"
    [nouveau]="nvidia_nouveau.sh"
    [input_group]="InputGroup.sh"
    [sddm]="sddm.sh"
    [sddm_theme]="sddm_theme.sh"
    [gtk_themes]="gtk_themes.sh"
    [bluetooth]="bluetooth.sh"
    [thunar]="thunar.sh thunar_default.sh"
    [quickshell]="quickshell.sh"
    [xdph]="xdph.sh"
    [zsh]="zsh.sh"
    [pokemon]="zsh_pokemon.sh"
    [rog]="rog.sh"
    [dots]="dotfiles-main.sh"
)

declare -A OPTION_LABEL=(
    [nvidia]="Configure NVIDIA GPU (open driver, Turing and newer)?"
    [nouveau]="Blacklist Nouveau (needs the NVIDIA driver)?"
    [input_group]="Add user to input group?"
    [sddm]="Install and configure SDDM?"
    [sddm_theme]="Install additional SDDM theme?"
    [gtk_themes]="Install GTK themes?"
    [bluetooth]="Configure Bluetooth?"
    [thunar]="Install Thunar file manager?"
    [quickshell]="Install Quickshell?"
    [xdph]="Install Hyprland desktop portal?"
    [zsh]="Install Zsh and Oh My Zsh?"
    [pokemon]="Install Pokemon color scripts?"
    [rog]="Install ASUS ROG packages?"
    [dots]="Deploy user configurations from hetfs/archdotfiles?"
)

readonly -a CORE_SCRIPTS_BEFORE_AUR=(00-base.sh pacman.sh)
readonly -a CORE_SCRIPTS_AFTER_AUR=(01-hypr-pkgs.sh pipewire.sh fonts.sh hyprland.sh)

# Modules verified to honor --dry-run without modifying the system.
# Add a module here only after testing it.
readonly -a DRY_RUN_MODULES=(nvidia.sh nvidia_nouveau.sh)

readonly DISPLAY_MANAGER_LINK="/etc/systemd/system/display-manager.service"

LOG=""
LOG_DIRECTORY=""
PRESET_FILE=""

# ============================================================
# Runtime state
# ============================================================

DRY_RUN=false
NON_INTERACTIVE=false
IGNORE_UPDATES=false
aur_helper_request=""

declare -a options=()
declare -a active_services=()
declare -a checklist_args=()
declare -a failed_modules=()

declare -A option_state=()
declare -A option_failed=()

aur_helper=""

nvidia_detected=false
input_group_needed=false
sddm_available=true
sddm_install_skipped=false

system_update_status="unknown"
system_update_details=""

error_logged=false
sudo_keepalive_pid=""

# ============================================================
# Terminal colors
# ============================================================

OK="[OK]"
ERROR="[ERROR]"
NOTE="[NOTE]"
INFO="[INFO]"
WARN="[WARN]"
CAT="[ACTION]"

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

    if [[ "$message" == *$'\x1B'* ]]; then
        plain="$(printf '%s' "$message" | strip_ansi)"
    else
        plain="$message"
    fi

    if [[ -n "$LOG" && -f "$LOG" && ! -L "$LOG" ]]; then
        printf '%s - %s\n' "$timestamp" "$plain" >> "$LOG"
    fi

    printf '%s - %s\n' "$timestamp" "$message"
}

initialize_logging() {
    local lock_file
    local resolved_log_dir
    local directory_owner
    local directory_mode
    local lock_owner
    local lock_mode

    if [[ "$LOG_DIR" != /* ]]; then
        printf '[ERROR] HETFS_LOG_DIR must be an absolute path.\n' >&2
        return 1
    fi

    if [[ -L "$LOG_DIR" ]]; then
        printf '[ERROR] Log directory must not be a symbolic link.\n' >&2
        return 1
    fi

    if ! ( umask 077; mkdir -p -- "$LOG_DIR" ); then
        printf '[ERROR] Unable to create the log directory.\n' >&2
        return 1
    fi

    if [[ ! -d "$LOG_DIR" || -L "$LOG_DIR" ]]; then
        printf '[ERROR] Invalid log directory.\n' >&2
        return 1
    fi

    if ! resolved_log_dir="$(realpath -e -- "$LOG_DIR")"; then
        printf '[ERROR] Unable to resolve the log directory.\n' >&2
        return 1
    fi

    directory_owner="$(stat -c '%u' -- "$resolved_log_dir")" || {
        printf '[ERROR] Unable to inspect log directory ownership.\n' >&2
        return 1
    }

    directory_mode="$(stat -c '%a' -- "$resolved_log_dir")" || {
        printf '[ERROR] Unable to inspect log directory permissions.\n' >&2
        return 1
    }

    if [[ "$directory_owner" != "$EUID" ]]; then
        printf '[ERROR] Log directory must be owned by the invoking user.\n' >&2
        return 1
    fi

    if [[ ! "$directory_mode" =~ ^[0-7]{3,4}$ ]]; then
        printf '[ERROR] Unable to validate log directory permissions.\n' >&2
        return 1
    fi

    if (( (8#$directory_mode & 0022) != 0 )); then
        printf '[ERROR] Log directory must not be group-writable or world-writable.\n' >&2
        return 1
    fi

    LOG_DIRECTORY="$resolved_log_dir"
    lock_file="${LOG_DIRECTORY}/.installer.lock"

    if [[ -L "$lock_file" ]]; then
        printf '[ERROR] Installer lock must not be a symbolic link.\n' >&2
        return 1
    fi

    if [[ -e "$lock_file" && ! -f "$lock_file" ]]; then
        printf '[ERROR] Installer lock is not a regular file.\n' >&2
        return 1
    fi

    if [[ -e "$lock_file" ]]; then
        lock_owner="$(stat -c '%u' -- "$lock_file")" || {
            printf '[ERROR] Unable to inspect installer lock ownership.\n' >&2
            return 1
        }

        if [[ "$lock_owner" != "$EUID" ]]; then
            printf '[ERROR] Installer lock must be owned by the invoking user.\n' >&2
            return 1
        fi

        # Existing lock files are private installer-owned files.
        if ! chmod 600 -- "$lock_file"; then
            printf '[ERROR] Unable to secure installer lock permissions.\n' >&2
            return 1
        fi
    else
        ( umask 077; : > "$lock_file" ) || {
            printf '[ERROR] Unable to create installer lock.\n' >&2
            return 1
        }
    fi

    if [[ -L "$lock_file" || ! -f "$lock_file" ]]; then
        printf '[ERROR] Invalid installer lock file.\n' >&2
        return 1
    fi

    lock_owner="$(stat -c '%u' -- "$lock_file")" || return 1
    lock_mode="$(stat -c '%a' -- "$lock_file")" || return 1

    if [[ "$lock_owner" != "$EUID" || "$lock_mode" != "600" ]]; then
        printf '[ERROR] Installer lock ownership or permissions are unsafe.\n' >&2
        return 1
    fi

    # Acquire the lock before creating the session log.
    exec 9>>"$lock_file"

    if ! flock -n 9; then
        printf '[ERROR] Another HETFS installer instance is running.\n' >&2
        return 1
    fi

    LOG="${LOG_DIRECTORY}/01-Hyprland-Install-Scripts-$(date +%Y%m%d-%H%M%S)-${BASHPID}.log"

    if [[ -L "$LOG" || -e "$LOG" ]]; then
        printf '[ERROR] Session log path already exists or is unsafe.\n' >&2
        return 1
    fi

    ( umask 077; : > "$LOG" ) || {
        printf '[ERROR] Unable to create the session log.\n' >&2
        return 1
    }

    chmod 600 -- "$LOG" || {
        printf '[ERROR] Unable to secure session log permissions.\n' >&2
        return 1
    }

    # Best-effort rotation of this installer's own logs only.
    # Disabled during dry-run because rotation deletes existing user data.
    if [[ "$DRY_RUN" != true ]]; then
        find "$LOG_DIRECTORY" \
            -maxdepth 1 \
            -type f \
            -name '01-Hyprland-Install-Scripts-*.log' \
            -mtime +30 \
            -delete 2>/dev/null || true
    fi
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

contains() {
    local needle="$1"
    local item
    shift

    for item in "$@"; do
        [[ "$item" == "$needle" ]] && return 0
    done

    return 1
}

# ============================================================
# Error handling
# ============================================================

stop_sudo_keepalive() {
    if [[ -n "$sudo_keepalive_pid" ]]; then
        kill "$sudo_keepalive_pid" 2>/dev/null || true
        sudo_keepalive_pid=""
    fi
}

handle_error() {
    local rc=$?
    local line="${BASH_LINENO[0]:-$LINENO}"
    local func="${FUNCNAME[1]:-main}"
    local src="${BASH_SOURCE[1]:-$0}"
    local failed_command="${BASH_COMMAND:-unknown}"

    trap - ERR

    printf '\n[FATAL] Command failed with exit code %s at %s:%s in %s.\n' \
        "$rc" "$src" "$line" "$func" >&2

    printf '[FATAL] Command: %s\n' "$failed_command" >&2

    if [[ -n "$LOG" && -f "$LOG" && ! -L "$LOG" ]]; then
        log_message "${ERROR} Installation aborted at ${src}:${line} in ${func}. Exit code: ${rc}" || true
        log_message "${NOTE} Check the installation log: ${LOG}" || true
    fi

    error_logged=true
    exit "$rc"
}

handle_exit() {
    local rc=$?

    trap - EXIT
    stop_sudo_keepalive

    if (( rc != 0 )) && [[ "$error_logged" != true ]] &&
       [[ -n "$LOG" && -f "$LOG" && ! -L "$LOG" ]]; then
        log_message "${ERROR} Installer exited with status ${rc}." || true
    fi

    exit "$rc"
}

handle_signal() {
    local sig="${1:-INT}"
    local code=130

    if [[ "$sig" == "TERM" ]]; then
        code=143
    fi

    log_message "${WARN} Interrupted by SIG${sig}." || true
    error_logged=true
    exit "$code"
}

trap handle_error ERR
trap handle_exit EXIT
trap 'handle_signal INT' INT
trap 'handle_signal TERM' TERM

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
        readlink
        realpath
        sed
        stat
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
        printf 'Use --yes with --preset for non-interactive runs.\n' >&2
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

start_sudo_keepalive() {
    (
        while true; do
            sleep 50

            if ! sudo -n true 2>/dev/null; then
                printf '%s sudo keepalive lost; a password prompt may appear.\n' \
                    '[WARN]' >&2

                if [[ -n "$LOG" && -f "$LOG" && ! -L "$LOG" ]]; then
                    printf '%s - %s\n' \
                        "$(date '+%Y-%m-%d %H:%M:%S')" \
                        '[WARN] sudo keepalive lost; a password prompt may appear.' \
                        >> "$LOG" 2>/dev/null || true
                fi

                exit 0
            fi

            kill -0 "$$" 2>/dev/null || exit 0
        done
    ) &

    sudo_keepalive_pid=$!
}

check_pulseaudio() {
    if pacman -Qq pulseaudio >/dev/null 2>&1; then
        log_message "${ERROR} PulseAudio is installed (conflicts with PipeWire)."
        log_message "${NOTE} Resolve the PulseAudio/PipeWire conflict before continuing."
        return 1
    fi
}

# ============================================================
# Logged command execution
# ============================================================

run_logged() {
    local command_status=0
    local tee_status=0
    local -a pipeline_status=()

    if (( $# == 0 )); then
        log_message "${ERROR} run_logged requires a command."
        return 2
    fi

    if "$@" 2>&1 | tee -a "$LOG"; then
        pipeline_status=(0 0)
    else
        pipeline_status=("${PIPESTATUS[@]}")
    fi

    command_status="${pipeline_status[0]:-0}"
    tee_status="${pipeline_status[1]:-0}"

    if (( command_status != 0 )); then
        log_message "${ERROR} Command failed with exit code ${command_status}: $*"
        return "$command_status"
    fi

    if (( tee_status != 0 )); then
        log_message "${ERROR} Unable to write command output to the session log."
        return "$tee_status"
    fi

    return 0
}

# ============================================================
# System update policy
# ============================================================

check_system_updates() {
    local output=""
    local rc=0

    system_update_status="unknown"
    system_update_details=""

    if [[ "$DRY_RUN" == true ]]; then
        log_message "${INFO} [dry-run] System update check skipped."
        return 0
    fi

    if ! command -v checkupdates >/dev/null 2>&1; then
        log_message "${WARN} checkupdates is unavailable."
        log_message "${NOTE} Install pacman-contrib to enable the update check."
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

    if [[ "$NON_INTERACTIVE" == true ]]; then
        case "$system_update_status" in
            pending)
                if [[ "$IGNORE_UPDATES" == true ]]; then
                    log_message "${WARN} Continuing with pending updates (--ignore-updates)."
                else
                    log_message "${ERROR} Pending system updates were detected."
                    log_message "${NOTE} Run 'sudo pacman -Syu' first, or pass --ignore-updates."
                    exit 1
                fi
                ;;
            unknown)
                log_message "${WARN} Update status could not be verified; continuing."
                ;;
        esac

        return 0
    fi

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
                --defaultno \
                --yesno \
                "Continue without performing a full system upgrade?\n\nChoose No to exit, update your system, then run the installer again." \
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
                --defaultno \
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

    if ! run_logged sudo pacman -S --needed --noconfirm "$package"; then
        log_message "${NOTE} If this is a 404 or database error, run 'sudo pacman -Syu' and try again."
        return 1
    fi

    if ! command -v "$executable" >/dev/null 2>&1; then
        log_message "${ERROR} Could not verify ${executable} after installation."
        return 1
    fi

    log_message "${OK} Installed and verified ${package}."
}

# ============================================================
# Option registry helpers
# ============================================================

initialize_option_state() {
    local key

    for key in "${OPTION_KEYS[@]}"; do
        option_state["$key"]="OFF"
    done
}

option_scripts_available() {
    local key="${1:-}"
    local -a scripts=()
    local script

    read -r -a scripts <<< "${OPTION_SCRIPTS[$key]:-}"
    (( ${#scripts[@]} > 0 )) || return 1

    for script in "${scripts[@]}"; do
        [[ ! -L "${SCRIPT_DIRECTORY}/${script}" &&
           -f "${SCRIPT_DIRECTORY}/${script}" &&
           -r "${SCRIPT_DIRECTORY}/${script}" ]] || return 1
    done
}

option_offered() {
    local key="${1:-}"

    case "$key" in
        nvidia|nouveau)
            [[ "$nvidia_detected" == true ]] || return 1
            ;;
        input_group)
            [[ "$input_group_needed" == true ]] || return 1
            ;;
        sddm|sddm_theme)
            [[ "$sddm_available" == true ]] || return 1
            ;;
    esac

    option_scripts_available "$key"
}

has_option() {
    local needle="${1:-}"
    local option

    for option in "${options[@]}"; do
        [[ "$option" == "$needle" ]] && return 0
    done

    return 1
}

# ============================================================
# Preset configuration
# ============================================================

is_valid_preset_key() {
    contains "${1:-}" "${OPTION_KEYS[@]}"
}

resolve_preset_path() {
    local preset="${1:-}"
    local name
    local candidate
    local resolved_path
    local preset_dir_real

    case "$preset" in
        "${PRESET_DIR}/"*)
            name="${preset#"${PRESET_DIR}/"}"
            ;;
        presets/*)
            name="${preset#presets/}"
            ;;
        *)
            name="$preset"
            ;;
    esac

    if ! contains "$name" "${APPROVED_PRESETS[@]}"; then
        log_message "${ERROR} Preset path is not permitted: ${preset}"
        return 1
    fi

    candidate="${PRESET_DIR}/${name}"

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

    if ! preset_dir_real="$(realpath -e -- "$PRESET_DIR")"; then
        log_message "${ERROR} Unable to resolve preset directory."
        return 1
    fi

    if ! resolved_path="$(realpath -e -- "$candidate")"; then
        log_message "${ERROR} Unable to resolve preset path."
        return 1
    fi

    if [[ "$resolved_path" != "$preset_dir_real/"* ]]; then
        log_message "${ERROR} Resolved preset path escapes the preset directory."
        return 1
    fi

    printf '%s\n' "$resolved_path"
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

    for key in "${!parsed_values[@]}"; do
        option_state["$key"]="${parsed_values[$key]}"
    done

    log_message "${OK} Preset loaded successfully."
    return 0
}

# ============================================================
# Display manager detection
# ============================================================

resolve_display_manager() {
    local target=""

    if [[ -L "$DISPLAY_MANAGER_LINK" ]]; then
        target="$(readlink -f -- "$DISPLAY_MANAGER_LINK" 2>/dev/null || true)"
    fi

    printf '%s' "${target##*/}"
}

check_display_managers_running() {
    local -a services=(
        gdm.service
        lightdm.service
        lxdm.service
        greetd.service
        ly.service
    )

    local service
    local enabled

    active_services=()

    enabled="$(resolve_display_manager)"

    if [[ -n "$enabled" && "$enabled" != "sddm.service" ]]; then
        active_services+=("${enabled} (enabled)")
    fi

    if command -v systemctl >/dev/null 2>&1; then
        for service in "${services[@]}"; do
            if systemctl is-enabled --quiet "$service" 2>/dev/null; then
                if ! contains "${service} (enabled)" "${active_services[@]}"; then
                    active_services+=("${service} (enabled)")
                fi
            fi

            if systemctl is-active --quiet "$service" 2>/dev/null; then
                if ! contains "${service} (active)" "${active_services[@]}"; then
                    active_services+=("${service} (active)")
                fi
            fi
        done
    fi

    (( ${#active_services[@]} > 0 ))
}

# ============================================================
# Hardware detection
# ============================================================

detect_nvidia() {
    local devices

    command -v lspci >/dev/null 2>&1 || return 1

    devices="$(lspci -nn -d 10de: 2>/dev/null)" || return 1

    grep -qE '\[03[[:xdigit:]]{2}\]' <<< "$devices"
}

detect_input_group() {
    local groups

    groups="$(id -nG)" || return 1

    [[ " ${groups} " == *" input "* ]]
}

apply_constraints() {
    local key

    for key in "${OPTION_KEYS[@]}"; do
        [[ "${option_state[$key]}" == ON ]] || continue

        if ! option_scripts_available "$key"; then
            log_message "${WARN} Option '${key}' disabled: its installation module is not available."
            option_state["$key"]="OFF"
            continue
        fi

        if ! option_offered "$key"; then
            log_message "${WARN} Option '${key}' disabled: not applicable on this system."
            option_state["$key"]="OFF"
        fi
    done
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

    [[ -n "${raw//[[:space:]]/}" ]] || return 0

    read -r -a options <<< "$raw"
}

show_message() {
    if [[ "$NON_INTERACTIVE" == true ]]; then
        log_message "${WARN} [$1] ${2//\\n/ }"
        return 0
    fi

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
        if [[ -n "$aur_helper_request" && "$aur_helper_request" != "paru" ]]; then
            log_message "${NOTE} --aur-helper ${aur_helper_request} ignored; paru is already installed."
        fi

        aur_helper="paru"
        log_message "${OK} Existing AUR helper detected: paru"
        return 0
    fi

    if command -v yay >/dev/null 2>&1; then
        if [[ -n "$aur_helper_request" && "$aur_helper_request" != "yay" ]]; then
            log_message "${NOTE} --aur-helper ${aur_helper_request} ignored; yay is already installed."
        fi

        aur_helper="yay"
        log_message "${OK} Existing AUR helper detected: yay"
        return 0
    fi

    log_message "${NOTE} No supported AUR helper detected."

    if [[ -n "$aur_helper_request" ]]; then
        aur_helper="$aur_helper_request"
        log_message "${INFO} AUR helper to install: ${aur_helper}"
        return 0
    fi

    if [[ "$NON_INTERACTIVE" == true ]]; then
        log_message "${ERROR} No AUR helper is installed. Pass --aur-helper yay|paru."
        return 1
    fi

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
        "${CORE_SCRIPTS_BEFORE_AUR[@]}"
        "${CORE_SCRIPTS_AFTER_AUR[@]}"
        02-Final-Check.sh
    )

    local -a option_scripts=()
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
        if ! is_valid_preset_key "$option"; then
            log_message "${ERROR} Unsupported installation option: ${option}"
            return 1
        fi

        option_scripts=()
        read -r -a option_scripts <<< "${OPTION_SCRIPTS[$option]}"
        required_scripts+=("${option_scripts[@]}")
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
    shift || true

    local script_path="${SCRIPT_DIRECTORY}/${script}"
    local -a args=("$@")
    local command_status=0
    local tee_status=0
    local -a pipeline_status=()

    if [[ -L "$script_path" || ! -f "$script_path" || ! -r "$script_path" ]]; then
        log_message "${ERROR} Invalid or missing script: ${script_path}"
        return 1
    fi

    if [[ "$DRY_RUN" == true ]]; then
        if contains "$script" "${DRY_RUN_MODULES[@]}"; then
            args+=(--dry-run)
        else
            log_message "${INFO} [dry-run] Would execute: ${script} (no dry-run support yet; not run)"
            return 0
        fi
    fi

    log_message "${INFO} Executing: ${script} ${args[*]}"

    if (
        cd "$SCRIPT_DIR" &&
        HETFS_AUR_HELPER="$aur_helper" \
        HETFS_LOG_DIR="$LOG_DIRECTORY" \
        HETFS_NONINTERACTIVE="$([[ "$NON_INTERACTIVE" == true ]] && printf 1 || printf 0)" \
        bash "$script_path" "${args[@]}"
    ) 9>&- 2>&1 | tee -a "$LOG"; then
        pipeline_status=(0 0)
    else
        pipeline_status=("${PIPESTATUS[@]}")
    fi

    command_status="${pipeline_status[0]:-0}"
    tee_status="${pipeline_status[1]:-0}"

    if (( command_status != 0 )); then
        log_message "${ERROR} Execution failed: ${script} (exit ${command_status})"
        return "$command_status"
    fi

    if (( tee_status != 0 )); then
        log_message "${ERROR} Unable to write ${script} output to the session log."
        return "$tee_status"
    fi

    log_message "${OK} Completed: ${script}"
    return 0
}

run_required() {
    if ! execute_script "$@"; then
        log_message "${ERROR} Required module failed: ${1}. Stopping the installation."
        log_message "${NOTE} Review the installation log: ${LOG}"
        exit 1
    fi
}

run_option_modules() {
    local option="${1:-}"
    local -a scripts=()
    local script

    read -r -a scripts <<< "${OPTION_SCRIPTS[$option]}"

    for script in "${scripts[@]}"; do
        if ! execute_script "$script"; then
            failed_modules+=("$script")
            option_failed["$option"]=1
            return 1
        fi
    done

    return 0
}

# ============================================================
# Selection validation
# ============================================================

nvidia_driver_installed() {
    local package

    for package in nvidia-open-dkms nvidia-580xx-dkms nvidia-open nvidia-open-lts \
                   nvidia nvidia-lts nvidia-dkms; do
        pacman -Qq "$package" >/dev/null 2>&1 && return 0
    done

    return 1
}

validate_option_dependencies() {
    if has_option sddm_theme && ! has_option sddm &&
       ! pacman -Qq sddm >/dev/null 2>&1; then
        show_message "Invalid Selection" \
            "The SDDM theme requires SDDM (select it, or install it first)." \
            10 65
        return 1
    fi

    if has_option nouveau && ! has_option nvidia && ! nvidia_driver_installed; then
        show_message "Invalid Selection" \
            "The Nouveau blacklist requires the NVIDIA driver (select NVIDIA configuration, or install the driver first)." \
            10 70
        return 1
    fi

    if has_option pokemon && ! has_option zsh && ! command -v zsh >/dev/null 2>&1; then
        show_message "Invalid Selection" \
            "Pokemon color scripts require Zsh (select it, or install it first)." \
            10 65
        return 1
    fi

    return 0
}

# ============================================================
# Installation options
# ============================================================

build_checklist() {
    local key

    checklist_args=(
        whiptail
        --title "Select Installation Options"
        --checklist
        "Choose the components you want to install or configure."
        28 90 20
    )

    for key in "${OPTION_KEYS[@]}"; do
        if option_offered "$key"; then
            checklist_args+=("$key" "${OPTION_LABEL[$key]}" "${option_state[$key]}")
        fi
    done
}

options_from_state() {
    local key

    options=()

    for key in "${OPTION_KEYS[@]}"; do
        if [[ "${option_state[$key]}" == ON ]]; then
            options+=("$key")
        fi
    done
}

select_options() {
    local selected_raw
    local option
    local confirmation

    if [[ "$NON_INTERACTIVE" == true ]]; then
        options_from_state

        if ! validate_option_dependencies; then
            return 1
        fi

        log_message "${INFO} Selected options: ${options[*]:-none (core installation only)}"
        return 0
    fi

    build_checklist

    while true; do
        if ! selected_raw=$(whiptail_checklist "${checklist_args[@]}"); then
            log_message "${INFO} Installation option selection cancelled."
            exit 0
        fi

        parse_selection "$selected_raw"

        if ! validate_option_dependencies; then
            continue
        fi

        if ! has_option dots && option_offered dots; then
            if ! whiptail --title "Optional Dotfiles Deployment" \
                --yesno \
                "You have not selected the optional hetfs/archdotfiles deployment.\n\nArch-Hyprland will continue without deploying HETFS user configurations. Its bundled Fastfetch default may still be installed if you do not already have a Fastfetch configuration.\n\nContinue without archdotfiles?" \
                16 78; then
                continue
            fi

            log_message "${INFO} Continuing without the optional archdotfiles deployment."
        fi

        confirmation="You have selected:\n\n"

        if (( ${#options[@]} == 0 )); then
            confirmation+=" (core installation only)\n"
        fi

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

    for option in "${OPTION_KEYS[@]}"; do
        has_option "$option" || continue

        case "$option" in
            sddm)
                if check_display_managers_running; then
                    active_list="$(printf '%s\n' "${active_services[@]}")"

                    show_message "Display Manager Conflict" \
                        "Another display manager is active or enabled:\n\n${active_list}\n\nSkipping SDDM and its theme." \
                        14 75

                    sddm_install_skipped=true
                    log_message "${WARN} SDDM installation skipped."
                    continue
                fi
                ;;
            sddm_theme)
                if [[ "$sddm_install_skipped" == true ||
                      -n "${option_failed[sddm]+x}" ]]; then
                    log_message "${WARN} SDDM theme skipped because SDDM was skipped or failed."
                    continue
                fi
                ;;
            nouveau)
                if [[ -n "${option_failed[nvidia]+x}" ]]; then
                    log_message "${WARN} Nouveau blacklist skipped because NVIDIA configuration failed."
                    continue
                fi
                ;;
            pokemon)
                if [[ -n "${option_failed[zsh]+x}" ]]; then
                    log_message "${WARN} Pokemon color scripts skipped because Zsh installation failed."
                    continue
                fi
                ;;
        esac

        log_message "${INFO} Installing option: ${option} - ${OPTION_LABEL[$option]}"

        if ! run_option_modules "$option"; then
            log_message "${WARN} Option '${option}' failed; continuing with the remaining options."
        fi
    done

    return 0
}

# ============================================================
# Fastfetch fallback configuration
# ============================================================

fastfetch_configuration_exists() {
    local config_directory="${1:-}"
    local config_name

    # Fastfetch supports JSONC and other configuration formats.
    # Treat any of these standard configuration files as user-owned.
    local -a config_names=(
        config.jsonc
        config.json
        config.yaml
        config.yml
        config.toml
    )

    for config_name in "${config_names[@]}"; do
        if [[ -e "${config_directory}/${config_name}" ||
              -L "${config_directory}/${config_name}" ]]; then
            return 0
        fi
    done

    return 1
}

install_fastfetch_default() {
    local source="${ASSETS_DIR}/fastfetch"
    local source_config="${source}/config.jsonc"
    local config_root="${HOME}/.config"
    local destination="${config_root}/fastfetch"

    # The external dotfiles repository owns user configuration when selected.
    # Do not deploy a competing fallback, even if its deployment reports a
    # failure. The user can resolve that deployment separately.
    if has_option dots; then
        log_message "${INFO} Fastfetch fallback skipped; archdotfiles deployment was selected."
        return 0
    fi

    # The fallback is only relevant when Fastfetch is installed.
    if ! command -v fastfetch >/dev/null 2>&1; then
        log_message "${INFO} Fastfetch is not installed; default configuration skipped."
        return 0
    fi

    if [[ ! -d "$source" || -L "$source" ]]; then
        log_message "${WARN} Fastfetch default asset directory is unavailable: ${source}"
        return 0
    fi

    if [[ ! -f "$source_config" || -L "$source_config" || ! -r "$source_config" ]]; then
        log_message "${ERROR} Fastfetch default config.jsonc is missing or invalid."
        return 1
    fi

    if [[ -L "$config_root" ]]; then
        log_message "${ERROR} User configuration directory must not be a symbolic link."
        return 1
    fi

    if [[ -e "$config_root" && ! -d "$config_root" ]]; then
        log_message "${ERROR} User configuration path is not a directory."
        return 1
    fi

    if [[ -L "$destination" ]]; then
        log_message "${ERROR} Fastfetch configuration directory must not be a symbolic link."
        return 1
    fi

    if [[ -e "$destination" && ! -d "$destination" ]]; then
        log_message "${ERROR} Fastfetch configuration path is not a directory."
        return 1
    fi

    if [[ -d "$destination" ]] && fastfetch_configuration_exists "$destination"; then
        log_message "${INFO} Existing Fastfetch configuration detected; preserving user configuration."
        return 0
    fi

    if [[ "$DRY_RUN" == true ]]; then
        log_message "${INFO} [dry-run] Would install missing Fastfetch defaults to ${destination}"
        return 0
    fi

    log_message "${INFO} Installing the bundled Fastfetch default configuration..."

    if ! mkdir -p -- "$destination"; then
        log_message "${ERROR} Unable to create Fastfetch configuration directory."
        return 1
    fi

    # Copy only missing assets. Existing files are never overwritten.
    if ! cp -a --update=none -- "${source}/." "$destination/"; then
        log_message "${ERROR} Failed to install Fastfetch default assets."
        return 1
    fi

    if [[ ! -f "${destination}/config.jsonc" ]]; then
        log_message "${ERROR} Fastfetch default configuration was not installed."
        return 1
    fi

    log_message "${OK} Fastfetch default configuration installed."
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
  --preset FILE        Load defaults from an approved repository preset.
  --aur-helper NAME    yay or paru; installed only if no AUR helper exists.
  --dry-run            Preview the run. The only permitted filesystem change
                       is the logging infrastructure (log directory, lock file,
                       and session log). Log rotation and system update checks
                       are disabled. Modules with verified dry-run support are
                       executed with --dry-run; other modules are listed and
                       skipped. AUR helper resolution still applies: pass
                       --aur-helper when no helper is installed.
  -y, --yes            Non-interactive: no dialogs, no sudo prompts beyond the
                       initial one, no reboot prompt. Selection comes from the
                       preset (no preset = core installation only).
  --ignore-updates     With --yes: continue even if updates are pending.
  --help, -h           Display this help message.

Examples:
  ./install.sh
  ./install.sh --preset presets/default.conf
  ./install.sh --dry-run --yes --preset presets/minimal.conf --aur-helper yay

Approved presets:
  presets/default.conf
  presets/minimal.conf
  presets/gaming.conf

Preset files support only KEY=ON and KEY=OFF assignments.
Preset files must be regular files in the repository presets directory.
Symbolic-link presets are not permitted.

Dotfiles:
  User-level HETFS configurations are optional.
  Select the dots option to deploy configurations from hetfs/archdotfiles.
  When dots is not selected, Arch-Hyprland may install its bundled Fastfetch
  default if Fastfetch is installed and no existing Fastfetch configuration
  is detected. Existing user configuration is preserved.

System update policy:
  The installer does not perform full system upgrades.
  Run 'sudo pacman -Syu' yourself when appropriate.
  The installer may check update status if checkupdates is available.

HETFS_LOG_DIR must resolve to a directory owned by the invoking user.
Do not point it at a shared or world-writable location.

Exit status:
  0 success | 1 failure | 2 usage error | 3 optional module(s) failed
EOF
}

usage_error() {
    printf '[ERROR] %s\n\n' "$1" >&2
    usage >&2
    exit 2
}

# ============================================================
# Argument parsing
# ============================================================

parse_arguments() {
    local preset_seen=false
    local aur_helper_seen=false

    while (( $# > 0 )); do
        case "$1" in
            --preset)
                [[ "$preset_seen" != true ]] ||
                    usage_error "--preset may only be specified once."

                (( $# >= 2 )) && [[ -n "$2" ]] ||
                    usage_error "--preset requires a file argument."

                PRESET_FILE="$2"
                preset_seen=true
                shift 2
                ;;
            --aur-helper)
                [[ "$aur_helper_seen" != true ]] ||
                    usage_error "--aur-helper may only be specified once."

                (( $# >= 2 )) && [[ -n "$2" ]] ||
                    usage_error "--aur-helper requires a value."

                case "$2" in
                    yay|paru)
                        aur_helper_request="$2"
                        ;;
                    *)
                        usage_error "--aur-helper must be yay or paru."
                        ;;
                esac

                aur_helper_seen=true
                shift 2
                ;;
            --dry-run)
                DRY_RUN=true
                shift
                ;;
            -y|--yes|--non-interactive)
                NON_INTERACTIVE=true
                shift
                ;;
            --ignore-updates)
                IGNORE_UPDATES=true
                shift
                ;;
            --help|-h)
                usage
                exit 0
                ;;
            *)
                usage_error "Unknown argument: $1"
                ;;
        esac
    done

    if [[ "$IGNORE_UPDATES" == true && "$NON_INTERACTIVE" != true ]]; then
        printf '[WARN] --ignore-updates has no effect without --yes.\n' >&2
    fi
}

# ============================================================
# Main
# ============================================================

print_plan() {
    local option
    local -a plan=("${CORE_SCRIPTS_BEFORE_AUR[@]}")
    local -a scripts=()

    plan+=("${aur_helper}.sh")
    plan+=("${CORE_SCRIPTS_AFTER_AUR[@]}")

    for option in "${OPTION_KEYS[@]}"; do
        if has_option "$option"; then
            scripts=()
            read -r -a scripts <<< "${OPTION_SCRIPTS[$option]}"
            plan+=("${scripts[@]}")
        fi
    done

    plan+=(02-Final-Check.sh)

    log_message "${INFO} Execution plan: ${plan[*]}"
}

main() {
    local active_list
    local answer

    check_bash_version
    parse_arguments "$@"
    initialize_option_state

    # --------------------------------------------------------
    # Preflight
    # --------------------------------------------------------

    check_root
    check_arch
    check_required_commands

    initialize_colors
    initialize_logging

    log_message "${INFO} Starting HETFS Arch-Hyprland installer."

    if [[ "$DRY_RUN" == true ]]; then
        log_message "${NOTE} Dry-run mode: the system will not be modified."
    fi

    if [[ -n "$PRESET_FILE" ]]; then
        if ! load_preset "$PRESET_FILE"; then
            log_message "${ERROR} Preset validation failed."
            exit 1
        fi
    fi

    if [[ "$NON_INTERACTIVE" != true ]]; then
        check_interactive_terminal
    fi

    if [[ "$DRY_RUN" != true ]]; then
        check_sudo
        start_sudo_keepalive
    fi

    check_pulseaudio

    if [[ "$DRY_RUN" == true ]]; then
        if [[ "$NON_INTERACTIVE" != true ]] && ! command -v whiptail >/dev/null 2>&1; then
            log_message "${ERROR} whiptail is required for the interactive dry run (install libnewt, or use --yes)."
            exit 1
        fi

        command -v lspci >/dev/null 2>&1 ||
            log_message "${WARN} lspci is missing; NVIDIA detection is skipped in this dry run."
    else
        if [[ "$NON_INTERACTIVE" != true ]]; then
            install_required_package libnewt whiptail
        fi

        install_required_package pciutils lspci
    fi

    # --------------------------------------------------------
    # System update status
    # --------------------------------------------------------

    check_system_updates

    # --------------------------------------------------------
    # Welcome
    # --------------------------------------------------------

    if [[ "$NON_INTERACTIVE" != true ]]; then
        clear_screen
        blank 2

        printf '%s\n' \
            "${MAGENTA}=======================================================${RESET}" \
            "${MAGENTA}             ARCH - HYPRLAND INSTALL SCRIPT${RESET}" \
            "${MAGENTA}=======================================================${RESET}"

        blank

        whiptail --title "ARCH - HYPRLAND INSTALL SCRIPT" \
            --msgbox \
            "Welcome to HETFS Arch-Hyprland!\n\nThis installer installs and configures Hyprland and selected components.\n\nUser-level HETFS dotfiles are optional and can be deployed from hetfs/archdotfiles.\n\nIt does not perform full system upgrades.\n\nOn virtual machines, enable 3D acceleration where available." \
            17 78
    fi

    confirm_system_update_status

    if [[ "$NON_INTERACTIVE" != true ]]; then
        if ! whiptail --title "Proceed with Installation?" \
            --yesno \
            "Would you like to proceed with the HETFS Arch-Hyprland installation?" \
            9 65; then
            log_message "${INFO} User cancelled installation."
            exit 0
        fi
    fi

    log_message "${OK} HETFS Arch-Hyprland installation confirmed."

    # --------------------------------------------------------
    # Resolve AUR helper
    # --------------------------------------------------------

    resolve_aur_helper

    # --------------------------------------------------------
    # Detect conflicting display managers
    # --------------------------------------------------------

    if check_display_managers_running; then
        sddm_available=false
        active_list="$(printf '%s\n' "${active_services[@]}")"

        show_message "Active Display Manager Detected" \
            "The following display managers are enabled or active:\n\n${active_list}\n\nStop and disable them before installing SDDM." \
            20 80
    fi

    # --------------------------------------------------------
    # Hardware detection
    # --------------------------------------------------------

    if detect_nvidia; then
        nvidia_detected=true

        show_message "NVIDIA GPU Detected" \
            "An NVIDIA GPU was detected.\n\nThe official driver supports Turing (GTX 16xx / RTX) and newer. Older GPUs are not supported and the NVIDIA module will stop with instructions." \
            14 75
    fi

    if ! detect_input_group; then
        input_group_needed=true

        show_message "Input Group" \
            "Your user is not currently in the input group.\n\nYou can select the input group configuration option." \
            12 65
    fi

    apply_constraints

    # --------------------------------------------------------
    # Select installation options
    # --------------------------------------------------------

    select_options || exit 1

    # --------------------------------------------------------
    # Validate scripts before installation
    # --------------------------------------------------------

    validate_script_files || exit 1
    print_plan

    # --------------------------------------------------------
    # Core installation
    # --------------------------------------------------------

    blank

    log_message "${INFO} Starting core installation..."

    run_required 00-base.sh
    run_required pacman.sh
    run_required "${aur_helper}.sh"
    run_required 01-hypr-pkgs.sh
    run_required pipewire.sh
    run_required fonts.sh
    run_required hyprland.sh

    # --------------------------------------------------------
    # Optional features
    # --------------------------------------------------------

    install_selected_options

    # --------------------------------------------------------
    # Fastfetch fallback
    # --------------------------------------------------------

    if ! install_fastfetch_default; then
        failed_modules+=("fastfetch-default")
    fi

    # --------------------------------------------------------
    # Final verification
    # --------------------------------------------------------

    if [[ "$NON_INTERACTIVE" != true ]]; then
        clear_screen
    fi

    if ! execute_script 02-Final-Check.sh; then
        failed_modules+=("02-Final-Check.sh")
        log_message "${WARN} The final check reported problems; review its output above."
    fi

    blank

    # --------------------------------------------------------
    # Final status
    # --------------------------------------------------------

    if [[ "$DRY_RUN" == true ]]; then
        log_message "${OK} Dry run complete. No system installation or user configuration changes were made."
        log_message "${NOTE} Logging infrastructure was created or updated."
    elif pacman -Qq hyprland >/dev/null 2>&1 ||
         pacman -Qq hyprland-git >/dev/null 2>&1; then

        log_message "${OK} Hyprland installation detected."

        printf '\n%s Hyprland is installed.\n' "$OK"
        printf '\n%s Rebooting is recommended before using your new environment.\n' "$NOTE"

        blank

        if [[ "$NON_INTERACTIVE" == true ]]; then
            log_message "${NOTE} Non-interactive run: reboot manually when ready."
        else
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
                            exit 1
                        fi

                        break
                        ;;
                    n|no)
                        log_message "${INFO} Reboot skipped."

                        if [[ "$nvidia_detected" == true ]]; then
                            log_message "${WARN} NVIDIA configuration may require a reboot."
                        fi

                        break
                        ;;
                    *)
                        printf '%s Please enter y or n.\n' "$WARN"
                        ;;
                esac
            done
        fi

        blank

        printf '%sThank you for using %sHETFS Arch-Hyprland%s.\n' \
            "$SKY_BLUE" "$MAGENTA" "$RESET"
    else
        log_message "${ERROR} Hyprland installation could not be verified."
        log_message "${NOTE} Review the installation log: ${LOG}"
        exit 1
    fi

    blank 2

    if (( ${#failed_modules[@]} > 0 )); then
        log_message "${WARN} Installer finished, but these steps failed:"
        printf '  - %s\n' "${failed_modules[@]}"
        log_message "${NOTE} Review the installation log: ${LOG}"
        exit 3
    fi

    log_message "${OK} Installer completed."
    exit 0
}

# ============================================================
# Entrypoint
# ============================================================

if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
    main "$@"
fi
