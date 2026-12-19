#!/usr/bin/env bash
#
# HETFS Arch-Hyprland Installer
# Final installation verification
#
# Repository:
#   https://github.com/hetfs/Arch-hyprland
#
# Minimum Bash: 4.4
#
# Responsibilities:
#   - Verify essential Arch packages.
#   - Verify required local executables.
#   - Report all missing dependencies.
#   - Return a nonzero status when verification fails.
#
# Ownership:
#   - Parent installer owns logging and output capture.
#   - This module does not create log files.
#   - This module does not install or remove packages.
#   - This module does not perform system upgrades.
#   - This module does not modify the caller's umask.
#
# Exit codes:
#   0  All verification checks passed.
#   1  One or more verification checks failed, or a required
#      prerequisite (library, platform, command) was missing.
#
# Contract:
#   - Progress output is always printed, including when stdout
#     is a pipe (the parent installer captures output via
#     `bash script 2>&1 | tee -a "$LOG"`).
#   - The module is read-only: it queries local state and never
#     mutates the system.
#

set -Eeuo pipefail
IFS=$' \t\n'

# ============================================================
# Essential packages
# ============================================================

readonly -a packages=(
    cliphist
    imagemagick
    kvantum
    neovim
    rofi-wayland
    swaync
    swww
    wallust
    waybar
    wezterm
    wl-clipboard
    wlogout
    hypridle
    hyprlock
    hyprland
)

# Local executables expected in /usr/local/bin.
#
# Add executable names only, not paths.
#
# Example:
#   readonly -a local_executables=(
#       my-custom-command
#       another-tool
#   )

readonly -a local_executables=()

readonly LOCAL_BIN_DIR="/usr/local/bin"

# ============================================================
# Global reporting state
# ============================================================
#
# Declared at top level so that report_results() always sees
# defined arrays under set -u, even if a verification function
# returns early. The verification functions reset these at
# their entry so repeated calls in the same shell session
# start from a clean state.

missing_packages=()
missing_executables=()

# ============================================================
# Early runtime validation
# ============================================================

# dirname is used below to resolve SCRIPT_DIR before the
# shared library is sourced. Check it with command -v here,
# because library helpers are not available yet.
if ! command -v dirname >/dev/null 2>&1; then
    printf '%s\n' \
        "[ERROR] Required command not found: dirname" >&2
    exit 1
fi

# ============================================================
# Script paths
# ============================================================

readonly SCRIPT_DIR="$(
    cd -- "$(dirname -- "${BASH_SOURCE[0]}")" &&
        pwd -P
)"

readonly GLOBAL_FUNCTIONS="${SCRIPT_DIR}/Global_functions.sh"

# ============================================================
# Preflight validation
# ============================================================

check_bash_version() {
    if (( BASH_VERSINFO[0] < 4 ||
          (BASH_VERSINFO[0] == 4 && BASH_VERSINFO[1] < 4) )); then
        printf '%s\n' \
            "[ERROR] Bash 4.4 or newer is required." >&2
        return 1
    fi
}

check_arch_linux() {
    if [[ ! -f /etc/arch-release ]]; then
        # /etc/os-release fallback handles environments where
        # the release marker file is absent but the distribution
        # identity is still clear. grep is checked inline because
        # this function may run before the shared library is
        # loaded; library helpers are not available yet.
        if ! command -v grep >/dev/null 2>&1; then
            printf '%s\n' \
                "[ERROR] Required command not found: grep" >&2
            return 1
        fi

        if [[ ! -r /etc/os-release ]] ||
           ! grep -Eq '^ID="?arch"?$' /etc/os-release; then
            printf '%s\n' \
                "[ERROR] This verification module requires Arch Linux." >&2
            return 1
        fi
    fi
}

load_global_functions() {
    if [[ -L "$GLOBAL_FUNCTIONS" ||
          ! -f "$GLOBAL_FUNCTIONS" ||
          ! -r "$GLOBAL_FUNCTIONS" ]]; then
        printf '%s\n' \
            "[ERROR] Global_functions.sh is missing, unreadable, or a symbolic link." >&2
        return 1
    fi

    # shellcheck source=Global_functions.sh
    if ! source "$GLOBAL_FUNCTIONS"; then
        printf '%s\n' \
            "[ERROR] Failed to load Global_functions.sh." >&2
        return 1
    fi
}

check_requirements() {
    require_not_root || return 1
    require_command pacman || return 1
}

# ============================================================
# Definition validation
# ============================================================

validate_package_list() {
    local package
    local previous
    local -a seen_packages=()

    for package in "${packages[@]}"; do
        if ! validate_package_name "$package"; then
            printf '%s\n' \
                "${ERROR} Invalid package definition: ${package}" >&2
            return 1
        fi

        for previous in "${seen_packages[@]}"; do
            if [[ "$package" == "$previous" ]]; then
                printf '%s\n' \
                    "${ERROR} Duplicate package definition: ${package}" >&2
                return 1
            fi
        done

        seen_packages+=("$package")
    done

    return 0
}

