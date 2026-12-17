#!/usr/bin/env bash
#
# HETFS Arch-Hyprland Installer
# Base system dependencies
#
# Minimum Bash: 4.4
#
# Responsibilities:
#   - Install archlinux-keyring.
#   - Install the base-devel package group.
#   - Install findutils.
#   - Verify foundational packages and AUR build tools.
#
# The parent installer owns:
#   - Execution order
#   - Logging
#   - System update policy
#   - Installation orchestration
#
# Requirements:
#   - Bash 4.4+
#   - Arch Linux
#   - pacman
#   - sudo
#
# This script must run as a regular user with sudo privileges.
#

set -Eeuo pipefail

# ============================================================
# Runtime validation
# ============================================================

if (( BASH_VERSINFO[0] < 4 ||
      (BASH_VERSINFO[0] == 4 && BASH_VERSINFO[1] < 4) )); then
    printf '[ERROR] Bash 4.4 or newer is required.\n' >&2
    exit 1
fi

if (( EUID == 0 )); then
    printf '[ERROR] Do not run this script as root. Use your regular user account.\n' >&2
    exit 1
fi

# ============================================================
# Script paths
# ============================================================

readonly SCRIPT_DIR="$(
    cd -- "$(dirname -- "${BASH_SOURCE[0]}")" &&
        pwd
)"

readonly GLOBAL_FUNCTIONS="${SCRIPT_DIR}/Global_functions.sh"

readonly -a BASE_PACKAGES=(
    archlinux-keyring
    base-devel
    findutils
)

# ============================================================
# Shared functions
# ============================================================

if [[ -L "$GLOBAL_FUNCTIONS" || ! -f "$GLOBAL_FUNCTIONS" ]]; then
    printf '[ERROR] Global_functions.sh is missing or is a symbolic link.\n' >&2
    exit 1
fi

# shellcheck source=install-scripts/Global_functions.sh
source "$GLOBAL_FUNCTIONS"

# ============================================================
# Platform validation
# ============================================================

if [[ ! -f /etc/arch-release ]]; then
    if [[ ! -r /etc/os-release ]] ||
       ! grep -Eq '^ID="?arch"?$' /etc/os-release; then
        printf '%s This script requires Arch Linux.\n' "${ERROR}" >&2
        exit 1
    fi
fi

# ============================================================
# Dependency validation
# ============================================================

for command_name in pacman sudo; do
    if ! command -v "$command_name" >/dev/null 2>&1; then
        printf '%s Required command not found: %s\n' \
            "${ERROR}" "$command_name" >&2
        exit 1
    fi
done

# ============================================================
# Privilege validation
# ============================================================

# Authenticate before beginning package operations.
# This does not execute package installation or system updates.

if ! sudo -v; then
    printf '%s Could not authenticate with sudo.\n' "${ERROR}" >&2
    exit 1
fi

# ============================================================
# Install foundational packages
# ============================================================

printf '\n%s Installing foundational Arch Linux packages.\n' "${NOTE}"

for package in "${BASE_PACKAGES[@]}"; do
    printf '\n%s Installing %s.\n' "${INFO}" "$package"

    if ! install_package_pacman "$package"; then
        printf '\n%s Failed to install %s.\n' \
            "${ERROR}" "$package" >&2
        exit 1
    fi

    printf '%s Installation completed: %s\n' "${OK}" "$package"
done

# ============================================================
# Verify individual packages
# ============================================================

printf '\n%s Verifying foundational packages.\n' "${INFO}"

for package in archlinux-keyring findutils; do
    if ! is_package_installed "$package"; then
        printf '%s Package verification failed: %s\n' \
            "${ERROR}" "$package" >&2
        exit 1
    fi

    printf '%s Verified: %s\n' "${OK}" "$package"
done

# ============================================================
# Verify base-devel package group
# ============================================================

# base-devel is a package group, not an individual package.
# Verify every current group member through the shared helper.

if ! is_group_installed base-devel; then
    printf '%s The base-devel package group is incomplete or could not be verified.\n' \
        "${ERROR}" >&2
    exit 1
fi

printf '%s Verified package group: base-devel\n' "${OK}"

# ============================================================
# Verify AUR build environment
# ============================================================

if ! command -v makepkg >/dev/null 2>&1; then
    printf '%s makepkg was not found after base-devel installation.\n' \
        "${ERROR}" >&2
    exit 1
fi

printf '%s Verified AUR build tool: makepkg\n' "${OK}"

# ============================================================
# Completion
# ============================================================

printf '\n%s Foundational package installation completed.\n' "${OK}"
