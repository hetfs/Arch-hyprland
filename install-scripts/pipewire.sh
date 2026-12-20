#!/usr/bin/env bash
#
# HETFS Arch-Hyprland Installer
# PipeWire audio configuration
#
# Repository:
#   https://github.com/hetfs/Arch-hyprland
#
# Minimum Bash: 4.4
#
# Responsibilities:
#   - Install the official PipeWire audio packages.
#   - Activate PipeWire user services and sockets.
#   - Verify the requested audio services.
#
# Ownership:
#   - Parent installer owns execution order and orchestration.
#   - Parent installer owns logging and output capture.
#   - Parent installer owns AUR helper selection.
#   - Parent installer owns system update policy.
#   - Parent installer owns final installation summary.
#   - Parent installer owns file-permission policy.
#   - This module does not change the caller's working directory.
#   - This module does not override the caller's umask.
#   - This module does not create log files.
#
# Package provenance note:
#   All packages (pipewire, wireplumber, pipewire-audio,
#   pipewire-alsa, pipewire-pulse, sof-firmware) are in
#   official Arch repositories. Installations use
#   install_package_pacman(), so no AUR helper is required
#   and HETFS_AUR_HELPER does not need to be set.
#
# Sudo note:
#   sudo -v is called in validate_environment(). It fails
#   early if credentials cannot be obtained and primes the
#   timestamp so the first sudo pacman -S call by
#   install_package_pacman() does not prompt mid-pipeline.
#
# User service note:
#   All service operations use `systemctl --user`, which
#   targets the current user's systemd session, not the
#   system session. The module must be invoked from a
#   session where a usable user systemd instance exists
#   (typical for a Hyprland desktop install). If the user
#   session is unavailable, package installation completes
#   but service activation is skipped with a clear error.
#
# PipeWire activation model:
#   pipewire.service and pipewire-pulse.service are
#   socket-activated daemons. The module enables and starts
#   pipewire.socket and pipewire-pulse.socket so the
#   sockets are listening, then explicitly starts
#   pipewire.service. This ensures the daemon is running
#   before the active-state verification regardless of
#   whether any client has connected to the socket yet.
#
#   wireplumber.service is enabled and started directly; it
#   is not socket-activated.
#
#   pipewire.service is not enabled: the unit may be static
#   (no [Install] section), in which case systemctl enable
#   would fail. Starting it is the correct operation for a
#   static or socket-activated unit.
#
# Argument handling:
#   This module accepts no command-line arguments. Any
#   argument causes an exit with code 2 before any other
#   validation, library load, or installation work.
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
#   - A working user systemd session
#
# Usage:
#   bash install-scripts/pipewire.sh
#

set -Eeuo pipefail
IFS=$' \t\n'

# ============================================================
# Argument validation
# ============================================================

