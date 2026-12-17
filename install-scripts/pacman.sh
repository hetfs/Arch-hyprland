#!/usr/bin/env bash
#
# HETFS Arch-Hyprland Installer
# Pacman configuration
#
# Repository:
# https://github.com/hetfs/Arch-hyprland
#
# Minimum Bash: 4.4
#
# Responsibilities:
# - Configure selected pacman [options] directives.
# - Enable ILoveCandy.
# - Validate the staged pacman configuration.
# - Apply configuration changes safely.
#
# The parent installer owns:
# - Logging and output capture.
# - Installation orchestration.
# - Repository synchronization.
# - Package installation.
# - AUR helper selection.
# - System update policy.
#
# Configuration policy:
# - Color = enabled.
# - CheckSpace = enabled.
# - VerbosePkgLists = enabled.
# - ParallelDownloads = preserve existing value or default to 5.
# - ILoveCandy = enabled.
#
# Requirements:
# - Bash 4.4+
# - Arch Linux
# - sudo
# - pacman-conf
# - sha256sum
# - awk
# - GNU core utilities
#
# Usage:
#   bash install-scripts/pacman.sh
#

set -Eeuo pipefail

# ============================================================
# Paths and state
# ============================================================

readonly SCRIPT_DIR="$(
    cd -- "$(dirname -- "${BASH_SOURCE[0]}")" &&
        pwd -P
)"

readonly PACMAN_CONF="/etc/pacman.conf"

readonly REQUIRED_OPTIONS=(
    Color
    CheckSpace
    VerbosePkgLists
    ParallelDownloads
)

TEMP_CONFIG=""
TRANSFORMED_CONFIG=""
ORIGINAL_HASH=""

# ============================================================
# Shared functions
# ============================================================

readonly SHARED_FUNCTIONS="${SCRIPT_DIR}/Global_functions.sh"

if [[ -L "${SHARED_FUNCTIONS}" || ! -f "${SHARED_FUNCTIONS}" || ! -r "${SHARED_FUNCTIONS}" ]]; then
    printf '[ERROR] Global_functions.sh is missing, unreadable, or a symbolic link.\n' >&2
    exit 1
fi

# shellcheck source=install-scripts/Global_functions.sh
source "${SHARED_FUNCTIONS}"

# ============================================================
# Cleanup
# ============================================================

cleanup() {
    local status=$?

    trap - EXIT

    if [[ -n "${TEMP_CONFIG}" ]]; then
        sudo rm -f -- "${TEMP_CONFIG}" || true
    fi

    if [[ -n "${TRANSFORMED_CONFIG}" ]]; then
        sudo rm -f -- "${TRANSFORMED_CONFIG}" || true
    fi

    return "${status}"
}

trap cleanup EXIT

# ============================================================
# Validation
# ============================================================

if ! require_not_root; then
    exit 1
fi

if [[ ! -f /etc/arch-release ]]; then
    printf '%s This installer requires Arch Linux.\n' "${ERROR}" >&2
    exit 1
fi

for command_name in \
    sudo \
    pacman-conf \
    sha256sum \
    awk \
    mktemp \
    cp \
    rm \
    chmod \
    chown \
    mv \
    tee
do
    if ! require_command "${command_name}"; then
        exit 1
    fi
done

if [[ -L "${PACMAN_CONF}" || ! -f "${PACMAN_CONF}" ]]; then
    printf '%s Invalid pacman configuration file: %s\n' \
        "${ERROR}" "${PACMAN_CONF}" >&2
    exit 1
fi

if [[ ! -r "${PACMAN_CONF}" ]]; then
    printf '%s Cannot read configuration file: %s\n' \
        "${ERROR}" "${PACMAN_CONF}" >&2
    exit 1
fi

if ! sudo -v; then
    printf '%s Could not authenticate with sudo.\n' "${ERROR}" >&2
    exit 1
fi

printf '\n%s Configuring pacman options.\n' "${NOTE}"

# ============================================================
# Capture original configuration state
# ============================================================

if ! ORIGINAL_HASH="$(
    sudo sha256sum -- "${PACMAN_CONF}" |
        awk '{ print $1 }'
)"; then
    printf '%s Could not calculate the original configuration hash.\n' \
        "${ERROR}" >&2
    exit 1
