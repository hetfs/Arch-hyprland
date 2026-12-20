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
#   - Configure selected pacman [options] directives.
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
#   - This script does not change the caller's working directory.
#   - This script does not create log files.
#
# Configuration policy:
#   - Color = enabled.
#   - CheckSpace = enabled.
#   - VerbosePkgLists = enabled.
#   - ParallelDownloads = preserve the effective active
#     value reported by pacman-conf, otherwise use this
#     module's fallback of 5. Commented directives are not
#     active configuration. Multiple active directives
#     resolve to the value pacman itself would use (the
#     last occurrence in [options], per pacman's parser).
#     Zero and non-numeric values fall back to 5. Leading
#     zeros are stripped via string manipulation, so
#     "08" becomes "8" and "005" becomes "5" without
#     converting through Bash integer arithmetic (which
#     would be subject to bounded overflow).
#   - ILoveCandy = enabled.
#
# Snapshot discipline:
#   The script stages a snapshot of /etc/pacman.conf at the
#   start of the operation. All detection, pre-checks,
#   transformation, and metadata preservation operate on
#   that snapshot, never on the live file. The snapshot is
#   verified to be byte-identical to live at staging time;
#   if it is not, the operation aborts without modifying
#   live. This binds detected values, transform input, and
#   the concurrency baseline to the same configuration
#   snapshot.
#
# Concurrency limitation:
#   The final mv into /etc/pacman.conf is preceded by a
#   hash comparison that verifies live has not changed
#   since the snapshot was captured. It detects changes
#   that occur before the check, but it cannot prevent
#   another process from modifying pacman.conf in the
#   window between that check and the mv. A post-mv hash
#   verification confirms the resulting file matches the
#   validated transformed content, but it also cannot
#   eliminate the concurrent-writer race. Strict
#   protection would require a locking strategy; this
#   module does not implement one. It assumes pacman
#   configuration is not being edited by another process
#   during a Hyprland installation run.
#
# Post-application verification failure:
#   If the post-mv hash verification fails, the new
#   configuration has already been moved into place at
#   /etc/pacman.conf. No rollback is attempted: rolling
#   back to the pre-modification snapshot could overwrite
#   legitimate changes made by another process, and the
#   snapshot is not guaranteed to reflect a valid state if
#   a concurrent writer has been active. The module exits
#   with an error; the operator must inspect
#   /etc/pacman.conf manually before proceeding.
#
# Options verification:
#   Every required option is validated against its expected
#   value via pacman-conf rather than merely checking that
#   the query succeeds. Boolean options are expected to
#   report an affirmative value ("true" on the version this
#   module targets; "yes", "1", or the option name itself
#   are also accepted). The numeric ParallelDownloads
#   option is compared against the value this script
#   computed from the snapshot and emitted into the
#   transformed file. ILoveCandy is not exposed by
#   pacman-conf; its presence is verified by an awk scan
#   scoped to the [options] section.
#
# Cleanup note:
#   The EXIT trap uses `sudo -n` so cleanup never prompts
#   for a password mid-pipeline. If sudo credentials have
#   expired, cleanup emits a [WARN] and leaves the
#   temporary files under /etc/pacman.conf.* rather than
#   hanging the parent installer's tee pipeline.
#
# Argument handling:
#   This script accepts no command-line arguments. Any
#   argument causes an exit with code 2 before any other
#   validation, library load, or configuration work.
#
# Requirements:
#   - Bash 4.4+
#   - Arch Linux
#   - Non-root execution
#   - sudo
#   - pacman-conf
#   - sha256sum
#   - awk, grep, dirname
#   - GNU core utilities (cp, chmod, chown, mv, tee, mktemp)
#
# Usage:
#   bash install-scripts/pacman.sh
#

set -Eeuo pipefail
IFS=$' \t\n'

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

TEMP_CONFIG=""
TRANSFORMED_CONFIG=""
ORIGINAL_HASH=""
EXPECTED_PARALLEL_DOWNLOADS=""

