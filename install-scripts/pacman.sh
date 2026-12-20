#!/usr/bin/env bash
#
# HETFS Arch-Hyprland Installer
# Pacman configuration
#
# Repository:
#   https://github.com/hetfs/Arch-hyprland
#
# Minimum Bash: 4.4
#
# Responsibilities:
#   - Enable selected pacman [options] directives.
#   - Preserve the effective ParallelDownloads value.
#   - Enable ILoveCandy.
#   - Validate the staged pacman configuration.
#   - Apply configuration changes safely.
#
# Ownership:
#   - Parent installer owns logging and output capture.
#   - Parent installer owns installation orchestration.
#   - Parent installer owns repository synchronization.
#   - Parent installer owns package installation.
#   - Parent installer owns AUR helper selection.
#   - Parent installer owns system update policy.
#   - This module does not change the caller's working directory.
#   - This module does not create log files.
#
# Configuration policy:
#   - Color = enabled.
#   - CheckSpace = enabled.
#   - VerbosePkgLists = enabled.
#   - ParallelDownloads = preserve the effective active value
#     reported by pacman-conf. Use 5 when the value is missing,
#     invalid, zero, or cannot be parsed.
#   - ILoveCandy = enabled.
#
# Safety:
#   - Stage the live configuration before making changes.
#   - Verify the snapshot against the live file.
#   - Perform detection and transformation against the snapshot.
#   - Validate the complete transformed configuration.
#   - Preserve the snapshot's file metadata.
#   - Check for concurrent modifications before replacement.
#   - Replace the live configuration using a same-filesystem mv.
#   - Verify the applied file against the validated content.
#
# Concurrency limitation:
#   The final hash comparison cannot prevent a concurrent writer
#   from modifying pacman.conf between the comparison and mv.
#   This module assumes no concurrent configuration editor.
#
# Post-application verification:
#   If verification fails after mv, no rollback is attempted.
#   The operator must inspect /etc/pacman.conf manually.
#
# Cleanup:
#   The EXIT trap uses sudo -n to avoid interactive prompts.
#   If sudo authentication has expired, temporary files may
#   remain under /etc/pacman.conf.*.
#
# Arguments:
#   This module accepts no arguments.
#
# Requirements:
#   - Bash 4.4+
#   - Arch Linux
#   - Non-root execution
#   - sudo
#   - pacman-conf
#   - sha256sum
#   - awk, grep, dirname
#   - GNU core utilities: cp, rm, mv, tee, mktemp
#
# Usage:
#   bash install-scripts/pacman.sh
#

set -Eeuo pipefail
IFS=$' \t\n'

export LC_ALL=C

# ============================================================
# Argument validation
# ============================================================

