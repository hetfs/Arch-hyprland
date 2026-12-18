#!/usr/bin/env bash
#
# HETFS Arch-Hyprland Installer
# ASUS ROG laptop support
#
# Repository: https://github.com/hetfs/Arch-hyprland
# Upstream:   https://github.com/OpenGamingCollective/asusctl
# Minimum Bash: 4.4
#
# Responsibilities:
# - Install ASUS ROG management utilities.
# - Install the ROG Control Center graphical interface.
# - Verify installed packages and executables.
# - Detect potential power-profile daemon conflicts.
#
# Ownership:
# - The parent installer owns orchestration and logging.
# - Global_functions.sh owns package installation.
# - This script does not configure pacman repositories.
# - This script does not enable asusd manually.
# - This script does not enable power-profiles-daemon.
# - This script does not perform system upgrades.
#
# Requirements:
# - Arch Linux or an Arch-based distribution.
# - Bash 4.4+
# - OGC pacman repository configured and synchronized.
# - sudo
# - pacman
# - systemctl
#
# Usage:
#   ./rog.sh
#   ./rog.sh --help

set -Eeuo pipefail

# ============================================================
# Constants
# ============================================================

readonly SCRIPT_NAME="${0##*/}"

readonly SCRIPT_DIR="$(
    cd -- "$(dirname -- "${BASH_SOURCE[0]}")" &&
        pwd -P
)"

readonly GLOBAL_FUNCTIONS="${SCRIPT_DIR}/Global_functions.sh"

readonly -a REQUIRED_PACKAGES=(
    asusctl
    rog-control-center
)

FAILURES=0

# ============================================================
# Output
# ============================================================

info() {
    printf '%s %s\n' "${INFO:-[INFO]}" "$*"
}

success() {
    printf '%s %s\n' "${OK:-[OK]}" "$*"
}

warning() {
    printf '%s %s\n' "${WARN:-[WARN]}" "$*" >&2
}

error() {
    printf '%s %s\n' "${ERROR:-[ERROR]}" "$*" >&2
}

print_usage() {
    cat <<EOF
Usage:
  ${SCRIPT_NAME} [OPTIONS]

Install ASUS ROG laptop management utilities.

Packages:
  asusctl
  rog-control-center

Options:
  --help, -h    Display this help message.

Behavior:
  - Installs packages through pacman.
  - Verifies installed packages and commands.
  - Checks for an active power-profiles-daemon.
  - Does not enable asusd manually.
  - Does not enable or disable power-profiles-daemon.
  - Does not configure GPU switching.

Requirements:
  The OGC pacman repository must be configured and synchronized
  before running this installer.

The parent installer owns logging and orchestration.
EOF
}

# ============================================================
# Argument handling
# ============================================================

parse_arguments() {
    while (($# > 0)); do
        case "$1" in
            --help|-h)
                print_usage
                exit 0
                ;;
            *)
                error "Unknown option: $1"
                print_usage >&2
                exit 2
                ;;
        esac

        shift
    done
}

# ============================================================
# Shared library
# ============================================================

load_global_functions() {
    if [[ ! -f "$GLOBAL_FUNCTIONS" ]]; then
        error "Global functions file not found: ${GLOBAL_FUNCTIONS}"
        return 1
    fi

    # shellcheck source=Global_functions.sh
    if ! source "$GLOBAL_FUNCTIONS"; then
        error "Failed to load Global_functions.sh."
        return 1
    fi

    return 0
}

# ============================================================
# Environment validation
# ============================================================

validate_environment() {
    if ((BASH_VERSINFO[0] < 4 ||
        (BASH_VERSINFO[0] == 4 && BASH_VERSINFO[1] < 4))); then
        error "Bash 4.4 or newer is required."
        return 1
    fi

    if [[ ! -f /etc/arch-release ]]; then
        error "This installer requires Arch Linux or an Arch-based system."
        return 1
    fi

    require_not_root || return 1

    require_command pacman || return 1
    require_command sudo || return 1
    require_command systemctl || return 1

    return 0
}

