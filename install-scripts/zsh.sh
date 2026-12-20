#!/usr/bin/env bash
#
# HETFS Arch-Hyprland Installer
# Zsh and Oh My Zsh runtime
#
# Minimum Bash: 4.4
#
# Responsibilities:
# - Install Zsh and its supporting system packages.
# - Install or validate the Oh My Zsh framework.
# - Install or validate the selected Oh My Zsh plugin sources.
# - Optionally change the user's default login shell.
#
# Configuration ownership:
# - hetfs/shell-config owns Bash, Zsh, Fish, and Yazi configuration.
# - hetfs/archdotfiles owns Arch-specific application dotfiles
#   that do not have a dedicated canonical configuration repository.
# - Arch-Hyprland owns system provisioning and runtime dependencies.
#
# The following legacy assets are intentionally preserved in the
# Arch-Hyprland repository but are not deployed by this installer:
# - assets/.zshrc
# - assets/.zprofile
# - assets/add_zsh_theme/
#
# The canonical shell configuration repository is responsible for
# deploying and maintaining the user's Zsh configuration.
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
#   ./zsh.sh --set-default-shell
#   ./zsh.sh --help
#
# Security:
# - Oh My Zsh and its plugins execute shell code.
# - Review upstream repositories before installation.
# - Existing user configuration is never modified.
# - Existing framework and plugin installations are validated.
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

readonly SHARED_FUNCTIONS="${SCRIPT_DIR}/Global_functions.sh"

readonly USER_HOME="${HOME:-}"
readonly OMZ_DIRECTORY="${USER_HOME}/.oh-my-zsh"

# Respect an explicitly configured Oh My Zsh custom directory.
# Otherwise, use the framework's standard custom directory.
readonly ZSH_CUSTOM_DIR="${ZSH_CUSTOM:-${OMZ_DIRECTORY}/custom}"

readonly ZSH_PLUGIN_DIRECTORY="${ZSH_CUSTOM_DIR}/plugins"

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

readonly OMZ_REPOSITORY="https://github.com/ohmyzsh/ohmyzsh.git"

# ============================================================
# Runtime state
# ============================================================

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

    return 0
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

Install Zsh, Oh My Zsh, and selected plugin runtime dependencies.

Options:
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

Installed runtime components:
  Oh My Zsh
  zsh-autosuggestions
  zsh-syntax-highlighting

Configuration ownership:
  Zsh configuration is maintained by hetfs/shell-config.
  Arch-Hyprland does not deploy .zshrc or .zprofile.
  Arch-Hyprland does not deploy custom Oh My Zsh themes.

Existing user configuration is preserved.

