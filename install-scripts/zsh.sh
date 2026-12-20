#!/usr/bin/env bash
#
# HETFS Arch-Hyprland Installer
# Zsh and Oh My Zsh
#
# Responsibilities:
# - Install Zsh and its supporting packages.
# - Install Oh My Zsh.
# - Install Oh My Zsh plugins.
# - Install HETFS Zsh configuration when appropriate.
# - Optionally change the user's default shell.
#
# Parent installer owns:
# - Logging and output capture.
# - Package database synchronization.
# - System update policy.
# - Installation orchestration.
#
# Requirements:
# - Bash 4.4+
# - Arch Linux
# - Non-root execution
# - sudo, pacman, git
#
# Usage:
#   ./zsh.sh
#   ./zsh.sh --replace-config
#   ./zsh.sh --set-default-shell
#   ./zsh.sh --replace-config --set-default-shell
#   ./zsh.sh --help
#
# Security:
# - Oh My Zsh and its plugins execute shell code.
# - Review upstream repositories before installation.
# - Existing user configuration is preserved by default.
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

readonly SCRIPT_NAME="${0##*/}"

# ============================================================
# Paths
# ============================================================

readonly SCRIPT_DIR="$(
    cd -- "$(dirname -- "${BASH_SOURCE[0]}")" &&
        pwd -P
)"

readonly REPOSITORY_DIR="$(
    cd -- "${SCRIPT_DIR}/.." &&
        pwd -P
)"

readonly ASSETS_DIR="${REPOSITORY_DIR}/assets"

readonly SHARED_FUNCTIONS="${SCRIPT_DIR}/Global_functions.sh"

readonly OMZ_DIRECTORY="${HOME:-}/.oh-my-zsh"

readonly ZSH_CUSTOM_DIR="${ZSH_CUSTOM:-${HOME:-}/.oh-my-zsh/custom}"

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
# Runtime state
# ============================================================

REPLACE_CONFIG=false
SET_DEFAULT_SHELL=false

ACTIVE_STAGE=""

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
}

# ============================================================
# Cleanup
# ============================================================

cleanup() {
    local status=$?

    trap - EXIT

    if [[ -n "${ACTIVE_STAGE}" && -d "${ACTIVE_STAGE}" ]]; then
        if ! rm -rf -- "${ACTIVE_STAGE}"; then
            printf '%s Failed to remove temporary directory: %s\n' \
                "${WARN}" "${ACTIVE_STAGE}" >&2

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
  Existing user configuration is preserved by default.
  Configuration is replaced only with --replace-config.

The parent installer owns logging, package database
synchronization, system updates, and execution order.
EOF
}

