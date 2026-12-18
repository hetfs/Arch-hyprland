#!/usr/bin/env bash
#
# HETFS Arch-Hyprland Installer
# Zsh and Oh My Zsh
#
# Responsibility:
# - Install Zsh and its supporting packages.
# - Install Oh My Zsh.
# - Install Oh My Zsh plugins.
# - Install HETFS Zsh configuration when appropriate.
# - Optionally change the user's default shell.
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
# - sudo
# - pacman
# - git
#
# Usage:
#   ./zsh.sh
#   ./zsh.sh --replace-config
#   ./zsh.sh --set-default-shell
#   ./zsh.sh --replace-config --set-default-shell
#   ./zsh.sh --help
#

set -Eeuo pipefail

readonly SCRIPT_NAME="${0##*/}"

# ============================================================
# Configuration
# ============================================================

readonly -a REQUIRED_PACKAGES=(
    curl
    fzf
    git
    lsd
    mercurial
    zsh
    zsh-completions
)

readonly -a ZSH_PLUGINS=(
    zsh-autosuggestions
    zsh-syntax-highlighting
)

readonly -A ZSH_PLUGIN_REPOSITORIES=(
    [zsh-autosuggestions]="https://github.com/zsh-users/zsh-autosuggestions.git"
    [zsh-syntax-highlighting]="https://github.com/zsh-users/zsh-syntax-highlighting.git"
)

readonly -A ZSH_PLUGIN_MARKERS=(
    [zsh-autosuggestions]="zsh-autosuggestions.zsh"
    [zsh-syntax-highlighting]="zsh-syntax-highlighting.zsh"
)

# ============================================================
# Paths
# ============================================================

SCRIPT_DIR="$(
    cd -- "$(dirname -- "${BASH_SOURCE[0]}")" &&
        pwd -P
)"

REPOSITORY_DIR="$(
    cd -- "$SCRIPT_DIR/.." &&
        pwd -P
)"

ASSETS_DIR="$REPOSITORY_DIR/assets"

GLOBAL_FUNCTIONS="$SCRIPT_DIR/Global_functions.sh"

ZSH_CUSTOM_DIR="${ZSH_CUSTOM:-${HOME:-}/.oh-my-zsh/custom}"

OMZ_DIRECTORY="${HOME:-}/.oh-my-zsh"

# ============================================================
# Runtime State
# ============================================================

REPLACE_CONFIG=false
SET_DEFAULT_SHELL=false

ACTIVE_STAGE=""

# ============================================================
# Cleanup
# ============================================================