# ============================================================
# Output (used only before the shared library is sourced)
# ============================================================

print_error() {
    printf '%s %s\n' "${ERROR:-[ERROR]}" "$*" >&2
}

# ============================================================
# Cleanup
# ============================================================

cleanup() {
    local status=$?

    trap - EXIT

    if [[ -n "${TEMP_CONFIG}" ]]; then
        if ! sudo -n rm -f -- "${TEMP_CONFIG}" 2>/dev/null; then
            printf '%s Could not remove temporary file: %s\n' \
                "${WARN:-[WARN]}" "${TEMP_CONFIG}" >&2
        fi
    fi

    if [[ -n "${TRANSFORMED_CONFIG}" ]]; then
        if ! sudo -n rm -f -- "${TRANSFORMED_CONFIG}" 2>/dev/null; then
            printf '%s Could not remove temporary file: %s\n' \
                "${WARN:-[WARN]}" "${TRANSFORMED_CONFIG}" >&2
        fi
    fi

    return "${status}"
}

trap cleanup EXIT

# ============================================================
# Environment validation
# ============================================================

validate_environment() {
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

    local command_name
    for command_name in \
        sudo \
        pacman-conf \
        sha256sum \
        awk \
        grep \
        mktemp \
        cp \
        rm \
        chmod \
        chown \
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
            printf '%s This installer requires Arch Linux.\n' \
                "${ERROR}" >&2
            return 1
        fi
    fi

    if [[ -L "${PACMAN_CONF}" || ! -f "${PACMAN_CONF}" ]]; then
        printf '%s Invalid pacman configuration file: %s\n' \
            "${ERROR}" "${PACMAN_CONF}" >&2
        return 1
    fi

    if [[ ! -r "${PACMAN_CONF}" ]]; then
        printf '%s Cannot read configuration file: %s\n' \
            "${ERROR}" "${PACMAN_CONF}" >&2
        return 1
    fi

    if ! sudo -v; then
        printf '%s Could not authenticate with sudo.\n' "${ERROR}" >&2
        return 1
    fi

    return 0
}

# ============================================================
# pacman.conf pre-checks (operate on staged snapshot)
# ============================================================

