#!/usr/bin/env bash
#
# HETFS Arch-Hyprland
# Automatic Repository Bootstrap
#
# Repository:
#   https://github.com/hetfs/Arch-hyprland
#
# Responsibilities:
#   - Validate the bootstrap environment.
#   - Install Git when it is missing.
#   - Clone the HETFS Arch-Hyprland repository.
#   - Safely fast-forward an existing clean checkout.
#   - Launch the main installer.
#
# The main installer owns:
#   - Installation orchestration.
#   - Logging and output capture.
#   - Package installation.
#   - System update policy.
#   - Interactive configuration.
#
# Requirements:
#   - Bash 4.4+
#   - Arch Linux
#   - pacman
#   - sudo when Git must be installed
#
# Usage:
#   ./auto-install.sh
#   ./auto-install.sh --help
#   ./auto-install.sh --preset presets/default.conf
#   ./auto-install.sh --dry-run --yes --preset presets/default.conf
#   ./auto-install.sh --aur-helper paru
#
# Exit status:
#   0  Success
#   1  Bootstrap or installer failure
#   2  Bootstrap usage error
#   3  Main installer completed with optional module failures
#
# System update policy:
#   - Never run pacman -Syu.
#   - Never run standalone pacman -Sy.
#   - Never request a full upgrade through an AUR helper.
#
# Repository safety:
#   - Never stash, reset, rebase, or discard local changes.
#   - Never overwrite an existing destination.
#   - Only fast-forward the configured main branch.
#
# Minimum Bash: 4.4

set -Eeuo pipefail
IFS=$' \t\n'
umask 077

# ============================================================
# Constants
# ============================================================

readonly MIN_BASH_MAJOR=4
readonly MIN_BASH_MINOR=4

readonly REPOSITORY_URL="https://github.com/hetfs/Arch-hyprland.git"
readonly REPOSITORY_BRANCH="main"
readonly REPOSITORY_NAME="Arch-Hyprland"

readonly REMOTE_TRACKING_REF="refs/remotes/origin/${REPOSITORY_BRANCH}"
readonly REMOTE_BRANCH_REF="refs/heads/${REPOSITORY_BRANCH}"

HOME_REAL=""
REPOSITORY_DIR=""
TEMP_DIR=""

# ============================================================
# Output
# ============================================================

OK="[OK]"
ERROR="[ERROR]"
NOTE="[NOTE]"
INFO="[INFO]"
WARN="[WARN]"

MAGENTA=""
RESET=""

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

initialize_colors() {
    [[ -t 1 ]] || return 0
    [[ -n "${TERM:-}" && "$TERM" != "dumb" ]] || return 0
    command -v tput >/dev/null 2>&1 || return 0

    local colors
    local magenta reset

    colors="$(tput colors 2>/dev/null)" || return 0
    [[ "$colors" =~ ^[0-9]+$ ]] || return 0
    (( colors >= 8 )) || return 0

    magenta="$(tput setaf 5 2>/dev/null)" || return 0
    reset="$(tput sgr0 2>/dev/null)" || return 0

    MAGENTA="$magenta"
    RESET="$reset"

    OK="${reset}$(tput setaf 2)[OK]${reset}"
    ERROR="$(tput setaf 1)[ERROR]${reset}"
    NOTE="$(tput setaf 3)[NOTE]${reset}"
    INFO="$(tput setaf 4)[INFO]${reset}"
    WARN="$(tput setaf 3)[WARN]${reset}"
}

print_banner() {
    printf '\n'
    printf '%s\n' \
        "${MAGENTA}=======================================================${RESET}" \
        "${MAGENTA}             HETFS ARCH-HYPRLAND BOOTSTRAP${RESET}" \
        "${MAGENTA}=======================================================${RESET}"
    printf '\n'
}

# ============================================================
# Help
# ============================================================

