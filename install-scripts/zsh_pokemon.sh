#!/usr/bin/env bash
#
# HETFS Arch-Hyprland Installer
# Pokemon Color Scripts
#
# Responsibilities:
# - Install pokemon-colorscripts-git from the AUR.
# - Verify package installation and executable ownership.
# - Enable the Pokemon colorscript in the user's Zsh configuration.
# - Disable the compact Fastfetch startup command.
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

readonly SHARED_FUNCTIONS="${SCRIPT_DIR}/00-functions.sh"
readonly ZSHRC="${HOME:-}/.zshrc"

readonly POKEMON_COMMAND='pokemon-colorscripts --no-title -s -r | fastfetch -c $HOME/.config/fastfetch/config-pokemon.jsonc --logo-type file-raw --logo-height 10 --logo-width 5 --logo -'

readonly FASTFETCH_COMMAND='fastfetch -c $HOME/.config/fastfetch/config-compact.jsonc'

# ============================================================
# Runtime state
# ============================================================

TEMPORARY_FILE=""

# ============================================================
# Cleanup
# ============================================================

cleanup() {
    local status=$?

    trap - EXIT

    if [[ -n "${TEMPORARY_FILE}" && -e "${TEMPORARY_FILE}" ]]; then
        if ! rm -f -- "${TEMPORARY_FILE}"; then
            printf '[WARN] Failed to remove temporary file: %s\n' \
                "${TEMPORARY_FILE}" >&2

            (( status != 0 )) || status=1
        fi
    fi

    exit "${status}"
}

trap cleanup EXIT

# ============================================================
# Help
# ============================================================

show_help() {
    cat <<EOF
Usage:
  ${SCRIPT_NAME} [OPTIONS]

Install Pokemon Color Scripts and enable its Zsh startup command.

Options:
  -h, --help    Display this help message.

Package:
  ${PACKAGE}

Configuration:
  Enables the Pokemon colorscript command in ~/.zshrc.
  Comments out the compact Fastfetch startup command.
  Creates a timestamped backup before modifying ~/.zshrc.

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
                printf '[ERROR] Unknown option: %s\n' "$1" >&2
                printf '[INFO] Use --help for usage information.\n' >&2
                return 2
                ;;
        esac

        shift
    done

    return 0
}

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

    # shellcheck source=install-scripts/00-functions.sh
    if ! source "${SHARED_FUNCTIONS}"; then
        printf '[ERROR] Failed to load shared functions.\n' >&2
        return 1
    fi

    if ! declare -F aur_helper_cmd >/dev/null 2>&1; then
        printf '[ERROR] Shared library does not provide aur_helper_cmd.\n' >&2
        return 1
    fi

    return 0
}

# ============================================================
# Environment validation
# ============================================================

validate_environment() {
    local command_name

    if [[ ! -f /etc/arch-release ]]; then
        printf '[ERROR] This installer supports Arch Linux only.\n' >&2
        return 1
    fi

    require_not_root || return 1

    if [[ -z "${HOME:-}" || ! -d "${HOME}" ]]; then
        printf '[ERROR] HOME is unset or does not exist.\n' >&2
        return 1
    fi

    for command_name in \
        pacman \
        awk \
        cp \
        mv \
        mktemp \
        chmod \
        date \
        cmp \
        rm \
        realpath
    do
        require_command "${command_name}" || return 1
    done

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
            printf '[ERROR] The parent installer must select paru or yay.\n' >&2
            return 1
            ;;
    esac

    if ! helper="$(aur_helper_cmd)"; then
        printf '[ERROR] Could not resolve the selected AUR helper.\n' >&2
        return 1
    fi

    if [[ "${helper}" != "${HETFS_AUR_HELPER}" ]]; then
        printf '[ERROR] Resolved AUR helper does not match parent selection.\n' >&2
        return 1
    fi

    if ! command -v "${helper}" >/dev/null 2>&1; then
        printf '[ERROR] Selected AUR helper is unavailable: %s\n' \
            "${helper}" >&2
        return 1
    fi

    printf '[INFO] Using AUR helper: %s\n' "${helper}"

    printf -v AUR_HELPER '%s' "${helper}"
}

# ============================================================
# Existing installation verification
# ============================================================

verify_installation() {
    local executable_path
    local package_owner

    if ! pacman -Qq -- "${PACKAGE}" >/dev/null 2>&1; then
        return 2
    fi

    executable_path="$(command -v "${EXECUTABLE}")" || {
        printf '[ERROR] Package is installed, but %s is unavailable.\n' \
            "${EXECUTABLE}" >&2
        return 1
    }

    executable_path="$(realpath -e -- "${executable_path}")" || {
        printf '[ERROR] Could not resolve the executable path.\n' >&2
        return 1
    }

    package_owner="$(pacman -Qqo -- "${executable_path}")" || {
        printf '[ERROR] Could not determine executable package ownership.\n' >&2
        return 1
    }

    if [[ "${package_owner}" != "${PACKAGE}" ]]; then
        printf '[ERROR] Executable is owned by %s, not %s.\n' \
            "${package_owner}" "${PACKAGE}" >&2
        return 1
    fi

    printf '[OK] %s is installed and verified.\n' "${PACKAGE}"

    return 0
}

# ============================================================
# Package installation
# ============================================================

