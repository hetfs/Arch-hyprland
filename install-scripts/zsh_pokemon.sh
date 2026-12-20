#!/usr/bin/env bash
#
# HETFS Arch-Hyprland Installer
# Pokemon Color Scripts
#
# Minimum Bash: 4.4
#
# Responsibilities:
# - Install pokemon-colorscripts-git from the AUR.
# - Verify package installation.
# - Verify executable availability and package ownership.
# - Report the command required for optional Zsh integration.
#
# Configuration ownership:
# - hetfs/shell-config owns Zsh configuration.
# - hetfs/archdotfiles owns Arch-specific application dotfiles
#   without a dedicated canonical configuration repository.
# - Fastfetch configuration belongs to its canonical owner.
# - This module must not modify ~/.zshrc or ~/.zprofile.
#
# Parent installer owns:
# - Logging and output capture.
# - Package database synchronization.
# - System update policy.
# - AUR helper selection.
# - Installation orchestration.
#
# Requirements:
# - Bash 4.4+
# - Arch Linux
# - Non-root execution
# - Supported AUR helper: paru or yay
#
# Usage:
#   ./zsh_pokemon.sh
#   ./zsh_pokemon.sh --help
#
# Security:
# - AUR packages execute build and installation scripts.
# - Review the package and its build files before installation.
# - Existing user shell configuration is never modified.
#

set -Eeuo pipefail

IFS=$' \t\n'
umask 077

# ============================================================
# Bash version
# ============================================================

if (( BASH_VERSINFO[0] < 4 ||
      ( BASH_VERSINFO[0] == 4 && BASH_VERSINFO[1] < 4 ) )); then
    printf '[ERROR] Bash 4.4 or newer is required.\n' >&2
    exit 1
fi

# ============================================================
# Constants and paths
# ============================================================

readonly SCRIPT_NAME="${0##*/}"
readonly PACKAGE="pokemon-colorscripts-git"
readonly EXECUTABLE="pokemon-colorscripts"

readonly SCRIPT_DIR="$(
    cd -- "$(dirname -- "${BASH_SOURCE[0]}")" &&
        pwd -P
)"

readonly SHARED_FUNCTIONS="${SCRIPT_DIR}/Global_functions.sh"

readonly POKEMON_COMMAND='pokemon-colorscripts --no-title -s -r'

# ============================================================
# Shared library
# ============================================================

load_shared_library() {
    if [[ -L "${SHARED_FUNCTIONS}" ||
          ! -f "${SHARED_FUNCTIONS}" ||
          ! -r "${SHARED_FUNCTIONS}" ]]; then
        printf '[ERROR] Shared functions file is missing or invalid: %s\n' \
            "${SHARED_FUNCTIONS}" >&2
        return 1
    fi

    # shellcheck source=install-scripts/Global_functions.sh
    source "${SHARED_FUNCTIONS}" || {
        printf '[ERROR] Failed to load shared functions.\n' >&2
        return 1
    }

    if ! declare -F aur_helper_cmd >/dev/null 2>&1; then
        printf '%s Shared library does not provide aur_helper_cmd.\n' \
            "${ERROR}" >&2
        return 1
    fi

    if ! declare -F validate_package_name >/dev/null 2>&1; then
        printf '%s Shared library does not provide validate_package_name.\n' \
            "${ERROR}" >&2
        return 1
    fi

    return 0
}

# ============================================================
# Help
# ============================================================

show_help() {
    cat <<EOF
Usage:
  ${SCRIPT_NAME} [OPTIONS]

Install Pokemon Color Scripts from the AUR.

Options:
  -h, --help    Display this help message.

Package:
  ${PACKAGE}

Executable:
  ${EXECUTABLE}

Zsh integration:
  This module does not modify ~/.zshrc or ~/.zprofile.

  Add the following command to your canonical Zsh configuration
  if you want Pokemon Color Scripts to run during shell startup:

  ${POKEMON_COMMAND}

Configuration ownership:
  Zsh configuration: hetfs/shell-config
  Arch-specific application dotfiles: hetfs/archdotfiles

Fastfetch configuration is managed separately.

The parent installer owns logging, package database
synchronization, system updates, AUR helper selection,
and execution order.
EOF
}

# ============================================================
# Argument validation
# ============================================================

parse_arguments() {
    while (($#)); do
        case "$1" in
            -h|--help)
                show_help
                exit 0
                ;;

            *)
                printf '%s Unknown option: %s\n' \
                    "${ERROR}" "$1" >&2
                printf '%s Use --help for usage information.\n' \
                    "${INFO}" >&2
                return 2
                ;;
        esac

        shift
    done

    return 0
}

# ============================================================
# Environment validation
# ============================================================

validate_environment() {
    if [[ ! -f /etc/arch-release ]]; then
        printf '%s This installer supports Arch Linux only.\n' \
            "${ERROR}" >&2
        return 1
    fi

    require_not_root || return 1

    if [[ -z "${HOME:-}" || ! -d "${HOME}" ]]; then
        printf '%s HOME is unset or does not exist.\n' \
            "${ERROR}" >&2
        return 1
    fi

    require_command pacman || return 1
    require_command realpath || return 1

    if ! validate_package_name "${PACKAGE}"; then
        printf '%s Invalid package name: %s\n' \
            "${ERROR}" "${PACKAGE}" >&2
        return 1
    fi

    return 0
}