fi

if [[ ! "${ORIGINAL_HASH}" =~ ^[[:xdigit:]]{64}$ ]]; then
    printf '%s Invalid original configuration hash.\n' \
        "${ERROR}" >&2
    exit 1
fi

# ============================================================
# Create staged configuration
# ============================================================

if ! TEMP_CONFIG="$(sudo mktemp /etc/pacman.conf.XXXXXX)"; then
    printf '%s Failed to create the staging configuration file.\n' \
        "${ERROR}" >&2
    exit 1
fi

if ! TRANSFORMED_CONFIG="$(sudo mktemp /etc/pacman.conf.XXXXXX)"; then
    printf '%s Failed to create the transformed configuration file.\n' \
        "${ERROR}" >&2
    exit 1
fi

if [[ -z "${TEMP_CONFIG}" || -z "${TRANSFORMED_CONFIG}" ]]; then
    printf '%s Temporary configuration paths are invalid.\n' \
        "${ERROR}" >&2
    exit 1
fi

if ! sudo cp --preserve=all -- "${PACMAN_CONF}" "${TEMP_CONFIG}"; then
    printf '%s Failed to stage pacman.conf.\n' "${ERROR}" >&2
    exit 1
fi

# ============================================================
# Transform pacman [options]
# ============================================================

printf '\n%s Updating pacman [options].\n' "${INFO}"

if ! sudo awk '
# ------------------------------------------------------------
# Configuration transformation
#
# Selected directives are normalized inside [options].
# Unrelated configuration lines remain unchanged.
# ------------------------------------------------------------

BEGIN {
    in_options = 0
    found_options = 0

    found_color = 0
    found_checkspace = 0
    found_verbose = 0
    found_parallel = 0
    found_ilovecandy = 0

    parallel_value = "5"
}

# Emit the normalized selected directives.
function emit_options() {
    print "Color"
    print "CheckSpace"
    print "VerbosePkgLists"
    print "ParallelDownloads = " parallel_value
    print "ILoveCandy"
}

# Identify configuration section headers.
/^[[:space:]]*\[[^]]+\][[:space:]]*$/ {

    if (in_options) {
        emit_options()
    }

    in_options = ($0 ~ /^[[:space:]]*\[options\][[:space:]]*$/)

    if (in_options) {
        found_options = 1
    }

    print
    next
}