# ============================================================
# Package validation
# ============================================================

validate_package_list() {
    local package
    local -A seen=()

    for package in "${REQUIRED_PACKAGES[@]}"; do
        if ! validate_package_name "$package"; then
            error "Invalid package entry: ${package}"
            return 1
        fi

        if [[ -n "${seen[$package]+present}" ]]; then
            error "Duplicate package entry: ${package}"
            return 1
        fi

        seen["$package"]=1
    done

    return 0
}

# ============================================================
# Repository preflight
# ============================================================

validate_package_availability() {
    local package
    local missing=0

    info "Checking package availability in configured repositories."

    for package in "${REQUIRED_PACKAGES[@]}"; do
        if pacman -Si -- "$package" >/dev/null 2>&1; then
            success "Repository package available: ${package}"
        else
            error "Package unavailable: ${package}"
            missing=$((missing + 1))
        fi
    done

    if ((missing > 0)); then
        error "One or more packages are unavailable."
        error "Configure and synchronize the OGC pacman repository first."
        return 1
    fi

    return 0
}

# ============================================================
# Package installation
# ============================================================

install_rog_packages() {
    local package

    info "Installing ASUS ROG packages."

    for package in "${REQUIRED_PACKAGES[@]}"; do
        info "Processing package: ${package}"

        if install_package_pacman "$package"; then
            success "Package installed and verified: ${package}"
        else
            error "Package installation failed: ${package}"
            FAILURES=$((FAILURES + 1))
        fi
    done

    return 0
}

# ============================================================
# Installation verification
# ============================================================

verify_rog_installation() {
    local failed=0

    info "Verifying ASUS ROG installation."

    if ! is_package_installed asusctl; then
        error "asusctl is not installed."
        failed=$((failed + 1))
    elif ! command -v asusctl >/dev/null 2>&1; then
        error "asusctl executable was not found in PATH."
        failed=$((failed + 1))
    else
        success "asusctl is installed."
    fi

    if ! is_package_installed rog-control-center; then
        error "rog-control-center is not installed."
        failed=$((failed + 1))
    elif ! command -v rog-control-center >/dev/null 2>&1; then
        error "rog-control-center executable was not found in PATH."
        failed=$((failed + 1))
    else
        success "ROG Control Center is installed."
    fi

    if ((failed > 0)); then
        error "Installation verification failed."
        return 1
    fi

    success "ASUS ROG packages verified."

    return 0
}

# ============================================================
# Power-profile conflict detection
# ============================================================

check_power_profile_conflict() {
    local service="power-profiles-daemon.service"

    if ! systemctl is-active --quiet "$service"; then
        info "power-profiles-daemon is not active."
        info "asusd can manage supported ASUS platform profiles."
        return 0
    fi

    warning "power-profiles-daemon is currently active."
    warning "asusd also manages platform profiles and CPU EPP settings."
    warning "Running both managers without configuration can cause conflicts."

    cat <<'EOF'

Recommended configuration:

Option 1: Let asusd manage power profiles.

  sudo systemctl disable --now power-profiles-daemon.service
  sudo systemctl mask power-profiles-daemon.service

Option 2: Keep power-profiles-daemon.

  Configure /etc/asusd/asusd.ron so these settings are false:

    change_platform_profile_on_ac: false,
    change_platform_profile_on_battery: false,
    platform_profile_linked_epp: false,

Review the ASUS Linux documentation before changing power management.

EOF

    return 0
}

# ============================================================
# Main
# ============================================================

main() {
    parse_arguments "$@"

    load_global_functions || return 1
    validate_environment || return 1
    validate_package_list || return 1

    printf '\n%s Installing ASUS ROG laptop support.\n' \
        "${NOTE:-[NOTE]}"

    validate_package_availability || return 1

    install_rog_packages

    if ((FAILURES > 0)); then
        error "ASUS ROG package installation failed."
        return 1
    fi

    verify_rog_installation || return 1

    check_power_profile_conflict

    printf '\n'
    success "ASUS ROG installation completed successfully."

    return 0
}

main "$@"
