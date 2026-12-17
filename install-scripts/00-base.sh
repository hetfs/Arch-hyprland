#!/usr/bin/env bash
#
# HETFS Arch-Hyprland Installer
# Base system dependencies
#
# Responsibility:
# - Install archlinux-keyring.
# - Install base-devel.
# - Install findutils.
#
# The parent installer owns:
# - Execution order
# - Logging
# - System update policy
# - Installation orchestration
#
# Requirements:
# - Bash 4.4+
# - Arch Linux
# - pacman
# - sudo
#

set -Eeuo pipefail

readonly SCRIPT_DIR="$(
    cd -- "$(dirname -- "${BASH_SOURCE[0]}")" &&
        pwd
)"

readonly -a BASE_PACKAGES=(
    archlinux-keyring
    base-devel
    findutils
)

# ------------------------------------------------------------
# Shared functions
# ------------------------------------------------------------

if [[ ! -f "${SCRIPT_DIR}/Global_functions.sh" ]]; then
    printf '[ERROR] Global_functions.sh was not found.\n' >&2
    exit 1
fi

# shellcheck source=install-scripts/Global_functions.sh
source "${SCRIPT_DIR}/Global_functions.sh"

# ------------------------------------------------------------
# Validation
# ------------------------------------------------------------

if [[ "${EUID}" -eq 0 ]]; then
    printf '%s Do not run this script as root. Use your regular user account.\n' \
        "${ERROR}" >&2
    exit 1
fi

if [[ ! -f /etc/arch-release ]]; then
    printf '%s This script requires Arch Linux.\n' "${ERROR}" >&2
    exit 1
fi

for command_name in pacman sudo; do
    if ! command -v "${command_name}" >/dev/null 2>&1; then
        printf '%s Required command not found: %s\n' \
            "${ERROR}" "${command_name}" >&2
        exit 1
    fi
done

# Validate sudo access before starting package installation.
if ! sudo -v; then
    printf '%s Could not authenticate with sudo.\n' "${ERROR}" >&2
    exit 1
fi

# ------------------------------------------------------------
# Install base packages
# ------------------------------------------------------------

printf '\n%s Installing foundational Arch Linux packages.\n' "${NOTE}"

for package in "${BASE_PACKAGES[@]}"; do
    printf '\n%s Installing %s.\n' "${INFO}" "${package}"

    if ! install_package_pacman "${package}"; then
        printf '\n%s Failed to install %s.\n' \
            "${ERROR}" "${package}" >&2
        exit 1
    fi

    printf '%s Installation completed: %s\n' "${OK}" "${package}"
done

# ------------------------------------------------------------
# Verify individual packages
# ------------------------------------------------------------

printf '\n%s Verifying foundational packages.\n' "${INFO}"

for package in archlinux-keyring findutils; do
    if ! pacman -Q "${package}" >/dev/null 2>&1; then
        printf '%s Package verification failed: %s\n' \
            "${ERROR}" "${package}" >&2
        exit 1
    fi

    printf '%s Verified: %s\n' "${OK}" "${package}"
done

# ------------------------------------------------------------
# Verify base-devel build environment
# ------------------------------------------------------------

if ! command -v makepkg >/dev/null 2>&1; then
    printf '%s makepkg was not found after base-devel installation.\n' \
        "${ERROR}" >&2
    exit 1
fi

printf '%s Verified AUR build tool: makepkg\n' "${OK}"

# ------------------------------------------------------------
# Completion
# ------------------------------------------------------------

printf '\n%s Foundational package installation completed.\n' "${OK}"
