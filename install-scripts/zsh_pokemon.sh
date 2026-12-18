#!/usr/bin/env bash
#
# HETFS Arch-Hyprland Installer
# Pokemon Color Scripts
#
# Responsibility:
# - Install pokemon-colorscripts-git from the AUR.
# - Verify the installed executable.
# - Enable the Pokemon colorscript in the user's Zsh configuration.
# - Disable the compact Fastfetch startup command.
#
# The parent installer owns:
# - Logging and output capture.
# - Package database synchronization.
# - System update policy.
# - Installation orchestration.
#
# Requirements:
# - Bash 4.4+
# - Arch Linux
# - Supported AUR helper (paru or yay)
#
# Usage:
#   ./zsh_pokemon.sh
#   ./zsh_pokemon.sh --help
#

set -Eeuo pipefail

readonly SCRIPT_NAME="${0##*/}"
readonly PACKAGE="pokemon-colorscripts-git"

# ============================================================
# Paths
# ============================================================

SCRIPT_DIR="$(
    cd -- "$(dirname -- "${BASH_SOURCE[0]}")" &&
        pwd -P
)"

readonly GLOBAL_FUNCTIONS="$SCRIPT_DIR/Global_functions.sh"
readonly ZSHRC="${HOME:-}/.zshrc"

# ============================================================
# Zsh Configuration
# ============================================================

readonly POKEMON_COMMAND='pokemon-colorscripts --no-title -s -r | fastfetch -c $HOME/.config/fastfetch/config-pokemon.jsonc --logo-type file-raw --logo-height 10 --logo-width 5 --logo -'

readonly FASTFETCH_COMMAND='fastfetch -c $HOME/.config/fastfetch/config-compact.jsonc'

TEMPORARY_FILE=""

cleanup() {
    if [[ -n "$TEMPORARY_FILE" && -e "$TEMPORARY_FILE" ]]; then
        rm -f -- "$TEMPORARY_FILE"
    fi
}

trap cleanup EXIT

# ============================================================
# Help
# ============================================================

show_help() {
    cat <<EOF
Usage:
  $SCRIPT_NAME [OPTIONS]

Install Pokemon Color Scripts and enable its Zsh startup command.

Options:
  -h, --help    Display this help message.

Package:
  $PACKAGE

Configuration:
  Enables the Pokemon colorscript command in ~/.zshrc.
  Comments out the compact Fastfetch startup command.
  Creates a timestamped backup before modifying ~/.zshrc.

The parent installer owns logging, package database
synchronization, system updates, and execution order.
EOF
}

# ============================================================
# Argument Validation
# ============================================================

parse_arguments() {
    while (($#)); do
        case "$1" in
            -h|--help)
                show_help
                exit 0
                ;;
            *)
                printf 'Error: Unknown option: %s\n' "$1" >&2
                printf 'Use --help for usage information.\n' >&2
                return 2
                ;;
        esac
    done
}

# ============================================================
# Shared Library
# ============================================================

load_shared_library() {
    if [[ ! -f "$GLOBAL_FUNCTIONS" ]]; then
        printf 'Error: Global_functions.sh not found: %s\n' \
            "$GLOBAL_FUNCTIONS" >&2
        return 1
    fi

    if ! source "$GLOBAL_FUNCTIONS"; then
        printf 'Error: Failed to load Global_functions.sh.\n' >&2
        return 1
    fi
}

# ============================================================
# Environment Validation
# ============================================================

validate_environment() {
    if [[ ! -f /etc/arch-release ]]; then
        printf 'Error: This installer supports Arch Linux only.\n' >&2
        return 1
    fi

    require_not_root || return 1

    if [[ -z "${HOME:-}" || ! -d "$HOME" ]]; then
        printf 'Error: HOME is unset or does not exist.\n' >&2
        return 1
    fi

    require_command pacman || return 1
    require_command git || return 1
    require_command awk || return 1
    require_command cp || return 1
    require_command mv || return 1
    require_command mktemp || return 1
    require_command chmod || return 1
    require_command date || return 1
    require_command cmp || return 1
    require_command rm || return 1
}

# ============================================================
# AUR Helper Validation
# ============================================================

validate_aur_helper() {
    local helper

    if ! helper="$(aur_helper_cmd)"; then
        printf 'Error: A supported AUR helper is required.\n' >&2
        return 1
    fi

    printf 'Using AUR helper: %s\n' "$helper"
}

# ============================================================
# Package Installation
# ============================================================

install_pokemon_colorscripts() {
    printf '\nInstalling Pokemon Color Scripts...\n'

    if ! install_package "$PACKAGE"; then
        printf 'Error: Failed to install %s.\n' "$PACKAGE" >&2
        return 1
    fi

    if ! is_package_installed "$PACKAGE"; then
        printf 'Error: Package installation could not be verified.\n' >&2
        return 1
    fi

    if ! command -v pokemon-colorscripts >/dev/null 2>&1; then
        printf 'Error: pokemon-colorscripts executable not found in PATH.\n' >&2
        return 1
    fi

    printf 'Pokemon Color Scripts installed and verified.\n'
}

