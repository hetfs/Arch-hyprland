#!/usr/bin/env bash
#
# HETFS Arch-Hyprland
# Automatic repository bootstrap
#
# Repository:
#   https://github.com/hetfs/Arch-hyprland
#
# Responsibility:
# - Validate the bootstrap environment.
# - Install Git when it is missing.
# - Clone the HETFS Arch-Hyprland repository.
# - Safely fast-forward an existing repository checkout.
# - Launch the main installer.
#
# The main installer owns:
# - Installation orchestration.
# - Logging and output capture.
# - Package installation.
# - System update policy.
# - Interactive configuration.
#
# Requirements:
# - Bash 4.4+
# - Arch Linux
# - sudo
# - pacman
#
# Usage:
#   ./auto-install.sh
#   ./auto-install.sh --help
#   ./auto-install.sh --preset presets/default.conf
#

set -Eeuo pipefail
IFS=$' \t\n'
umask 077

# ============================================================
# Constants
# ============================================================

readonly MIN_BASH_MAJOR=4
readonly MIN_BASH_MINOR=4

readonly DISTRO_NAME="Arch-Hyprland"
readonly REPOSITORY_URL="https://github.com/hetfs/Arch-hyprland.git"
readonly REPOSITORY_BRANCH="main"
readonly REPOSITORY_DIR="${HOME:-}/Arch-Hyprland"

TEMP_DIR=""

# ============================================================
# Terminal colors
# ============================================================

OK=""
ERROR=""
NOTE=""
INFO=""
WARN=""
MAGENTA=""
YELLOW=""
GREEN=""
BLUE=""
SKY_BLUE=""
RESET=""

initialize_colors() {
    [[ -t 1 ]] || return 0
    [[ -n "${TERM:-}" && "$TERM" != "dumb" ]] || return 0
    command -v tput >/dev/null 2>&1 || return 0

    local colors
    local green red yellow blue cyan magenta reset

    colors="$(tput colors 2>/dev/null)" || return 0

    [[ "$colors" =~ ^[0-9]+$ ]] || return 0
    (( colors >= 8 )) || return 0

    green="$(tput setaf 2 2>/dev/null)" || return 0
    red="$(tput setaf 1 2>/dev/null)" || return 0
    yellow="$(tput setaf 3 2>/dev/null)" || return 0
    blue="$(tput setaf 4 2>/dev/null)" || return 0
    cyan="$(tput setaf 6 2>/dev/null)" || return 0
    magenta="$(tput setaf 5 2>/dev/null)" || return 0
    reset="$(tput sgr0 2>/dev/null)" || return 0

    OK="${green}[OK]${reset}"
    ERROR="${red}[ERROR]${reset}"
    NOTE="${yellow}[NOTE]${reset}"
    INFO="${blue}[INFO]${reset}"
    WARN="${red}[WARN]${reset}"

    MAGENTA="$magenta"
    YELLOW="$yellow"
    GREEN="$green"
    BLUE="$blue"
    SKY_BLUE="$cyan"
    RESET="$reset"
}

# ============================================================
# Output
# ============================================================

info() {
    printf '%s %s\n' "$INFO" "$*"
}

success() {
    printf '%s %s\n' "$OK" "$*"
}

warning() {
    printf '%s %s\n' "$WARN" "$*" >&2
}

error() {
    printf '%s %s\n' "$ERROR" "$*" >&2
}

# ============================================================
# Cleanup
# ============================================================

cleanup() {
    if [[ -n "$TEMP_DIR" && -d "$TEMP_DIR" ]]; then
        rm -rf -- "$TEMP_DIR"
    fi
}

trap cleanup EXIT

# ============================================================
# Help
# ============================================================

show_help() {
    cat <<EOF
HETFS Arch-Hyprland Bootstrap

Usage:
  ./auto-install.sh [INSTALLER_OPTIONS]

Options:
  -h, --help    Display this help message.

Installer options:
  Arguments other than --help are forwarded to install.sh.

Repository:
  $REPOSITORY_URL

Branch:
  $REPOSITORY_BRANCH

Installation directory:
  $REPOSITORY_DIR

Behavior:
  - Installs Git if it is missing.
  - Clones the repository when it does not exist.
  - Fast-forwards a clean existing checkout.
  - Refuses to modify a checkout with local changes.
  - Never stashes, resets, rebases, or discards user changes.
  - Launches the repository's install.sh using Bash.

System update policy:
  This bootstrap does not perform a full system upgrade.
  The main installer retains responsibility for system updates.
EOF
}