# Process directives only inside [options].
in_options {

    line = $0
    directive = line

    # Remove leading whitespace for directive matching.
    sub(/^[[:space:]]*/, "", directive)

    # Detect commented directives.
    if (directive ~ /^#/) {
        sub(/^#[[:space:]]*/, "", directive)
    }

    # Color.
    if (directive ~ /^Color([[:space:]]*=|[[:space:]]*$)/) {
        found_color = 1
        next
    }

    # CheckSpace.
    if (directive ~ /^CheckSpace([[:space:]]*=|[[:space:]]*$)/) {
        found_checkspace = 1
        next
    }

    # VerbosePkgLists.
    if (directive ~ /^VerbosePkgLists([[:space:]]*=|[[:space:]]*$)/) {
        found_verbose = 1
        next
    }

    # ParallelDownloads.
    if (directive ~ /^ParallelDownloads([[:space:]]*=|[[:space:]]*$)/) {

        if (!found_parallel) {
            found_parallel = 1

            # Preserve a configured numeric value.
            if (directive ~ /^ParallelDownloads[[:space:]]*=/) {
                sub(/^ParallelDownloads[[:space:]]*=[[:space:]]*/, "", directive)

                # Remove trailing inline comments.
                sub(/[[:space:]]*#.*/, "", directive)

                if (directive ~ /^[0-9]+$/ && directive + 0 >= 1) {
                    parallel_value = directive
                }
            }
        }

        next
    }

    # ILoveCandy.
    if (directive ~ /^ILoveCandy([[:space:]]|$)/) {
        found_ilovecandy = 1
        next
    }
}

# Preserve all unrelated lines.
{
    print
}

END {

    if (!found_options) {
        exit 2
    }

    # The final section may be [options].
    if (in_options) {
        emit_options()
    }
}
' "${TEMP_CONFIG}" |
    sudo tee "${TRANSFORMED_CONFIG}" >/dev/null
then
    printf '%s Failed to transform pacman.conf.\n' \
        "${ERROR}" >&2
    exit 1
fi

# ============================================================
# Preserve file metadata
# ============================================================

# Preserve ACLs, extended attributes, ownership, and other
# supported metadata from the original configuration.
#
# The destination remains a temporary file in /etc.

if ! sudo cp \
    --attributes-only \
    --preserve=all \
    -- "${PACMAN_CONF}" "${TRANSFORMED_CONFIG}"
then
    printf '%s Failed to preserve pacman.conf metadata.\n' \
        "${ERROR}" >&2
    exit 1
fi

# Explicitly restore ownership and permissions.
if ! sudo chown --reference="${PACMAN_CONF}" "${TRANSFORMED_CONFIG}"; then
    printf '%s Failed to preserve configuration ownership.\n' \
        "${ERROR}" >&2
    exit 1
fi

if ! sudo chmod --reference="${PACMAN_CONF}" "${TRANSFORMED_CONFIG}"; then
    printf '%s Failed to preserve configuration permissions.\n' \
        "${ERROR}" >&2
    exit 1
fi

# ============================================================
# Validate staged configuration
# ============================================================

printf '\n%s Validating staged pacman configuration.\n' "${INFO}"

if ! sudo pacman-conf --config "${TRANSFORMED_CONFIG}" >/dev/null; then
    printf '%s Staged pacman configuration is invalid.\n' \
        "${ERROR}" >&2
    exit 1
fi

# ============================================================
# Verify required directives
# ============================================================

for option in "${REQUIRED_OPTIONS[@]}"; do

    if ! sudo pacman-conf \
        --config "${TRANSFORMED_CONFIG}" \
        "${option}" >/dev/null
    then
        printf '%s Required pacman option is missing: %s\n' \
            "${ERROR}" "${option}" >&2
        exit 1
    fi

done

if ! sudo grep -Eq '^[[:space:]]*ILoveCandy[[:space:]]*$' \
    "${TRANSFORMED_CONFIG}"
then
    printf '%s ILoveCandy was not enabled successfully.\n' \
        "${ERROR}" >&2
    exit 1
fi

# ============================================================
# Check for concurrent modifications
# ============================================================

CURRENT_HASH="$(
    sudo sha256sum -- "${PACMAN_CONF}" |
        awk '{ print $1 }'
)"

if [[ "${CURRENT_HASH}" != "${ORIGINAL_HASH}" ]]; then
    printf '%s pacman.conf changed during this operation.\n' \
        "${ERROR}" >&2
    printf '%s Refusing to overwrite newer configuration changes.\n' \
        "${WARN}" >&2
    exit 1
fi

# ============================================================
# Skip replacement when configuration is unchanged
# ============================================================

ORIGINAL_STAGED_HASH="$(
    sudo sha256sum -- "${PACMAN_CONF}" |
        awk '{ print $1 }'
)"

TRANSFORMED_HASH="$(
    sudo sha256sum -- "${TRANSFORMED_CONFIG}" |
        awk '{ print $1 }'
)"

if [[ "${ORIGINAL_STAGED_HASH}" == "${TRANSFORMED_HASH}" ]]; then
    printf '\n%s pacman.conf already has the required configuration.\n' \
        "${OK}"

    exit 0
fi

# ============================================================
# Apply configuration
# ============================================================

printf '\n%s Applying pacman configuration.\n' "${INFO}"

if ! sudo mv -f -- "${TRANSFORMED_CONFIG}" "${PACMAN_CONF}"; then
    printf '%s Failed to apply pacman configuration.\n' \
        "${ERROR}" >&2
    exit 1
fi

# The transformed file has been moved successfully.
TRANSFORMED_CONFIG=""

# ============================================================
# Completion
# ============================================================

printf '\n%s Pacman configuration updated successfully.\n' "${OK}"

printf '%s Enabled options: Color, CheckSpace, VerbosePkgLists, ParallelDownloads, ILoveCandy.\n' \
    "${INFO}"

printf '%s Repository synchronization remains the responsibility of the parent installer.\n' \
    "${INFO}"

exit 0
