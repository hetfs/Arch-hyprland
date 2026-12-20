#!/usr/bin/env bash
#
# HETFS Arch-Hyprland Installer
# External dotfiles deployment
#
# Repository:
#   https://github.com/hetfs/Arch-hyprland
#
# Configuration source:
#   https://github.com/hetfs/archdotfiles
#
# Configuration manager:
#   chezmoi
#
# Minimum Bash: 4.4
#
# Responsibilities:
#   - Verify dotfiles deployment prerequisites.
#   - Install chezmoi from the official Arch repositories when missing.
#   - Initialize the external HETFS archdotfiles source when absent.
#   - Verify the initialized source repository and its origin.
#   - Display proposed configuration changes for review.
#
# Ownership:
#   - archdotfiles owns its dotfile contents and templates.
#   - Arch-Hyprland owns deployment orchestration only.
#   - shell-config owns shell configuration.
#   - nvim-config owns Neovim configuration.
#   - wezterm-config owns WezTerm configuration.
#
# Safety:
#   - Never maintain dotfile contents in this repository.
#   - Never replace or reinitialize an existing chezmoi source.
#   - Never automatically apply configuration changes.
#   - Never modify system services or the login shell.
#   - Never run a full system upgrade.
#
# The parent installer owns logging and output capture.
#

set -Eeuo pipefail

# ============================================================
# Constants
# ============================================================

readonly DOTFILES_REPOSITORY="https://github.com/hetfs/archdotfiles.git"
readonly DOTFILES_REPOSITORY_NAME="hetfs/archdotfiles"

# ============================================================
# Script paths
# ============================================================

readonly SCRIPT_DIR="$(
    cd -- "$(dirname -- "${BASH_SOURCE[0]}")" &&
        pwd -P
)"

readonly GLOBAL_FUNCTIONS="${SCRIPT_DIR}/Global_functions.sh"

# ============================================================
# Shared library
# ============================================================

if [[ -L "${GLOBAL_FUNCTIONS}" ||
      ! -f "${GLOBAL_FUNCTIONS}" ||
      ! -r "${GLOBAL_FUNCTIONS}" ]]; then
    printf '[ERROR] Global_functions.sh is missing or invalid.\n' >&2
    exit 1
fi

# shellcheck source=install-scripts/Global_functions.sh
source "${GLOBAL_FUNCTIONS}"

# ============================================================
# Runtime validation
# ============================================================

