#!/usr/bin/env bash
#
# HETFS Arch-Hyprland Installer
# Input Group Configuration
#
# Repository:
# https://github.com/hetfs/Arch-hyprland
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
#
# Ownership:
#   - Parent installer owns execution order.
#   - Parent installer owns logging and output capture.
#   - Parent installer owns system update policy.
#   - This module does not change the working directory.
#   - This module does not create log files.
#   - This module does not install packages.
#
# Usage:
#   ./InputGroup.sh --help
#   ./InputGroup.sh --enable
#

set -Eeuo pipefail
IFS=$' \t\n'
umask 077

# ============================================================
# Constants
# ============================================================

readonly SCRIPT_NAME="${BASH_SOURCE[0]}"
readonly SCRIPT_DIR="$(
    cd -- "$(dirname -- "$SCRIPT_NAME")" &&
        pwd -P
)"

readonly GLOBAL_FUNCTIONS="${SCRIPT_DIR}/Global_functions.sh"
readonly INPUT_GROUP="input"

# ============================================================
# Output
# ============================================================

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
    if (( BASH_VERSINFO[0] < 4 )) ||
        {
            (( BASH_VERSINFO[0] == 4 )) &&
                (( BASH_VERSINFO[1] < 4 ))
        }; then
        print_error "Bash 4.4 or newer is required."
        return 1
    fi
}

check_arch_linux() {
    if [[ ! -f /etc/arch-release ]]; then
        print_error "This module supports Arch Linux only."
        return 1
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

is_user_in_input_group() {
    local target_user="$1"
    local user_groups

    if ! user_groups="$(id -nG "$target_user")"; then
        print_error "Unable to inspect groups for ${target_user}."
        return 1
    fi

    [[ " ${user_groups} " == *" ${INPUT_GROUP} "* ]]
}

add_user_to_input_group() {
    local target_user="$1"

    if is_user_in_input_group "$target_user"; then
        print_success "${target_user} is already a member of ${INPUT_GROUP}."
        return 0
    fi

    print_info "Adding ${target_user} to the ${INPUT_GROUP} group..."

    if ! sudo usermod -aG "$INPUT_GROUP" "$target_user"; then
        # Verify whether the requested change was completed
        # despite an unsuccessful command result.
        if is_user_in_input_group "$target_user"; then
            print_success "${target_user} is a member of ${INPUT_GROUP}."
            return 0
        fi

        print_error "Failed to add ${target_user} to ${INPUT_GROUP}."
        return 1
    fi

    if ! is_user_in_input_group "$target_user"; then
        print_error "Group membership verification failed for ${target_user}."
        return 1
    fi

    print_success "${target_user} was added to ${INPUT_GROUP}."
}

# ============================================================
# Main
# ============================================================

main() {
    local target_user

    parse_arguments "$@" || return $?

    check_bash_version
    check_arch_linux
    load_global_functions
    check_requirements

    target_user="$(get_target_user)"

    printf '\n'
    print_info "Configuring input group membership..."

    ensure_input_group
    add_user_to_input_group "$target_user"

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
