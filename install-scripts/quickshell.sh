#!/usr/bin/env bash
#
# HETFS Arch-Hyprland Installer
# Quickshell installation
#
# Repository: https://github.com/hetfs/Arch-hyprland
# Upstream:   https://git.outfoxxed.me/quickshell/quickshell
# Minimum Bash: 4.4
#
# Responsibilities:
# - Install Quickshell from the official Arch repositories.
# - Install qt6-5compat from the official Arch repositories.
# - Verify the installed packages and executable.
# - Optionally remove known legacy AGS installation files.
#
# Ownership:
# - The parent installer owns orchestration and logging.
# - Global_functions.sh owns package installation.
# - This script does not perform system upgrades.
# - This script does not change the caller's working directory.
#
# Usage:
#   ./quickshell.sh
#   ./quickshell.sh --remove-ags
#   ./quickshell.sh --help
#
# Notes:
# - AGS removal is opt-in.
# - Only the known legacy AGS paths under /usr/local are targeted.
# - An AGS package installed through pacman or an AUR helper is not removed.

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
    qt6-5compat
    quickshell
)

readonly AGS_EXECUTABLE="/usr/local/bin/ags"
readonly AGS_DATA_DIRECTORY="/usr/local/share/com.github.Aylur.ags"

REMOVE_AGS=false
FAILURES=0

# ============================================================
# Output
# ============================================================

print_usage() {
    cat <<EOF
Usage:
  ${SCRIPT_NAME} [OPTIONS]

Install Quickshell and its Qt compatibility dependency.

Options:
  --remove-ags  Remove known legacy AGS files under /usr/local.
  --help        Display this help message.

Default behavior:
  - Install quickshell and qt6-5compat.
  - Verify package installation.
  - Verify the Quickshell executable.
  - Leave existing AGS installations untouched.

The parent installer owns logging and orchestration.
EOF
}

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

# ============================================================
# Argument handling
# ============================================================

parse_arguments() {
    while (($# > 0)); do
        case "$1" in
            --remove-ags)
                REMOVE_AGS=true
                ;;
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
    require_command realpath || return 1

    return 0
}

# ============================================================
# Package validation
# ============================================================

validate_package_list() {
    local package
    local previous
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
# Package installation
# ============================================================

install_quickshell_packages() {
    local package

    info "Installing Quickshell packages from official repositories."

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

verify_quickshell() {
    local executable_found=false

    info "Verifying Quickshell installation."

    if ! is_package_installed quickshell; then
        error "Quickshell package is not installed."
        return 1
    fi

    if ! is_package_installed qt6-5compat; then
        error "qt6-5compat package is not installed."
        return 1
    fi

    if command -v quickshell >/dev/null 2>&1; then
        success "Quickshell executable found: $(command -v quickshell)"
        executable_found=true
    elif command -v qs >/dev/null 2>&1; then
        success "Quickshell executable found: $(command -v qs)"
        executable_found=true
    fi

    if [[ "$executable_found" != true ]]; then
        error "Neither quickshell nor qs was found in PATH."
        return 1
    fi

    success "Quickshell installation verified."

    return 0
}

# ============================================================
# Optional AGS cleanup
# ============================================================

remove_legacy_ags_executable() {
    if [[ ! -e "$AGS_EXECUTABLE" && ! -L "$AGS_EXECUTABLE" ]]; then
        info "Legacy AGS executable not found. Nothing to remove."
        return 0
    fi

    if [[ -d "$AGS_EXECUTABLE" && ! -L "$AGS_EXECUTABLE" ]]; then
        error "Expected an AGS executable, but found a directory: ${AGS_EXECUTABLE}"
        return 1
    fi

    info "Removing legacy AGS executable: ${AGS_EXECUTABLE}"

    if ! sudo rm -- "$AGS_EXECUTABLE"; then
        error "Failed to remove: ${AGS_EXECUTABLE}"
        return 1
    fi

    if [[ -e "$AGS_EXECUTABLE" || -L "$AGS_EXECUTABLE" ]]; then
        error "AGS executable still exists after removal."
        return 1
    fi

    success "Removed legacy AGS executable."
    return 0
}

remove_legacy_ags_data() {
    local resolved_path

    if [[ ! -e "$AGS_DATA_DIRECTORY" && ! -L "$AGS_DATA_DIRECTORY" ]]; then
        info "Legacy AGS data directory not found. Nothing to remove."
        return 0
    fi

    if [[ -L "$AGS_DATA_DIRECTORY" ]]; then
        error "Refusing to remove a symlink at: ${AGS_DATA_DIRECTORY}"
        return 1
    fi

    if [[ ! -d "$AGS_DATA_DIRECTORY" ]]; then
        error "Expected an AGS data directory: ${AGS_DATA_DIRECTORY}"
        return 1
    fi

    if ! resolved_path="$(realpath -e -- "$AGS_DATA_DIRECTORY")"; then
        error "Could not resolve AGS data directory."
        return 1
    fi

    if [[ "$resolved_path" != "$AGS_DATA_DIRECTORY" ]]; then
        error "Resolved AGS path does not match the expected location."
        return 1
    fi

    warning "Removing legacy AGS data directory: ${AGS_DATA_DIRECTORY}"

    if ! sudo rm -r -- "$AGS_DATA_DIRECTORY"; then
        error "Failed to remove AGS data directory."
        return 1
    fi

    if [[ -e "$AGS_DATA_DIRECTORY" || -L "$AGS_DATA_DIRECTORY" ]]; then
        error "AGS data directory still exists after removal."
        return 1
    fi

    success "Removed legacy AGS data directory."
    return 0
}

remove_legacy_ags() {
    local cleanup_failures=0

    if [[ "$REMOVE_AGS" != true ]]; then
        info "AGS cleanup was not requested. Existing AGS files are untouched."
        return 0
    fi

    warning "AGS cleanup was explicitly requested."
    warning "Only the two documented legacy paths will be targeted."

    if ! remove_legacy_ags_executable; then
        cleanup_failures=$((cleanup_failures + 1))
    fi

    if ! remove_legacy_ags_data; then
        cleanup_failures=$((cleanup_failures + 1))
    fi

    if ((cleanup_failures > 0)); then
        error "AGS cleanup completed with ${cleanup_failures} failure(s)."
        return 1
    fi

    success "Legacy AGS cleanup completed."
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

    printf '\n%s Installing Quickshell for the desktop shell.\n' \
        "${NOTE:-[NOTE]}"

    install_quickshell_packages

    if ((FAILURES > 0)); then
        error "Quickshell package installation failed."
        return 1
    fi

    if ! verify_quickshell; then
        return 1
    fi

    if ! remove_legacy_ags; then
        return 1
    fi

    printf '\n'
    success "Quickshell setup completed successfully."

    return 0
}

main "$@"