validate_environment() {
    local resolved_home

    if (( BASH_VERSINFO[0] < 4 ||
          (BASH_VERSINFO[0] == 4 &&
           BASH_VERSINFO[1] < 4) )); then
        printf '%s Bash 4.4 or newer is required.\n' \
            "${ERROR}" >&2
        return 1
    fi

    require_not_root || return 1

    if [[ -z "${HOME:-}" || "${HOME}" != /* ]]; then
        printf '%s HOME must contain an absolute directory path.\n' \
            "${ERROR}" >&2
        return 1
    fi

    require_command realpath || return 1
    require_command pacman || return 1
    require_command sudo || return 1
    require_command git || return 1

    if [[ ! -d "${HOME}" || ! -w "${HOME}" ]]; then
        printf '%s Home directory is unavailable or not writable: %s\n' \
            "${ERROR}" "${HOME}" >&2
        return 1
    fi

    resolved_home="$(realpath -e -- "${HOME}")" || {
        printf '%s Could not resolve the home directory.\n' \
            "${ERROR}" >&2
        return 1
    }

    if [[ ! -d "${resolved_home}" ]]; then
        printf '%s Resolved home path is not a directory.\n' \
            "${ERROR}" >&2
        return 1
    fi

    return 0
}

# ============================================================
# Install chezmoi
# ============================================================

install_chezmoi() {
    printf '\n%s Checking chezmoi installation.\n' "${INFO}"

    if command -v chezmoi >/dev/null 2>&1; then
        printf '%s chezmoi is already available.\n' "${OK}"
        return 0
    fi

    printf '%s chezmoi is not installed.\n' "${NOTE}"
    printf '%s Installing chezmoi from the official Arch repositories.\n' \
        "${INFO}"

    install_package_pacman chezmoi || {
        printf '%s Could not install chezmoi.\n' "${ERROR}" >&2
        return 1
    }

    require_command chezmoi || return 1

    printf '%s chezmoi installation verified.\n' "${OK}"

    return 0
}

# ============================================================
# Repository URL validation
# ============================================================

normalize_repository_url() {
    local repository_url="${1:-}"

    # Remove a trailing slash.
    repository_url="${repository_url%/}"

    # Treat HTTPS and SSH URLs with or without .git as equivalent.
    repository_url="${repository_url%.git}"

    printf '%s\n' "${repository_url}"
}

is_approved_repository_url() {
    local repository_url="${1:-}"
    local normalized_url

    normalized_url="$(normalize_repository_url "${repository_url}")"

    case "${normalized_url}" in
        "https://github.com/hetfs/archdotfiles"|\
        "git@github.com:hetfs/archdotfiles"|\
        "ssh://git@github.com/hetfs/archdotfiles")
            return 0
            ;;
        *)
            return 1
            ;;
    esac
}

# ============================================================
# Resolve chezmoi source directory
# ============================================================

resolve_chezmoi_source() {
    local source_directory

    source_directory="$(chezmoi source-path 2>/dev/null)" || {
        printf '%s Could not resolve the chezmoi source directory.\n' \
            "${ERROR}" >&2
        return 1
    }

    if [[ -z "${source_directory}" || "${source_directory}" != /* ]]; then
        printf '%s Invalid chezmoi source directory: %s\n' \
            "${ERROR}" "${source_directory}" >&2
        return 1
    fi

    printf '%s\n' "${source_directory}"
}

# ============================================================
# Verify initialized source repository
# ============================================================

verify_dotfiles_repository() {
    local source_directory="${1:-}"
    local resolved_source
    local repository_root
    local resolved_repository_root
    local repository_url

    if [[ -z "${source_directory}" ]]; then
        printf '%s Source directory cannot be empty.\n' \
            "${ERROR}" >&2
        return 1
    fi

    if [[ -L "${source_directory}" ||
          ! -d "${source_directory}" ]]; then
        printf '%s Invalid chezmoi source directory: %s\n' \
            "${ERROR}" "${source_directory}" >&2
        return 1
    fi

    resolved_source="$(realpath -e -- "${source_directory}")" || {
        printf '%s Could not resolve the chezmoi source path.\n' \
            "${ERROR}" >&2
        return 1
    }

    repository_root="$(
        git -C "${resolved_source}" rev-parse --show-toplevel 2>/dev/null
    )" || {
        printf '%s The chezmoi source is not a Git repository.\n' \
            "${ERROR}" >&2
        return 1
    }

    resolved_repository_root="$(
        realpath -e -- "${repository_root}"
    )" || {
        printf '%s Could not resolve the Git repository root.\n' \
            "${ERROR}" >&2
        return 1
    }

    if [[ "${resolved_repository_root}" != "${resolved_source}" ]]; then
        printf '%s Git repository root does not match the chezmoi source.\n' \
            "${ERROR}" >&2
        return 1
    fi

    repository_url="$(
        git -C "${resolved_source}" remote get-url origin 2>/dev/null
    )" || {
        printf '%s The source repository has no origin remote.\n' \
            "${ERROR}" >&2
        return 1
    }

    if ! is_approved_repository_url "${repository_url}"; then
        printf '%s Existing chezmoi source belongs to another repository.\n' \
            "${ERROR}" >&2
        printf '%s Expected repository: %s\n' \
            "${INFO}" "${DOTFILES_REPOSITORY}" >&2
        printf '%s Found origin: %s\n' \
            "${INFO}" "${repository_url}" >&2
        return 1
    fi

    printf '%s Verified source repository: %s\n' \
        "${OK}" "${DOTFILES_REPOSITORY_NAME}"

    return 0
}

# ============================================================
# Initialize external dotfiles repository
# ============================================================

initialize_dotfiles_repository() {
    local source_directory

    source_directory="$(resolve_chezmoi_source)" || return 1

    # Refuse symlinks and every pre-existing filesystem object.
    # This prevents initialization from replacing an existing source,
    # including an empty directory or an unrelated repository.
    if [[ -L "${source_directory}" ]]; then
        printf '%s Refusing a symbolic-link chezmoi source directory.\n' \
            "${ERROR}" >&2
        return 1
    fi

    if [[ -e "${source_directory}" ]]; then
        if [[ ! -d "${source_directory}" ]]; then
            printf '%s Existing chezmoi source path is not a directory.\n' \
                "${ERROR}" >&2
            return 1
        fi

        printf '%s Existing chezmoi source detected.\n' "${INFO}"

        verify_dotfiles_repository "${source_directory}" || return 1

        printf '%s Existing archdotfiles source will be reused.\n' \
            "${OK}"

        return 0
    fi

    printf '\n%s Initializing HETFS archdotfiles.\n' "${INFO}"
    printf '%s Repository: %s\n' \
        "${INFO}" "${DOTFILES_REPOSITORY}"

    # Deliberately omit --apply.
    # Configuration changes must be reviewed before deployment.
    if ! chezmoi init "${DOTFILES_REPOSITORY}"; then
        printf '%s chezmoi initialization failed.\n' "${ERROR}" >&2
        return 1
    fi

    source_directory="$(resolve_chezmoi_source)" || return 1

    verify_dotfiles_repository "${source_directory}" || return 1

    printf '%s HETFS archdotfiles initialized successfully.\n' "${OK}"

    return 0
}

# ============================================================
# Review proposed configuration changes
# ============================================================

review_dotfiles_changes() {
    printf '\n%s Reviewing proposed dotfiles changes.\n' "${INFO}"
    printf '%s Running chezmoi diff.\n' "${NOTE}"

    if ! chezmoi diff; then
        printf '%s Could not generate the chezmoi diff.\n' \
            "${ERROR}" >&2
        return 1
    fi

    printf '\n%s Dotfiles source is ready for review.\n' "${OK}"

    printf '\n%s Review the proposed changes before applying them.\n' \
        "${NOTE}"

    printf '%s Inspect proposed changes with:\n' "${INFO}"
    printf '  chezmoi diff\n'

    printf '\n%s Apply only after reviewing the changes:\n' "${INFO}"
    printf '  chezmoi apply\n'

    return 0
}

# ============================================================
# Main
# ============================================================

main() {
    printf '\n%s HETFS external dotfiles deployment\n' "${NOTE}"
    printf '%s Source: %s\n' \
        "${INFO}" "${DOTFILES_REPOSITORY}"

    validate_environment || return 1

    install_chezmoi || return 1

    require_command git || return 1
    require_command chezmoi || return 1

    initialize_dotfiles_repository || return 1

    review_dotfiles_changes || return 1

    printf '\n%s Dotfiles initialization and review completed.\n' \
        "${OK}"

    return 0
}

# ============================================================
# Entrypoint
# ============================================================

main "$@"
