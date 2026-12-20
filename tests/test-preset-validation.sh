#!/usr/bin/env bash
#
# HETFS Arch-Hyprland
# Preset validation regression tests
#
# Run:
#   bash tests/test-preset-validation.sh
#
# Requirements:
#   - Bash 4.4+
#   - Standard GNU utilities
#
# These tests do not execute installation modules or modify the host system.
#
# Coverage:
#   - Installer functions load without running main().
#   - Optional features default to OFF.
#   - Registered modules exist.
#   - Approved presets load successfully.
#   - Presets cannot enable unregistered options.
#   - Invalid presets do not partially modify option state.
#   - Dotfiles deployment is registered correctly.
#   - Optional module dispatch uses the expected module.
#   - Dependency validation accepts a valid dots selection.

set -Eeuo pipefail
IFS=$' \t\n'

readonly ROOT_DIR="$(
    cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." &&
        pwd -P
)"

temporary_root=""

# ------------------------------------------------------------
# Test lifecycle
# ------------------------------------------------------------

cleanup() {
    local status=$?

    trap - EXIT

    if [[ -n "$temporary_root" && -d "$temporary_root" ]]; then
        if ! rm -rf -- "$temporary_root"; then
            printf '[WARN] Could not remove temporary test directory: %s\n' \
                "$temporary_root" >&2

            (( status == 0 )) && status=1
        fi
    fi

    exit "$status"
}

trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

fail() {
    printf '[FAIL] %s\n' "$1" >&2
    exit 1
}

pass() {
    printf '[PASS] %s\n' "$1"
}

assert_function() {
    local function_name="${1:-}"

    declare -F "$function_name" >/dev/null ||
        fail "Required installer function '${function_name}' is missing."
}

assert_equal() {
    local expected="${1:-}"
    local actual="${2:-}"
    local description="${3:-Values differ.}"

    [[ "$actual" == "$expected" ]] ||
        fail "${description} Expected '${expected}', got '${actual}'."
}

assert_file() {
    local path="${1:-}"

    [[ -f "$path" && ! -L "$path" && -r "$path" ]] ||
        fail "Expected a readable regular file: ${path}"
}

# ------------------------------------------------------------
# Load installer functions
# ------------------------------------------------------------

# install.sh exposes its functions without running main().
# shellcheck source=../install.sh
source "${ROOT_DIR}/install.sh"

# The test runner owns its lifecycle and output.
log_message() {
    :
}

for function_name in \
    initialize_option_state \
    option_scripts_available \
    option_offered \
    load_preset \
    resolve_preset_path \
    validate_option_dependencies \
    run_option_modules \
    install_selected_options \
    has_option; do
    assert_function "$function_name"
done

pass "Installer functions load without running main()."

# ------------------------------------------------------------
# Default option state
# ------------------------------------------------------------

initialize_option_state

for option in "${OPTION_KEYS[@]}"; do
    assert_equal \
        "OFF" \
        "${option_state[$option]}" \
        "Optional feature '${option}' must default to OFF."
done

pass "All optional features default to OFF."

# ------------------------------------------------------------
# Option registry integrity
# ------------------------------------------------------------

for option in "${OPTION_KEYS[@]}"; do
    [[ -n "${OPTION_SCRIPTS[$option]:-}" ]] ||
        fail "Option '${option}' has no registered installation module."

    option_scripts_available "$option" ||
        fail "Option '${option}' references a missing or invalid module."
done

pass "Every registered option references available installation modules."

# ------------------------------------------------------------
# Dotfiles integration boundary
# ------------------------------------------------------------

assert_equal \
    "dotfiles-main.sh" \
    "${OPTION_SCRIPTS[dots]:-}" \
    "The dots option must map to dotfiles-main.sh."

assert_file "${SCRIPT_DIRECTORY}/dotfiles-main.sh"

option_scripts_available dots ||
    fail "The dotfiles integration module is unavailable."

assert_equal \
    "OFF" \
    "${option_state[dots]}" \
    "Dotfiles deployment must remain disabled by default."

pass "Dotfiles deployment is registered and remains opt-in."

# ------------------------------------------------------------
# Approved preset validation
# ------------------------------------------------------------

readonly -a EXPECTED_PRESETS=(
    default.conf
    minimal.conf
    gaming.conf
)

assert_equal \
    "${#EXPECTED_PRESETS[@]}" \
    "${#APPROVED_PRESETS[@]}" \
    "Unexpected number of approved presets."

for preset in "${EXPECTED_PRESETS[@]}"; do
    contains "$preset" "${APPROVED_PRESETS[@]}" ||
        fail "Preset '${preset}' is not in the approved preset registry."

    initialize_option_state

    load_preset "$preset" ||
        fail "Approved preset '${preset}' failed validation."

    assert_equal \
        "OFF" \
        "${option_state[dots]}" \
        "Preset '${preset}' must leave dotfiles deployment disabled."

    for option in "${OPTION_KEYS[@]}"; do
        if [[ "${option_state[$option]}" == ON ]]; then
            option_scripts_available "$option" ||
                fail "Preset '${preset}' enables unavailable option '${option}'."
        fi
    done

    pass "Approved preset '${preset}' loads successfully."
done

# ------------------------------------------------------------
# Preset path validation
# ------------------------------------------------------------

if resolve_preset_path "../install.sh" >/dev/null 2>&1; then
    fail "Preset path traversal was accepted."
fi

if resolve_preset_path "/etc/passwd" >/dev/null 2>&1; then
    fail "An external preset path was accepted."
