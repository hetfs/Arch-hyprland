#!/usr/bin/env bash
#
# HETFS Arch-Hyprland Installer
# Input Group Configuration
#
# Repository:
#   https://github.com/hetfs/Arch-hyprland
#
# Minimum Bash: 4.4
#
# Responsibilities:
#   - Verify that the input group exists.
#   - Create the input group when it does not exist.
#   - Add the current user to the input group when necessary.
#   - Verify the resulting group membership.
#
# Security:
#   - Input group membership can grant access to input devices.
#   - Configuration requires explicit opt-in through --enable.
#   - Root execution is not permitted.
#   - Membership in the input group grants access to sensitive
#     input devices and must remain an explicit opt-in rather
#     than an unconditional part of the Hyprland installation.
#
# Ownership:
#   - Parent installer owns execution order.
#   - Parent installer owns logging and output capture.
#   - Parent installer owns system update policy.
#   - Parent installer owns file-permission policy.
#   - This module does not change the working directory.
#   - This module does not create log files.
#   - This module does not install packages.
#   - This module does not override the caller's umask.
#
# Dry-run note:
#   This module does not implement a dry-run path. The parent
#   installer must not invoke it with --enable in dry-run mode.
#   Do not add a silent skip based on an environment variable;
#   keep dry-run decisions at the caller.
#
# Membership-check return codes:
#   is_user_in_input_group() returns:
#     0  the account is a member of the input group
#     1  the account is not a member of the input group
#     2  the membership query itself failed
#   Callers must not treat rc=2 as "not a member"; a query
#   failure must not trigger a privileged modification.
#
# Usage:
#   ./InputGroup.sh --help
#   ./InputGroup.sh --enable
#

set -Eeuo pipefail
IFS=$' \t\n'

# ============================================================
# Early runtime validation
# ============================================================

# dirname is used below to resolve SCRIPT_DIR before the shared
# library is sourced. Check it with command -v here because
# library helpers are not available yet; a missing dirname
# would otherwise fail inside the command substitution with a
# cryptic cd error.
if ! command -v dirname >/dev/null 2>&1; then
    printf '[ERROR] Required command not found: dirname\n' >&2
    exit 1
fi

# ============================================================
# Constants
# ============================================================

readonly SCRIPT_DIR="$(
    cd -- "$(dirname -- "${BASH_SOURCE[0]}")" &&
        pwd -P
)"

readonly GLOBAL_FUNCTIONS="${SCRIPT_DIR}/Global_functions.sh"
readonly INPUT_GROUP="input"

# ============================================================
# Output
# ============================================================
#
# These helpers fall back to plain-text labels when the shared
# library has not been sourced yet (argument parsing, platform
# detection). Once the library is loaded, INFO/OK/WARN/ERROR
# are either colorized (TTY) or plain tags (non-TTY), and the
# fallback only triggers for the early validation paths where
# the library is unavailable.

print_info() {
    printf '%s %s\n' "${INFO:-[INFO]}" "$1"
}

print_success() {
    printf '%s %s\n' "${OK:-[OK]}" "$1"
}

print_warning() {
    printf '%s %s\n' "${WARN:-[WARN]}" "$1"
}

print_error() {
    printf '%s %s\n' "${ERROR:-[ERROR]}" "$1" >&2
}

# ============================================================
# Usage
# ============================================================

usage() {
    cat <<'EOF'
HETFS Arch-Hyprland Input Group Configuration

Usage:
  InputGroup.sh --help
  InputGroup.sh --enable

Options:
  --enable    Explicitly enable input group membership
  --help      Display this help message

Security:
  Adding a user to the input group can grant access to
  keyboard and other input devices.

  Use --enable only when this access is required.

Requirements:
  - Bash 4.4 or newer
  - Arch Linux
  - Non-root execution
  - sudo
  - Global_functions.sh
EOF
}

# ============================================================
# Argument Validation
# ============================================================

