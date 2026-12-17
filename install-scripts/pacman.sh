#!/usr/bin/env bash
#
# HETFS Arch-Hyprland Installer
# Pacman configuration
#
# Responsibility:
# - Enable selected pacman.conf options.
# - Enable ILoveCandy.
#
# The parent installer owns:
# - Logging
# - Repository synchronization
# - Package installation
# - System update policy
#
# Requirements:
# - Bash 4.4+
# - sudo
# - pacman
#

set -Eeuo pipefail

readonly SCRIPT_DIR="$(
    cd -- "$(dirname -- "${BASH_SOURCE[0]}")" &&
        pwd
)"

readonly PACMAN_CONF="/etc/pacman.conf"

TEMP_CONFIG=""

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
# Cleanup
# ------------------------------------------------------------

cleanup() {
    local status=$?

    if [[ -n "${TEMP_CONFIG}" ]]; then
        sudo rm -f -- "${TEMP_CONFIG}" || true
    fi

    return "${status}"
}

trap cleanup EXIT

# ------------------------------------------------------------
# Validation
# ------------------------------------------------------------

if [[ "${EUID}" -eq 0 ]]; then
    printf '%s Do not run this script as root. Use your regular user account.\n' \
        "${ERROR}" >&2
    exit 1
fi

if ! command -v sudo >/dev/null 2>&1; then
    printf '%s sudo is required.\n' "${ERROR}" >&2
    exit 1
fi

if ! command -v pacman-conf >/dev/null 2>&1; then
    printf '%s pacman-conf is required.\n' "${ERROR}" >&2
    exit 1
fi

if [[ ! -f "${PACMAN_CONF}" ]]; then
    printf '%s Configuration file not found: %s\n' \
        "${ERROR}" "${PACMAN_CONF}" >&2
    exit 1
fi

if [[ -L "${PACMAN_CONF}" ]]; then
    printf '%s Refusing to modify a symbolic-link configuration file.\n' \
        "${ERROR}" >&2
    exit 1
fi

printf '\n%s Configuring pacman options.\n' "${NOTE}"

# Request elevated privileges before making changes.
sudo -v

# ------------------------------------------------------------
# Create staged configuration
# ------------------------------------------------------------

TEMP_CONFIG="$(sudo mktemp /etc/pacman.conf.XXXXXX)" || {
    printf '%s Failed to create temporary configuration file.\n' \
        "${ERROR}" >&2
    exit 1
}

# Preserve the original configuration file's permissions and ownership.
sudo cp -p -- "${PACMAN_CONF}" "${TEMP_CONFIG}" || {
    printf '%s Failed to stage pacman.conf.\n' "${ERROR}" >&2
    exit 1
}

# ------------------------------------------------------------
# Enable selected options
# ------------------------------------------------------------

options=(
    Color
    CheckSpace
    VerbosePkgLists
    ParallelDownloads
)

for option in "${options[@]}"; do
    # Uncomment only the exact option directive.
    # Existing values, such as ParallelDownloads = 5, are preserved.
    if sudo grep -Eq \
        "^[[:space:]]*#[[:space:]]*${option}([[:space:]]*=|[[:space:]]*$)" \
        "${TEMP_CONFIG}"; then

        sudo sed -E -i \
            "s/^[[:space:]]*#[[:space:]]*(${option})([[:space:]]*=|[[:space:]]*$)/\1\2/" \
            "${TEMP_CONFIG}"

        printf '%s Enabled pacman option: %s\n' \
            "${CAT}" "${option}"

    elif sudo grep -Eq \
        "^[[:space:]]*${option}([[:space:]]*=|[[:space:]]*$)" \
        "${TEMP_CONFIG}"; then

        printf '%s Pacman option already enabled: %s\n' \
            "${INFO}" "${option}"

    else
        printf '%s Option not found in pacman.conf: %s\n' \
            "${WARN}" "${option}"
    fi
done

# ------------------------------------------------------------
# Enable ILoveCandy
# ------------------------------------------------------------

if sudo grep -Eq \
    '^[[:space:]]*ILoveCandy([[:space:]]|$)' \
    "${TEMP_CONFIG}"; then

    printf '%s ILoveCandy is already enabled.\n' "${INFO}"

else
    if sudo grep -Eq \
        '^[[:space:]]*ParallelDownloads([[:space:]]*=|[[:space:]]*$)' \
        "${TEMP_CONFIG}"; then

        sudo sed -E -i \
            '/^[[:space:]]*ParallelDownloads([[:space:]]*=|[[:space:]]*$)/a ILoveCandy' \
            "${TEMP_CONFIG}"

    elif sudo grep -Eq \
        '^[[:space:]]*\[options\][[:space:]]*$' \
        "${TEMP_CONFIG}"; then

        sudo sed -i \
            '/^[[:space:]]*\[options\][[:space:]]*$/a ILoveCandy' \
            "${TEMP_CONFIG}"

    else
        printf '%s Could not locate the pacman [options] section.\n' \
            "${ERROR}" >&2
        exit 1
    fi

    printf '%s Enabled ILoveCandy.\n' "${CAT}"
fi

# ------------------------------------------------------------
# Validate staged configuration
# ------------------------------------------------------------

if ! sudo pacman-conf --config "${TEMP_CONFIG}" Color >/dev/null; then
    printf '%s Staged pacman configuration validation failed.\n' \
        "${ERROR}" >&2
    exit 1
fi

# ------------------------------------------------------------
# Apply configuration
# ------------------------------------------------------------

printf '\n%s Applying pacman configuration.\n' "${INFO}"

# Both files are on /etc, so mv performs a same-filesystem replacement.
sudo mv -f -- "${TEMP_CONFIG}" "${PACMAN_CONF}" || {
    printf '%s Failed to apply pacman configuration.\n' \
        "${ERROR}" >&2
    exit 1
}

TEMP_CONFIG=""

printf '\n%s Pacman configuration updated successfully.\n' "${OK}"

# ------------------------------------------------------------
# Completion
# ------------------------------------------------------------

printf '\n%s Repository synchronization is managed separately by the parent installer.\n' \
    "${INFO}"
