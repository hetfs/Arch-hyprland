#!/usr/bin/env bash
#
# HETFS Arch-Hyprland Installer
# XDG Desktop Portals for Hyprland
#
# Responsibility:
# - Install the Hyprland and GTK desktop portal backends.
# - Install umockdev.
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
# - sudo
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

# ============================================================
# Help
# ============================================================

show_help() {
    cat <<EOF
Usage:
  $SCRIPT_NAME [OPTIONS]

Install XDG desktop portal backends for Hyprland.

Options:
  -h, --help    Display this help message.

Packages:
  xdg-desktop-portal-hyprland
  xdg-desktop-portal-gtk
  umockdev

The parent installer owns package database synchronization,
system updates, logging, and execution order.
EOF
}

# ============================================================
# Argument Validation
# ============================================================

while (($#)); do
    case "$1" in
        -h|--help)
            show_help
            exit 0
            ;;
        *)
            printf 'Error: Unknown option: %s\n' "$1" >&2
            printf 'Use --help for usage information.\n' >&2
            exit 2
            ;;
    esac
done

# ============================================================
# Shared Library
# ============================================================

SCRIPT_DIR="$(
    cd -- "$(dirname -- "${BASH_SOURCE[0]}")" &&
        pwd -P
)"

GLOBAL_FUNCTIONS="$SCRIPT_DIR/Global_functions.sh"

if [[ ! -f "$GLOBAL_FUNCTIONS" ]]; then
    printf 'Error: Global_functions.sh not found: %s\n' \
        "$GLOBAL_FUNCTIONS" >&2
    exit 1
fi

if ! source "$GLOBAL_FUNCTIONS"; then
    printf 'Error: Failed to load Global_functions.sh.\n' >&2
    exit 1
fi

# ============================================================
# Environment Validation
# ============================================================

validate_environment() {
    if [[ ! -f /etc/arch-release ]]; then
        printf 'Error: This installer supports Arch Linux only.\n' >&2
        return 1
    fi

    require_not_root || return 1

    require_command sudo || return 1
    require_command pacman || return 1

    if ! sudo -v; then
        printf 'Error: Failed to authenticate with sudo.\n' >&2
        return 1
    fi
}

# ============================================================
# Package Validation
# ============================================================

validate_packages() {
    local package

    for package in "${REQUIRED_PACKAGES[@]}"; do
        if ! validate_package_name "$package"; then
            printf 'Error: Invalid package name: %s\n' \
                "$package" >&2
            return 1
        fi

        if ! pacman -Si "$package" >/dev/null 2>&1; then
            printf 'Error: Package is unavailable in the configured repositories: %s\n' \
                "$package" >&2
            return 1
        fi
    done
}

# ============================================================
# Package Installation
# ============================================================

install_portal_packages() {
    local package
    local failed=0

    printf '\nInstalling XDG desktop portal packages...\n'

    for package in "${REQUIRED_PACKAGES[@]}"; do
        printf '\nInstalling: %s\n' "$package"

        if is_package_installed "$package"; then
            printf 'Already installed: %s\n' "$package"
            continue
        fi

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
# Main
# ============================================================

main() {
    printf '\nXDG Desktop Portals for Hyprland\n'
    printf '%s\n' '================================'

    validate_environment || return 1
    validate_packages || return 1
    install_portal_packages || return 1

    printf '\nXDG desktop portal package installation completed.\n'
}

main "$@"
