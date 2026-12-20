#!/usr/bin/env bash
#
# HETFS Arch-Hyprland
# Preset validation regression tests
#
# Run:
#   bash tests/test-preset-validation.sh
#

set -Eeuo pipefail

readonly ROOT_DIR="$(
    cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." &&
        pwd -P
)"

# Load installer functions without executing the installer.
# shellcheck source=../install.sh
source "${ROOT_DIR}/install.sh"

# Remove installer traps so the test runner controls its own lifecycle.
trap - ERR EXIT INT TERM

log_message() {
    :
}

fail() {
    printf '[FAIL] %s\n' "$1" >&2
    exit 1
}

pass() {
    printf '[PASS] %s\n' "$1"
}

assert_unavailable() {
    local option="$1"

    if option_scripts_available "$option"; then
        fail "Expected option '${option}' to be unavailable."
    fi
}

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
# Approved preset validation
# ------------------------------------------------------------

for preset in default.conf minimal.conf gaming.conf; do
    initialize_option_state

    load_preset "$preset" ||
        fail "Approved preset '${preset}' failed validation."

    [[ "${option_state[dots]}" == OFF ]] ||
        fail "Preset '${preset}' must explicitly disable dotfiles."

    pass "Preset '${preset}' loads with dotfiles disabled."
done

# ------------------------------------------------------------
# Dotfiles module availability
# ------------------------------------------------------------

assert_unavailable dots
pass "Dotfiles integration is not advertised as executable."

# ------------------------------------------------------------
# Preset rejection for unavailable features
# ------------------------------------------------------------

temporary_root="$(mktemp -d)"
trap 'rm -rf -- "$temporary_root"' EXIT

mkdir -p -- "${temporary_root}/presets"

cp -- "${ROOT_DIR}/install.sh" "${temporary_root}/install.sh"
cp -- "${ROOT_DIR}/presets/gaming.conf" \
    "${temporary_root}/presets/gaming.conf"
cp -a -- "${ROOT_DIR}/install-scripts" \
    "${temporary_root}/install-scripts"

# Simulate a preset attempting to enable the unavailable feature.
sed -i 's/^dots=OFF$/dots=ON/' \
    "${temporary_root}/presets/gaming.conf"

if ! grep -q '^dots=ON$' \
    "${temporary_root}/presets/gaming.conf"; then
    fail "Unable to prepare the unavailable-feature test fixture."
fi

preset_output="$(
    bash -c '
        source "$1"
        trap - ERR EXIT INT TERM

        initialize_option_state

        if load_preset gaming.conf; then
            printf "Preset unexpectedly accepted.\n" >&2
            exit 1
        fi

        [[ "${option_state[dots]}" == OFF ]]
    ' _ "${temporary_root}/install.sh" 2>&1
)" || fail "Preset validation did not reject dots=ON."

[[ "$preset_output" == *"Preset enables unavailable option 'dots'"* ]] ||
    fail "Preset rejection did not report the unavailable dots option."

pass "Presets cannot enable unavailable features."

# ------------------------------------------------------------
# Selection and execution boundary
# ------------------------------------------------------------

initialize_option_state
options=(dots)

if validate_selected_options; then
    fail "Unavailable features passed selection validation."
fi

pass "Unavailable features cannot pass selection validation."

if run_option_modules dots; then
    fail "Unavailable dotfiles module entered execution."
fi

pass "Unavailable modules cannot enter module execution."

if install_selected_options; then
    fail "Installer accepted an unavailable selected feature."
fi

pass "Optional-feature installation rejects unavailable selections."

# ------------------------------------------------------------
# Completion
# ------------------------------------------------------------

printf '\nAll preset validation tests passed.\n'