precheck_options_section() {
    local config="$1"
    local options_count

    if ! options_count="$(sudo awk '
        BEGIN { count = 0 }
        /^[[:space:]]*\[options\][[:space:]]*$/ { count++ }
        END { print count }
    ' "${config}")"; then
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

# Determine the effective ParallelDownloads value.
#
# pacman-conf is the authoritative parser. It honors the
# active (non-commented) configuration, applies the last
# occurrence when duplicates exist, follows Include
# directives, and reports the effective value pacman
# itself would use. This matches pacman's own parsing
# behavior, so the value we preserve is the value pacman
# would actually use.
#
# If pacman-conf fails (for example, ParallelDownloads
# contains a value of 0 or a non-numeric string), the
# snapshot's ParallelDownloads state is unusable. This
# module falls back to the value 5, which is this
# module's own policy choice, not pacman's universal
# default. pacman's behavior when the option is unset is
# sequential downloads; this module sets a positive
# parallel-download count as part of the Hyprland
# configuration policy.
#
# Leading zeros are stripped by string manipulation, not
# by arithmetic conversion. Bash integer arithmetic is
# bounded (typically 64-bit signed), so an unusually large
# numeric value could overflow during $((10#...)) — either
# producing an incorrect value or failing outright. String
# stripping via parameter expansion preserves
# arbitrary-length decimal values and removes all leading
# zeros in one operation.

detect_parallel_downloads() {
    local config="$1"
    local effective
    local leading_zeros

    if ! effective="$(
        sudo pacman-conf \
            --config "${config}" \
            ParallelDownloads 2>/dev/null
    )"; then
        printf '%s' "5"
        return 0
    fi

    effective="${effective#"${effective%%[![:space:]]*}"}"
    effective="${effective%"${effective##*[![:space:]]}"}"

    if [[ "${effective}" =~ ^[0-9]+$ ]]; then

        # Remove every leading zero in one parameter
        # expansion. leading_zeros holds the maximal prefix
        # of zero characters; removing it leaves the
        # significant digits. If the value was all zeros,
        # the result is empty and we normalize to "0" so
        # the positive-value check below rejects it.
        leading_zeros="${effective%%[!0]*}"
        effective="${effective#"${leading_zeros}"}"

        if [[ -z "${effective}" ]]; then
            effective="0"
        fi

        if [[ "${effective}" != "0" ]]; then
            printf '%s' "${effective}"
            return 0
        fi
    fi

    printf '%s' "5"
}

# ============================================================
# File hash helper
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
# Staged configuration validation helpers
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

option_present_in_options_section() {
    local directive="$1"

    if ! sudo awk -v target="${directive}" '
        BEGIN { in_options = 0; found = 0 }
        /^[[:space:]]*\[options\][[:space:]]*$/ { in_options = 1; next }
        /^[[:space:]]*\[[^]]+\][[:space:]]*$/ { in_options = 0; next }
        in_options {
            line = $0
            sub(/^[[:space:]]*/, "", line)
            sub(/[[:space:]]*$/, "", line)

            if (line == target) { found = 1; exit }

            if (length(line) > length(target)) {
                if (substr(line, 1, length(target)) == target) {
                    c = substr(line, length(target) + 1, 1)
                    if (c == "=" || c == " " || c == "\t") {
                        found = 1
                        exit
                    }
                }
            }
        }
        END { exit(found ? 0 : 1) }
    ' "${TRANSFORMED_CONFIG}"; then
        return 1
    fi

    return 0
}

# ============================================================
# Main
# ============================================================