# ============================================================
# Bash validation
# ============================================================

check_bash_version() {
    if (( BASH_VERSINFO[0] < MIN_BASH_MAJOR )) ||
       (( BASH_VERSINFO[0] == MIN_BASH_MAJOR &&
          BASH_VERSINFO[1] < MIN_BASH_MINOR )); then

        error "Bash ${MIN_BASH_MAJOR}.${MIN_BASH_MINOR}+ is required."
        error "Detected version: ${BASH_VERSION}"
        return 1
    fi
}

# ============================================================
# Argument handling
# ============================================================

parse_arguments() {
    if (( $# == 1 )); then
        case "$1" in
            -h|--help)
                show_help
                exit 0
                ;;
        esac
    fi
}

# ============================================================
# Environment validation
# ============================================================

validate_environment() {
    if (( EUID == 0 )); then
        error "Do not run this bootstrap as root."
        error "Run it using your regular user account."
        return 1
    fi

    if [[ -z "${HOME:-}" || ! -d "$HOME" ]]; then
        error "HOME is unset or does not reference an existing directory."
        return 1
    fi

    if [[ "$HOME" != /* ]]; then
        error "HOME must be an absolute path."
        return 1
    fi

    if [[ ! -f /etc/arch-release ]]; then
        error "This bootstrap supports Arch Linux only."
        return 1
    fi

    if ! command -v pacman >/dev/null 2>&1; then
        error "pacman is required."
        return 1
    fi

    if ! command -v sudo >/dev/null 2>&1; then
        error "sudo is required."
        return 1
    fi

    if ! command -v mkdir >/dev/null 2>&1 ||
       ! command -v mktemp >/dev/null 2>&1 ||
       ! command -v mv >/dev/null 2>&1 ||
       ! command -v rm >/dev/null 2>&1; then
        error "Required system utilities are missing."
        return 1
    fi
}

# ============================================================
# Git installation
# ============================================================

ensure_git() {
    if command -v git >/dev/null 2>&1; then
        success "Git is already installed."
        return 0
    fi

    info "Git is not installed. Installing Git..."

    if ! sudo -v; then
        error "Sudo authentication failed."
        return 1
    fi

    if ! sudo pacman -S --needed --noconfirm git; then
        error "Failed to install Git."
        return 1
    fi

    if ! command -v git >/dev/null 2>&1; then
        error "Git installation could not be verified."
        return 1
    fi

    success "Git installed and verified."
}

# ============================================================
# Repository path validation
# ============================================================

validate_repository_path() {
    if [[ -L "$REPOSITORY_DIR" ]]; then
        error "Repository destination must not be a symbolic link:"
        error "$REPOSITORY_DIR"
        return 1
    fi

    if [[ -e "$REPOSITORY_DIR" && ! -d "$REPOSITORY_DIR" ]]; then
        error "Repository destination exists but is not a directory:"
        error "$REPOSITORY_DIR"
        return 1
    fi
}

# ============================================================
# Existing repository validation
# ============================================================

validate_existing_repository() {
    local actual_remote
    local current_branch
    local repository_root
    local working_tree

    info "Validating existing repository..."

    if ! git -C "$REPOSITORY_DIR" rev-parse --is-inside-work-tree \
        >/dev/null 2>&1; then
        error "The destination is not a valid Git repository."
        error "Refusing to replace or overwrite existing files."
        return 1
    fi

    repository_root="$(
        git -C "$REPOSITORY_DIR" rev-parse --show-toplevel
    )" || {
        error "Could not determine the repository root."
        return 1
    }

    if [[ "$repository_root" != "$REPOSITORY_DIR" ]]; then
        error "The destination is not the root of the Git repository."
        return 1
    fi

    actual_remote="$(
        git -C "$REPOSITORY_DIR" remote get-url origin
    )" || {
        error "The repository does not have an origin remote."
        return 1
    }

    if [[ "$actual_remote" != "$REPOSITORY_URL" ]]; then
        error "Unexpected Git origin URL."
        error "Expected: $REPOSITORY_URL"
        error "Found:    $actual_remote"
        return 1
    fi

    current_branch="$(
        git -C "$REPOSITORY_DIR" branch --show-current
    )" || {
        error "Could not determine the current Git branch."
        return 1
    }

    if [[ "$current_branch" != "$REPOSITORY_BRANCH" ]]; then
        error "Expected branch '$REPOSITORY_BRANCH'."
        error "Current branch: ${current_branch:-detached HEAD}"
        return 1
    fi

    working_tree="$(
        git -C "$REPOSITORY_DIR" status \
            --porcelain \
            --untracked-files=all
    )" || {
        error "Could not inspect the repository working tree."
        return 1
    }

    if [[ -n "$working_tree" ]]; then
        error "The repository contains local modifications or untracked files."
        error "Refusing to update the repository."
        printf '\n%s\n' "$working_tree" >&2
        printf '\n' >&2
        info "Commit, move, or otherwise resolve these changes before retrying."
        return 1
    fi

    success "Existing repository validated."
}

# ============================================================
# Repository update
# ============================================================

update_repository() {
    info "Fetching the latest repository state..."

    if ! git -C "$REPOSITORY_DIR" fetch \
        --prune \
        origin \
        "+refs/heads/${REPOSITORY_BRANCH}:refs/remotes/origin/${REPOSITORY_BRANCH}"; then

        error "Failed to fetch the remote repository."
        return 1
    fi

    # Only fast-forward updates are permitted.
    # Local commits and divergent histories are never rewritten.
    if ! git -C "$REPOSITORY_DIR" merge-base \
        --is-ancestor HEAD "refs/remotes/origin/${REPOSITORY_BRANCH}"; then

        error "The local branch cannot be safely fast-forwarded."
        error "The local and remote histories may have diverged."
        error "Resolve the Git history manually before retrying."
        return 1
    fi

    if ! git -C "$REPOSITORY_DIR" merge \
        --ff-only "refs/remotes/origin/${REPOSITORY_BRANCH}"; then

        error "Failed to fast-forward the repository."
        return 1
    fi

    success "Repository updated successfully."
}

# ============================================================
# Initial repository clone
# ============================================================

clone_repository() {
    local staged_repository

    info "Repository does not exist. Preparing a fresh clone..."

    TEMP_DIR="$(
        mktemp -d "${HOME}/.arch-hyprland-bootstrap.XXXXXX"
    )" || {
        error "Could not create a temporary directory."
        return 1
    }

    staged_repository="${TEMP_DIR}/repository"

    if ! git clone \
        --depth 1 \
        --single-branch \
        --branch "$REPOSITORY_BRANCH" \
        "$REPOSITORY_URL" \
        "$staged_repository"; then

        error "Failed to clone the HETFS Arch-Hyprland repository."
        return 1
    fi

    if [[ ! -f "${staged_repository}/install.sh" ||
          -L "${staged_repository}/install.sh" ]]; then
        error "The cloned repository does not contain a valid install.sh."
        return 1
    fi

    # Do not replace a destination created while cloning.
    if [[ -e "$REPOSITORY_DIR" || -L "$REPOSITORY_DIR" ]]; then
        error "Repository destination appeared during cloning."
        error "Refusing to overwrite it."
        return 1
    fi

    if ! mv -- "$staged_repository" "$REPOSITORY_DIR"; then
        error "Could not move the cloned repository into place."
        return 1
    fi

    success "Repository cloned successfully."

    # The repository has been moved out of the staging directory.
    # The EXIT trap removes the remaining temporary directory.
}

# ============================================================
# Installer validation
# ============================================================

validate_installer() {
    local installer="${REPOSITORY_DIR}/install.sh"

    if [[ -L "$installer" || ! -f "$installer" ]]; then
        error "The main installer is missing or is not a regular file."
        return 1
    fi

    if [[ ! -r "$installer" ]]; then
        error "The main installer is not readable."
        return 1
    fi

    success "Main installer validated."
}

# ============================================================
# Main installer execution
# ============================================================

launch_installer() {
    local installer="${REPOSITORY_DIR}/install.sh"

    printf '\n'
    info "Launching HETFS Arch-Hyprland installer..."
    printf '\n'

    # Bash invocation does not require executable permissions.
    # Forward all arguments to the main installer.
    exec bash "$installer" "$@"
}

# ============================================================
# Main
# ============================================================

main() {
    parse_arguments "$@"

    check_bash_version || return 1
    initialize_colors

    printf '\n'
    printf '%s\n' \
        "${MAGENTA}=======================================================${RESET}" \
        "${MAGENTA}             HETFS ARCH-HYPRLAND BOOTSTRAP${RESET}" \
        "${MAGENTA}=======================================================${RESET}"
    printf '\n'

    validate_environment || return 1
    ensure_git || return 1
    validate_repository_path || return 1

    if [[ -d "$REPOSITORY_DIR" ]]; then
        validate_existing_repository || return 1
        update_repository || return 1
    else
        clone_repository || return 1
    fi

    validate_installer || return 1

    launch_installer "$@"
}

main "$@"