# ============================================================
# Argument validation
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
    local command_name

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

    if [[ "${ZSH_CUSTOM_DIR}" != /* ]]; then
        printf '%s ZSH_CUSTOM must be an absolute path.\n' \
            "${ERROR}" >&2
        return 1
    fi

    for command_name in \
        sudo \
        pacman \
        git \
        mktemp \
        mkdir \
        rm \
        cp \
        mv \
        chmod \
        date \
        realpath
    do
        require_command "${command_name}" || return 1
    done

    if ! sudo -v; then
        printf '%s Sudo authentication failed.\n' \
            "${ERROR}" >&2
        return 1
    fi

    return 0
}

# ============================================================
# Package validation
# ============================================================

validate_packages() {
    local package

    printf '\n%s Validating required packages.\n' "${INFO}"

    for package in "${REQUIRED_PACKAGES[@]}"; do
        if ! validate_package_name "${package}"; then
            printf '%s Invalid package name: %s\n' \
                "${ERROR}" "${package}" >&2
            return 1
        fi

        if ! pacman -Si -- "${package}" >/dev/null 2>&1; then
            printf '%s Package unavailable in configured repositories: %s\n' \
                "${ERROR}" "${package}" >&2
            return 1
        fi
    done

    printf '%s Required packages validated.\n' "${OK}"

    return 0
}

# ============================================================
# Package installation
# ============================================================

install_required_packages() {
    local package
    local failed=0

    printf '\n%s Installing Zsh packages.\n' "${INFO}"

    for package in "${REQUIRED_PACKAGES[@]}"; do
        printf '\n%s Installing: %s\n' "${INFO}" "${package}"

        if ! install_package_pacman "${package}"; then
            printf '%s Package installation failed: %s\n' \
                "${ERROR}" "${package}" >&2
            failed=1
        fi
    done

    if (( failed != 0 )); then
        printf '%s One or more required packages failed to install.\n' \
            "${ERROR}" >&2
        return 1
    fi

    printf '\n%s Required packages installed.\n' "${OK}"

    return 0
}

# ============================================================
# Directory validation
# ============================================================

ensure_directory() {
    local directory="$1"

    if [[ -z "${directory}" || "${directory}" == "/" ]]; then
        printf '%s Refusing to create an invalid directory path.\n' \
            "${ERROR}" >&2
        return 1
    fi

    if [[ -L "${directory}" ]]; then
        printf '%s Refusing to use a symbolic-link directory: %s\n' \
            "${ERROR}" "${directory}" >&2
        return 1
    fi

    if [[ -e "${directory}" && ! -d "${directory}" ]]; then
        printf '%s Expected a directory: %s\n' \
            "${ERROR}" "${directory}" >&2
        return 1
    fi

    if [[ ! -d "${directory}" ]]; then
        mkdir -p -- "${directory}" || {
            printf '%s Failed to create directory: %s\n' \
                "${ERROR}" "${directory}" >&2
            return 1
        }
    fi

    return 0
}

# ============================================================
# Repository validation
# ============================================================

validate_repository_installation() {
    local directory="$1"
    local marker="$2"

    if [[ -L "${directory}" || ! -d "${directory}" ]]; then
        return 1
    fi

    if [[ -L "${directory}/.git" ||
          ! -d "${directory}/.git" ]]; then
        return 1
    fi

    if [[ -L "${directory}/${marker}" ||
          ! -f "${directory}/${marker}" ]]; then
        return 1
    fi

    return 0
}

# ============================================================
# Repository installation
# ============================================================

clone_repository() {
    local repository="$1"
    local destination="$2"
    local marker="$3"

    local parent
    local name

    parent="$(dirname -- "${destination}")"
    name="$(basename -- "${destination}")"

    if [[ -L "${destination}" ]]; then
        printf '%s Refusing to use a symbolic-link destination: %s\n' \
            "${ERROR}" "${destination}" >&2
        return 1
    fi

    if [[ -e "${destination}" ]]; then
        if validate_repository_installation "${destination}" "${marker}"; then
            printf '%s Already installed: %s\n' "${OK}" "${name}"
            return 0
        fi

        printf '%s Existing directory is not a valid repository installation: %s\n' \
            "${ERROR}" "${destination}" >&2
        return 1
    fi

    ensure_directory "${parent}" || return 1

    ACTIVE_STAGE="$(
        mktemp -d "${parent}/.hetfs-${name}.XXXXXX"
    )" || {
        printf '%s Could not create staging directory for %s.\n' \
            "${ERROR}" "${name}" >&2
        return 1
    }

    printf '\n%s Cloning %s.\n' "${INFO}" "${name}"

    if ! GIT_TERMINAL_PROMPT=0 \
        git clone --depth 1 -- "${repository}" \
            "${ACTIVE_STAGE}/repository"; then
        printf '%s Failed to clone repository: %s\n' \
            "${ERROR}" "${repository}" >&2
        return 1
    fi

    if ! validate_repository_installation \
        "${ACTIVE_STAGE}/repository" "${marker}"; then
        printf '%s Repository validation failed: %s\n' \
            "${ERROR}" "${name}" >&2
        return 1
    fi

    if ! mv -- "${ACTIVE_STAGE}/repository" "${destination}"; then
        printf '%s Could not install repository: %s\n' \
            "${ERROR}" "${destination}" >&2
        return 1
    fi

    if ! rm -rf -- "${ACTIVE_STAGE}"; then
        printf '%s Repository was installed, but staging cleanup failed: %s\n' \
            "${WARN}" "${ACTIVE_STAGE}" >&2
        return 1
    fi

    ACTIVE_STAGE=""

    printf '%s Installed: %s\n' "${OK}" "${name}"

    return 0
}

# ============================================================
# Oh My Zsh
# ============================================================

install_oh_my_zsh() {
    printf '\n%s Installing Oh My Zsh.\n' "${INFO}"

    clone_repository \
        "https://github.com/ohmyzsh/ohmyzsh.git" \
        "${OMZ_DIRECTORY}" \
        "oh-my-zsh.sh"
}

# ============================================================
# Oh My Zsh plugins
# ============================================================

install_zsh_plugins() {
    local plugin
    local destination
    local repository
    local marker

    ensure_directory "${ZSH_CUSTOM_DIR}" || return 1

    ensure_directory "${ZSH_CUSTOM_DIR}/plugins" || return 1

    printf '\n%s Installing Oh My Zsh plugins.\n' "${INFO}"

    for plugin in "${ZSH_PLUGINS[@]}"; do
        destination="${ZSH_CUSTOM_DIR}/plugins/${plugin}"
        repository="${ZSH_PLUGIN_REPOSITORIES[${plugin}]}"
        marker="${ZSH_PLUGIN_MARKERS[${plugin}]}"

        if ! clone_repository \
            "${repository}" "${destination}" "${marker}"; then
            printf '%s Failed to install plugin: %s\n' \
                "${ERROR}" "${plugin}" >&2
            return 1
        fi
    done

    return 0
}

# ============================================================
# Configuration installation
# ============================================================

install_config_file() {
    local source_file="$1"
    local destination="$2"
    local replace="$3"

    local filename
    local temporary_file
    local backup_file
    local timestamp

    filename="$(basename -- "${destination}")"

    if [[ -L "${source_file}" ||
          ! -f "${source_file}" ||
          ! -r "${source_file}" ]]; then
        printf '%s Configuration source is missing or invalid: %s\n' \
            "${ERROR}" "${source_file}" >&2
        return 1
    fi

    if [[ -L "${destination}" ]]; then
        printf '%s Refusing to replace a symbolic link: %s\n' \
            "${ERROR}" "${destination}" >&2
        return 1
    fi

    if [[ -e "${destination}" && ! -f "${destination}" ]]; then
        printf '%s Configuration destination is not a regular file: %s\n' \
            "${ERROR}" "${destination}" >&2
        return 1
    fi

    if [[ -f "${destination}" && "${replace}" != true ]]; then
        printf '%s Preserving existing configuration: %s\n' \
            "${INFO}" "${filename}"
        return 0
    fi

    if [[ -f "${destination}" ]]; then
        timestamp="$(date '+%Y%m%d%H%M%S')" || return 1

        backup_file="${destination}.backup.${timestamp}.$$"

        if [[ -e "${backup_file}" || -L "${backup_file}" ]]; then
            printf '%s Backup destination already exists: %s\n' \
                "${ERROR}" "${backup_file}" >&2
            return 1
        fi

        if ! cp -a -- "${destination}" "${backup_file}"; then
            printf '%s Could not back up %s.\n' \
                "${ERROR}" "${filename}" >&2
            return 1
        fi

        printf '%s Backup created: %s\n' "${OK}" "${backup_file}"
    fi

    temporary_file="$(
        mktemp "${HOME}/.${filename}.hetfs.XXXXXX"
    )" || {
        printf '%s Could not create temporary configuration file.\n' \
            "${ERROR}" >&2
        return 1
    }

    if ! cp -- "${source_file}" "${temporary_file}"; then
        rm -f -- "${temporary_file}"
        printf '%s Could not stage %s.\n' \
            "${ERROR}" "${filename}" >&2
        return 1
    fi

    if ! chmod 0644 "${temporary_file}"; then
        rm -f -- "${temporary_file}"
        printf '%s Could not set permissions on %s.\n' \
            "${ERROR}" "${filename}" >&2
        return 1
    fi

    if ! mv -f -- "${temporary_file}" "${destination}"; then
        rm -f -- "${temporary_file}"
        printf '%s Could not install %s.\n' \
            "${ERROR}" "${filename}" >&2
        return 1
    fi

    printf '%s Installed configuration: %s\n' "${OK}" "${filename}"

    return 0
}

install_zsh_configuration() {
    printf '\n%s Installing Zsh configuration.\n' "${INFO}"

    install_config_file \
        "${ASSETS_DIR}/.zshrc" \
        "${HOME}/.zshrc" \
        "${REPLACE_CONFIG}" || return 1

    install_config_file \
        "${ASSETS_DIR}/.zprofile" \
        "${HOME}/.zprofile" \
        "${REPLACE_CONFIG}" || return 1

    return 0
}

# ============================================================
# Additional Oh My Zsh themes
# ============================================================

install_additional_themes() {
    local theme_source="${ASSETS_DIR}/add_zsh_theme"
    local theme_destination="${OMZ_DIRECTORY}/themes"

    if [[ -L "${theme_source}" ]]; then
        printf '%s Theme source must not be a symbolic link.\n' \
            "${ERROR}" >&2
        return 1
    fi

    if [[ ! -d "${theme_source}" ]]; then
        printf '%s No additional theme assets found. Skipping.\n' \
            "${INFO}"
        return 0
    fi

    ensure_directory "${theme_destination}" || return 1

    printf '\n%s Installing additional Oh My Zsh themes.\n' "${INFO}"

    # Preserve existing themes. Only missing files are copied.
    if ! cp -a -n -- "${theme_source}/." "${theme_destination}/"; then
        printf '%s Failed to install additional themes.\n' \
            "${ERROR}" >&2
        return 1
    fi

    printf '%s Existing theme files were preserved.\n' "${INFO}"

    return 0
}

# ============================================================
# Default login shell
# ============================================================

change_default_shell() {
    local zsh_path
    local current_uid
    local passwd_entry
    local username
    local current_shell

    require_command chsh || return 1
    require_command getent || return 1
    require_command id || return 1
    require_command grep || return 1

    zsh_path="$(command -v zsh)" || {
        printf '%s Zsh executable was not found.\n' \
            "${ERROR}" >&2
        return 1
    }

    zsh_path="$(realpath -e -- "${zsh_path}")" || {
        printf '%s Could not resolve the Zsh executable.\n' \
            "${ERROR}" >&2
        return 1
    }

    current_uid="$(id -u)" || return 1

    passwd_entry="$(getent passwd "${current_uid}")" || {
        printf '%s Could not resolve the current user account.\n' \
            "${ERROR}" >&2
        return 1
    }

    IFS=: read -r username _ _ _ _ _ current_shell <<< "${passwd_entry}"

    if [[ -z "${username}" || -z "${current_shell}" ]]; then
        printf '%s Current account information is incomplete.\n' \
            "${ERROR}" >&2
        return 1
    fi

    if [[ "${current_shell}" == "${zsh_path}" ]]; then
        printf '%s Zsh is already the default login shell.\n' "${OK}"
        return 0
    fi

    if [[ ! -f /etc/shells ]] ||
       ! grep -Fxq -- "${zsh_path}" /etc/shells; then
        printf '%s Zsh is not listed in /etc/shells: %s\n' \
            "${ERROR}" "${zsh_path}" >&2
        return 1
    fi

    printf '\n%s Changing the default login shell to %s.\n' \
        "${INFO}" "${zsh_path}"

    if ! chsh -s "${zsh_path}" "${username}"; then
        printf '%s Failed to change the default login shell.\n' \
            "${ERROR}" >&2
        return 1
    fi

    printf '%s Default login shell changed to Zsh.\n' "${OK}"
    printf '%s Log out and log in again for the change to take effect.\n' \
        "${INFO}"

    return 0
}

# ============================================================
# Configuration warnings
# ============================================================

report_configuration_warnings() {
    local theme_file="${OMZ_DIRECTORY}/themes/agnosterzak.zsh-theme"

    if [[ ! -f "${theme_file}" ]]; then
        printf '\n%s The configured agnosterzak theme was not found:\n' \
            "${WARN}" >&2
        printf '%s\n' "${theme_file}" >&2
    fi

    if ! command -v fastfetch >/dev/null 2>&1; then
        printf '\n%s The Zsh configuration may invoke fastfetch, but it is not installed.\n' \
            "${WARN}" >&2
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

    printf '\n%s\n' 'Zsh and Oh My Zsh Installation'
    printf '%s\n' '=============================='

    install_required_packages || return 1

    # Verify executables after package installation.
    require_command zsh || return 1
    require_command git || return 1

    install_oh_my_zsh || return 1

    install_zsh_plugins || return 1

    install_additional_themes || return 1

    install_zsh_configuration || return 1

    if [[ "${SET_DEFAULT_SHELL}" == true ]]; then
        change_default_shell || return 1
    else
        printf '\n%s Default login shell was not changed.\n' "${INFO}"
        printf '%s Use --set-default-shell to change it explicitly.\n' \
            "${INFO}"
    fi

    report_configuration_warnings

    printf '\n%s Zsh installation completed.\n' "${OK}"

    return 0
}

main "$@"