if (( $# > 0 )); then
    printf '[ERROR] This script does not accept arguments.\n' >&2
    exit 2
fi

# ============================================================
# Early runtime validation
# ============================================================

if ! command -v dirname >/dev/null 2>&1; then
    printf '[ERROR] Required command not found: dirname\n' >&2
    exit 1
fi

if (( BASH_VERSINFO[0] < 4 ||
      (BASH_VERSINFO[0] == 4 && BASH_VERSINFO[1] < 4) )); then
    printf '[ERROR] Bash 4.4 or newer is required.\n' >&2
    exit 1
fi

if (( EUID == 0 )); then
    printf '[ERROR] Do not run this script as root.\n' >&2
    printf '[ERROR] Run it using your regular user account.\n' >&2
    exit 1
fi

# ============================================================
# Paths and state
# ============================================================

readonly SCRIPT_DIR="$(
    cd -- "$(dirname -- "${BASH_SOURCE[0]}")" &&
        pwd -P
)"

readonly SHARED_FUNCTIONS="${SCRIPT_DIR}/Global_functions.sh"
readonly PACMAN_CONF="/etc/pacman.conf"

readonly -a REQUIRED_BOOL_OPTIONS=(
    Color
    CheckSpace
    VerbosePkgLists
)

readonly REQUIRED_NUMERIC_OPTION="ParallelDownloads"
readonly REQUIRED_FLAG_DIRECTIVE="ILoveCandy"
readonly FALLBACK_PARALLEL_DOWNLOADS="5"

TEMP_CONFIG=""
TRANSFORMED_CONFIG=""
ORIGINAL_HASH=""
EXPECTED_PARALLEL_DOWNLOADS=""

# ============================================================
# Output
# ============================================================

print_error() {
    printf '%s %s\n' "${ERROR:-[ERROR]}" "$*" >&2
}

print_warning() {
    printf '%s %s\n' "${WARN:-[WARN]}" "$*" >&2
}

# ============================================================
# Cleanup
# ============================================================

cleanup() {
    local status=$?

    trap - EXIT

    if [[ -n "${TEMP_CONFIG}" ]]; then
        if ! sudo -n rm -f -- "${TEMP_CONFIG}" 2>/dev/null; then
            print_warning "Could not remove temporary file: ${TEMP_CONFIG}"
        fi
    fi

    if [[ -n "${TRANSFORMED_CONFIG}" ]]; then
        if ! sudo -n rm -f -- "${TRANSFORMED_CONFIG}" 2>/dev/null; then
            print_warning "Could not remove temporary file: ${TRANSFORMED_CONFIG}"
        fi
    fi

    return "${status}"
}

trap cleanup EXIT

# ============================================================
# Environment validation
# ============================================================

validate_environment() {
    local command_name

    if [[ -L "${SHARED_FUNCTIONS}" ||
          ! -f "${SHARED_FUNCTIONS}" ||
          ! -r "${SHARED_FUNCTIONS}" ]]; then
        print_error "Global_functions.sh is missing, unreadable, or a symbolic link."
        return 1
    fi

    # shellcheck source=install-scripts/Global_functions.sh
    if ! source "${SHARED_FUNCTIONS}"; then
        print_error "Failed to load Global_functions.sh."
        return 1
    fi

    for command_name in \
        sudo \
        pacman-conf \
        sha256sum \
        awk \
        grep \
        mktemp \
        cp \
        rm \
        mv \
        tee
    do
        if ! require_command "${command_name}"; then
            return 1
        fi
    done

    require_not_root || return 1

    if [[ ! -f /etc/arch-release ]]; then
        if [[ ! -r /etc/os-release ]] ||
           ! grep -Eq '^ID="?arch"?$' /etc/os-release; then
            print_error "This installer requires Arch Linux."
            return 1
        fi
    fi

    if [[ -L "${PACMAN_CONF}" || ! -f "${PACMAN_CONF}" ]]; then
        print_error "Invalid pacman configuration file: ${PACMAN_CONF}"
        return 1
    fi

    if [[ ! -r "${PACMAN_CONF}" ]]; then
        print_error "Cannot read configuration file: ${PACMAN_CONF}"
        return 1
    fi

    if ! sudo -v; then
        print_error "Could not authenticate with sudo."
        return 1
    fi

    return 0
}

# ============================================================
# pacman.conf structural validation
# ============================================================

precheck_options_section() {
    local config="$1"
    local options_count

    if ! options_count="$(
        sudo awk '
            BEGIN {
                count = 0
            }

            /^[[:space:]]*\[options\][[:space:]]*$/ {
                count++
            }

            END {
                print count
            }
        ' "${config}"
    )"; then
        print_error "Could not scan pacman.conf for [options] sections."
        return 1
    fi

    if [[ ! "${options_count}" =~ ^[0-9]+$ ]]; then
        print_error "Invalid [options] section count: ${options_count}"
        return 1
    fi

    if (( options_count == 0 )); then
        print_error "No [options] section found in pacman.conf."
        return 1
    fi

    if (( options_count > 1 )); then
        print_error "Multiple [options] sections found in pacman.conf (${options_count})."
        return 1
    fi

    return 0
}

# ============================================================
# ParallelDownloads detection
# ============================================================

# pacman-conf is the authoritative parser for the effective
# ParallelDownloads value. It handles active directives,
# duplicate directives, and Include processing.
#
# A successful pacman-conf query establishes that pacman can
# parse the returned value. We still require a positive decimal
# value because this module intentionally configures parallel
# downloads rather than accepting zero.
#
# Leading zeros are removed using Bash string operations.
# No arithmetic conversion is performed, avoiding integer
# overflow for unusually large decimal values.

normalize_positive_decimal() {
    local value="$1"
    local zero_prefix

    if [[ ! "${value}" =~ ^[0-9]+$ ]]; then
        return 1
    fi

    if [[ "${value}" =~ ^0+ ]]; then
        zero_prefix="${BASH_REMATCH[0]}"
        value="${value#"${zero_prefix}"}"
    fi

    [[ -n "${value}" ]] || value="0"

    if [[ "${value}" == "0" ]]; then
        return 1
    fi

    printf '%s' "${value}"
}

