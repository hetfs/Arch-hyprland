#!/usr/bin/env bash
#
# HETFS Arch-Hyprland Installer
# Bluetooth installation and service configuration
#
# Repository:
#   https://github.com/hetfs/Arch-hyprland
#
# Minimum Bash: 4.4
#
# Responsibilities:
#   - Install Bluetooth packages.
#   - Enable bluetooth.service.
#   - Start and verify the service when Bluetooth hardware is available.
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
#   All packages in the Bluetooth collection (bluez, bluez-utils,
#   blueman) are available in official Arch repositories.
#   Installations use install_package_pacman() from the shared
#   library rather than the AUR helper. This is deliberate:
#   the module does not need an AUR helper and does not require
#   HETFS_AUR_HELPER to be set.
#
# Hardware detection note:
#   The service is enabled unconditionally so it will start
#   when hardware becomes available. The module only attempts
#   to start and verify the service when a Bluetooth adapter
#   device (/sys/class/bluetooth/hci*) is present.
#
#   This remains a sysfs-based heuristic. An adapter whose
#   driver has not initialized will not be detected. If an
#   adapter exists but the sysfs entry is absent, the service
#   will be left enabled but not started by this module; the
#   user can start it manually with
#   `sudo systemctl start bluetooth.service`.
#
# Argument handling note:
#   This module accepts no command-line arguments. Any
#   argument causes an exit with code 2 before any
#   environment validation, library load, or install work.
#
# Idempotency note:
#   systemctl enable and systemctl start on an already
#   configured or already active unit return zero. Repeated
#   runs of this module do not produce spurious failures.
#
# Sudo note:
#   sudo -v is called in validate_environment() and again
#   before systemctl enable. The second refresh ensures
#   configure_bluetooth_service() does not prompt in piped
#   execution if the installation loop performed no
#   privileged operations because all packages were
#   already installed.
#
# Dry-run note:
#   This module does not implement a dry-run path. The
#   parent installer must not invoke it in dry-run mode.
#
# Requirements:
#   - Bash 4.4+
#   - Arch Linux
#   - Non-root execution
#   - Global_functions.sh alongside this script
#   - pacman, sudo, systemctl, dirname, grep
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
# Bluetooth Packages
# ============================================================

readonly -a bluetooth_packages=(
    bluez
    bluez-utils
    blueman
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
    require_command systemctl || return 1

    # sudo -v fails early if credentials cannot be obtained
    # and primes the timestamp so that the first privileged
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
    local -A seen_packages=()

    for package in "${bluetooth_packages[@]}"; do
        if ! validate_package_name "$package"; then
            printf '%s Invalid Bluetooth package: %s\n' \
                "$ERROR" "$package" >&2
            return 1
        fi

        if [[ -n "${seen_packages[$package]:-}" ]]; then
            printf '%s Duplicate Bluetooth package: %s\n' \
                "$ERROR" "$package" >&2
            return 1
        fi

        seen_packages["$package"]=1
    done

    return 0
}

# ============================================================
# Package Installation
# ============================================================
#
# The library's install_package_pacman() prints its own
# per-package progress and completion messages:
#
#   [NOTE] Installing package or group: <name> ...
#   [OK] Installed and verified: <name>
#
# This function adds only the collection heading and
# failure reporting. A skipped (already installed) package
# produces [INFO] Package or group <name> is already
# installed. Skipping., which the library also owns.

