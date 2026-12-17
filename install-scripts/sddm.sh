#!/usr/bin/env bash
#
# HETFS Arch-Hyprland Installer
# SDDM Display Manager Installation
#
# Repository:
#   https://github.com/hetfs/Arch-hyprland
#
# Requirements:
#   - Bash 4.4+
#   - Arch Linux
#   - Non-root execution
#   - sudo
#   - pacman
#   - systemd
#
# Responsibilities:
#   - Validate the installation environment.
#   - Load shared installer functions.
#   - Install SDDM and its required Qt dependencies.
#   - Enable the SDDM system service.
#   - Verify the installation.
#
# The parent installer owns:
#   - Logging and log-file management.
#   - Installation orchestration.
#   - Display-manager selection.
#   - Existing display-manager conflict handling.
#   - Error reporting and execution sequencing.
#
# Important:
#   - Does not disable or stop another display manager.
#   - Does not start SDDM during installation.
#   - Does not install or configure SDDM themes.
#   - Does not modify existing SDDM configuration.
#   - Does not perform a full system upgrade.
#
# Usage:
#   bash install-scripts/sddm.sh
#

set -Eeuo pipefail
IFS=$'\n\t'

# ============================================================
# Constants
# ============================================================

readonly SCRIPT_NAME="sddm.sh"
readonly SCRIPT_DIR="$(
    cd -- "$(dirname -- "${BASH_SOURCE[0]}")" &&
    pwd -P
)"

readonly REPO_ROOT="$(
    cd -- "${SCRIPT_DIR}/.." &&
    pwd -P
)"

readonly INSTALL_SCRIPTS_DIR="${REPO_ROOT}/install-scripts"
readonly GLOBAL_FUNCTIONS="${INSTALL_SCRIPTS_DIR}/Global_functions.sh"

readonly SDDM_SERVICE="sddm.service"

# Required SDDM packages.
readonly -a SDDM_PACKAGES=(
    sddm
    qt6-declarative
    qt6-svg
    qt6-virtualkeyboard
    qt6-multimedia-ffmpeg
    qt5-quickcontrols2
)

# ============================================================
# Logging
# ============================================================

log_info() {
    printf '[INFO] %s\n' "$*"
}

log_success() {
    printf '[SUCCESS] %s\n' "$*"
}

log_warning() {
    printf '[WARNING] %s\n' "$*" >&2
}

log_error() {
    printf '[ERROR] %s\n' "$*" >&2
}

die() {
    log_error "$*"
    exit 1
}

# ============================================================
# Error Handling
# ============================================================

on_error() {
    local exit_code=$?
    local line_number="${1:-unknown}"

    log_error \
        "${SCRIPT_NAME} failed at line ${line_number} (exit code: ${exit_code})."

    return "${exit_code}"
}

trap 'on_error "${LINENO}"' ERR

# ============================================================
# Environment Validation
# ============================================================

validate_execution_context() {
    log_info "Validating execution environment..."

    # Require Bash 4.4 or newer.
    if (( BASH_VERSINFO[0] < 4 ||
          (BASH_VERSINFO[0] == 4 && BASH_VERSINFO[1] < 4) )); then
        die "Bash 4.4 or newer is required."
    fi

    # Installation must not run as root.
    if (( EUID == 0 )); then
        die "Do not run this script as root. Execute it as a regular user."
    fi

    # Require Arch Linux.
    if [[ ! -r /etc/os-release ]]; then
        die "Cannot identify the operating system: /etc/os-release is missing."
    fi

    local os_id=""

    # shellcheck disable=SC1091
    source /etc/os-release

    os_id="${ID:-}"

    if [[ "${os_id}" != "arch" ]]; then
        die "This installer supports Arch Linux only. Detected: ${os_id:-unknown}."
    fi

    # Validate required commands.
    local required_commands=(
        sudo
        pacman
        systemctl
        readlink
    )

    local command_name

    for command_name in "${required_commands[@]}"; do
        if ! command -v "${command_name}" >/dev/null 2>&1; then
            die "Required command not found: ${command_name}"
        fi
    done

    # Validate repository structure.
    if [[ ! -d "${INSTALL_SCRIPTS_DIR}" ]]; then
        die "Installation scripts directory not found: ${INSTALL_SCRIPTS_DIR}"
    fi

    if [[ -L "${GLOBAL_FUNCTIONS}" || ! -f "${GLOBAL_FUNCTIONS}" ]]; then
        die "Global_functions.sh must be a regular, non-symlink file."
    fi

    # Confirm that the shared functions belong to this repository.
    local resolved_functions

    resolved_functions="$(readlink -f -- "${GLOBAL_FUNCTIONS}")" ||
        die "Unable to resolve Global_functions.sh."

    if [[ "${resolved_functions}" != "${GLOBAL_FUNCTIONS}" ]]; then
        die "Global_functions.sh resolves outside its expected repository path."
    fi

    log_success "Execution environment validated."
}