validate_local_executable_list() {
    local executable
    local previous
    local -a seen_executables=()

    for executable in "${local_executables[@]}"; do
        if [[ ! "$executable" =~ ^[A-Za-z0-9][A-Za-z0-9._+-]*$ ]]; then
            printf '%s\n' \
                "${ERROR} Invalid local executable name: ${executable}" >&2
            return 1
        fi

        for previous in "${seen_executables[@]}"; do
            if [[ "$executable" == "$previous" ]]; then
                printf '%s\n' \
                    "${ERROR} Duplicate local executable definition: ${executable}" >&2
                return 1
            fi
        done

        seen_executables+=("$executable")
    done

    return 0
}

# ============================================================
# Package verification
# ============================================================

verify_packages() {
    local package
    local installed_count=0
    local missing_count=0

    # Reset the top-level tracking array so repeated calls in
    # the same shell session start clean.
    missing_packages=()

    printf '\n%s\n' \
        "${NOTE} Checking essential Arch packages..."

    for package in "${packages[@]}"; do
        if is_package_installed "$package"; then
            printf '%s Package installed: %s\n' \
                "$OK" "$package"

            (( installed_count += 1 ))
        else
            printf '%s Package missing: %s\n' \
                "$WARN" "$package"

            missing_packages+=("$package")
            (( missing_count += 1 ))
        fi
    done

    printf '\n%s\n' \
        "Package verification: ${installed_count}/${#packages[@]} installed."

    if (( missing_count > 0 )); then
        printf '%s\n' \
            "${WARN} Missing packages: ${missing_count}"
    fi
}

# ============================================================
# Local executable verification
# ============================================================

verify_local_executables() {
    local executable
    local executable_path
    local verified_count=0
    local missing_count=0

    # Reset before the early return so report_results() always
    # sees a defined array under set -u.
    missing_executables=()

    if (( ${#local_executables[@]} == 0 )); then
        printf '\n%s\n' \
            "${INFO} No additional local executables configured."

        return 0
    fi

    printf '\n%s\n' \
        "${NOTE} Checking local executables in ${LOCAL_BIN_DIR}..."

    for executable in "${local_executables[@]}"; do
        executable_path="${LOCAL_BIN_DIR}/${executable}"

        if [[ -x "$executable_path" && ! -d "$executable_path" ]]; then
            printf '%s Local executable verified: %s\n' \
                "$OK" "$executable"

            (( verified_count += 1 ))
        else
            printf '%s Local executable missing or not executable: %s\n' \
                "$WARN" "$executable"

            missing_executables+=("$executable")
            (( missing_count += 1 ))
        fi
    done

    printf '\n%s\n' \
        "Local executable verification: ${verified_count}/${#local_executables[@]} verified."

    if (( missing_count > 0 )); then
        printf '%s\n' \
            "${WARN} Missing local executables: ${missing_count}"
    fi
}

# ============================================================
# Final report
# ============================================================

report_results() {
    local package
    local executable
    local total_missing

    total_missing=$(( ${#missing_packages[@]} + ${#missing_executables[@]} ))

    printf '\n%s\n' \
        "============================================================"
    printf '%s\n' \
        "HETFS Arch-Hyprland: Final Verification"
    printf '%s\n' \
        "============================================================"

    printf 'Essential packages: %s\n' \
        "${#packages[@]}"

    printf 'Missing packages: %s\n' \
        "${#missing_packages[@]}"

    printf 'Required local executables: %s\n' \
        "${#local_executables[@]}"

    printf 'Missing local executables: %s\n' \
        "${#missing_executables[@]}"

    printf 'Total missing dependencies: %s\n' \
        "$total_missing"

    if (( total_missing == 0 )); then
        printf '\n%s\n' \
            "${OK} All essential installation checks passed."

        return 0
    fi

    printf '\n%s\n' \
        "${ERROR} Final verification failed."

    if (( ${#missing_packages[@]} > 0 )); then
        printf '\n%s\n' \
            "Missing Arch packages:"

        for package in "${missing_packages[@]}"; do
            printf '  - %s\n' "$package"
        done
    fi

    if (( ${#missing_executables[@]} > 0 )); then
        printf '\n%s\n' \
            "Missing local executables:"

        for executable in "${missing_executables[@]}"; do
            printf '  - %s\n' "$executable"
        done
    fi

    printf '\n%s\n' \
        "${NOTE} Review the installer output and resolve the missing dependencies."

    return 1
}

# ============================================================
# Main
# ============================================================

main() {
    check_bash_version
    check_arch_linux
    load_global_functions
    check_requirements

    validate_package_list
    validate_local_executable_list

    verify_packages
    verify_local_executables

    report_results
}

# ============================================================
# Entrypoint
# ============================================================

main "$@"
