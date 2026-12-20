#!/usr/bin/env bash
#
# HETFS Arch-Hyprland
# Hyprland Version Management Launcher
#
# Responsibility:
# - Launch the stable Hyprland installation workflow.
# - Launch the Hyprland Git installation workflow.
# - Launch the Hyprland Git update workflow.
#
# Requirements:
# - Bash 4.4+
# - Arch Linux
# - Required child scripts
#
# Usage:
#   ./actions.sh
#

set -Eeuo pipefail

readonly SCRIPT_NAME="${0##*/}"

# ============================================================
# Paths
# ============================================================

SCRIPT_DIR="$(
    cd -- "$(dirname -- "${BASH_SOURCE[0]}")" &&
        pwd -P
)"

readonly SCRIPT_DIR
readonly SCRIPTS_DIR="${SCRIPT_DIR}/scripts"

readonly UNINSTALL_SCRIPT="${SCRIPTS_DIR}/uninstall.sh"
readonly STABLE_SCRIPT="${SCRIPTS_DIR}/install-hyprland.sh"
readonly GIT_SCRIPT="${SCRIPTS_DIR}/install-hyprland-git.sh"

# ============================================================
# Terminal Colors
# ============================================================

initialize_colors() {
    OK=''
    ERROR=''
    NOTE=''
    INFO=''
    WARN=''
    ACTION=''
    BLUE=''
    YELLOW=''
    MAGENTA=''
    RESET=''

    if [[ -t 1 && -n "${TERM:-}" && "${TERM}" != dumb ]] &&
        command -v tput >/dev/null 2>&1 &&
        [[ "$(tput colors 2>/dev/null || printf '0')" =~ ^[0-9]+$ ]] &&
        (( $(tput colors 2>/dev/null || printf '0') >= 8 )); then

        OK="$(tput setaf 2)[OK]$(tput sgr0)"
        ERROR="$(tput setaf 1)[ERROR]$(tput sgr0)"
        NOTE="$(tput setaf 3)[NOTE]$(tput sgr0)"
        INFO="$(tput setaf 4)[INFO]$(tput sgr0)"
        WARN="$(tput setaf 1)[WARN]$(tput sgr0)"
        ACTION="$(tput setaf 6)[ACTION]$(tput sgr0)"

        BLUE="$(tput setaf 4)"
        YELLOW="$(tput setaf 3)"
        MAGENTA="$(tput setaf 5)"
        RESET="$(tput sgr0)"
    else
        OK='[OK]'
        ERROR='[ERROR]'
        NOTE='[NOTE]'
        INFO='[INFO]'
        WARN='[WARN]'
        ACTION='[ACTION]'
    fi
}

# ============================================================
# Output
# ============================================================

print_error() {
    printf '%s %s\n' "$ERROR" "$*" >&2
}

print_info() {
    printf '%s %s\n' "$INFO" "$*"
}

print_success() {
    printf '%s %s\n' "$OK" "$*"
}

# ============================================================
# Environment Validation
# ============================================================

validate_environment() {
    if [[ ! -f /etc/arch-release ]]; then
        print_error 'This launcher supports Arch Linux only.'
        return 1
    fi

    if ((BASH_VERSINFO[0] < 4 ||
         (BASH_VERSINFO[0] == 4 && BASH_VERSINFO[1] < 4))); then
        print_error 'Bash 4.4 or newer is required.'
        return 1
    fi

    if [[ $EUID -eq 0 ]]; then
        print_error 'Do not run this launcher as root.'
        return 1
    fi

    if ! command -v pacman >/dev/null 2>&1; then
        print_error 'Required command not found: pacman'
        return 1
    fi

    if ! command -v sudo >/dev/null 2>&1; then
        print_error 'Required command not found: sudo'
        return 1
    fi

    return 0
}

# ============================================================
# Child Script Validation
# ============================================================

validate_script() {
    local script="$1"

    if [[ ! -f "$script" ]]; then
        print_error "Required script not found: $script"
        return 1
    fi

    if [[ ! -r "$script" ]]; then
        print_error "Required script is not readable: $script"
        return 1
    fi

    return 0
}

validate_scripts() {
    local script

    for script in \
        "$UNINSTALL_SCRIPT" \
        "$STABLE_SCRIPT" \
        "$GIT_SCRIPT"; do
        validate_script "$script" || return 1
    done
}

# ============================================================
# Menu
# ============================================================

show_menu() {
    printf '\n'
    printf '%s\n' "${BLUE}  Hyprland Version Management${RESET}"
    printf '%s\n' '  ============================'
    printf '\n'
    printf '%s\n' "${YELLOW}  1 - Install stable Hyprland${RESET}"
    printf '%s\n' "${YELLOW}  2 - Install Git Hyprland${RESET}"
    printf '%s\n' "${YELLOW}  3 - Update Git Hyprland${RESET}"
    printf '%s\n' "${MAGENTA}  4 - Quit${RESET}"
    printf '\n'
}

# ============================================================
# Workflow Execution
# ============================================================

run_workflow() {
    local description="$1"
    shift

    printf '\n'
    print_info "$description"

    if "$@"; then
        printf '\n'
        print_success 'Workflow completed successfully.'
        return 0
    else
        local status=$?

        printf '\n'
        print_error "Workflow failed with exit status ${status}."
        return "$status"
    fi
}

install_stable() {
    run_workflow \
        'Removing conflicting Hyprland packages...' \
        bash "$UNINSTALL_SCRIPT" || return $?

    run_workflow \
        'Installing stable Hyprland...' \
        bash "$STABLE_SCRIPT"
}

install_git() {
    run_workflow \
        'Removing conflicting Hyprland packages...' \
        bash "$UNINSTALL_SCRIPT" || return $?

    run_workflow \
        'Installing Git Hyprland...' \
        bash "$GIT_SCRIPT"
}

update_git() {
    run_workflow \
        'Updating Git Hyprland packages...' \
        bash "$GIT_SCRIPT"
}

# ============================================================
# Menu Controller
# ============================================================

main() {
    local choice
    local status

    if [[ ! -t 0 ]]; then
        print_error 'Interactive terminal input is required.'
        return 1
    fi

    validate_environment || return 1
    validate_scripts || return 1

    while true; do
        show_menu

        if ! IFS= read -r -p "${ACTION} Enter your choice [1-4]: " choice; then
            printf '\n'
            print_info 'Input closed. Exiting.'
            return 0
        fi

        case "$choice" in
            1)
                printf '\n%s\n' \
                    "${NOTE} Installing stable Hyprland..."
                install_stable
                return $?
                ;;

            2)
                printf '\n%s\n' \
                    "${NOTE} Installing Git Hyprland..."
                install_git
                return $?
                ;;

            3)
                printf '\n%s\n' \
                    "${NOTE} Updating Git Hyprland..."
                update_git
                return $?
                ;;

            4)
                printf '\n%s\n' \
                    "${MAGENTA} Operation cancelled. Goodbye!${RESET}"
                return 0
                ;;

            *)
                print_error 'Invalid choice. Enter 1, 2, 3, or 4.'
                ;;
        esac
    done
}

# ============================================================
# Entry Point
# ============================================================

initialize_colors
main "$@"