main() {
    validate_environment || return 1

    printf '\n%s Configuring pacman options.\n' "${NOTE}"

    # --------------------------------------------------------
    # Stage a snapshot of the live configuration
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
    # Verify the staged snapshot matches live
    # --------------------------------------------------------

    local staged_hash
    local live_hash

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
    # Pre-checks against the staged snapshot
    # --------------------------------------------------------

    precheck_options_section "${TEMP_CONFIG}" || return 1

    if ! EXPECTED_PARALLEL_DOWNLOADS="$(
        detect_parallel_downloads "${TEMP_CONFIG}"
    )"; then
        return 1
    fi

    if [[ -z "${EXPECTED_PARALLEL_DOWNLOADS}" ]]; then
        EXPECTED_PARALLEL_DOWNLOADS=5
    fi

    if [[ ! "${EXPECTED_PARALLEL_DOWNLOADS}" =~ ^[0-9]+$ ]]; then
        print_error "Invalid computed ParallelDownloads value: ${EXPECTED_PARALLEL_DOWNLOADS}"
        return 1
    fi

    # --------------------------------------------------------
    # Transform staged snapshot → transformed configuration
    # --------------------------------------------------------

    printf '\n%s Updating pacman [options].\n' "${INFO}"

    if ! sudo awk \
        -v parallel_value="${EXPECTED_PARALLEL_DOWNLOADS}" '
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
            line = $0
            directive = line

            sub(/^[[:space:]]*/, "", directive)

            if (directive ~ /^#/) {
                sub(/^#[[:space:]]*/, "", directive)
            }

            if (directive ~ /^Color([[:space:]]*=|[[:space:]]*$)/) next
            if (directive ~ /^CheckSpace([[:space:]]*=|[[:space:]]*$)/) next
            if (directive ~ /^VerbosePkgLists([[:space:]]*=|[[:space:]]*$)/) next
            if (directive ~ /^ParallelDownloads([[:space:]]*=|[[:space:]]*$)/) next
            if (directive ~ /^ILoveCandy([[:space:]]*=.*|[[:space:]]*)$/) next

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
    ' "${TEMP_CONFIG}" |
        sudo tee "${TRANSFORMED_CONFIG}" >/dev/null
    then
        print_error "Failed to transform pacman.conf."
        return 1
    fi

    # --------------------------------------------------------
    # Preserve file metadata from the snapshot
    # --------------------------------------------------------
    #
    # The transformed content is derived from TEMP_CONFIG,
    # so its metadata is also derived from TEMP_CONFIG. This
    # keeps content and metadata bound to the same snapshot
    # rather than mixing live and staged state.

    if ! sudo cp \
        --attributes-only \
        --preserve=all \
        -- "${TEMP_CONFIG}" "${TRANSFORMED_CONFIG}"
    then
        print_error "Failed to preserve pacman.conf metadata."
        return 1
    fi

    if ! sudo chown --reference="${TEMP_CONFIG}" "${TRANSFORMED_CONFIG}"; then
        print_error "Failed to preserve configuration ownership."
        return 1
    fi

    if ! sudo chmod --reference="${TEMP_CONFIG}" "${TRANSFORMED_CONFIG}"; then
        print_error "Failed to preserve configuration permissions."
        return 1
    fi

    # --------------------------------------------------------
    # Validate staged configuration
    # --------------------------------------------------------

    printf '\n%s Validating staged pacman configuration.\n' "${INFO}"

    if ! sudo pacman-conf --config "${TRANSFORMED_CONFIG}" >/dev/null; then
        print_error "Staged pacman configuration is invalid."
        return 1
    fi

    # --------------------------------------------------------
    # Verify required option values
    # --------------------------------------------------------

    local option
    for option in "${REQUIRED_BOOL_OPTIONS[@]}"; do
        verify_pacman_bool_option "${option}" || return 1
    done

    verify_pacman_numeric_option \
        "${REQUIRED_NUMERIC_OPTION}" \
        "${EXPECTED_PARALLEL_DOWNLOADS}" || return 1

    if ! option_present_in_options_section "${REQUIRED_FLAG_DIRECTIVE}"; then
        print_error "${REQUIRED_FLAG_DIRECTIVE} was not enabled successfully."
        return 1
    fi

    # --------------------------------------------------------
    # Check for concurrent modifications
    # --------------------------------------------------------

    local current_hash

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
    # Skip replacement when configuration is unchanged
    # --------------------------------------------------------

    local transformed_hash

    if ! transformed_hash="$(compute_file_hash "${TRANSFORMED_CONFIG}")"; then
        print_error "Could not calculate the transformed configuration hash."
        return 1
    fi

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

    # The transformed file has been moved successfully.
    TRANSFORMED_CONFIG=""

    # --------------------------------------------------------
    # Verify the applied file matches the validated content
    # --------------------------------------------------------
    #
    # The pre-mv validation confirmed the transformed file
    # was acceptable. This post-mv check confirms the file
    # now living at PACMAN_CONF is byte-identical to that
    # validated content.
    #
    # If this check fails, /etc/pacman.conf has already
    # been replaced by the mv above. No rollback is
    # attempted: rolling back to the pre-modification
    # snapshot could overwrite legitimate changes made by
    # another process, and the snapshot is not guaranteed
    # to reflect a valid state if a concurrent writer has
    # been active. The operator must inspect
    # /etc/pacman.conf manually.
    #
    # This does not eliminate the documented race with
    # another writer; it only catches cases where the
    # applied file differs from what was validated.

    local applied_hash

    if ! applied_hash="$(compute_file_hash "${PACMAN_CONF}")"; then
        print_error "Could not verify the applied pacman configuration."
        print_error "/etc/pacman.conf has already been replaced; inspect it manually."
        return 1
    fi

    if [[ "${applied_hash}" != "${transformed_hash}" ]]; then
        print_error "The applied pacman configuration does not match the validated file."
        print_error "/etc/pacman.conf has already been replaced; no rollback was attempted."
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