if (( $# > 0 )); then
    printf '[ERROR] This script does not accept arguments.\n' >&2
    exit 2
fi

# ============================================================
# Early runtime validation
# ============================================================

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

readonly -a pipewire_packages=(
    pipewire
    wireplumber
    pipewire-audio
    pipewire-alsa
    pipewire-pulse
    sof-firmware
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
            print_error "This module supports Arch Linux only."
            return 1
        fi
    fi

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

    require_not_root || return 1
    require_command pacman || return 1
    require_command sudo || return 1
    require_command systemctl || return 1

    # sudo -v fails early if credentials cannot be obtained
    # and primes the timestamp so the first sudo pacman -S
    # call does not prompt mid-pipeline.
    if ! sudo -v; then
        printf '%s sudo authentication failed.\n' "$ERROR" >&2
        return 1
    fi

    return 0
}

# ============================================================
# Package configuration validation
# ============================================================

validate_pipewire_packages() {
    local package
    local -A seen=()

    for package in "${pipewire_packages[@]}"; do
        if ! validate_package_name "$package"; then
            printf '%s Invalid PipeWire package configuration: %s\n' \
                "$ERROR" "$package" >&2
            return 1
        fi

        if [[ -n "${seen[$package]:-}" ]]; then
            printf '%s Duplicate PipeWire package: %s\n' \
                "$ERROR" "$package" >&2
            return 1
        fi

        seen["$package"]=1
    done

    return 0
}

# ============================================================
# Service verification
# ============================================================

verify_user_unit() {
    local unit="$1"

    if ! systemctl --user is-active --quiet "$unit"; then
        printf '%s Required user unit is not active: %s\n' \
            "$ERROR" "$unit" >&2
        return 1
    fi

    printf '%s Active: %s\n' "$OK" "$unit"
    return 0
}

# ============================================================
# Main
# ============================================================

main() {
    local package
    local package_success=0
    local package_failed=0
    local service_failed=0
    local -a failed_packages=()
    local unit

    validate_environment || return 1
    validate_pipewire_packages || return 1

    # --------------------------------------------------------
    # Package installation
    # --------------------------------------------------------
    #
    # install_package_pacman() prints its own per-package
    # progress and completion messages, and its own failure
    # message with the pacman exit code. This loop adds only
    # the collection heading, the success/failure counters,
    # and the aggregated failure summary.

    printf '\n%s Installing PipeWire packages.\n' "$NOTE"

    for package in "${pipewire_packages[@]}"; do
        printf '\n'

        if install_package_pacman "$package"; then
            package_success=$((package_success + 1))
        else
            package_failed=$((package_failed + 1))
            failed_packages+=("$package")
        fi
    done

    printf '\n'
    printf '%s PipeWire package installation summary:\n' "$NOTE"
    printf '  Successful: %s\n' "$package_success"
    printf '  Failed:     %s\n' "$package_failed"

    if (( package_failed > 0 )); then
        printf '\n%s Failed PipeWire packages:\n' "$ERROR" >&2

        for package in "${failed_packages[@]}"; do
            printf '  - %s\n' "$package" >&2
        done

        printf '\n%s Service activation skipped because package installation failed.\n' \
            "$ERROR" >&2
        return 1
    fi

    # --------------------------------------------------------
    # User systemd session validation
    # --------------------------------------------------------

    printf '\n%s Checking the user systemd session.\n' "$NOTE"

    if ! systemctl --user show-environment >/dev/null 2>&1; then
        printf '%s No usable user systemd session is available.\n' \
            "$ERROR" >&2

        printf '%s PipeWire packages were installed, but services were not activated.\n' \
            "$WARN" >&2

        return 1
    fi

    # --------------------------------------------------------
    # Legacy PulseAudio handling
    # --------------------------------------------------------
    #
    # pipewire-pulse provides PulseAudio compatibility. The
    # package manager handles package conflicts during
    # installation.
    #
    # Do not blindly disable PulseAudio user units:
    #   - They may not exist.
    #   - They may already be disabled.
    #   - They may belong to a different audio configuration.
    #
    # Existing PulseAudio packages or conflicting units
    # should be handled explicitly if package installation
    # or activation fails.

    # --------------------------------------------------------
    # PipeWire service activation
    # --------------------------------------------------------

    printf '\n%s Activating PipeWire user services and sockets.\n' \
        "$NOTE"

    # Enable and start the two sockets and WirePlumber.
    #
    # pipewire.service and pipewire-pulse.service are
    # socket-activated daemons: enabling the socket makes the
    # kernel's socket unit ready to spawn the daemon when a
    # client connects. That is not enough to guarantee the
    # service is running at verification time — the daemon
    # only starts when the first client connects to the
    # socket.
    #
    # Explicitly starting pipewire.service after enabling the
    # socket guarantees the daemon is up before the
    # active-state verification below, regardless of whether
    # any client has connected yet.
    #
    # pipewire.service is started but not enabled: the unit
    # may be static (no [Install] section), in which case
    # `systemctl --user enable pipewire.service` would fail.
    # Starting a static or socket-activated unit is the
    # correct operation.

    if ! systemctl --user enable --now \
        pipewire.socket \
        pipewire-pulse.socket \
        wireplumber.service; then

        printf '%s Failed to enable or start PipeWire user services.\n' \
            "$ERROR" >&2
        return 1
    fi

    if ! systemctl --user start pipewire.service; then
        printf '%s Failed to start pipewire.service.\n' \
            "$ERROR" >&2
        return 1
    fi

    # --------------------------------------------------------
    # Service verification
    # --------------------------------------------------------

    printf '\n%s Verifying PipeWire services.\n' "$NOTE"

    for unit in \
        pipewire.socket \
        pipewire.service \
        pipewire-pulse.socket \
        wireplumber.service; do

        if ! verify_user_unit "$unit"; then
            service_failed=1
        fi
    done

    if (( service_failed != 0 )); then
        printf '%s PipeWire service verification failed.\n' \
            "$ERROR" >&2
        return 1
    fi

    # --------------------------------------------------------
    # Final summary
    # --------------------------------------------------------

    printf '\n'
    printf '%s\n' '============================================================'
    printf '%s\n' 'PipeWire installation summary'
    printf '%s\n' '============================================================'

    printf 'Packages installed or verified: %s\n' "$package_success"
    printf 'Package failures:               %s\n' "$package_failed"
    printf 'Service verification failures:  %s\n' "$service_failed"

    printf '\n%s PipeWire installation and service activation completed successfully.\n' \
        "$OK"

    return 0
}

# ============================================================
# Entry point
# ============================================================

main