parse_arguments() {
    if (( $# == 0 )); then
        print_error "No action specified."
        printf '\n' >&2
        usage >&2
        return 2
    fi

    if (( $# != 1 )); then
        print_error "Unexpected arguments."
        printf '\n' >&2
        usage >&2
        return 2
    fi

    case "$1" in
        --enable)
            return 0
            ;;
        --help|-h)
            usage
            exit 0
            ;;
        *)
            print_error "Unknown option: $1"
            printf '\n' >&2
            usage >&2
            return 2
            ;;
    esac
}

# ============================================================
# Environment Validation
# ============================================================

check_bash_version() {
    if (( BASH_VERSINFO[0] < 4 ||
          (BASH_VERSINFO[0] == 4 && BASH_VERSINFO[1] < 4) )); then
        print_error "Bash 4.4 or newer is required."
        return 1
    fi
}

check_arch_linux() {
    if [[ ! -f /etc/arch-release ]]; then
        # /etc/os-release fallback. grep is checked inline
        # because this function may run before the shared
        # library is loaded; library helpers are unavailable.
        if ! command -v grep >/dev/null 2>&1; then
            print_error "Required command not found: grep"
            return 1
        fi

        if [[ ! -r /etc/os-release ]] ||
           ! grep -Eq '^ID="?arch"?$' /etc/os-release; then
            print_error "This module supports Arch Linux only."
            return 1
        fi
    fi
}

load_global_functions() {
    if [[ -L "$GLOBAL_FUNCTIONS" ||
          ! -f "$GLOBAL_FUNCTIONS" ||
          ! -r "$GLOBAL_FUNCTIONS" ]]; then
        print_error "Global_functions.sh is missing, unreadable, or a symbolic link."
        return 1
    fi

    # shellcheck source=Global_functions.sh
    if ! source "$GLOBAL_FUNCTIONS"; then
        print_error "Failed to load Global_functions.sh."
        return 1
    fi
}

check_requirements() {
    require_not_root || return 1

    require_command sudo || return 1
    require_command getent || return 1
    require_command id || return 1
    require_command usermod || return 1
    require_command groupadd || return 1

    # sudo -v is intentionally not called here. Unlike the base
    # and Hyprland modules, this script only needs sudo when the
    # group is missing or the user is not yet a member. On an
    # idempotent re-run, no privileged operation is needed and
    # no prompt should appear. sudo will prompt naturally when
    # a modification is actually required.
}

# ============================================================
# User Validation
# ============================================================

get_target_user() {
    local target_user

    if ! target_user="$(id -un)"; then
        print_error "Unable to determine the current user."
        return 1
    fi

    if [[ -z "$target_user" ]]; then
        print_error "The current username is empty."
        return 1
    fi

    printf '%s\n' "$target_user"
}

# ============================================================
# Group Management
# ============================================================

ensure_input_group() {
    if getent group "$INPUT_GROUP" >/dev/null 2>&1; then
        print_success "The ${INPUT_GROUP} group already exists."
        return 0
    fi

    print_info "Creating the ${INPUT_GROUP} group..."

    if sudo groupadd "$INPUT_GROUP"; then
        print_success "The ${INPUT_GROUP} group was created."
    else
        # Account for another process creating the group
        # between the initial lookup and groupadd.
        if getent group "$INPUT_GROUP" >/dev/null 2>&1; then
            print_success "The ${INPUT_GROUP} group now exists."
            return 0
        fi

        print_error "Failed to create the ${INPUT_GROUP} group."
        return 1
    fi

    if ! getent group "$INPUT_GROUP" >/dev/null 2>&1; then
        print_error "The ${INPUT_GROUP} group could not be verified."
        return 1
    fi
}

# ============================================================
# Membership Verification
# ============================================================
#
# Return codes:
#   0  member
#   1  not a member
#   2  membership query failed
#
# `id -nG "$target_user"` explicitly queries the named account
# rather than the current process's inherited group list, and
# accounts for primary group membership. A Boolean return would
# collapse "not a member" and "query failed" into the same
# value, which would let a query failure trigger a privileged
# modification. The three-way return avoids that.

is_user_in_input_group() {
    local target_user="$1"
    local user_groups

    if ! user_groups="$(id -nG "$target_user")"; then
        print_error "Unable to inspect groups for ${target_user}."
        return 2
    fi

    if [[ " ${user_groups} " == *" ${INPUT_GROUP} "* ]]; then
        return 0
    fi

    return 1
}

add_user_to_input_group() {
    local target_user="$1"
    local rc=0

    # Initial membership check.
    #
    # rc semantics:
    #   0  already a member       -> done
    #   1  confirmed not a member -> proceed to add
    #   2  query failed           -> do not attempt a
    #                                privileged modification on
    #                                top of an unverifiable state
    is_user_in_input_group "$target_user" || rc=$?

    if (( rc == 0 )); then
        print_success "${target_user} is already a member of ${INPUT_GROUP}."
        return 0
    fi

    if (( rc != 1 )); then
        return "$rc"
    fi

    print_info "Adding ${target_user} to the ${INPUT_GROUP} group..."

    if ! sudo usermod -aG "$INPUT_GROUP" "$target_user"; then
        # Verify whether the requested change was completed
        # despite an unsuccessful command result.
        #
        # Preserve the three-way distinction here too:
        #   rc == 0  -> usermod "failed" but the account is
        #               a member; treat as success.
        #   rc == 2  -> membership could not be queried;
        #               report as an unverifiable state.
        #   rc == 1  -> confirmed non-membership; report
        #               the usermod failure.
        rc=0
        is_user_in_input_group "$target_user" || rc=$?

        if (( rc == 0 )); then
            print_success "${target_user} is a member of ${INPUT_GROUP}."
            return 0
        fi

        if (( rc == 2 )); then
            print_error "Unable to verify membership after the usermod failure."
            return 2
        fi

        print_error "Failed to add ${target_user} to ${INPUT_GROUP}."
        return 1
    fi

    # Post-modification verification. Preserve the three-way
    # distinction: a query failure is not the same as a
    # confirmed non-membership.
    rc=0
    is_user_in_input_group "$target_user" || rc=$?

    if (( rc == 0 )); then
        print_success "${target_user} was added to ${INPUT_GROUP}."
        return 0
    fi

    if (( rc == 2 )); then
        print_error "Group membership could not be verified for ${target_user}."
        return 2
    fi

    print_error "Group membership verification failed for ${target_user}."
    return 1
}

# ============================================================
# Main
# ============================================================

main() {
    local target_user

    parse_arguments "$@" || return $?

    # Explicit failure propagation makes main()'s control flow
    # independent of the caller's execution context and of
    # `set -e` behavior when main() is invoked conditionally.
    check_bash_version || return 1
    check_arch_linux || return 1
    load_global_functions || return 1
    check_requirements || return 1

    target_user="$(get_target_user)" || return 1

    printf '\n'
    print_info "Configuring input group membership..."

    ensure_input_group || return 1
    add_user_to_input_group "$target_user" || return 1

    printf '\n'
    print_success "Input group configuration completed."

    print_warning \
        "Log out and log back in for new group membership to take effect."

    return 0
}

# ============================================================
# Entrypoint
# ============================================================

main "$@"
