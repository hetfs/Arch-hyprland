#!/usr/bin/env bash
#
# HETFS Arch-Hyprland
# Stable Hyprland Package Installation
#
# Responsibility:
# - Install the stable Hyprland package collection.
# - Validate package availability in configured repositories.
# - Verify package installation.
#
# The parent installer owns:
# - Logging and output capture.
# - Package database synchronization.
# - System update policy.
# - Installation orchestration.
#
# Requirements:
# - Bash 4.4+
# - Arch Linux
# - sudo (when installation is required)
# - pacman
# - Global_functions.sh
#
# Usage:
#   ./install-hyprland.sh
#   ./install-hyprland.sh --help
#

set -Eeuo pipefail

readonly SCRIPT_NAME="${0##*/}"

# ============================================================
# Package Collection
# ============================================================

readonly -a REQUIRED_PACKAGES=(
    aquamarine
    hyprutils
    hyprcursor
    hyprwayland-scanner
    hyprgraphics
    hyprlang
    hyprland-protocols
    hyprland-qt-support
    hyprland-qtutils
    hyprland
    hyprlock
    hypridle
    xdg-desktop-portal-hyprland
    hyprpolkitagent
)

PACKAGES_TO_INSTALL=()

# ============================================================
# Help
# ============================================================

show_help() {
    cat <<EOF
Usage:
  $SCRIPT_NAME [OPTIONS]

Install the stable Hyprland package collection from configured
Arch Linux repositories.

Options:
  -h, --help    Display this help message.

The parent installer owns package database synchronization,
system updates, logging, and execution order.

This module does not install Git variants or clear package caches.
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
                printf 'Error: Unknown option: %s\n' "$1" >&2
                printf 'Use --help for usage information.\n' >&2
                return 2
                ;;
        esac
    done
}

# ============================================================
# Shared Library
# ============================================================

SCRIPT_DIR="$(
    cd -- "$(dirname -- "${BASH_SOURCE[0]}")" &&
        pwd -P
)"
readonly SCRIPT_DIR

GLOBAL_FUNCTIONS="${SCRIPT_DIR}/Global_functions.sh"
readonly GLOBAL_FUNCTIONS

load_global_functions() {
    if [[ ! -f "$GLOBAL_FUNCTIONS" ]]; then
        printf 'Error: Global_functions.sh not found: %s\n' \
            "$GLOBAL_FUNCTIONS" >&2
        return 1
    fi

    if ! source "$GLOBAL_FUNCTIONS"; then
        printf 'Error: Failed to load Global_functions.sh.\n' >&2
        return 1
    fi
}

# ============================================================
# Environment Validation
# ============================================================

validate_environment() {
    if ((BASH_VERSINFO[0] < 4 ||
         (BASH_VERSINFO[0] == 4 && BASH_VERSINFO[1] < 4))); then
        printf 'Error: Bash 4.4 or newer is required.\n' >&2
        return 1
    fi

    if [[ ! -f /etc/arch-release ]]; then
        printf 'Error: This installer supports Arch Linux only.\n' >&2
        return 1
    fi

    require_not_root || return 1
    require_command pacman || return 1
}

# ============================================================
# Package Validation
# ============================================================

validate_packages() {
    local package

    PACKAGES_TO_INSTALL=()

    printf '\nValidating stable Hyprland packages...\n'

    for package in "${REQUIRED_PACKAGES[@]}"; do
        if ! validate_package_name "$package"; then
            printf 'Error: Invalid package name: %s\n' \
                "$package" >&2
            return 1
        fi

        if is_package_installed "$package"; then
            printf '[OK] Already installed: %s\n' "$package"
            continue
        fi

        if ! pacman -Si "$package" >/dev/null 2>&1; then
            printf 'Error: Package unavailable in configured repositories: %s\n' \
                "$package" >&2
            return 1
        fi

        PACKAGES_TO_INSTALL+=("$package")
    done

    if ((${#PACKAGES_TO_INSTALL[@]} == 0)); then
        printf '\nAll required packages are already installed.\n'
    else
        printf '\nPackages requiring installation: %s\n' \
            "${#PACKAGES_TO_INSTALL[@]}"
    fi
}

# ============================================================
# Privilege Validation
# ============================================================

validate_installation_privileges() {
    if ((${#PACKAGES_TO_INSTALL[@]} == 0)); then
        return 0
    fi

    require_command sudo || return 1

    if ! sudo -v; then
        printf 'Error: Failed to authenticate with sudo.\n' >&2
        return 1
    fi
}

# ============================================================
# Package Installation
# ============================================================

install_hyprland_packages() {
    local package
    local failed=0

    if ((${#PACKAGES_TO_INSTALL[@]} == 0)); then
        printf '\nNo package installation is required.\n'
        return 0
    fi

    printf '\nInstalling stable Hyprland packages...\n'

    for package in "${PACKAGES_TO_INSTALL[@]}"; do
        printf '\nInstalling: %s\n' "$package"

        if ! install_package_pacman "$package"; then
            printf 'Error: Installation failed: %s\n' \
                "$package" >&2
            failed=1
            continue
        fi

        if ! is_package_installed "$package"; then
            printf 'Error: Package verification failed: %s\n' \
                "$package" >&2
            failed=1
            continue
        fi

        printf '[OK] Installed and verified: %s\n' "$package"
    done

    return "$failed"
}

# ============================================================
# Final Verification
# ============================================================

verify_required_packages() {
    local package
    local failed=0

    printf '\nVerifying stable Hyprland package collection...\n'

    for package in "${REQUIRED_PACKAGES[@]}"; do
        if is_package_installed "$package"; then
            printf '[OK] %s\n' "$package"
        else
            printf '[ERROR] Required package is missing: %s\n' \
                "$package" >&2
            failed=1
        fi
    done

    return "$failed"
}

# ============================================================
# Main
# ============================================================

main() {
    printf '\nStable Hyprland Package Installation\n'
    printf '%s\n' '===================================='

    validate_environment || return 1
    validate_packages || return 1
    validate_installation_privileges || return 1
    install_hyprland_packages || return 1
    verify_required_packages || return 1

    printf '\nStable Hyprland packages are installed and verified.\n'
}

# ============================================================
# Entry Point
# ============================================================

parse_arguments "$@" || exit $?

load_global_functions || exit 1

main
