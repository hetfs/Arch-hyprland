#!/usr/bin/env bash
#
# HETFS Arch-Hyprland Installer
# Thunar file manager
#
# Repository: https://github.com/hetfs/Arch-hyprland
# Minimum Bash: 4.4
#
# Responsibilities:
# - Install Thunar and its supporting packages.
# - Install thumbnail and archive integration.
# - Provision default GTK 3, Thunar, and XFCE configurations.
# - Preserve existing user configuration files.
#
# Ownership:
# - The parent installer owns orchestration and logging.
# - Global_functions.sh owns package installation.
# - This script does not change the caller's working directory.
# - This script does not perform system upgrades.
# - This script does not overwrite existing user configuration.
#
# Packages:
# - thunar
# - thunar-volman
# - tumbler
# - ffmpegthumbnailer
# - thunar-archive-plugin
# - xarchiver
#
# Usage:
#   ./thunar.sh
#   ./thunar.sh --help

set -Eeuo pipefail

# ============================================================
# Constants
# ============================================================

readonly SCRIPT_NAME="${0##*/}"

readonly SCRIPT_DIR="$(
    cd -- "$(dirname -- "${BASH_SOURCE[0]}")" &&
        pwd -P
)"

readonly PROJECT_DIR="$(
    cd -- "${SCRIPT_DIR}/.." &&
        pwd -P
)"

readonly GLOBAL_FUNCTIONS="${SCRIPT_DIR}/Global_functions.sh"
readonly ASSETS_DIR="${PROJECT_DIR}/assets"

readonly -a REQUIRED_PACKAGES=(
    thunar
    thunar-volman
    tumbler
    ffmpegthumbnailer
    thunar-archive-plugin
    xarchiver
)

readonly -a CONFIG_DIRECTORIES=(
    gtk-3.0
    Thunar
    xfce4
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

Install Thunar and its supporting packages.

Packages:
  thunar
  thunar-volman
  tumbler
  ffmpegthumbnailer
  thunar-archive-plugin
  xarchiver

Configuration:
  gtk-3.0/
  Thunar/
  xfce4/

Options:
  --help, -h    Display this help message.

Existing configuration files are never overwritten.
Missing files are copied from the repository assets.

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
    require_command cp || return 1
    require_command mkdir || return 1

    if [[ -z "${HOME:-}" || ! -d "$HOME" ]]; then
        error "A valid HOME directory is required."
        return 1
    fi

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
# Package availability
# ============================================================

validate_package_availability() {
    local package
    local missing=0

    info "Checking package availability."

    for package in "${REQUIRED_PACKAGES[@]}"; do
        if pacman -Si -- "$package" >/dev/null 2>&1; then
            success "Package available: ${package}"
        else
            error "Package unavailable in configured repositories: ${package}"
            missing=$((missing + 1))
        fi
    done

    if ((missing > 0)); then
        error "${missing} required package(s) are unavailable."
        error "Check the configured repositories and package databases."
        return 1
    fi

    return 0
}

# ============================================================
# Package installation
# ============================================================

install_thunar_packages() {
    local package

    info "Installing Thunar and supporting packages."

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
# Configuration paths
# ============================================================

resolve_config_home() {
    local config_home="${XDG_CONFIG_HOME:-}"

    if [[ -z "$config_home" ]]; then
        config_home="${HOME}/.config"
    elif [[ "$config_home" != /* ]]; then
        error "XDG_CONFIG_HOME must be an absolute path."
        return 1
    fi

    printf '%s\n' "${config_home%/}"
}

# ============================================================
# Configuration provisioning
# ============================================================

install_config_directory() {
    local directory="$1"
    local source_directory="${ASSETS_DIR}/${directory}"
    local destination_directory="$2"

    if [[ ! -d "$source_directory" || -L "$source_directory" ]]; then
        error "Configuration asset directory is missing or invalid: ${source_directory}"
        return 1
    fi

    if [[ -L "$destination_directory" ]]; then
        warning "Configuration directory is a symlink; preserving it: ${destination_directory}"
        return 0
    fi

    if [[ -e "$destination_directory" && ! -d "$destination_directory" ]]; then
        error "Configuration destination exists but is not a directory: ${destination_directory}"
        return 1
    fi

    if [[ ! -d "$destination_directory" ]]; then
        if ! mkdir -p -- "$destination_directory"; then
            error "Could not create configuration directory: ${destination_directory}"
            return 1
        fi

        info "Created configuration directory: ${directory}"
    fi

    info "Provisioning configuration: ${directory}"

    # Copy only missing files.
    # Existing files and directories are preserved.
    #
    # -a: preserve attributes and directory structure.
    # -n: never overwrite existing destination files.
    if ! cp -a -n -- "${source_directory}/." "${destination_directory}/"; then
        error "Configuration copy failed: ${directory}"
        return 1
    fi

    success "Configuration provisioned: ${directory}"

    return 0
}

install_thunar_configuration() {
    local config_home
    local directory
    local destination
    local config_failures=0

    if ! config_home="$(resolve_config_home)"; then
        return 1
    fi

    if [[ -z "$config_home" ]]; then
        error "Could not resolve the configuration directory."
        return 1
    fi

    info "Using configuration directory: ${config_home}"

    if [[ -L "$config_home" ]]; then
        warning "XDG configuration directory is a symlink."
        warning "Configuration provisioning will follow the configured location."
    fi

    if [[ -e "$config_home" && ! -d "$config_home" ]]; then
        error "Configuration path exists but is not a directory: ${config_home}"
        return 1
    fi

    if [[ ! -d "$config_home" ]]; then
        if ! mkdir -p -- "$config_home"; then
            error "Could not create configuration directory: ${config_home}"
            return 1
        fi
    fi

    for directory in "${CONFIG_DIRECTORIES[@]}"; do
        destination="${config_home}/${directory}"

        if install_config_directory "$directory" "$destination"; then
            :
        else
            config_failures=$((config_failures + 1))
        fi
    done

    if ((config_failures > 0)); then
        error "Configuration provisioning completed with ${config_failures} failure(s)."
        return 1
    fi

    success "Thunar configuration provisioning completed."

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

    printf '\n%s Installing Thunar and supporting packages.\n' \
        "${NOTE:-[NOTE]}"

    validate_package_availability || return 1

    install_thunar_packages

    if ((FAILURES > 0)); then
        error "Thunar package installation failed."
        return 1
    fi

    if ! install_thunar_configuration; then
        return 1
    fi

    printf '\n'
    success "Thunar installation completed successfully."

    return 0
}

main "$@"
