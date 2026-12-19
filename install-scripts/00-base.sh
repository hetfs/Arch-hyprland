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
#   - Arch Linux
#   - pacman
#   - sudo
#
# Run as a regular user with sudo privileges.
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
    printf '[ERROR] Do not run this script as root.\n' >&2
    printf 'Run it using your regular user account.\n' >&2
    exit 1
fi

# ============================================================
# Script paths
# ============================================================

readonly SCRIPT_DIR="$(
    cd -- "$(dirname -- "${BASH_SOURCE[0]}")" &&
        pwd -P
)"

readonly GLOBAL_FUNCTIONS="${SCRIPT_DIR}/Global_functions.sh"

readonly -a BASE_PACKAGES=(
    archlinux-keyring
    base-devel
    findutils
)

# ============================================================
# Shared library
# ============================================================

if [[ -L "$GLOBAL_FUNCTIONS" || ! -f "$GLOBAL_FUNCTIONS" ]]; then
    printf '[ERROR] Global_functions.sh is missing or is a symbolic link.\n' >&2
    exit 1
fi

if [[ ! -r "$GLOBAL_FUNCTIONS" ]]; then
    printf '[ERROR] Global_functions.sh is not readable.\n' >&2
    exit 1
fi

# shellcheck source=install-scripts/Global_functions.sh
source "$GLOBAL_FUNCTIONS"

# ============================================================
# Dependency validation
# ============================================================

# Checked before platform validation so that grep is available
# for the /etc/os-release fallback below. Under set -e, a missing
# grep would otherwise turn the fallback into a misleading
# "requires Arch Linux" error.
for command_name in pacman sudo grep; do
    require_command "$command_name" || exit 1
done

# ============================================================
# Platform validation
# ============================================================

if [[ ! -f /etc/arch-release ]]; then
    if [[ ! -r /etc/os-release ]] ||
       ! grep -Eq '^ID="?arch"?$' /etc/os-release; then
        printf '%s This script requires Arch Linux.\n' "$ERROR" >&2
        exit 1
    fi
fi

# ============================================================
# Privilege validation
# ============================================================

if ! sudo -v; then
    printf '%s Could not authenticate with sudo.\n' "$ERROR" >&2
    exit 1
fi

# ============================================================
# Install foundational packages
# ============================================================

# Each install_package_pacman call owns its own output:
#
#   [NOTE] Installing package or group: <name> ...
#   [OK] Installed and verified: <name>
#
# On failure it prints the pacman exit code before returning
# non-zero. The loop therefore does not add its own per-package
# progress, completion, or error lines.
#
# install_package_pacman also performs post-install verification
# via is_package_installed / is_group_installed, so a successful
# return already guarantees the package or group is present.

printf '\n%s Installing foundational Arch Linux packages.\n' "$NOTE"

for package in "${BASE_PACKAGES[@]}"; do
    printf '\n'
    if ! install_package_pacman "$package"; then
        exit 1
    fi
done

# ============================================================
# Final verification
# ============================================================

# Defense-in-depth confirmation of the final environment state.
#
# archlinux-keyring and findutils were verified individually by
# install_package_pacman via is_package_installed, so they are
# not re-checked here. base-devel is re-checked explicitly to
# make the group semantics of this script visible and to guard
# against state drift after the install loop.

printf '\n%s Verifying foundational environment.\n' "$INFO"

if ! is_group_installed base-devel; then
    printf '%s The base-devel package group is incomplete.\n' "$ERROR" >&2
    exit 1
fi

printf '%s Verified package group: base-devel\n' "$OK"

if ! command -v makepkg >/dev/null 2>&1; then
    printf '%s makepkg was not found after base-devel installation.\n' \
        "$ERROR" >&2
    exit 1
fi

printf '%s Verified AUR build tool: makepkg\n' "$OK"

# ============================================================
# Completion
# ============================================================

printf '\n%s Foundational package installation completed.\n' "$OK"