fi

if resolve_preset_path "unknown.conf" >/dev/null 2>&1; then
    fail "An unapproved preset name was accepted."
fi

pass "Preset path validation rejects unapproved paths."

# ------------------------------------------------------------
# Invalid preset fixtures
# ------------------------------------------------------------

temporary_root="$(mktemp -d "${TMPDIR:-/tmp}/hetfs-preset-tests.XXXXXXXX")"

mkdir -p -- \
    "${temporary_root}/presets" \
    "${temporary_root}/install-scripts"

cp -- "${ROOT_DIR}/install.sh" "${temporary_root}/install.sh"

cp -a -- \
    "${ROOT_DIR}/presets/." \
    "${temporary_root}/presets/"

cp -a -- \
    "${ROOT_DIR}/install-scripts/." \
    "${temporary_root}/install-scripts/"

assert_rejected_preset() {
    local description="${1:-}"
    local contents="${2:-}"
    local expected_message="${3:-}"
    local output=""

    printf '%s\n' "$contents" \
        > "${temporary_root}/presets/gaming.conf"

    if output="$(
        bash -c '
            set -Eeuo pipefail

            source "$1"

            log_message() {
                printf "%s\n" "$*" >&2
            }

            initialize_option_state

            # Confirm failed parsing does not overwrite existing state.
            option_state[bluetooth]="ON"
            option_state[dots]="OFF"

            if load_preset gaming.conf; then
                printf "Invalid preset was unexpectedly accepted.\n" >&2
                exit 10
            fi

            [[ "${option_state[bluetooth]}" == ON ]] || {
                printf "Existing option state was modified.\n" >&2
                exit 11
            }

            [[ "${option_state[dots]}" == OFF ]] || {
                printf "Dotfiles option state was modified.\n" >&2
                exit 12
            }
        ' _ "${temporary_root}/install.sh" 2>&1
    )"; then
        fail "${description}: invalid preset was accepted."
    fi

    [[ "$output" == *"$expected_message"* ]] ||
        fail "${description}: expected validation message was not reported. Output: ${output}"

    pass "$description"
}

assert_rejected_preset \
    "Unregistered preset options are rejected" \
    "$(cat <<'PRESET'
bluetooth=OFF
unknown_feature=ON
dots=OFF
PRESET
)" \
    "Unsupported preset option: unknown_feature"

assert_rejected_preset \
    "Duplicate preset options are rejected" \
    "$(cat <<'PRESET'
bluetooth=OFF
dots=OFF
dots=ON
PRESET
)" \
    "Duplicate preset option 'dots'"

assert_rejected_preset \
    "Invalid preset syntax is rejected" \
    "$(cat <<'PRESET'
bluetooth=OFF
dots=YES
PRESET
)" \
    "Invalid preset syntax"

# ------------------------------------------------------------
# Dotfiles preset acceptance
# ------------------------------------------------------------

cat > "${temporary_root}/presets/gaming.conf" <<'PRESET'
dots=ON
PRESET

(
    source "${ROOT_DIR}/install.sh"

    log_message() {
        :
    }

    initialize_option_state

    load_preset default.conf >/dev/null ||
        exit 1

    # Use the actual repository preset path, not the temporary fixture.
    if ! load_preset gaming.conf >/dev/null; then
        exit 1
    fi
) || fail "The approved gaming preset failed to load."

# Verify the registered dots option can be enabled by an approved preset.
# Use a temporary repository copy to avoid changing tracked files.
(
    source "${temporary_root}/install.sh"

    log_message() {
        :
    }

    initialize_option_state

    load_preset gaming.conf >/dev/null ||
        exit 1

    [[ "${option_state[dots]}" == ON ]]
) || fail "A valid dots=ON preset was not accepted."

pass "The registered dotfiles feature can be enabled by a preset."

# ------------------------------------------------------------
# Selection dependency validation
# ------------------------------------------------------------

initialize_option_state
options=(dots)

validate_option_dependencies ||
    fail "A valid dotfiles selection failed dependency validation."

pass "Dotfiles selection passes dependency validation."

# ------------------------------------------------------------
# Optional module dispatch
# ------------------------------------------------------------

dispatched_scripts=()

execute_script() {
    local script="${1:-}"

    dispatched_scripts+=("$script")

    # Do not execute the actual installation module.
    return 0
}

run_option_modules dots ||
    fail "The registered dotfiles module could not be dispatched."

assert_equal \
    "1" \
    "${#dispatched_scripts[@]}" \
    "Unexpected number of dotfiles module dispatches."

assert_equal \
    "dotfiles-main.sh" \
    "${dispatched_scripts[0]}" \
    "The dots option dispatched the wrong module."

pass "Dotfiles selection dispatches dotfiles-main.sh without executing it."

# ------------------------------------------------------------
# Installation option dispatch
# ------------------------------------------------------------

dispatched_options=()

run_option_modules() {
    local option="${1:-}"

    dispatched_options+=("$option")
    return 0
}

initialize_option_state
options=(dots)

install_selected_options ||
    fail "Optional installation selection failed."

assert_equal \
    "1" \
    "${#dispatched_options[@]}" \
    "Unexpected number of selected options dispatched."

assert_equal \
    "dots" \
    "${dispatched_options[0]}" \
    "The installer dispatched an unexpected option."

pass "Selected optional features are dispatched in registry order."

# ------------------------------------------------------------
# Completion
# ------------------------------------------------------------

printf '\nAll preset validation tests passed.\n'