install_pokemon_colorscripts() {
    local existing_status

    printf '\n[INFO] Installing Pokemon Color Scripts.\n'

    if verify_installation; then
        printf '[INFO] Existing installation is valid. Skipping installation.\n'
        return 0
    else
        existing_status=$?
    fi

    if (( existing_status != 2 )); then
        return 1
    fi

    resolve_aur_helper || return 1

    if ! "${AUR_HELPER}" -S --needed --noconfirm "${PACKAGE}"; then
        printf '[ERROR] Failed to install %s.\n' "${PACKAGE}" >&2
        return 1
    fi

    if ! verify_installation; then
        printf '[ERROR] Package installation could not be verified.\n' >&2
        return 1
    fi

    printf '[OK] Pokemon Color Scripts installed successfully.\n'

    return 0
}

# ============================================================
# Zsh configuration validation
# ============================================================

validate_zsh_configuration() {
    if [[ ! -e "${ZSHRC}" && ! -L "${ZSHRC}" ]]; then
        printf '[WARN] %s does not exist.\n' "${ZSHRC}" >&2
        printf '[WARN] Pokemon integration will be skipped.\n' >&2
        return 2
    fi

    if [[ -L "${ZSHRC}" ]]; then
        printf '[ERROR] Refusing to modify a symbolic-link .zshrc.\n' >&2
        return 1
    fi

    if [[ ! -f "${ZSHRC}" ]]; then
        printf '[ERROR] .zshrc is not a regular file.\n' >&2
        return 1
    fi

    if [[ ! -r "${ZSHRC}" || ! -w "${ZSHRC}" ]]; then
        printf '[ERROR] .zshrc must be readable and writable.\n' >&2
        return 1
    fi

    return 0
}

# ============================================================
# Configuration backup
# ============================================================

backup_zsh_configuration() {
    local timestamp
    local backup

    timestamp="$(date '+%Y%m%d%H%M%S')" || return 1
    backup="${ZSHRC}.backup.${timestamp}.$$"

    if [[ -e "${backup}" || -L "${backup}" ]]; then
        printf '[ERROR] Backup destination already exists: %s\n' \
            "${backup}" >&2
        return 1
    fi

    if ! cp -a -- "${ZSHRC}" "${backup}"; then
        printf '[ERROR] Failed to back up .zshrc.\n' >&2
        return 1
    fi

    printf '[OK] Configuration backup created: %s\n' "${backup}"

    return 0
}

# ============================================================
# Pokemon configuration
# ============================================================

enable_pokemon_colorscripts() {
    local awk_status

    TEMPORARY_FILE="$(mktemp "${HOME}/.zshrc.pokemon.XXXXXX")" || {
        printf '[ERROR] Could not create temporary configuration file.\n' >&2
        return 1
    }

    if awk \
        -v pokemon="${POKEMON_COMMAND}" \
        -v compact="${FASTFETCH_COMMAND}" '
        {
            original = $0
            indent = original
            sub(/[^[:space:]].*$/, "", indent)

            content = substr(original, length(indent) + 1)

            # Enable the Pokemon command whether active or commented.
            if (content == pokemon ||
                content == "#" pokemon ||
                content == "# " pokemon) {
                print indent pokemon
                pokemon_found = 1
                next
            }

            # Disable compact Fastfetch whether active or already commented.
            if (content == compact ||
                content == "#" compact ||
                content == "# " compact) {
                print indent "#" compact
                next
            }

            print original
        }

        END {
            if (!pokemon_found) {
                exit 3
            }
        }
        ' "${ZSHRC}" > "${TEMPORARY_FILE}"; then
        awk_status=0
    else
        awk_status=$?
    fi

    if (( awk_status != 0 )); then
        if (( awk_status == 3 )); then
            printf '[ERROR] Expected Pokemon command was not found in .zshrc.\n' >&2
            printf '[INFO] No configuration changes were applied.\n' >&2
        else
            printf '[ERROR] Failed to process .zshrc.\n' >&2
        fi

        return 1
    fi

    if cmp -s -- "${ZSHRC}" "${TEMPORARY_FILE}"; then
        printf '[OK] Zsh configuration already matches the requested state.\n'
        return 0
    fi

    if ! chmod --reference="${ZSHRC}" "${TEMPORARY_FILE}"; then
        printf '[ERROR] Could not preserve .zshrc permissions.\n' >&2
        return 1
    fi

    backup_zsh_configuration || return 1

    if ! mv -f -- "${TEMPORARY_FILE}" "${ZSHRC}"; then
        printf '[ERROR] Could not update .zshrc.\n' >&2
        return 1
    fi

    TEMPORARY_FILE=""

    printf '[OK] Pokemon Color Scripts enabled in .zshrc.\n'
    printf '[OK] Compact Fastfetch startup command disabled.\n'

    return 0
}

# ============================================================
# Main
# ============================================================

main() {
    local config_status

    parse_arguments "$@" || return $?

    load_shared_library || return 1
    validate_environment || return 1

    printf '\n[INFO] Pokemon Color Scripts Installation\n'
    printf '%s\n' '========================================'

    install_pokemon_colorscripts || return 1

    if validate_zsh_configuration; then
        config_status=0
    else
        config_status=$?
    fi

    case "${config_status}" in
        0)
            enable_pokemon_colorscripts || return 1
            ;;

        2)
            printf '\n[WARN] Pokemon Zsh integration was skipped.\n'
            ;;

        *)
            return 1
            ;;
    esac

    printf '\n[OK] Pokemon Color Scripts installation completed.\n'

    return 0
}

main "$@"
