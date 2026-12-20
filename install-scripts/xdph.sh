#!/usr/bin/env bash
#
# HETFS Arch-Hyprland Installer
# XDG Desktop Portals for Hyprland
#
# Responsibility:
# - Install the Hyprland desktop portal backend.
# - Install the GTK desktop portal backend.
# - Install umockdev as a supporting device-emulation utility.
# - Verify the required packages are installed.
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
# - sudo (only when package installation is required)
# - pacman
#
# Usage:
#   ./xdg-desktop-portals.sh
#   ./xdg-desktop-portals.sh --help
#

set -Eeuo pipefail

readonly SCRIPT_NAME="${0##*/}"

readonly -a REQUIRED_PACKAGES=(
    xdg-desktop-portal-hyprland
    xdg-desktop-portal-gtk
    umockdev
)

# Packages that are not currently installed and need installation.
PACKAGES_TO_INSTALL=()

# ============================================================
# Help
# ============================================================

show_help() {
    cat <<EOF
Usage:
  $SCRIPT_NAME [OPTIONS]

Install XDG desktop portal packages for Hyprland.

Options:
  -h, --help    Display this help message.

Packages:
  xdg-desktop-portal-hyprland
      Hyprland-specific XDG desktop portal backend.

  xdg-desktop-portal-gtk
      GTK-based XDG desktop portal backend.

  umockdev
      Supporting utility for device emulation and testing.

The parent installer owns package database synchronization,
system updates, logging, and execution order.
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

GLOBAL_FUNCTIONS="$SCRIPT_DIR/Global_functions.sh"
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

    printf '\nValidating required packages...\n'

    for package in "${REQUIRED_PACKAGES[@]}"; do
        if ! validate_package_name "$package"; then
            printf 'Error: Invalid package name: %s\n' \
                "$package" >&2
            return 1
        fi

        if is_package_installed "$package"; then
            printf 'Already installed: %s\n' "$package"
            continue
        fi

        if ! pacman -Si "$package" >/dev/null 2>&1; then
            printf 'Error: Package is unavailable in the configured repositories: %s\n' \
                "$package" >&2
            return 1
        fi

        PACKAGES_TO_INSTALL+=("$package")
    done

    if ((${#PACKAGES_TO_INSTALL[@]} > 0)); then
        printf '\nPackages requiring installation: %s\n' \
            "${#PACKAGES_TO_INSTALL[@]}"
    else
        printf '\nAll required packages are already installed.\n'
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

install_portal_packages() {
    local package
    local failed=0

    if ((${#PACKAGES_TO_INSTALL[@]} == 0)); then
        printf '\nNo package installation is required.\n'
        return 0
    fi

    printf '\nInstalling XDG desktop portal packages...\n'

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

        printf 'Installed and verified: %s\n' "$package"
    done

    return "$failed"
}

# ============================================================
# Final Verification
# ============================================================

verify_required_packages() {
    local package
    local failed=0

    printf '\nVerifying required packages...\n'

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
    printf '\nXDG Desktop Portals for Hyprland\n'
    printf '%s\n' '================================'

    validate_environment || return 1

    validate_packages || return 1

    validate_installation_privileges || return 1

    install_portal_packages || return 1

    verify_required_packages || return 1

    printf '\nXDG desktop portal package installation completed successfully.\n'
}

# ============================================================
# Entry Point
# ============================================================

parse_arguments "$@" || exit $?

load_global_functions || exit 1

main
