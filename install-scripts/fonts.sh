#!/usr/bin/env bash
#
# HETFS Arch-Hyprland Installer
# Font installation
#
# Repository:
#   https://github.com/hetfs/Arch-hyprland
#
# Minimum Bash: 4.4
#
# Responsibilities:
#   - Install the required fonts for the HETFS desktop configuration.
#   - Install Nerd Font variants for terminal and developer-tool glyphs.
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
#   Font packages are installed via install_package(), which
#   invokes the selected AUR helper. Both yay and paru resolve
#   official-repository packages as well as AUR packages with
#   -S. At least one package in the collection
#   (ttf-victor-mono) may be AUR-only, so the AUR helper is
#   used for the entire collection. This module does not
#   guarantee that any individual package originates from
#   either source. The AUR helper is validated early so that
#   a missing helper fails once, before any install attempt.
#
# Verification note:
#   install_package() verifies every successful install via
#   is_package_installed() before returning zero, and it
#   accepts already-installed packages as success. The
#   library's per-package return value is therefore
#   authoritative, and no separate verification loop is
#   needed here. Per-package failures are aggregated and
#   reported at the end of the collection.
#
# Sudo note:
#   sudo -v is called in validate_environment(). The AUR
#   helper uses sudo internally; the early refresh covers
#   the first prompt so it does not appear mid-pipeline.
#
# Dry-run note:
#   This module does not implement a dry-run path. The
#   parent installer must not invoke it in dry-run mode.
#
# Argument handling note:
#   This module accepts no command-line arguments. Any
#   argument causes an exit with code 2 before any
#   environment validation, library load, or install work.
#
# Requirements:
#   - Bash 4.4+
#   - Arch Linux
#   - Non-root execution
#   - Global_functions.sh alongside this script
#   - pacman, sudo, dirname, grep
#   - A supported AUR helper (yay or paru), or HETFS_AUR_HELPER
#

set -Eeuo pipefail
IFS=$' \t\n'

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
# Font Packages
# ============================================================

readonly -a fonts=(
    # --------------------------------------------------------
    # Existing fonts
    # --------------------------------------------------------

    adobe-source-code-pro-fonts
    noto-fonts-emoji
    otf-font-awesome
    ttf-droid
    ttf-fira-code
    ttf-fantasque-nerd
    ttf-jetbrains-mono
    ttf-jetbrains-mono-nerd
    ttf-victor-mono
    noto-fonts
    ttf-hack-nerd
    ttf-firacode-nerd
    otf-codenewroman-nerd
    ttf-meslo-nerd
)

# ============================================================
# Script Paths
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
# Environment Validation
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
    require_command sudo || return 1
    require_command pacman || return 1

    # Validate that a supported AUR helper is available.
    # install_package() uses the AUR helper; without one,
    # every package in the collection would fail. Fail once,
    # early, instead of iterating the full list.
    if ! aur_helper_cmd >/dev/null; then
        print_error "A supported AUR helper (yay or paru) is required."
        return 1
    fi

    # sudo -v fails early if credentials cannot be obtained
    # and primes the timestamp so the first privileged
    # operation does not prompt mid-pipeline.
    if ! sudo -v; then
        print_error "sudo authentication failed."
        return 1
    fi

    return 0
}

# ============================================================
# Package Validation
# ============================================================

validate_packages() {
    local package
    local -A seen=()

    for package in "${fonts[@]}"; do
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
# Font Installation
# ============================================================
#
# The library's install_package() prints its own per-package
# progress and completion messages:
#
#   [NOTE] Installing AUR package via <helper>: <name> ...
#   [OK] Installed and verified: <name>
#
# Already-installed packages produce:
#
#   [INFO] Package <name> is already installed. Skipping.
#
# A package whose install or verification failed returns
# non-zero and produces its own [ERROR] line before this
# function aggregates the failure. This function adds only
# the collection heading, per-package separation, and the
# final aggregated report.

install_fonts() {
    local package
    local -a failed_packages=()

    printf '\n%s Installing required fonts...\n' "$NOTE"

    for package in "${fonts[@]}"; do
        printf '\n'

        if ! install_package "$package"; then
            failed_packages+=("$package")
        fi
    done

    if (( ${#failed_packages[@]} > 0 )); then
        printf '\n%s Font installation completed with failures.\n' \
            "$ERROR" >&2

        printf '\nFailed packages:\n' >&2

        for package in "${failed_packages[@]}"; do
            printf '  - %s\n' "$package" >&2
        done

        return 1
    fi

    printf '\n%s All %d font packages are installed and verified.\n' \
        "$OK" "${#fonts[@]}"

    return 0
}

# ============================================================
# Main
# ============================================================

main() {
    # The library is sourced inside validate_environment(),
    # so the header banner uses plain text until then.
    printf '\n[NOTE] HETFS Font Installation\n'

    validate_environment || return 1
    validate_packages || return 1
    install_fonts || return 1

    return 0
}

# ============================================================
# Argument handling
# ============================================================
#
# This module accepts no command-line arguments. Reject any
# argument before main runs so that accidental invocations
# such as `fonts.sh --dry-run` cannot silently perform
# installation work.

if (( $# > 0 )); then
    printf '[ERROR] This script does not accept arguments.\n' >&2
    exit 2
fi

# ============================================================
# Entrypoint
# ============================================================

main
