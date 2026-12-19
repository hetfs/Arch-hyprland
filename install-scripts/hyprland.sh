#!/usr/bin/env bash
#
# HETFS Arch-Hyprland Installer
# Hyprland package installation
#
# Repository:
#   https://github.com/hetfs/Arch-hyprland
#
# Minimum Bash: 4.4
#
# Responsibilities:
#   - Install the Hyprland compositor.
#   - Install Hyprland ecosystem packages.
#   - Report per-package installation failures.
#
# Ownership:
#   - Parent installer owns execution order.
#   - Parent installer owns logging and output capture.
#   - Parent installer owns user interaction.
#   - Parent installer owns system update policy.
#   - Parent installer owns file-permission policy.
#   - This module does not change the caller's working directory.
#   - This module does not override the caller's umask.
#   - This module does not create log files.
#
# Package provenance note:
#   All packages in this module (hyprland, hypridle, hyprlock)
#   are available in official Arch repositories (extra).
#   Installations use install_package_pacman() from the shared
#   library rather than the AUR helper. No AUR helper
#   (yay/paru) is required and HETFS_AUR_HELPER does not need
#   to be set.
#
# Verification note:
#   install_package_pacman() verifies every successful install
#   via is_installed() before returning zero, and it treats
#   already-installed packages as success. The library's
#   per-package return value is therefore authoritative, and
#   no separate verification loop is needed here.
#   Per-package failures are aggregated per collection and
#   reported at the end of each collection.
#
# Sudo note:
#   sudo -v is called in validate_environment(). It fails
#   early if credentials cannot be obtained and primes the
#   timestamp so the first sudo pacman -S call does not
#   prompt mid-pipeline in the parent installer's tee context.
#
# Dry-run note:
#   This module does not implement a dry-run path. The
#   parent installer must not invoke it in dry-run mode.
#
# Argument handling note:
#   This module accepts no command-line arguments. Any
#   argument causes an exit with code 2 before any other
#   validation, library load, or install work. The check
#   runs immediately after shell options so that the exit
#   code is deterministic regardless of environment state
#   (missing dirname, old shell, root execution, etc.).
#
# Requirements:
#   - Bash 4.4+
#   - Arch Linux
#   - Non-root execution
#   - Global_functions.sh alongside this script
#   - pacman, sudo, dirname, grep
#

set -Eeuo pipefail
IFS=$' \t\n'

# ============================================================
# Argument validation
# ============================================================
#
# This module accepts no command-line arguments. Reject any
# argument before any other check so that exit code 2 is
# deterministic regardless of environment state.
#
# Placed first (before dirname check, Bash version check,
# root check, library load) so that an invocation such as
# `hyprland.sh --dry-run` cannot be misinterpreted as a
# genuine failure by the caller.