show_help() {
    cat <<EOF
HETFS Arch-Hyprland Bootstrap

Usage:
  ./auto-install.sh [INSTALLER_OPTIONS]

Bootstrap options:
  -h, --help          Display this help message.

Installer options:
  --preset FILE       Load an approved installation preset.
  --aur-helper NAME   Select yay or paru.
  --dry-run           Preview supported installation operations.
  -y, --yes           Run without interactive prompts.
  --non-interactive   Run without interactive prompts.
  --ignore-updates    Ignore the installer update warning when used with --yes.

Repository:
  ${REPOSITORY_URL}

Branch:
  ${REPOSITORY_BRANCH}

Installation directory:
  \${HOME}/${REPOSITORY_NAME}

Behavior:
  - Installs Git when it is missing.
  - Clones the repository when no checkout exists.
  - Fast-forwards an existing clean checkout.
  - Refuses to update a checkout with local changes.
  - Rejects unexpected repository remotes and branches.
  - Never stashes, resets, rebases, or discards user changes.
  - Launches the repository's install.sh using Bash.
  - Forwards installer arguments without modification.

System update policy:
  This bootstrap does not perform a full system upgrade.
  The main installer retains responsibility for installation policy.

Examples:
  ./auto-install.sh
  ./auto-install.sh --preset presets/default.conf
  ./auto-install.sh --dry-run --yes --preset presets/default.conf
  ./auto-install.sh --aur-helper paru
EOF
}

# ============================================================
# Bash validation
# ============================================================

