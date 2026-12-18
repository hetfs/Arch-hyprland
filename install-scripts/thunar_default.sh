#!/usr/bin/env bash
#
# HETFS Arch-Hyprland Installer
# Thunar default file manager configuration
#
# Repository: https://github.com/hetfs/Arch-hyprland
# Minimum Bash: 4.4
#
# Responsibilities:
# - Set Thunar as the default file manager.
# - Associate inode/directory with thunar.desktop.
# - Associate application/x-wayland-gnome-saved-search with thunar.desktop.
# - Verify the resulting MIME associations.
#
# Ownership:
# - The parent installer owns orchestration and logging.
# - This script configures the current user's MIME associations.
# - This script does not install packages.
# - This script does not use sudo.
# - This script does not change the caller's working directory.
#
# Requirements:
# - Bash 4.4+
# - Thunar installed
# - xdg-utils installed
# - A valid user graphical-session environment
#
# Usage:
#   ./thunar_default.sh
#   ./thunar_default.sh --help

set -Eeuo pipefail

# ============================================================
# Constants
# ============================================================

readonly SCRIPT_NAME="${0##*/}"
readonly DESKTOP_ENTRY="thunar.desktop"

readonly -a MIME_TYPES=(
    inode/directory
    application/x-wayland-gnome-saved-search
)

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

Set Thunar as the default file manager for the current user.

MIME associations:
  inode/directory
  application/x-wayland-gnome-saved-search

Options:
  --help, -h    Display this help message.

Requirements:
  - Thunar must be installed.
  - xdg-utils must be installed.
  - Run this script as the regular desktop-session user.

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
# Environment validation
# ============================================================

validate_environment() {
    if ((BASH_VERSINFO[0] < 4 ||
        (BASH_VERSINFO[0] == 4 && BASH_VERSINFO[1] < 4))); then
        error "Bash 4.4 or newer is required."
        return 1
    fi

    if ((EUID == 0)); then
        error "Run this script as the regular desktop-session user."
        return 1
    fi

    if [[ -z "${HOME:-}" || ! -d "$HOME" ]]; then
        error "A valid HOME directory is required."
        return 1
    fi

    if ! command -v xdg-mime >/dev/null 2>&1; then
        error "xdg-mime was not found. Install the xdg-utils package."
        return 1
    fi

    if ! command -v pacman >/dev/null 2>&1; then
        error "pacman is required to verify installed packages."
        return 1
    fi

    if ! pacman -Q thunar >/dev/null 2>&1; then
        error "Thunar is not installed."
        return 1
    fi

    return 0
}

# ============================================================
# Desktop entry discovery
# ============================================================

find_thunar_desktop_entry() {
    local data_home
    local data_dirs
    local directory
    local candidate

    data_home="${XDG_DATA_HOME:-${HOME}/.local/share}"

    data_dirs="${XDG_DATA_DIRS:-/usr/local/share:/usr/share}"

    # User-local desktop entries take precedence.
    candidate="${data_home}/applications/${DESKTOP_ENTRY}"

    if [[ -f "$candidate" ]]; then
        printf '%s\n' "$candidate"
        return 0
    fi

    # Search the configured system data directories.
    while IFS= read -r directory; do
        [[ -n "$directory" ]] || continue

        candidate="${directory%/}/applications/${DESKTOP_ENTRY}"

        if [[ -f "$candidate" ]]; then
            printf '%s\n' "$candidate"
            return 0
        fi
    done < <(printf '%s\n' "$data_dirs" | tr ':' '\n')

    return 1
}

validate_thunar_desktop_entry() {
    local desktop_entry_path

    if ! desktop_entry_path="$(find_thunar_desktop_entry)"; then
        error "Could not find ${DESKTOP_ENTRY} in the XDG application directories."
        return 1
    fi

    success "Thunar desktop entry found: ${desktop_entry_path}"

    return 0
}

# ============================================================
# MIME association configuration
# ============================================================

set_mime_default() {
    local mime_type="$1"
    local current_default

    info "Setting ${mime_type} default to ${DESKTOP_ENTRY}."

    if ! xdg-mime default "$DESKTOP_ENTRY" "$mime_type"; then
        error "Failed to configure MIME association: ${mime_type}"
        return 1
    fi

    if ! current_default="$(xdg-mime query default "$mime_type")"; then
        error "Could not query MIME association: ${mime_type}"
        return 1
    fi

    if [[ "$current_default" != "$DESKTOP_ENTRY" ]]; then
        error "MIME association verification failed: ${mime_type}"
        error "Expected: ${DESKTOP_ENTRY}"
        error "Actual: ${current_default:-<unset>}"
        return 1
    fi

    success "${mime_type} is associated with ${DESKTOP_ENTRY}."

    return 0
}

configure_thunar_defaults() {
    local mime_type
    local failures=0

    for mime_type in "${MIME_TYPES[@]}"; do
        if ! set_mime_default "$mime_type"; then
            failures=$((failures + 1))
        fi
    done

    if ((failures > 0)); then
        error "Failed to configure ${failures} MIME association(s)."
        return 1
    fi

    return 0
}

# ============================================================
# Main
# ============================================================

main() {
    parse_arguments "$@"

    printf '\n%s Configuring Thunar as the default file manager.\n' \
        "${NOTE:-[NOTE]}"

    validate_environment || return 1
    validate_thunar_desktop_entry || return 1
    configure_thunar_defaults || return 1

    printf '\n'
    success "Thunar is configured as the default file manager."

    return 0
}

main "$@"