# ============================================================
# Shared Functions
# ============================================================

load_global_functions() {
    log_info "Loading shared installer functions..."

    # shellcheck source=install-scripts/Global_functions.sh
    if ! source "${GLOBAL_FUNCTIONS}"; then
        die "Failed to load Global_functions.sh."
    fi

    log_success "Shared installer functions loaded."
}

# ============================================================
# Display Manager Conflict Protection
# ============================================================

check_display_manager() {
    log_info "Checking the active display manager..."

    # Never replace or interfere with an active display manager.
    if ! systemctl is-active --quiet display-manager.service; then
        log_success "No active display manager detected."
        return 0
    fi

    local active_manager=""

    active_manager="$(
        systemctl show \
            --property=Id \
            --value \
            display-manager.service
    )" || die "Unable to identify the active display manager."

    if [[ "${active_manager}" == "${SDDM_SERVICE}" ]]; then
        log_success "SDDM is already the active display manager."
        return 0
    fi

    die "Another display manager is active (${active_manager}). Refusing to modify it."
}

# ============================================================
# Package Installation
# ============================================================

install_sddm_packages() {
    log_info "Installing SDDM and required Qt dependencies..."

    printf 'Packages:\n'

    local package

    for package in "${SDDM_PACKAGES[@]}"; do
        printf '  - %s\n' "${package}"
    done

    printf '\n'

    # Install all packages in one pacman transaction.
    if ! sudo pacman -S --needed --noconfirm "${SDDM_PACKAGES[@]}"; then
        die "Failed to install SDDM packages."
    fi

    log_success "SDDM packages installed successfully."
}

# ============================================================
# Package Verification
# ============================================================

verify_sddm_packages() {
    log_info "Verifying installed SDDM packages..."

    local package

    for package in "${SDDM_PACKAGES[@]}"; do
        if ! pacman -Q "${package}" >/dev/null 2>&1; then
            die "Package verification failed: ${package}"
        fi
    done

    log_success "All SDDM packages are installed."
}

# ============================================================
# SDDM Service Configuration
# ============================================================

enable_sddm_service() {
    log_info "Enabling SDDM system service..."

    # Enable at boot without starting the display manager now.
    if ! sudo systemctl enable "${SDDM_SERVICE}"; then
        die "Failed to enable ${SDDM_SERVICE}."
    fi

    log_success "SDDM service enabled."
}

# ============================================================
# Service Verification
# ============================================================

verify_sddm_service() {
    log_info "Verifying SDDM service configuration..."

    if ! systemctl cat "${SDDM_SERVICE}" >/dev/null 2>&1; then
        die "SDDM service unit is unavailable."
    fi

    if ! systemctl is-enabled --quiet "${SDDM_SERVICE}"; then
        die "SDDM service is not enabled."
    fi

    log_success "SDDM service is installed and enabled."
}

# ============================================================
# Main
# ============================================================

main() {
    printf '\n'
    printf '%s\n' "============================================"
    printf '%s\n' " HETFS SDDM Installation"
    printf '%s\n' "============================================"
    printf '\n'

    validate_execution_context

    load_global_functions

    check_display_manager

    install_sddm_packages

    verify_sddm_packages

    enable_sddm_service

    verify_sddm_service

    printf '\n'
    printf '%s\n' "============================================"
    log_success "SDDM installation completed successfully."
    printf '%s\n' "============================================"
    printf '\n'

    log_info "SDDM is enabled for the next system boot."
    log_info "SDDM was not started during this installation."
    log_info "SDDM theme configuration remains the responsibility of sddm_theme.sh."
}

main "$@"