check_bash_version() {
    if (( BASH_VERSINFO[0] < MIN_BASH_MAJOR )) ||
       (( BASH_VERSINFO[0] == MIN_BASH_MAJOR &&
          BASH_VERSINFO[1] < MIN_BASH_MINOR )); then

        error "Bash ${MIN_BASH_MAJOR}.${MIN_BASH_MINOR} or newer is required."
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

    # All other arguments belong to install.sh.
    # Do not consume or rewrite installer arguments here.
    return 0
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

    if [[ -z "${HOME:-}" || "$HOME" != /* || ! -d "$HOME" ]]; then
        error "HOME is unset, invalid, or does not reference an existing directory."
        return 1
    fi

    if [[ ! -f /etc/arch-release ]]; then
        error "This bootstrap supports Arch Linux only."
        return 1
    fi

    local cmd
    for cmd in realpath mktemp mv rm; do
        if ! command -v "$cmd" >/dev/null 2>&1; then
            error "Required command not found: $cmd"
            return 1
        fi
    done

    HOME_REAL="$(realpath -e -- "$HOME")" || {
        error "Could not resolve the home directory."
        return 1
    }

    if [[ "$HOME_REAL" == "/" ]]; then
        error "Refusing to use the filesystem root as HOME."
        return 1
    fi

    REPOSITORY_DIR="${HOME_REAL}/${REPOSITORY_NAME}"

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
# Cleanup
# ============================================================

cleanup() {
    [[ -n "$TEMP_DIR" ]] || return 0

    # Only remove the temporary directory created by this bootstrap.
    if [[ "$TEMP_DIR" == "${HOME_REAL}/.hetfs-arch-hyprland-bootstrap."* &&
          -d "$TEMP_DIR" &&
          ! -L "$TEMP_DIR" ]]; then

        if ! rm -rf --one-file-system -- "$TEMP_DIR"; then
            warning "Could not completely remove temporary directory: $TEMP_DIR"
            return 1
        fi
    fi

    TEMP_DIR=""
}

trap cleanup EXIT

# ============================================================
# Git installation
# ============================================================

ensure_git() {
    if command -v git >/dev/null 2>&1; then
        success "Git is already installed."
        return 0
    fi

    info "Git is not installed."

    if ! command -v pacman >/dev/null 2>&1; then
        error "pacman is required to install Git."
        return 1
    fi

    if ! command -v sudo >/dev/null 2>&1; then
        error "sudo is required to install Git."
        return 1
    fi

    # Check the existing package database.
    # Do not synchronize databases or perform a system upgrade here.
    if ! pacman -Si git >/dev/null 2>&1; then
        error "Git is not available in the configured package database."
        error "Check your repository configuration and package database."
        error "Update your Arch Linux system manually when appropriate."
        return 1
    fi

    info "Installing Git through pacman..."

    if ! sudo -v; then
        error "Sudo authentication failed."
        return 1
    fi

    if ! sudo pacman -S --needed --noconfirm git; then
        error "Failed to install Git."
        return 1
    fi

    # Refresh Bash command lookup after package installation.
    hash -r

    if ! command -v git >/dev/null 2>&1; then
        error "Git installation could not be verified."
        return 1
    fi

    success "Git installed and verified."
}

# ============================================================
# Repository remote validation
# ============================================================

is_approved_remote() {
    local remote="$1"

    case "$remote" in
        https://github.com/hetfs/Arch-hyprland.git|\
        https://github.com/hetfs/Arch-hyprland|\
        git@github.com:hetfs/Arch-hyprland.git|\
        git@github.com:hetfs/Arch-hyprland|\
        ssh://git@github.com/hetfs/Arch-hyprland.git|\
        ssh://git@github.com/hetfs/Arch-hyprland)
            return 0
            ;;
        *)
            return 1
            ;;
    esac
}

# ============================================================
# Existing repository validation
# ============================================================

validate_existing_repository() {
    local repository_root
    local repository_root_real
    local actual_remote
    local current_branch
    local working_tree
    local remote_urls

    info "Validating existing repository..."

    if ! git -C "$REPOSITORY_DIR" rev-parse \
        --is-inside-work-tree >/dev/null 2>&1; then

        error "The destination is not a valid Git working tree."
        error "Refusing to replace or overwrite existing files."
        return 1
    fi

    repository_root="$(
        git -C "$REPOSITORY_DIR" rev-parse --show-toplevel
    )" || {
        error "Could not determine the repository root."
        return 1
    }

    repository_root_real="$(realpath -e -- "$repository_root")" || {
        error "Could not resolve the repository root."
        return 1
    }

    if [[ "$repository_root_real" != "$REPOSITORY_DIR" ]]; then
        error "The destination is not the root of the Git repository."
        return 1
    fi

    remote_urls="$(
        git -C "$REPOSITORY_DIR" remote get-url --all origin
    )" || {
        error "The repository does not have an origin remote."
        return 1
    }

    if [[ -z "$remote_urls" || "$remote_urls" == *$'\n'* ]]; then
        error "The repository must have exactly one origin fetch URL."
        return 1
    fi

    actual_remote="$remote_urls"

    if ! is_approved_remote "$actual_remote"; then
        error "Unexpected Git origin URL."
        error "Expected the HETFS Arch-Hyprland repository."
        error "Found: $actual_remote"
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
            --porcelain=v1 \
            --untracked-files=all
    )" || {
        error "Could not inspect the repository working tree."
        return 1
    }

    if [[ -n "$working_tree" ]]; then
        error "The repository contains local modifications or untracked files."
        error "Refusing to update the repository."
        printf '\n%s\n\n' "$working_tree" >&2
        info "Commit, move, or otherwise resolve these changes before retrying."
        return 1
    fi

    success "Existing repository validated."
}

# ============================================================
# Repository update
# ============================================================

update_repository() {
    local working_tree

    info "Fetching the latest repository state..."

    if ! git -C "$REPOSITORY_DIR" fetch \
        --no-tags \
        --prune \
        origin \
        "+${REMOTE_BRANCH_REF}:${REMOTE_TRACKING_REF}"; then

        error "Failed to fetch the remote repository."
        return 1
    fi

    # Check again after fetching to reduce the chance of updating
    # a checkout that changed while the fetch was running.
    working_tree="$(
        git -C "$REPOSITORY_DIR" status \
            --porcelain=v1 \
            --untracked-files=all
    )" || {
        error "Could not recheck the repository working tree."
        return 1
    }

    if [[ -n "$working_tree" ]]; then
        error "The repository changed during the update operation."
        error "Refusing to merge into a modified working tree."
        printf '\n%s\n\n' "$working_tree" >&2
        return 1
    fi

    # HEAD must be an ancestor of origin/main.
    # This permits a fast-forward but rejects local-only or divergent commits.
    if ! git -C "$REPOSITORY_DIR" merge-base \
        --is-ancestor HEAD "$REMOTE_TRACKING_REF"; then

        error "The local branch cannot be safely fast-forwarded."
        error "The local and remote histories may have diverged."
        error "Resolve the Git history manually before retrying."
        return 1
    fi

    if ! git -C "$REPOSITORY_DIR" merge \
        --ff-only \
        --no-edit \
        "$REMOTE_TRACKING_REF"; then

        error "Failed to fast-forward the repository."
        return 1
    fi

    success "Repository updated successfully."
}

# ============================================================
# Temporary clone preparation
# ============================================================

create_temporary_directory() {
    TEMP_DIR="$(
        mktemp -d "${HOME_REAL}/.hetfs-arch-hyprland-bootstrap.XXXXXX"
    )" || {
        error "Could not create a temporary directory."
        return 1
    }

    if [[ ! -d "$TEMP_DIR" || -L "$TEMP_DIR" ]]; then
        error "The temporary directory is invalid."
        return 1
    fi

    return 0
}

# ============================================================
# Initial repository clone
# ============================================================

clone_repository() {
    local staged_repository

    info "Repository does not exist."
    info "Preparing a fresh clone..."

    create_temporary_directory || return 1

    staged_repository="${TEMP_DIR}/repository"

    if ! git clone \
        --depth 1 \
        --no-tags \
        --single-branch \
        --branch "$REPOSITORY_BRANCH" \
        "$REPOSITORY_URL" \
        "$staged_repository"; then

        error "Failed to clone the HETFS Arch-Hyprland repository."
        return 1
    fi

    if [[ ! -d "$staged_repository" || -L "$staged_repository" ]]; then
        error "The cloned repository directory is invalid."
        return 1
    fi

    if [[ -L "${staged_repository}/install.sh" ||
          ! -f "${staged_repository}/install.sh" ||
          ! -r "${staged_repository}/install.sh" ]]; then

        error "The cloned repository does not contain a readable install.sh."
        return 1
    fi

    # Do not replace a destination created while cloning.
    # GNU mv -n prevents overwriting an existing destination.
    if ! mv -Tn -- "$staged_repository" "$REPOSITORY_DIR"; then
        error "Could not move the cloned repository into place."
        return 1
    fi

    # mv -n can return success when it skips an existing destination.
    if [[ -e "$staged_repository" || -L "$staged_repository" ]]; then
        error "Repository destination appeared during cloning."
        error "Refusing to overwrite it."
        return 1
    fi

    if [[ -L "$REPOSITORY_DIR" || ! -d "$REPOSITORY_DIR" ]]; then
        error "The repository destination is invalid after cloning."
        return 1
    fi

    success "Repository cloned successfully."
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
    local installer_status

    printf '\n'
    info "Launching HETFS Arch-Hyprland installer..."
    printf '\n'

    # Remove the bootstrap staging directory before launching the installer.
    # Do not use exec: the bootstrap must preserve cleanup and exit handling.
    cleanup || return 1

    # The main installer expects the repository root as its working directory.
    if (
        cd -- "$REPOSITORY_DIR" &&
        bash "$installer" "$@"
    ); then
        success "Main installer completed successfully."
        return 0
    else
        installer_status=$?
    fi

    case "$installer_status" in
        2)
            error "The main installer reported a usage error."
            ;;
        3)
            warning "The main installer completed with optional module failures."
            ;;
        *)
            error "The main installer failed with exit status ${installer_status}."
            ;;
    esac

    return "$installer_status"
}

# ============================================================
# Main
# ============================================================

main() {
    parse_arguments "$@"

    check_bash_version || return 1

    initialize_colors
    print_banner

    validate_environment || return 1

    # Validate the destination before installing any packages.
    if [[ -d "$REPOSITORY_DIR" ]]; then
        info "An existing repository directory was found."
    else
        info "A new repository checkout will be created."
    fi

    ensure_git || return 1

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