if (( $# > 0 )); then
    printf '[ERROR] This script does not accept arguments.\n' >&2
    exit 2
fi

# ============================================================
# Early runtime validation
# ============================================================

# dirname is used below to resolve SCRIPT_DIR before the
# shared library is sourced.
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
# Package definitions
# ============================================================
#
# All packages are available in official Arch repositories.
# install_package_pacman() is used below, so no AUR helper
# is needed.

readonly -a HYPR_PACKAGES=(
    hyprland
)

readonly -a HYPR_ECO_PACKAGES=(
    hypridle
    hyprlock
)

# ============================================================
# Script paths
# ============================================================

readonly SCRIPT_DIR="$(
    cd -- "$(dirname -- "${BASH_SOURCE[0]}")" &&
        pwd -P
)"

readonly GLOBAL_FUNCTIONS="${SCRIPT_DIR}/Global_functions.sh"

# ============================================================
# Output (used only before the shared library is sourced)
# ============================================================
#
# The library provides colorized or plain-tag versions of
# these labels once sourced. This helper is used only in
# early validation paths where the library is unavailable.

print_error() {
    printf '[ERROR] %s\n' "$1" >&2
}

# ============================================================
# Environment validation
# ============================================================

validate_environment() {
    if [[ ! -f /etc/arch-release ]]; then
        # /etc/os-release fallback. grep is checked inline
        # because the shared library is not yet sourced.
        if ! command -v grep >/dev/null 2>&1; then
            print_error "Required command not found: grep"
            return 1
        fi

        if [[ ! -r /etc/os-release ]] ||
           ! grep -Eq '^ID="?arch"?$' /etc/os-release; then
            print_error "This installer supports Arch Linux only."
            return 1
        fi
    fi

    if [[ -L "$GLOBAL_FUNCTIONS" ||
          ! -f "$GLOBAL_FUNCTIONS" ||
          ! -r "$GLOBAL_FUNCTIONS" ]]; then
        print_error "Global_functions.sh is missing, unreadable, or a symlink."
        return 1
    fi

    # shellcheck source=Global_functions.sh
    if ! source "$GLOBAL_FUNCTIONS"; then
        print_error "Failed to load Global_functions.sh."
        return 1
    fi

    require_not_root || return 1
    require_command pacman || return 1
    require_command sudo || return 1

    # sudo -v fails early if credentials cannot be obtained
    # and primes the timestamp so the first sudo pacman -S
    # call does not prompt mid-pipeline.
    if ! sudo -v; then
        print_error "sudo authentication failed."
        return 1
    fi

    return 0
}

# ============================================================
# Package list validation
# ============================================================

validate_packages() {
    local package
    local -A seen=()
    local -a all=(
        "${HYPR_PACKAGES[@]}"
        "${HYPR_ECO_PACKAGES[@]}"
    )

    if (( ${#all[@]} == 0 )); then
        printf '%s No Hyprland packages were defined.\n' \
            "$ERROR" >&2
        return 1
    fi

    for package in "${all[@]}"; do
        if ! validate_package_name "$package"; then
            printf '%s Invalid package name: %s\n' \
                "$ERROR" "$package" >&2
            return 1
        fi

        if [[ -n "${seen[$package]:-}" ]]; then
            printf '%s Duplicate package entry: %s\n' \
                "$ERROR" "$package" >&2
            return 1
        fi

        seen["$package"]=1
    done

    return 0
}

# ============================================================
# Package installation
# ============================================================
#
# install_package_pacman() prints its own per-package
# progress and completion messages:
#
#   [NOTE] Installing package or group: <name> ...
#   [OK] Installed and verified: <name>
#
# Already-installed packages produce:
#
#   [INFO] Package or group <name> is already installed. Skipping.
#
# A package whose install or verification failed returns
# non-zero and produces its own [ERROR] line before this
# function aggregates the failure.
#
# This function adds only the collection heading, per-package
# separation, and per-collection failure summary.

install_package_collection() {
    local collection_name="$1"
    shift

    local package
    local -a failed=()

    printf '\n%s Installing %s...\n' "$NOTE" "$collection_name"

    for package in "$@"; do
        printf '\n'

        if ! install_package_pacman "$package"; then
            failed+=("$package")
        fi
    done

    if (( ${#failed[@]} > 0 )); then
        printf '\n%s Failed packages in %s:\n' \
            "$ERROR" "$collection_name" >&2

        for package in "${failed[@]}"; do
            printf '  - %s\n' "$package" >&2
        done

        return 1
    fi

    return 0
}

# ============================================================
# Main
# ============================================================

main() {
    local failed=0

    # The library is sourced inside validate_environment(),
    # so the header banner uses plain text until then.
    printf '\n[NOTE] HETFS Hyprland Installation\n'

    validate_environment || return 1
    validate_packages || return 1

    if ! install_package_collection "Hyprland compositor" \
        "${HYPR_PACKAGES[@]}"; then

        failed=1
    fi

    if ! install_package_collection "Hyprland ecosystem packages" \
        "${HYPR_ECO_PACKAGES[@]}"; then

        failed=1
    fi

    if (( failed != 0 )); then
        printf '\n%s Hyprland installation completed with failures.\n' \
            "$ERROR" >&2
        printf '%s See the per-collection failure lists above for details.\n' \
            "$INFO" >&2
        return 1
    fi

    printf '\n%s All %d Hyprland packages are installed and verified.\n' \
        "$OK" "$(( ${#HYPR_PACKAGES[@]} + ${#HYPR_ECO_PACKAGES[@]} ))"

    return 0
}

# ============================================================
# Entry point
# ============================================================

main
