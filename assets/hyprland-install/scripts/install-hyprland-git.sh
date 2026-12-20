#!/usr/bin/env bash
#
# HETFS Arch-Hyprland
# Hyprland Git Package Installation
#
# Responsibility:
# - Install or update the Hyprland Git package collection.
# - Resolve the configured AUR helper.
# - Verify the requested packages are installed.
#
# The parent launcher owns:
# - Workflow orchestration.
# - Logging and output capture.
#
# This script does not:
# - Perform a full system upgrade.
# - Clear package caches.
# - Change the caller's working directory.
# - Install or configure an AUR helper.
#
# Requirements:
# - Bash 4.4+
# - Arch Linux
# - pacman
# - yay or paru
# - sudo
#
# Usage:
#   ./install-hyprland-git.sh
#   ./install-hyprland-git.sh --help
#

set -Eeuo pipefail

readonly SCRIPT_NAME="${0##*/}"

readonly -a REQUIRED_PACKAGES=(
    hyprutils-git
    hyprcursor-git
    hyprwayland-scanner-git
    aquamarine-git
    hyprgraphics-git
    hyprlang-git
    hyprland-protocols-git
    hyprland-qt-support-git
    hyprland-qtutils-git
    hyprland-git
    hyprlock-git
    hypridle-git
    xdg-desktop-portal-hyprland-git
    hyprpolkitagent-git
)

# ============================================================
# Output
# ============================================================

initialize_colors() {
    local colors=0

    OK='[OK]'
    ERROR='[ERROR]'
    INFO='[INFO]'
    NOTE='[NOTE]'
    WARN='[WARN]'
    RESET=''
    GREEN=''
    RED=''
    YELLOW=''
    BLUE=''
    ORANGE=''

    if [[ -t 1 && -n "${TERM:-}" && "$TERM" != dumb ]] &&
        command -v tput >/dev/null 2>&1; then
        colors="$(tput colors 2>/dev/null || printf '0')"

        if [[ "$colors" =~ ^[0-9]+$ ]] && ((colors >= 8)); then
            OK="$(tput setaf 2)[OK]$(tput sgr0)"
            ERROR="$(tput setaf 1)[ERROR]$(tput sgr0)"
            INFO="$(tput setaf 4)[INFO]$(tput sgr0)"
            NOTE="$(tput setaf 3)[NOTE]$(tput sgr0)"
            WARN="$(tput setaf 1)[WARN]$(tput sgr0)"

            GREEN="$(tput setaf 2)"
            RED="$(tput setaf 1)"
            YELLOW="$(tput setaf 3)"
            BLUE="$(tput setaf 4)"
            ORANGE="$(tput setaf 214 2>/dev/null || tput setaf 3)"
            RESET="$(tput sgr0)"
        fi
    fi
}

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
# Help
# ============================================================

show_help() {
    cat <<EOF
Usage:
  $SCRIPT_NAME [OPTIONS]

Install or update the Hyprland Git package collection.

Options:
  -h, --help    Display this help message.

The script uses yay or paru to install the requested packages
in one transaction.

The parent installer owns workflow orchestration and logging.
No full system upgrade or package-cache cleanup is performed.
EOF
}

# ============================================================
# Argument Validation
# ============================================================

parse_arguments() {
    while (($#)); do
        case "$1" in
            -h|--help)
                show_help
                exit 0
                ;;
            *)
                print_error "Unknown option: $1"
                printf 'Use --help for usage information.\n' >&2
                return 2
                ;;
        esac
    done
}

# ============================================================
# Environment Validation
# ============================================================

validate_environment() {
    if [[ ! -f /etc/arch-release ]]; then
        print_error 'This installer supports Arch Linux only.'
        return 1
    fi

    if ((BASH_VERSINFO[0] < 4 ||
         (BASH_VERSINFO[0] == 4 && BASH_VERSINFO[1] < 4))); then
        print_error 'Bash 4.4 or newer is required.'
        return 1
    fi

    if ((EUID == 0)); then
        print_error 'Do not run this script as root.'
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
}

# ============================================================
# AUR Helper
# ============================================================

resolve_aur_helper() {
    local requested_helper="${HETFS_AUR_HELPER:-}"

    if [[ -n "$requested_helper" ]]; then
        case "$requested_helper" in
            yay|paru)
                if ! command -v "$requested_helper" >/dev/null 2>&1; then
                    print_error "Configured AUR helper is unavailable: $requested_helper"
                    return 1
                fi
                AUR_HELPER="$requested_helper"
                ;;
            *)
                print_error "Unsupported AUR helper: $requested_helper"
                print_error 'Supported helpers: yay, paru'
                return 1
                ;;
        esac
    elif command -v paru >/dev/null 2>&1; then
        AUR_HELPER='paru'
    elif command -v yay >/dev/null 2>&1; then
        AUR_HELPER='yay'
    else
        print_error 'No supported AUR helper was found.'
        print_error 'Install yay or paru before continuing.'
        return 1
    fi

    readonly AUR_HELPER

    print_info "Using AUR helper: $AUR_HELPER"
}

# ============================================================
# Package Validation
# ============================================================

validate_packages() {
    local package

    for package in "${REQUIRED_PACKAGES[@]}"; do
        if [[ ! "$package" =~ ^[A-Za-z0-9][A-Za-z0-9@._+-]*$ ]]; then
            print_error "Invalid package name: $package"
            return 1
        fi
    done
}

# ============================================================
# Privilege Validation
# ============================================================

validate_sudo_access() {
    print_info 'Validating sudo access...'

    if ! sudo -v; then
        print_error 'Sudo authentication failed.'
        return 1
    fi
}

# ============================================================
# Package Installation
# ============================================================

install_hyprland_git_packages() {
    printf '\n'
    print_info 'Installing or updating Hyprland Git packages...'
    printf '\n'

    if "$AUR_HELPER" -S --needed --noconfirm \
        "${REQUIRED_PACKAGES[@]}"; then
        print_success 'AUR helper completed the package transaction.'
    else
        local status=$?

        print_error "Hyprland Git package transaction failed (exit status: $status)."
        return "$status"
    fi
}

# ============================================================
# Package Verification
# ============================================================

verify_packages() {
    local package
    local failed=0

    printf '\n'
    print_info 'Verifying Hyprland Git packages...'

    for package in "${REQUIRED_PACKAGES[@]}"; do
        if pacman -Qq -- "$package" >/dev/null 2>&1; then
            print_success "$package"
        else
            print_error "Package is not installed: $package"
            failed=1
        fi
    done

    return "$failed"
}

# ============================================================
# Main
# ============================================================

main() {
    printf '\n'
    printf '%s\n' 'Hyprland Git Package Installation'
    printf '%s\n' '================================='

    validate_environment || return 1
    validate_packages || return 1
    resolve_aur_helper || return 1
    validate_sudo_access || return 1

    install_hyprland_git_packages || return $?
    verify_packages || return 1

    printf '\n'
    print_success 'Hyprland Git packages are installed and verified.'

    printf '\n'
    printf '%s\n' \
        'Log out of your current Hyprland session and log back in to use the updated packages.'
}

# ============================================================
# Entry Point
# ============================================================

initialize_colors
parse_arguments "$@" || exit $?

main "$@"