# ============================================================
# AUR helper validation
# ============================================================

resolve_aur_helper() {
    local helper

    case "${HETFS_AUR_HELPER:-}" in
        paru|yay)
            ;;
        *)
            printf '%s The parent installer must select paru or yay.\n' \
                "${ERROR}" >&2
            return 1
            ;;
    esac

    if ! helper="$(aur_helper_cmd)"; then
        printf '%s Could not resolve the selected AUR helper.\n' \
            "${ERROR}" >&2
        return 1
    fi

    if [[ "${helper}" != "${HETFS_AUR_HELPER}" ]]; then
        printf '%s Resolved AUR helper does not match parent selection.\n' \
            "${ERROR}" >&2
        return 1
    fi

    if ! command -v "${helper}" >/dev/null 2>&1; then
        printf '%s Selected AUR helper is unavailable: %s\n' \
            "${ERROR}" "${helper}" >&2
        return 1
    fi

    # Keep standard output reserved for the resolved executable name.
    printf '%s Using AUR helper: %s\n' "${INFO}" "${helper}" >&2

    printf '%s\n' "${helper}"

    return 0
}

# ============================================================
# Installation verification
# ============================================================

verify_installation() {
    local executable_path
    local package_owner

    # Return 2 when the package is not installed.
    # Return 1 when an installed package fails verification.
    if ! pacman -Qq -- "${PACKAGE}" >/dev/null 2>&1; then
        return 2
    fi

    executable_path="$(command -v "${EXECUTABLE}")" || {
        printf '%s Package is installed, but %s is unavailable in PATH.\n' \
            "${ERROR}" "${EXECUTABLE}" >&2
        return 1
    }

    executable_path="$(realpath -e -- "${executable_path}")" || {
        printf '%s Could not resolve the executable path.\n' \
            "${ERROR}" >&2
        return 1
    }

    if [[ ! -f "${executable_path}" || ! -x "${executable_path}" ]]; then
        printf '%s Resolved executable is not an executable regular file: %s\n' \
            "${ERROR}" "${executable_path}" >&2
        return 1
    fi

    package_owner="$(pacman -Qqo -- "${executable_path}")" || {
        printf '%s Could not determine executable package ownership.\n' \
            "${ERROR}" >&2
        return 1
    }

    if [[ "${package_owner}" != "${PACKAGE}" ]]; then
        printf '%s Executable is owned by %s, not %s.\n' \
            "${ERROR}" "${package_owner}" "${PACKAGE}" >&2
        return 1
    fi

    printf '%s %s is installed and verified.\n' \
        "${OK}" "${PACKAGE}"

    printf '%s Executable: %s\n' \
        "${INFO}" "${executable_path}"

    return 0
}

# ============================================================
# Package installation
# ============================================================

install_pokemon_colorscripts() {
    local existing_status
    local helper

    printf '\n%s Installing Pokemon Color Scripts.\n' "${INFO}"

    if verify_installation; then
        printf '%s Existing installation is valid. Skipping installation.\n' \
            "${INFO}"
        return 0
    else
        existing_status=$?
    fi

    # Do not attempt installation when an installed package has
    # an invalid executable or ownership state.
    if (( existing_status != 2 )); then
        return 1
    fi

    helper="$(resolve_aur_helper)" || return 1

    printf '\n%s Installing package: %s\n' "${INFO}" "${PACKAGE}"

    if ! "${helper}" -S --needed --noconfirm "${PACKAGE}"; then
        printf '%s Failed to install %s.\n' \
            "${ERROR}" "${PACKAGE}" >&2
        return 1
    fi

    if ! verify_installation; then
        printf '%s Package installation could not be verified.\n' \
            "${ERROR}" >&2
        return 1
    fi

    printf '%s Pokemon Color Scripts installed successfully.\n' \
        "${OK}"

    return 0
}

# ============================================================
# Configuration guidance
# ============================================================

show_configuration_guidance() {
    printf '\n%s Zsh integration was not modified by this installer.\n' \
        "${INFO}"

    printf '%s Optional startup command:\n\n' "${INFO}"

    printf '    %s\n' "${POKEMON_COMMAND}"

    printf '\n%s Add the command to your canonical Zsh configuration.\n' \
        "${INFO}"

    printf '%s Configuration owner: hetfs/shell-config\n' \
        "${INFO}"

    printf '%s https://github.com/hetfs/shell-config\n' \
        "${INFO}"

    return 0
}

# ============================================================
# Main
# ============================================================

main() {
    parse_arguments "$@" || return $?

    load_shared_library || return 1
    validate_environment || return 1

    printf '\n%s\n' 'Pokemon Color Scripts Installation'
    printf '%s\n' '==================================='

    install_pokemon_colorscripts || return 1

    show_configuration_guidance

    printf '\n%s Pokemon Color Scripts installation completed.\n' \
        "${OK}"

    return 0
}

# ============================================================
# Entrypoint
# ============================================================

if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
    main "$@"
fi
