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
# - Arch Linux
# - sudo
# - pacman-conf
# - sha256sum
#

set -Eeuo pipefail

readonly SCRIPT_DIR="$(
    cd -- "$(dirname -- "${BASH_SOURCE[0]}")" &&
        pwd
)"

readonly PACMAN_CONF="/etc/pacman.conf"

TEMP_CONFIG=""
TRANSFORMED_CONFIG=""
ORIGINAL_HASH=""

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

    if [[ -n "${TRANSFORMED_CONFIG}" ]]; then
        sudo rm -f -- "${TRANSFORMED_CONFIG}" || true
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

for command_name in sudo pacman-conf sha256sum awk; do
    if ! command -v "${command_name}" >/dev/null 2>&1; then
        printf '%s Required command not found: %s\n' \
            "${ERROR}" "${command_name}" >&2
        exit 1
    fi
done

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

if ! sudo -v; then
    printf '%s Could not authenticate with sudo.\n' "${ERROR}" >&2
    exit 1
fi

printf '\n%s Configuring pacman options.\n' "${NOTE}"

# ------------------------------------------------------------
# Capture original configuration state
# ------------------------------------------------------------

ORIGINAL_HASH="$(
    sudo sha256sum "${PACMAN_CONF}" |
        awk '{ print $1 }'
)"

if [[ -z "${ORIGINAL_HASH}" ]]; then
    printf '%s Could not calculate the original configuration hash.\n' \
        "${ERROR}" >&2
    exit 1
fi

# ------------------------------------------------------------
# Create staged configuration
# ------------------------------------------------------------

TEMP_CONFIG="$(sudo mktemp /etc/pacman.conf.XXXXXX)"
TRANSFORMED_CONFIG="$(sudo mktemp /etc/pacman.conf.XXXXXX)"

if [[ -z "${TEMP_CONFIG}" || -z "${TRANSFORMED_CONFIG}" ]]; then
    printf '%s Failed to create temporary configuration files.\n' \
        "${ERROR}" >&2
    exit 1
fi

sudo cp -p -- "${PACMAN_CONF}" "${TEMP_CONFIG}" || {
    printf '%s Failed to stage pacman.conf.\n' "${ERROR}" >&2
    exit 1
}

# ------------------------------------------------------------
# Transform [options] section
# ------------------------------------------------------------

printf '\n%s Updating the pacman [options] section.\n' "${INFO}"

if ! sudo awk '
BEGIN {
    in_options = 0
    found_options = 0
    found_ilovecandy = 0
}

/^[[:space:]]*\[[^]]+\][[:space:]]*$/ {
    if (in_options && !found_ilovecandy) {
        print "ILoveCandy"
        found_ilovecandy = 1
    }

    in_options = ($0 ~ /^[[:space:]]*\[options\][[:space:]]*$/)

    if (in_options) {
        found_options = 1
    }

    print
    next
}

in_options {
    # Uncomment selected pacman directives.
    if ($0 ~ /^[[:space:]]*#[[:space:]]*(Color|CheckSpace|VerbosePkgLists|ParallelDownloads)([[:space:]]*=|[[:space:]]*$)/) {
        sub(/^([[:space:]]*)#[[:space:]]*/, "\\1")
        print
        next
    }

    # Uncomment ILoveCandy if it is already present but commented.
    if ($0 ~ /^[[:space:]]*#[[:space:]]*ILoveCandy([[:space:]]|$)/) {
        sub(/^([[:space:]]*)#[[:space:]]*/, "\\1")
        found_ilovecandy = 1
        print
        next
    }

    # Preserve an existing active ILoveCandy directive.
    if ($0 ~ /^[[:space:]]*ILoveCandy([[:space:]]|$)/) {
        found_ilovecandy = 1
    }
}

{
    print
}

END {
    if (!found_options) {
        exit 2
    }

    if (!found_ilovecandy) {
        print "ILoveCandy"
    }
}
' "${TEMP_CONFIG}" |
    sudo tee "${TRANSFORMED_CONFIG}" >/dev/null; then

    printf '%s Failed to update the pacman [options] section.\n' \
        "${ERROR}" >&2
    exit 1
fi

# ------------------------------------------------------------
# Preserve file metadata
# ------------------------------------------------------------

sudo chmod --reference="${PACMAN_CONF}" "${TRANSFORMED_CONFIG}"
sudo chown --reference="${PACMAN_CONF}" "${TRANSFORMED_CONFIG}"

# ------------------------------------------------------------
# Validate staged configuration
# ------------------------------------------------------------

printf '\n%s Validating staged pacman configuration.\n' "${INFO}"

if ! sudo pacman-conf --config "${TRANSFORMED_CONFIG}" >/dev/null; then
    printf '%s Staged pacman configuration is invalid.\n' \
        "${ERROR}" >&2
    exit 1
fi

# ------------------------------------------------------------
# Detect concurrent modifications
# ------------------------------------------------------------

CURRENT_HASH="$(
    sudo sha256sum "${PACMAN_CONF}" |
        awk '{ print $1 }'
)"

if [[ "${CURRENT_HASH}" != "${ORIGINAL_HASH}" ]]; then
    printf '%s pacman.conf changed during this operation.\n' \
        "${ERROR}" >&2
    printf '%s Refusing to overwrite newer configuration changes.\n' \
        "${WARN}" >&2
    exit 1
fi

# ------------------------------------------------------------
# Apply configuration
# ------------------------------------------------------------

printf '\n%s Applying pacman configuration.\n' "${INFO}"

if ! sudo mv -f -- "${TRANSFORMED_CONFIG}" "${PACMAN_CONF}"; then
    printf '%s Failed to apply pacman configuration.\n' \
        "${ERROR}" >&2
    exit 1
fi

TRANSFORMED_CONFIG=""

# ------------------------------------------------------------
# Completion
# ------------------------------------------------------------

printf '\n%s Pacman configuration updated successfully.\n' "${OK}"

printf '%s Repository synchronization remains the responsibility of the parent installer.\n' \
    "${INFO}"