The legacy --replace-config option is no longer supported.
Use the canonical shell-config deployment workflow instead.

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
            --set-default-shell)
                SET_DEFAULT_SHELL=true
                ;;

            --replace-config)
                printf '%s Configuration deployment is no longer owned by Arch-Hyprland.\n' \
                    "${ERROR}" >&2
                printf '%s Manage Zsh configuration through hetfs/shell-config.\n' \
                    "${INFO}" >&2
                return 2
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

    if [[ -z "${USER_HOME}" || ! -d "${USER_HOME}" ]]; then
        printf '%s HOME is unset or does not exist.\n' \
            "${ERROR}" >&2
        return 1
    fi

    if [[ "${ZSH_CUSTOM_DIR}" != /* ||
          "${ZSH_CUSTOM_DIR}" == "/" ]]; then
        printf '%s ZSH_CUSTOM must be a valid absolute directory path.\n' \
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
        mv \
        realpath \
        chsh \
        getent \
        id \
        grep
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

        # An installed package does not need to be present in the
        # currently configured sync databases.
        if pacman -Qq -- "${package}" >/dev/null 2>&1; then
            continue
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
    local directory="${1:-}"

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
        if ! mkdir -p -- "${directory}"; then
            printf '%s Failed to create directory: %s\n' \
                "${ERROR}" "${directory}" >&2
            return 1
        fi
    fi

    return 0
}

# ============================================================
# Git repository validation
# ============================================================

normalize_github_origin() {
    local origin="${1:-}"

    origin="${origin%/}"
    origin="${origin%.git}"

    case "${origin}" in
        https://github.com/*)
            origin="${origin#https://github.com/}"
            ;;
        http://github.com/*)
            origin="${origin#http://github.com/}"
            ;;
        git@github.com:*)
            origin="${origin#git@github.com:}"
            ;;
        ssh://git@github.com/*)
            origin="${origin#ssh://git@github.com/}"
            ;;
        *)
            return 1
            ;;
    esac

    printf '%s\n' "${origin}"
}

validate_repository_installation() {
    local directory="${1:-}"
    local marker="${2:-}"
    local expected_origin="${3:-}"
    local actual_origin
    local normalized_origin
    local normalized_expected
    local repository_root

    if [[ -z "${directory}" ||
          -z "${marker}" ||
          -z "${expected_origin}" ]]; then
        return 1
    fi

    if [[ -L "${directory}" || ! -d "${directory}" ]]; then
        return 1
    fi

    if [[ -L "${directory}/.git" ||
          ! -e "${directory}/.git" ]]; then
        return 1
    fi

    if [[ -L "${directory}/${marker}" ||
          ! -f "${directory}/${marker}" ]]; then
        return 1
    fi

    repository_root="$(
        git -C "${directory}" rev-parse --show-toplevel 2>/dev/null
    )" || return 1

    repository_root="$(realpath -e -- "${repository_root}")" || return 1

    if [[ "${repository_root}" != "$(realpath -e -- "${directory}")" ]]; then
        return 1
    fi

    actual_origin="$(
        git -C "${directory}" remote get-url origin 2>/dev/null
    )" || return 1

    normalized_origin="$(normalize_github_origin "${actual_origin}")" ||
        return 1

    normalized_expected="$(
        normalize_github_origin "${expected_origin}"
    )" || return 1

    [[ "${normalized_origin}" == "${normalized_expected}" ]]
}

# ============================================================
# Repository installation
# ============================================================

clone_repository() {
    local repository="${1:-}"
    local destination="${2:-}"
    local marker="${3:-}"
    local expected_origin="${4:-}"

    local parent
    local name
    local staged_repository

    if [[ -z "${repository}" ||
          -z "${destination}" ||
          -z "${marker}" ||
          -z "${expected_origin}" ]]; then
        printf '%s Invalid repository installation arguments.\n' \
            "${ERROR}" >&2
        return 1
    fi

    parent="$(dirname -- "${destination}")"
    name="$(basename -- "${destination}")"

    if [[ "${destination}" == "/" ||
          "${destination}" == "${parent}" ]]; then
        printf '%s Invalid repository destination: %s\n' \
            "${ERROR}" "${destination}" >&2
        return 1
    fi

    if [[ -L "${destination}" ]]; then
        printf '%s Refusing to use a symbolic-link destination: %s\n' \
            "${ERROR}" "${destination}" >&2
        return 1
    fi

    if [[ -e "${destination}" ]]; then
        if validate_repository_installation \
            "${destination}" "${marker}" "${expected_origin}"; then
            printf '%s Already installed and validated: %s\n' \
                "${OK}" "${name}"
            return 0
        fi

        printf '%s Existing installation is invalid or has an unexpected origin: %s\n' \
            "${ERROR}" "${destination}" >&2
        printf '%s Inspect the directory before replacing it manually.\n' \
            "${INFO}" >&2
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

    staged_repository="${ACTIVE_STAGE}/repository"

    printf '\n%s Cloning %s.\n' "${INFO}" "${name}"

    if ! GIT_TERMINAL_PROMPT=0 \
        git clone --depth 1 -- "${repository}" "${staged_repository}"; then
        printf '%s Failed to clone repository: %s\n' \
            "${ERROR}" "${repository}" >&2
        return 1
    fi

    if ! validate_repository_installation \
        "${staged_repository}" "${marker}" "${expected_origin}"; then
        printf '%s Repository validation failed: %s\n' \
            "${ERROR}" "${name}" >&2
        return 1
    fi

    # -T prevents mv from placing the staged directory inside a
    # destination that appears during installation.
    # -n prevents replacing a destination created concurrently.
    if ! mv -T -n -- "${staged_repository}" "${destination}"; then
        printf '%s Could not install repository: %s\n' \
            "${ERROR}" "${destination}" >&2
        return 1
    fi

    if ! validate_repository_installation \
        "${destination}" "${marker}" "${expected_origin}"; then
        printf '%s Repository installation could not be verified: %s\n' \
            "${ERROR}" "${destination}" >&2
        return 1
    fi

    if ! rm -rf -- "${ACTIVE_STAGE}"; then
        printf '%s Repository was installed, but staging cleanup failed: %s\n' \
            "${WARN}" "${ACTIVE_STAGE}" >&2
        return 1
    fi

    ACTIVE_STAGE=""

    printf '%s Installed and validated: %s\n' "${OK}" "${name}"

    return 0
}

# ============================================================
# Oh My Zsh framework
# ============================================================

install_oh_my_zsh() {
    printf '\n%s Validating Oh My Zsh installation.\n' "${INFO}"

    clone_repository \
        "${OMZ_REPOSITORY}" \
        "${OMZ_DIRECTORY}" \
        "oh-my-zsh.sh" \
        "${OMZ_REPOSITORY}"
}

# ============================================================
# Oh My Zsh plugin runtime dependencies
# ============================================================

install_zsh_plugins() {
    local plugin
    local destination
    local repository
    local marker

    if [[ -L "${ZSH_CUSTOM_DIR}" ]]; then
        printf '%s ZSH_CUSTOM must not be a symbolic link: %s\n' \
            "${ERROR}" "${ZSH_CUSTOM_DIR}" >&2
        return 1
    fi

    ensure_directory "${ZSH_CUSTOM_DIR}" || return 1
    ensure_directory "${ZSH_PLUGIN_DIRECTORY}" || return 1

    printf '\n%s Installing Oh My Zsh plugin runtime dependencies.\n' \
        "${INFO}"

    for plugin in "${ZSH_PLUGINS[@]}"; do
        destination="${ZSH_PLUGIN_DIRECTORY}/${plugin}"
        repository="${ZSH_PLUGIN_REPOSITORIES[${plugin}]}"
        marker="${ZSH_PLUGIN_MARKERS[${plugin}]}"

        if ! clone_repository \
            "${repository}" \
            "${destination}" \
            "${marker}" \
            "${repository}"; then
            printf '%s Failed to install plugin runtime dependency: %s\n' \
                "${ERROR}" "${plugin}" >&2
            return 1
        fi
    done

    printf '%s Plugin runtime dependencies are ready.\n' "${OK}"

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
# Configuration ownership notice
# ============================================================

report_configuration_ownership() {
    printf '\n%s Zsh configuration was not deployed or modified.\n' \
        "${INFO}"

    printf '%s Canonical configuration owner: hetfs/shell-config\n' \
        "${INFO}"

    printf '%s Arch-Hyprland legacy Zsh assets were left untouched.\n' \
        "${INFO}"

    printf '%s Review and deploy shell configuration through the canonical repository.\n' \
        "${NOTE}"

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

    validate_packages || return 1

    printf '\n%s\n' 'Zsh and Oh My Zsh Runtime Installation'
    printf '%s\n' '======================================'

    install_required_packages || return 1

    # Verify executables after package installation.
    require_command zsh || return 1
    require_command git || return 1

    install_oh_my_zsh || return 1

    install_zsh_plugins || return 1

    if [[ "${SET_DEFAULT_SHELL}" == true ]]; then
        change_default_shell || return 1
    else
        printf '\n%s Default login shell was not changed.\n' "${INFO}"
        printf '%s Use --set-default-shell to change it explicitly.\n' \
            "${INFO}"
    fi

    report_configuration_ownership

    printf '\n%s Zsh runtime installation completed.\n' "${OK}"

    return 0
}

# ============================================================
# Entrypoint
# ============================================================

if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
    main "$@"
fi