install_bluetooth_packages() {
    local package
    local -a failed_packages=()

    printf '\n%s Installing Bluetooth packages...\n' \
        "$NOTE"

    for package in "${bluetooth_packages[@]}"; do
        printf '\n'

        if ! install_package_pacman "$package"; then
            printf '%s Installation failed: %s\n' \
                "$ERROR" "$package" >&2

            failed_packages+=("$package")
        fi
    done

    if (( ${#failed_packages[@]} > 0 )); then
        printf '\n%s Bluetooth package installation failed.\n' \
            "$ERROR" >&2

        printf '\nFailed packages:\n' >&2

        for package in "${failed_packages[@]}"; do
            printf '  - %s\n' "$package" >&2
        done

        return 1
    fi

    printf '\n%s All Bluetooth packages are installed.\n' \
        "$OK"

    return 0
}

# ============================================================
# Hardware Detection
# ============================================================
#
# Detect a Bluetooth adapter device entry in sysfs. The
# glob /sys/class/bluetooth/hci* expands to the literal
# pattern when no matches exist; the -e check on that
# literal returns false, which correctly reports "no
# adapter". When adapters exist, each is checked with -e.
#
# This is a sysfs heuristic. An adapter whose driver has
# not yet initialized will not be visible here. That case
# is treated as "no adapter", and the service is left
# enabled but not started.

has_bluetooth_adapter() {
    local adapter

    for adapter in /sys/class/bluetooth/hci*; do
        if [[ -e "$adapter" ]]; then
            return 0
        fi
    done

    return 1
}

# ============================================================
# Bluetooth Service Configuration
# ============================================================

configure_bluetooth_service() {
    printf '\n%s Enabling Bluetooth service...\n' \
        "$NOTE"

    # Refresh sudo credentials before the privileged service
    # operations. If the installation loop performed no
    # privileged operations because all packages were
    # already installed, no sudo call has happened since
    # validate_environment() and the timestamp may have
    # expired.
    if ! sudo -v; then
        printf '%s sudo authentication failed.\n' \
            "$ERROR" >&2
        return 1
    fi

    # Enable Bluetooth at system startup.
    if ! sudo systemctl enable bluetooth.service; then
        printf '%s Failed to enable bluetooth.service.\n' \
            "$ERROR" >&2
        return 1
    fi

    # is-enabled reads unit files that are normally
    # world-readable. sudo is unnecessary for the query and
    # would only risk a mid-pipeline prompt if the sudo
    # timestamp expired between enable and verify.
    if ! systemctl is-enabled --quiet bluetooth.service; then
        printf '%s Bluetooth service could not be verified as enabled.\n' \
            "$ERROR" >&2
        return 1
    fi

    printf '%s Bluetooth service is enabled at startup.\n' \
        "$OK"

    # Arch Linux may skip starting bluetooth.service when no
    # Bluetooth adapter is present. Keep the service enabled
    # so it can start when an adapter is attached, but do not
    # report a false installation failure on systems without
    # a detected adapter.

    if ! has_bluetooth_adapter; then
        printf '%s No Bluetooth adapter is currently detected.\n' \
            "$WARN" >&2

        printf '%s The service is enabled and will start when an adapter becomes available.\n' \
            "$INFO"

        return 0
    fi

    printf '\n%s Starting Bluetooth service...\n' \
        "$NOTE"

    if ! sudo systemctl start bluetooth.service; then
        printf '%s Failed to start bluetooth.service.\n' \
            "$ERROR" >&2
        return 1
    fi

    if ! systemctl is-active --quiet bluetooth.service; then
        printf '%s Bluetooth service is not active after startup.\n' \
            "$ERROR" >&2

        printf '%s Inspect the service with: systemctl status bluetooth.service\n' \
            "$INFO" >&2

        return 1
    fi

    printf '%s Bluetooth service is enabled and active.\n' \
        "$OK"

    return 0
}

# ============================================================
# Main
# ============================================================

main() {
    # The library is sourced inside validate_environment(),
    # so the header banner uses plain text until then.
    printf '\n[NOTE] HETFS Bluetooth Setup\n'

    validate_environment || return 1
    validate_packages || return 1

    install_bluetooth_packages || return 1
    configure_bluetooth_service || return 1

    printf '\n%s Bluetooth setup completed successfully.\n' \
        "$OK"

    return 0
}

# ============================================================
# Argument handling
# ============================================================
#
# This module accepts no command-line arguments. Reject any
# argument before main runs so that accidental invocations
# such as `bluetooth.sh --dry-run` cannot silently perform
# installation work.

if (( $# > 0 )); then
    printf '[ERROR] This script does not accept arguments.\n' >&2
    exit 2
fi

# ============================================================
# Entrypoint
# ============================================================

main