detect_parallel_downloads() {
    local config="$1"
    local effective
    local normalized

    if ! effective="$(
        sudo pacman-conf \
            --config "${config}" \
            ParallelDownloads 2>/dev/null
    )"; then
        printf '%s' "${FALLBACK_PARALLEL_DOWNLOADS}"
        return 0
    fi

    effective="${effective#"${effective%%[![:space:]]*}"}"
    effective="${effective%"${effective##*[![:space:]]}"}"

    if ! normalized="$(normalize_positive_decimal "${effective}")"; then
        printf '%s' "${FALLBACK_PARALLEL_DOWNLOADS}"
        return 0
    fi

    printf '%s' "${normalized}"
}

# ============================================================
# File hashing
# ============================================================

compute_file_hash() {
    local file="$1"
    local hash

    if ! hash="$(
        sudo sha256sum -- "${file}" |
            awk '{ print $1 }'
    )"; then
        return 1
    fi

    if [[ ! "${hash}" =~ ^[[:xdigit:]]{64}$ ]]; then
        return 1
    fi

    printf '%s' "${hash}"
}

# ============================================================
# Staged configuration validation
# ============================================================

verify_pacman_bool_option() {
    local option="$1"
    local actual
    local actual_lower

    if ! actual="$(
        sudo pacman-conf \
            --config "${TRANSFORMED_CONFIG}" \
            "${option}"
    )"; then
        print_error "Could not read pacman option: ${option}"
        return 1
    fi

    actual="${actual#"${actual%%[![:space:]]*}"}"
    actual="${actual%"${actual##*[![:space:]]}"}"
    actual_lower="${actual,,}"

    case "${actual_lower}" in
        true|yes|1|"${option,,}")
            return 0
            ;;

        false|no|0)
            print_error "Pacman option ${option} is disabled (got '${actual}')."
            return 1
            ;;

        *)
            print_error "Unexpected value for ${option}: '${actual}'."
            return 1
            ;;
    esac
}

verify_pacman_numeric_option() {
    local option="$1"
    local expected="$2"
    local actual

    if ! actual="$(
        sudo pacman-conf \
            --config "${TRANSFORMED_CONFIG}" \
            "${option}"
    )"; then
        print_error "Could not read pacman option: ${option}"
        return 1
    fi

    actual="${actual#"${actual%%[![:space:]]*}"}"
    actual="${actual%"${actual##*[![:space:]]}"}"

    if [[ "${actual}" != "${expected}" ]]; then
        print_error "Unexpected value for ${option}: expected '${expected}', got '${actual}'."
        return 1
    fi

    return 0
}

# ILoveCandy is checked structurally because pacman-conf does
# not expose it as a normal queryable boolean option.
#
# Only the exact bare directive inside [options] is accepted.
# An assignment such as ILoveCandy = false is not accepted.

verify_flag_directive() {
    local directive="$1"

    if ! sudo awk -v target="${directive}" '
        BEGIN {
            in_options = 0
            found = 0
        }

        /^[[:space:]]*\[options\][[:space:]]*$/ {
            in_options = 1
            next
        }

        /^[[:space:]]*\[[^]]+\][[:space:]]*$/ {
            in_options = 0
            next
        }

        in_options {
            line = $0

            sub(/^[[:space:]]*/, "", line)
            sub(/[[:space:]]*$/, "", line)

            if (line == target) {
                found = 1
                exit
            }
        }

        END {
            exit(found ? 0 : 1)
        }
    ' "${TRANSFORMED_CONFIG}"; then
        print_error "${directive} was not enabled successfully."
        return 1
    fi

    return 0
}

# ============================================================
# Configuration transformation
# ============================================================