cleanup() {
    if [[ -n "$ACTIVE_STAGE" && -d "$ACTIVE_STAGE" ]]; then
        rm -rf -- "$ACTIVE_STAGE"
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

Install Zsh, Oh My Zsh, and selected plugins.

Options:
  --replace-config       Back up and replace existing .zshrc
                         and .zprofile files.
  --set-default-shell    Change the user's login shell to Zsh.
  -h, --help             Display this help message.

Installed packages:
  curl
  fzf
  git
  lsd
  mercurial
  zsh
  zsh-completions

Installed plugins:
  zsh-autosuggestions
  zsh-syntax-highlighting

Configuration:
  Default behavior preserves existing user configuration.
  Existing configuration is replaced only with --replace-config.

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
            --replace-config)
                REPLACE_CONFIG=true
                ;;
            --set-default-shell)
                SET_DEFAULT_SHELL=true
                ;;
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

        shift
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

    require_command sudo || return 1
    require_command pacman || return 1
    require_command git || return 1
    require_command zsh || {
        # Zsh is installed by this script, so it is not
        # required to exist before package installation.
        :
    }

    if [[ "$ZSH_CUSTOM_DIR" != /* ]]; then
        printf 'Error: ZSH_CUSTOM must be an absolute path.\n' >&2
        return 1
    fi

    if ! sudo -v; then
        printf 'Error: Failed to authenticate with sudo.\n' >&2
        return 1
    fi
}

# ============================================================
# Package Validation
# ============================================================

validate_packages() {
    local package

    for package in "${REQUIRED_PACKAGES[@]}"; do
        if ! validate_package_name "$package"; then
            printf 'Error: Invalid package name: %s\n' \
                "$package" >&2
            return 1
        fi

        if ! pacman -Si "$package" >/dev/null 2>&1; then
            printf 'Error: Package unavailable in configured repositories: %s\n' \
                "$package" >&2
            return 1
        fi
    done
}

# ============================================================
# Package Installation
# ============================================================

install_required_packages() {
    local package
    local failed=0

    printf '\nInstalling Zsh packages...\n'

    for package in "${REQUIRED_PACKAGES[@]}"; do
        printf '\nInstalling: %s\n' "$package"

        if ! install_package_pacman "$package"; then
            printf 'Error: Package installation failed: %s\n' \
                "$package" >&2
            failed=1
        fi
    done

    return "$failed"
}

# ============================================================
# Directory Validation
# ============================================================

ensure_directory() {
    local directory="$1"

    if [[ -L "$directory" ]]; then
        printf 'Error: Refusing to use a symbolic-link directory: %s\n' \
            "$directory" >&2
        return 1
    fi

    if [[ -e "$directory" && ! -d "$directory" ]]; then
        printf 'Error: Expected a directory: %s\n' \
            "$directory" >&2
        return 1
    fi

    mkdir -p -- "$directory"
}

# ============================================================
# Repository Installation
# ============================================================

clone_repository() {
    local repository="$1"
    local destination="$2"
    local marker="$3"
    local parent
    local name

    parent="$(dirname -- "$destination")"
    name="$(basename -- "$destination")"

    if [[ -L "$destination" ]]; then
        printf 'Error: Refusing to use a symbolic-link destination: %s\n' \
            "$destination" >&2
        return 1
    fi

    if [[ -e "$destination" ]]; then
        if [[ -f "$destination/$marker" ]]; then
            printf 'Already installed: %s\n' "$name"
            return 0
        fi

        printf 'Error: Existing directory is not a valid installation: %s\n' \
            "$destination" >&2
        return 1
    fi

    ensure_directory "$parent" || return 1

    ACTIVE_STAGE="$(
        mktemp -d "$parent/.hetfs-${name}.XXXXXX"
    )" || {
        printf 'Error: Could not create staging directory for %s.\n' \
            "$name" >&2
        return 1
    }

    printf 'Cloning %s...\n' "$name"

    if ! git clone --depth 1 -- "$repository" "$ACTIVE_STAGE/repository"; then
        printf 'Error: Failed to clone %s.\n' "$repository" >&2
        return 1
    fi

    if [[ ! -f "$ACTIVE_STAGE/repository/$marker" ]]; then
        printf 'Error: Repository validation failed for %s.\n' \
            "$name" >&2
        return 1
    fi

    if ! mv -- "$ACTIVE_STAGE/repository" "$destination"; then
        printf 'Error: Could not install repository: %s\n' \
            "$destination" >&2
        return 1
    fi

    rm -rf -- "$ACTIVE_STAGE"
    ACTIVE_STAGE=""

    printf 'Installed: %s\n' "$name"
}

# ============================================================
# Oh My Zsh
# ============================================================

install_oh_my_zsh() {
    printf '\nInstalling Oh My Zsh...\n'

    clone_repository \
        "https://github.com/ohmyzsh/ohmyzsh.git" \
        "$OMZ_DIRECTORY" \
        "oh-my-zsh.sh"
}

# ============================================================
# Oh My Zsh Plugins
# ============================================================

install_zsh_plugins() {
    local plugin
    local destination
    local repository
    local marker

    ensure_directory "$ZSH_CUSTOM_DIR/plugins" || return 1

    printf '\nInstalling Oh My Zsh plugins...\n'

    for plugin in "${ZSH_PLUGINS[@]}"; do
        destination="$ZSH_CUSTOM_DIR/plugins/$plugin"
        repository="${ZSH_PLUGIN_REPOSITORIES[$plugin]}"
        marker="${ZSH_PLUGIN_MARKERS[$plugin]}"

        if ! clone_repository "$repository" "$destination" "$marker"; then
            printf 'Error: Failed to install plugin: %s\n' \
                "$plugin" >&2
            return 1
        fi
    done
}

# ============================================================
# Configuration Installation
# ============================================================

install_config_file() {
    local source_file="$1"
    local destination="$2"
    local replace="$3"
    local filename
    local temporary_file
    local backup_file

    filename="$(basename -- "$destination")"

    if [[ ! -f "$source_file" || -L "$source_file" ]]; then
        printf 'Error: Configuration source is missing or invalid: %s\n' \
            "$source_file" >&2
        return 1
    fi

    if [[ -L "$destination" ]]; then
        printf 'Error: Refusing to replace a symbolic link: %s\n' \
            "$destination" >&2
        return 1
    fi

    if [[ -e "$destination" && ! -f "$destination" ]]; then
        printf 'Error: Configuration destination is not a regular file: %s\n' \
            "$destination" >&2
        return 1
    fi

    if [[ -f "$destination" && "$replace" != true ]]; then
        printf 'Preserving existing configuration: %s\n' "$filename"
        return 0
    fi

    if [[ -f "$destination" ]]; then
        backup_file="${destination}.backup.$(date +%Y%m%d%H%M%S)"

        if [[ -e "$backup_file" || -L "$backup_file" ]]; then
            printf 'Error: Backup destination already exists: %s\n' \
                "$backup_file" >&2
            return 1
        fi

        if ! cp -a -- "$destination" "$backup_file"; then
            printf 'Error: Could not back up %s.\n' "$filename" >&2
            return 1
        fi

        printf 'Backup created: %s\n' "$backup_file"
    fi

    temporary_file="$(
        mktemp "$HOME/.${filename}.hetfs.XXXXXX"
    )" || {
        printf 'Error: Could not create temporary configuration file.\n' >&2
        return 1
    }

    if ! cp -- "$source_file" "$temporary_file"; then
        rm -f -- "$temporary_file"
        printf 'Error: Could not stage %s.\n' "$filename" >&2
        return 1
    fi

    chmod 0644 "$temporary_file"

    if ! mv -f -- "$temporary_file" "$destination"; then
        rm -f -- "$temporary_file"
        printf 'Error: Could not install %s.\n' "$filename" >&2
        return 1
    fi

    printf 'Installed configuration: %s\n' "$filename"
}

install_zsh_configuration() {
    printf '\nInstalling Zsh configuration...\n'

    install_config_file \
        "$ASSETS_DIR/.zshrc" \
        "$HOME/.zshrc" \
        "$REPLACE_CONFIG" || return 1

    install_config_file \
        "$ASSETS_DIR/.zprofile" \
        "$HOME/.zprofile" \
        "$REPLACE_CONFIG" || return 1
}

# ============================================================
# Additional Oh My Zsh Themes
# ============================================================

install_additional_themes() {
    local theme_source="$ASSETS_DIR/add_zsh_theme"
    local theme_destination="$OMZ_DIRECTORY/themes"

    if [[ ! -d "$theme_source" ]]; then
        printf 'Warning: Additional theme assets were not found: %s\n' \
            "$theme_source" >&2
        return 0
    fi

    if [[ -L "$theme_source" ]]; then
        printf 'Error: Theme source must not be a symbolic link.\n' >&2
        return 1
    fi

    ensure_directory "$theme_destination" || return 1

    printf '\nInstalling additional Oh My Zsh themes...\n'

    # Preserve existing themes. Only missing files are copied.
    if ! cp -a -n -- "$theme_source/." "$theme_destination/"; then
        printf 'Error: Failed to install additional themes.\n' >&2
        return 1
    fi
}

# ============================================================
# Default Shell
# ============================================================

change_default_shell() {
    local zsh_path
    local current_shell

    require_command chsh || return 1
    require_command getent || return 1
    require_command grep || return 1

    zsh_path="$(command -v zsh)" || {
        printf 'Error: Zsh executable was not found.\n' >&2
        return 1
    }

    current_shell="$(
        getent passwd "$USER" | awk -F: '{print $7}'
    )" || {
        printf 'Error: Could not determine the current login shell.\n' >&2
        return 1
    }

    if [[ "$current_shell" == "$zsh_path" ]]; then
        printf 'Zsh is already the default login shell.\n'
        return 0
    fi

    if [[ ! -f /etc/shells ]] || ! grep -Fxq -- "$zsh_path" /etc/shells; then
        printf 'Error: Zsh is not listed in /etc/shells: %s\n' \
            "$zsh_path" >&2
        return 1
    fi

    printf 'Changing the default login shell to %s...\n' "$zsh_path"

    if ! chsh -s "$zsh_path"; then
        printf 'Error: Failed to change the default login shell.\n' >&2
        return 1
    fi

    printf 'Default login shell changed to Zsh.\n'
    printf 'Log out and log in again for the change to take effect.\n'
}

# ============================================================
# Configuration Warnings
# ============================================================

report_configuration_warnings() {
    local theme_file="$OMZ_DIRECTORY/themes/agnosterzak.zsh-theme"

    if [[ ! -f "$theme_file" ]]; then
        printf '\nWarning: The supplied .zshrc selects the agnosterzak theme,\n' >&2
        printf 'but the theme file was not found at:\n%s\n' \
            "$theme_file" >&2
    fi

    if ! command -v fastfetch >/dev/null 2>&1; then
        printf '\nWarning: The supplied .zshrc invokes fastfetch,\n' >&2
        printf 'but fastfetch is not installed or available in PATH.\n' >&2
    fi
}

# ============================================================
# Main
# ============================================================

main() {
    parse_arguments "$@" || return $?

    load_shared_library || return 1
    validate_environment || return 1
    validate_packages || return 1

    printf '\nZsh and Oh My Zsh Installation\n'
    printf '%s\n' '=============================='

    install_required_packages || return 1

    # Confirm that the required executables are now available.
    require_command zsh || return 1
    require_command git || return 1

    install_oh_my_zsh || return 1
    install_zsh_plugins || return 1
    install_additional_themes || return 1
    install_zsh_configuration || return 1

    if [[ "$SET_DEFAULT_SHELL" == true ]]; then
        change_default_shell || return 1
    else
        printf '\nDefault login shell was not changed.\n'
        printf 'Use --set-default-shell to change it explicitly.\n'
    fi

    report_configuration_warnings

    printf '\nZsh installation completed.\n'
}

main "$@"