# ============================================================
# Zsh Configuration Validation
# ============================================================

validate_zsh_configuration() {
    if [[ ! -e "$ZSHRC" && ! -L "$ZSHRC" ]]; then
        printf 'Warning: %s does not exist.\n' "$ZSHRC" >&2
        printf 'Pokemon Color Scripts was installed, but Zsh integration was skipped.\n' >&2
        return 2
    fi

    if [[ -L "$ZSHRC" ]]; then
        printf 'Error: Refusing to modify a symbolic-link .zshrc.\n' >&2
        return 1
    fi

    if [[ ! -f "$ZSHRC" ]]; then
        printf 'Error: .zshrc is not a regular file.\n' >&2
        return 1
    fi

    if [[ ! -r "$ZSHRC" || ! -w "$ZSHRC" ]]; then
        printf 'Error: .zshrc must be readable and writable.\n' >&2
        return 1
    fi

    return 0
}

# ============================================================
# Backup
# ============================================================

backup_zsh_configuration() {
    local timestamp
    local backup

    timestamp="$(date +%Y%m%d%H%M%S)"
    backup="${ZSHRC}.backup.${timestamp}"

    if [[ -e "$backup" || -L "$backup" ]]; then
        printf 'Error: Backup already exists: %s\n' "$backup" >&2
        return 1
    fi

    if ! cp -a -- "$ZSHRC" "$backup"; then
        printf 'Error: Failed to back up .zshrc.\n' >&2
        return 1
    fi

    printf 'Configuration backup created: %s\n' "$backup"
}

# ============================================================
# Pokemon Configuration
# ============================================================

enable_pokemon_colorscripts() {
    local awk_status

    TEMPORARY_FILE="$(
        mktemp "$HOME/.zshrc.pokemon.XXXXXX"
    )" || {
        printf 'Error: Could not create temporary configuration file.\n' >&2
        return 1
    }

    if awk \
        -v pokemon="$POKEMON_COMMAND" \
        -v compact="$FASTFETCH_COMMAND" '
        {
            original = $0
            indent = original
            sub(/[^[:space:]].*$/, "", indent)

            content = substr(original, length(indent) + 1)

            # Enable the Pokemon colorscript command.
            if (content == pokemon || content == ("#" pokemon)) {
                print indent pokemon
                pokemon_found = 1
                next
            }

            # Disable the compact Fastfetch command.
            if (content == compact) {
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
        ' "$ZSHRC" > "$TEMPORARY_FILE"; then
        awk_status=0
    else
        awk_status=$?
    fi

    if ((awk_status != 0)); then
        if ((awk_status == 3)); then
            printf 'Error: The expected Pokemon command was not found in .zshrc.\n' >&2
            printf 'No configuration changes were applied.\n' >&2
        else
            printf 'Error: Failed to process .zshrc.\n' >&2
        fi

        return 1
    fi

    # Avoid unnecessary backups and rewrites.
    if cmp -s -- "$ZSHRC" "$TEMPORARY_FILE"; then
        printf 'Zsh configuration already matches the requested state.\n'
        return 0
    fi

    if ! chmod --reference="$ZSHRC" "$TEMPORARY_FILE"; then
        printf 'Error: Could not preserve .zshrc permissions.\n' >&2
        return 1
    fi

    # Back up before replacing the original configuration.
    if ! backup_zsh_configuration; then
        return 1
    fi

    if ! mv -f -- "$TEMPORARY_FILE" "$ZSHRC"; then
        printf 'Error: Could not update .zshrc.\n' >&2
        return 1
    fi

    TEMPORARY_FILE=""

    printf 'Pokemon Color Scripts enabled in .zshrc.\n'
    printf 'Compact Fastfetch startup command disabled.\n'
}

# ============================================================
# Main
# ============================================================

main() {
    local config_status

    parse_arguments "$@" || return $?

    load_shared_library || return 1
    validate_environment || return 1
    validate_aur_helper || return 1

    printf '\nPokemon Color Scripts Installation\n'
    printf '%s\n' '================================='

    install_pokemon_colorscripts || return 1

    # Capture the optional configuration status without
    # allowing set -e to terminate the script.
    if validate_zsh_configuration; then
        config_status=0
    else
        config_status=$?
    fi

    case "$config_status" in
        0)
            enable_pokemon_colorscripts || return 1
            ;;
        2)
            printf '\nZsh integration was skipped.\n'
            ;;
        *)
            return 1
            ;;
    esac

    printf '\nPokemon Color Scripts installation completed.\n'
}

main "$@"