transform_configuration() {
    local source_config="$1"
    local destination_config="$2"
    local parallel_value="$3"

    if ! sudo awk \
        -v parallel_value="${parallel_value}" '
        BEGIN {
            in_options = 0
            found_options = 0
        }

        function emit_options() {
            print "Color"
            print "CheckSpace"
            print "VerbosePkgLists"
            print "ParallelDownloads = " parallel_value
            print "ILoveCandy"
        }

        /^[[:space:]]*\[options\][[:space:]]*$/ {
            in_options = 1
            found_options = 1
            print
            next
        }

        /^[[:space:]]*\[[^]]+\][[:space:]]*$/ {
            if (in_options) {
                emit_options()
                in_options = 0
            }

            print
            next
        }

        in_options {
            directive = $0

            sub(/^[[:space:]]*/, "", directive)

            if (directive ~ /^#/) {
                sub(/^#[[:space:]]*/, "", directive)
            }

            if (directive ~ /^Color([[:space:]]*=|[[:space:]]*$)/) {
                next
            }

            if (directive ~ /^CheckSpace([[:space:]]*=|[[:space:]]*$)/) {
                next
            }

            if (directive ~ /^VerbosePkgLists([[:space:]]*=|[[:space:]]*$)/) {
                next
            }

            if (directive ~ /^ParallelDownloads([[:space:]]*=|[[:space:]]*$)/) {
                next
            }

            if (directive ~ /^ILoveCandy([[:space:]]*=.*|[[:space:]]*)$/) {
                next
            }

            print
            next
        }

        {
            print
        }

        END {
            if (!found_options) {
                print "[ERROR] No [options] section found in pacman.conf." > "/dev/stderr"
                exit 2
            }

            if (in_options) {
                emit_options()
            }
        }
    ' "${source_config}" |
        sudo tee -- "${destination_config}" >/dev/null
    then
        print_error "Failed to transform pacman.conf."
        return 1
    fi

    return 0
}

# ============================================================
# Main
# ============================================================

