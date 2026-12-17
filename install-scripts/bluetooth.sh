#!/usr/bin/env bash
#
# HETFS Arch-Hyprland Installer
# Bluetooth installation and service configuration
#
# Responsibility:
# - Install Bluetooth packages.
# - Enable bluetooth.service.
# - Start and verify the service when Bluetooth hardware is available.
#
# The parent installer owns:
# - Execution order
# - Logging and output capture
# - User interaction
# - System update policy
#
# Requirements:
# - Bash 4.4+
# - Arch Linux
# - Non-root execution
# - sudo
# - systemctl
# - Global_functions.sh
#

set -Eeuo pipefail
IFS=$' \t\n'

# ============================================================
# Bluetooth Packages
# ============================================================

bluetooth_packages=(
    bluez
    bluez-utils
    blueman
)

# ============================================================
# Script Paths
# ============================================================

SCRIPT_DIR="$(
    cd -- "$(dirname -- "${BASH_SOURCE[0]}")" &&
        pwd -P
)"

GLOBAL_FUNCTIONS="$SCRIPT_DIR/Global_functions.sh"

# ============================================================
# Environment Validation
# ============================================================

validate_environment() {
    if (( BASH_VERSINFO[0] < 4 ||
          (BASH_VERSINFO[0] == 4 && BASH_VERSINFO[1] < 4) )); then
        printf 'ERROR: Bash 4.4 or newer is required.\n' >&2
        return 1
    fi

    if [[ ! -f /etc/arch-release ]]; then
        printf 'ERROR: This installer supports Arch Linux only.\n' >&2
        return 1
    fi

    if [[ ! -f "$GLOBAL_FUNCTIONS" ||
          ! -r "$GLOBAL_FUNCTIONS" ]]; then
        printf 'ERROR: Global_functions.sh is missing or unreadable.\n' >&2
        return 1
    fi

    if ! source "$GLOBAL_FUNCTIONS"; then
        printf 'ERROR: Failed to load Global_functions.sh.\n' >&2
        return 1
    fi

    require_not_root || return 1
    require_command sudo || return 1
    require_command pacman || return 1
    require_command systemctl || return 1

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
            printf 'ERROR: Invalid Bluetooth package: %s\n' \
                "$package" >&2
            return 1
        fi

        if [[ -n "${seen_packages[$package]:-}" ]]; then
            printf 'ERROR: Duplicate Bluetooth package: %s\n' \
                "$package" >&2
            return 1
        fi

        seen_packages["$package"]=1
    done

    return 0
}

# ============================================================
# Package Installation
# ============================================================

install_bluetooth_packages() {
    local package
    local -a failed_packages=()

    printf '\n%s Installing Bluetooth packages...\n' \
        "${NOTE:-INFO:}"

    for package in "${bluetooth_packages[@]}"; do
        printf '\n%s Installing %s...\n' \
            "${INFO:-INFO:}" "$package"

        if ! install_package "$package"; then
            printf '%s Installation failed: %s\n' \
                "${ERROR:-ERROR:}" "$package" >&2

            failed_packages+=("$package")
        fi
    done

    if (( ${#failed_packages[@]} > 0 )); then
        printf '\n%s Bluetooth package installation failed.\n' \
            "${ERROR:-ERROR:}" >&2

        printf '\nFailed packages:\n' >&2

        for package in "${failed_packages[@]}"; do
            printf '  - %s\n' "$package" >&2
        done

        return 1
    fi

    printf '\n%s All Bluetooth packages are installed and verified.\n' \
        "${OK:-SUCCESS:}"

    return 0
}

# ============================================================
# Bluetooth Service Configuration
# ============================================================

configure_bluetooth_service() {
    printf '\n%s Enabling Bluetooth service...\n' \
        "${NOTE:-INFO:}"

    # Enable Bluetooth at system startup.
    if ! sudo systemctl enable bluetooth.service; then
        printf '%s Failed to enable bluetooth.service.\n' \
            "${ERROR:-ERROR:}" >&2
        return 1
    fi

    if ! sudo systemctl is-enabled --quiet bluetooth.service; then
        printf '%s Bluetooth service could not be verified as enabled.\n' \
            "${ERROR:-ERROR:}" >&2
        return 1
    fi

    printf '%s Bluetooth service is enabled at startup.\n' \
        "${OK:-SUCCESS:}"

    # Arch Linux may skip bluetooth.service when no Bluetooth
    # hardware has created /sys/class/bluetooth.
    #
    # Keep the service enabled so it can start when hardware
    # becomes available, but do not report a false installation
    # failure on systems without a detected Bluetooth adapter.

    if [[ ! -d /sys/class/bluetooth ]]; then
        printf '%s No Bluetooth hardware is currently detected.\n' \
            "${WARN:-WARNING:}" >&2

        printf '%s The service is enabled and can start when hardware becomes available.\n' \
            "${INFO:-INFO:}"

        return 0
    fi

    printf '\n%s Starting Bluetooth service...\n' \
        "${NOTE:-INFO:}"

    if ! sudo systemctl start bluetooth.service; then
        printf '%s Failed to start bluetooth.service.\n' \
            "${ERROR:-ERROR:}" >&2
        return 1
    fi

    if ! sudo systemctl is-active --quiet bluetooth.service; then
        printf '%s Bluetooth service is not active after startup.\n' \
            "${ERROR:-ERROR:}" >&2

        printf '%s Inspect the service with: systemctl status bluetooth.service\n' \
            "${INFO:-INFO:}" >&2

        return 1
    fi

    printf '%s Bluetooth service is enabled and active.\n' \
        "${OK:-SUCCESS:}"

    return 0
}

# ============================================================
# Main
# ============================================================

main() {
    printf '\n%s HETFS Bluetooth Setup\n' \
        "${NOTE:-INFO:}"

    validate_environment || return 1
    validate_packages || return 1

    install_bluetooth_packages || return 1
    configure_bluetooth_service || return 1

    printf '\n%s Bluetooth setup completed successfully.\n' \
        "${OK:-SUCCESS:}"

    return 0
}

main "$@"
