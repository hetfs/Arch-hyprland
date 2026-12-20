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

set -Eeuo pipefail

readonly ROOT_DIR="$(
    cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." &&
        pwd -P
)"

# ------------------------------------------------------------
# Test lifecycle
# ------------------------------------------------------------

temporary_root=""

cleanup() {
    if [[ -n "$temporary_root" && -d "$temporary_root" ]]; then
        rm -rf -- "$temporary_root"
    fi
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
    local function_name="$1"

    declare -F "$function_name" >/dev/null ||
        fail "Required installer function '${function_name}' is missing."
}

assert_unavailable() {
    local option="$1"

    if option_scripts_available "$option"; then
        fail "Expected option '${option}' to be unavailable."
    fi
}

# ------------------------------------------------------------
# Load installer functions
# ------------------------------------------------------------

# install.sh must expose its functions without executing main().
# shellcheck source=../install.sh
source "${ROOT_DIR}/install.sh"

# The test runner controls its own traps and logging.
trap - ERR
trap - EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

log_message() {
    :
}

# Confirm the installer exposes the functions this suite exercises.
for function_name in \
    initialize_option_state \
    option_scripts_available \
    load_preset \
    validate_selected_options \
    run_option_modules \
    install_selected_options; do
    assert_function "$function_name"
done

pass "Installer functions can be loaded without running the installer."

# ------------------------------------------------------------
# Default state
# ------------------------------------------------------------

initialize_option_state

for option in "${OPTION_KEYS[@]}"; do
    [[ "${option_state[$option]}" == OFF ]] ||
        fail "Option '${option}' must default to OFF."
done

pass "All optional features default to OFF."

# ------------------------------------------------------------
# Dotfiles integration boundary
# ------------------------------------------------------------

[[ -z "${OPTION_SCRIPTS[dots]:-}" ]] ||
    fail "The unavailable dots feature must not reference an installer module."

assert_unavailable dots

pass "Dotfiles integration is not registered as an executable module."

# ------------------------------------------------------------
# Approved preset validation
# ------------------------------------------------------------

for preset in default.conf minimal.conf gaming.conf; do
    initialize_option_state

    load_preset "$preset" ||
        fail "Approved preset '${preset}' failed validation."

    [[ "${option_state[dots]}" == OFF ]] ||
        fail "Preset '${preset}' must explicitly disable dotfiles."

    for option in "${OPTION_KEYS[@]}"; do
        if [[ "${option_state[$option]}" == ON ]]; then
            option_scripts_available "$option" ||
                fail "Preset '${preset}' enables unavailable option '${option}'."
        fi
    done

    pass "Preset '${preset}' loads with valid options."
done

# ------------------------------------------------------------
# Preset rejection for unavailable features
# ------------------------------------------------------------

temporary_root="$(mktemp -d "${TMPDIR:-/tmp}/hetfs-preset-tests.XXXXXXXX")"

mkdir -p -- \
    "${temporary_root}/presets" \
    "${temporary_root}/install-scripts"

cp -- "${ROOT_DIR}/install.sh" "${temporary_root}/install.sh"

cp -- \
    "${ROOT_DIR}/presets/gaming.conf" \
    "${temporary_root}/presets/gaming.conf"

cp -a -- \
    "${ROOT_DIR}/install-scripts/." \
    "${temporary_root}/install-scripts/"

# Simulate a preset attempting to enable the unavailable dots feature.
sed -i 's/^dots=OFF$/dots=ON/' \
    "${temporary_root}/presets/gaming.conf"

[[ "$(grep -c '^dots=ON$' "${temporary_root}/presets/gaming.conf")" == 1 ]] ||
    fail "Unable to prepare the unavailable-feature test fixture."

if preset_output="$(
    bash -c '
        set -Eeuo pipefail

        source "$1"

        trap - ERR EXIT INT TERM

        log_message() {
            printf "%s\n" "$*" >&2
        }

        initialize_option_state

        if load_preset gaming.conf; then
            printf "Preset unexpectedly accepted.\n" >&2
            exit 10
        fi

        [[ "${option_state[dots]}" == OFF ]] || {
            printf "Failed preset partially modified option state.\n" >&2
            exit 11
        }
    ' _ "${temporary_root}/install.sh" 2>&1
)"; then
    fail "Preset validation accepted dots=ON."
fi

[[ "$preset_output" == *"Preset enables unavailable option 'dots'"* ]] ||
    fail "Preset rejection did not report the unavailable dots option."

pass "Presets reject unavailable features without partially applying state."

# ------------------------------------------------------------
# Selection validation boundary
# ------------------------------------------------------------

initialize_option_state
options=(dots)

if validate_selected_options; then
    fail "Unavailable features passed selection validation."
fi

pass "Unavailable features cannot pass selection validation."

# ------------------------------------------------------------
# Module execution boundary
# ------------------------------------------------------------

# If execution is reached, fail immediately. No real module is run.
execute_script() {
    fail "An unavailable module reached execute_script()."
}

if run_option_modules dots; then
    fail "Unavailable dotfiles module entered execution."
fi

pass "Unavailable modules cannot enter module execution."

# ------------------------------------------------------------
# Installation boundary
# ------------------------------------------------------------

if install_selected_options; then
    fail "Installer accepted an unavailable selected feature."
fi

pass "Optional-feature installation rejects unavailable selections."

# ------------------------------------------------------------
# Completion
# ------------------------------------------------------------

printf '\nAll preset validation tests passed.\n'