main() {
    local staged_hash
    local live_hash
    local current_hash
    local transformed_hash
    local applied_hash
    local option

    validate_environment || return 1

    printf '\n%s Configuring pacman options.\n' "${NOTE}"

    # --------------------------------------------------------
    # Stage configuration
    # --------------------------------------------------------

    if ! TEMP_CONFIG="$(sudo mktemp /etc/pacman.conf.XXXXXX)"; then
        print_error "Failed to create the staging configuration file."
        return 1
    fi

    if ! TRANSFORMED_CONFIG="$(sudo mktemp /etc/pacman.conf.XXXXXX)"; then
        print_error "Failed to create the transformed configuration file."
        return 1
    fi

    if [[ -z "${TEMP_CONFIG}" || -z "${TRANSFORMED_CONFIG}" ]]; then
        print_error "Temporary configuration paths are invalid."
        return 1
    fi

    if ! sudo cp --preserve=all -- "${PACMAN_CONF}" "${TEMP_CONFIG}"; then
        print_error "Failed to stage pacman.conf."
        return 1
    fi

    # --------------------------------------------------------
    # Verify snapshot against live configuration
    # --------------------------------------------------------

    if ! staged_hash="$(compute_file_hash "${TEMP_CONFIG}")"; then
        print_error "Could not calculate the staged configuration hash."
        return 1
    fi

    if ! live_hash="$(compute_file_hash "${PACMAN_CONF}")"; then
        print_error "Could not calculate the live configuration hash."
        return 1
    fi

    if [[ "${staged_hash}" != "${live_hash}" ]]; then
        print_error "pacman.conf changed during staging."
        print_error "Refusing to continue with an inconsistent snapshot."
        return 1
    fi

    ORIGINAL_HASH="${live_hash}"

    # --------------------------------------------------------
    # Validate snapshot structure
    # --------------------------------------------------------

    precheck_options_section "${TEMP_CONFIG}" || return 1

    # --------------------------------------------------------
    # Detect effective ParallelDownloads value
    # --------------------------------------------------------

    if ! EXPECTED_PARALLEL_DOWNLOADS="$(
        detect_parallel_downloads "${TEMP_CONFIG}"
    )"; then
        print_error "Could not determine ParallelDownloads."
        return 1
    fi

    if [[ -z "${EXPECTED_PARALLEL_DOWNLOADS}" ]]; then
        EXPECTED_PARALLEL_DOWNLOADS="${FALLBACK_PARALLEL_DOWNLOADS}"
    fi

    if [[ ! "${EXPECTED_PARALLEL_DOWNLOADS}" =~ ^[0-9]+$ ]] ||
       [[ "${EXPECTED_PARALLEL_DOWNLOADS}" == "0" ]]; then
        print_error "Invalid computed ParallelDownloads value."
        return 1
    fi

    # --------------------------------------------------------
    # Transform staged configuration
    # --------------------------------------------------------

    printf '\n%s Updating pacman [options].\n' "${INFO}"

    transform_configuration \
        "${TEMP_CONFIG}" \
        "${TRANSFORMED_CONFIG}" \
        "${EXPECTED_PARALLEL_DOWNLOADS}" || return 1

    # --------------------------------------------------------
    # Preserve snapshot metadata
    # --------------------------------------------------------
    #
    # GNU cp --attributes-only --preserve=all preserves the
    # source file's metadata without replacing destination
    # content. This includes ownership, permissions,
    # timestamps, ACLs, extended attributes, and security
    # context where supported.

    if ! sudo cp \
        --attributes-only \
        --preserve=all \
        -- "${TEMP_CONFIG}" "${TRANSFORMED_CONFIG}"; then
        print_error "Failed to preserve pacman.conf metadata."
        return 1
    fi

    # --------------------------------------------------------
    # Validate transformed configuration
    # --------------------------------------------------------

    printf '\n%s Validating staged pacman configuration.\n' "${INFO}"

    if ! sudo pacman-conf \
        --config "${TRANSFORMED_CONFIG}" \
        >/dev/null; then
        print_error "Staged pacman configuration is invalid."
        return 1
    fi

    # --------------------------------------------------------
    # Verify required boolean options
    # --------------------------------------------------------

    for option in "${REQUIRED_BOOL_OPTIONS[@]}"; do
        verify_pacman_bool_option "${option}" || return 1
    done

    # --------------------------------------------------------
    # Verify ParallelDownloads
    # --------------------------------------------------------

    verify_pacman_numeric_option \
        "${REQUIRED_NUMERIC_OPTION}" \
        "${EXPECTED_PARALLEL_DOWNLOADS}" || return 1

    # --------------------------------------------------------
    # Verify ILoveCandy
    # --------------------------------------------------------

    verify_flag_directive "${REQUIRED_FLAG_DIRECTIVE}" || return 1

    # --------------------------------------------------------
    # Calculate transformed configuration hash
    # --------------------------------------------------------

    if ! transformed_hash="$(
        compute_file_hash "${TRANSFORMED_CONFIG}"
    )"; then
        print_error "Could not calculate the transformed configuration hash."
        return 1
    fi

    # --------------------------------------------------------
    # Detect concurrent modifications
    # --------------------------------------------------------

    if ! current_hash="$(compute_file_hash "${PACMAN_CONF}")"; then
        print_error "Could not calculate the current configuration hash."
        return 1
    fi

    if [[ "${current_hash}" != "${ORIGINAL_HASH}" ]]; then
        print_error "pacman.conf changed during this operation."
        print_error "Refusing to overwrite newer configuration changes."
        return 1
    fi

    # --------------------------------------------------------
    # Skip replacement when content is unchanged
    # --------------------------------------------------------

    if [[ "${current_hash}" == "${transformed_hash}" ]]; then
        printf '\n%s pacman.conf already has the required configuration.\n' \
            "${OK}"
        return 0
    fi

    # --------------------------------------------------------
    # Apply configuration
    # --------------------------------------------------------

    printf '\n%s Applying pacman configuration.\n' "${INFO}"

    if ! sudo mv -f -- "${TRANSFORMED_CONFIG}" "${PACMAN_CONF}"; then
        print_error "Failed to apply pacman configuration."
        return 1
    fi

    # The transformed file is now the live configuration.
    # Do not let cleanup attempt to remove its former path.
    TRANSFORMED_CONFIG=""

    # --------------------------------------------------------
    # Verify applied configuration
    # --------------------------------------------------------

    if ! applied_hash="$(compute_file_hash "${PACMAN_CONF}")"; then
        print_error "Could not verify the applied pacman configuration."
        print_error "The live configuration has already been replaced."
        print_error "Inspect /etc/pacman.conf manually."
        return 1
    fi

    if [[ "${applied_hash}" != "${transformed_hash}" ]]; then
        print_error "The applied configuration differs from the validated content."
        print_error "No rollback was attempted."
        print_error "Inspect /etc/pacman.conf manually."
        return 1
    fi

    # --------------------------------------------------------
    # Completion
    # --------------------------------------------------------

    printf '\n%s Pacman configuration updated successfully.\n' "${OK}"

    printf '%s Enabled options: Color, CheckSpace, VerbosePkgLists, ParallelDownloads=%s, ILoveCandy.\n' \
        "${INFO}" "${EXPECTED_PARALLEL_DOWNLOADS}"

    printf '%s Repository synchronization remains the responsibility of the parent installer.\n' \
        "${INFO}"

    return 0
}

# ============================================================
# Entry point
# ============================================================

main
