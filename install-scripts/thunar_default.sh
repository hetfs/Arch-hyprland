#!/usr/bin/env bash
#
# HETFS Arch-Hyprland Installer
# Thunar default file manager configuration
#
# Repository:
#   https://github.com/hetfs/Arch-hyprland
#
# Minimum Bash: 4.4
#
# Responsibilities:
#   - Set Thunar as the default file manager.
#   - Associate inode/directory with thunar.desktop.
#   - Associate application/x-wayland-gnome-saved-search with thunar.desktop.
#   - Validate the installed Thunar desktop entry.
#   - Verify the resulting MIME associations.
#
# Ownership:
#   - The parent installer owns orchestration and logging.
#   - This module configures the current user's MIME associations.
#   - This module does not install packages.
#   - This module does not use sudo.
#   - This module does not change the working directory or umask.
#   - This module does not modify system-wide MIME configuration.
#
# Requirements:
#   - Bash 4.4+
#   - Thunar installed
#   - xdg-utils installed
#   - Regular, non-root user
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
  -h, --help    Display this help message.

Requirements:
  - Thunar must be installed.
  - xdg-utils must be installed.
  - Run as the regular user whose MIME associations should change.

The module does not require an active graphical session.
The parent installer owns logging and orchestration.
EOF
}

# ============================================================
# Argument handling
# ============================================================

parse_arguments() {
    while (($# > 0)); do
        case "$1" in
            -h|--help)
                print_usage
                return 10
                ;;
            *)
                error "Unknown option: $1"
                print_usage >&2
                return 2
                ;;
        esac
    done

    return 0
}

# ============================================================
# Environment validation
# ============================================================

validate_absolute_path_variable() {
    local variable_name="$1"
    local variable_value="${!variable_name:-}"

    if [[ -n "$variable_value" && "$variable_value" != /* ]]; then
        error "${variable_name} must contain an absolute path."
        return 1
    fi

    return 0
}

validate_xdg_environment() {
    local data_dirs
    local directory
    local -a directories=()

    validate_absolute_path_variable XDG_CONFIG_HOME || return 1
    validate_absolute_path_variable XDG_DATA_HOME || return 1

    data_dirs="${XDG_DATA_DIRS:-/usr/local/share:/usr/share}"

    if [[ -z "$data_dirs" ]]; then
        error "XDG_DATA_DIRS must not be empty."
        return 1
    fi

    local IFS=':'
    read -r -a directories <<< "$data_dirs"

    if ((${#directories[@]} == 0)); then
        error "XDG_DATA_DIRS contains no directories."
        return 1
    fi

    for directory in "${directories[@]}"; do
        if [[ -z "$directory" || "$directory" != /* ]]; then
            error "XDG_DATA_DIRS contains an empty or relative directory."
            return 1
        fi
    done

    return 0
}

validate_environment() {
    if (( BASH_VERSINFO[0] < 4 ||
          (BASH_VERSINFO[0] == 4 && BASH_VERSINFO[1] < 4) )); then
        error "Bash 4.4 or newer is required."
        return 1
    fi

    if (( EUID == 0 )); then
        error "Run this module as the regular desktop user."
        return 1
    fi

    if [[ -z "${HOME:-}" || "$HOME" != /* || ! -d "$HOME" ]]; then
        error "A valid absolute HOME directory is required."
        return 1
    fi

    validate_xdg_environment || return 1

    if ! command -v pacman >/dev/null 2>&1; then
        error "pacman is required to verify installed packages."
        return 1
    fi

    if ! command -v xdg-mime >/dev/null 2>&1; then
        error "xdg-mime was not found. Install xdg-utils."
        return 1
    fi

    if ! pacman -Qq -- thunar >/dev/null 2>&1; then
        error "Thunar is not installed."
        return 1
    fi

    if ! pacman -Qq -- xdg-utils >/dev/null 2>&1; then
        error "The xdg-utils package is not installed."
        return 1
    fi

    if ! command -v thunar >/dev/null 2>&1; then
        error "The Thunar executable could not be found in PATH."
        return 1
    fi

    return 0
}

# ============================================================
# MIME type validation
# ============================================================

validate_mime_types() {
    local mime_type
    local -A seen=()

    for mime_type in "${MIME_TYPES[@]}"; do
        if [[ ! "$mime_type" =~ ^[A-Za-z0-9.+-]+/[A-Za-z0-9.+-]+$ ]]; then
            error "Invalid MIME type: ${mime_type}"
            return 1
        fi

        if [[ -n "${seen[$mime_type]+present}" ]]; then
            error "Duplicate MIME type: ${mime_type}"
            return 1
        fi

        seen["$mime_type"]=1
    done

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
    local -a directories=()

    data_home="${XDG_DATA_HOME:-${HOME}/.local/share}"
    data_dirs="${XDG_DATA_DIRS:-/usr/local/share:/usr/share}"

    # Search the user data directory first because user entries
    # take precedence over system desktop entries.

    candidate="${data_home%/}/applications/${DESKTOP_ENTRY}"

    if [[ -e "$candidate" || -L "$candidate" ]]; then
        if [[ -L "$candidate" || ! -f "$candidate" || ! -r "$candidate" ]]; then
            error "The user desktop entry is not a readable regular file: ${candidate}"
            return 1
        fi

        printf '%s\n' "$candidate"
        return 0
    fi

    local IFS=':'
    read -r -a directories <<< "$data_dirs"

    for directory in "${directories[@]}"; do
        candidate="${directory%/}/applications/${DESKTOP_ENTRY}"

        if [[ -e "$candidate" || -L "$candidate" ]]; then
            if [[ -L "$candidate" || ! -f "$candidate" || ! -r "$candidate" ]]; then
                error "The system desktop entry is not a readable regular file: ${candidate}"
                return 1
            fi

            printf '%s\n' "$candidate"
            return 0
        fi
    done

    error "Could not find ${DESKTOP_ENTRY} in the configured XDG data directories."
    return 1
}

# ============================================================
# Desktop entry validation
# ============================================================

validate_thunar_desktop_entry() {
    local desktop_entry_path="$1"
    local desktop_metadata
    local desktop_type
    local desktop_name
    local desktop_exec
    local desktop_mime_types
    local mime_type
    local supported

    if ! desktop_metadata="$(
        awk '
            /^\[Desktop Entry\]$/ {
                if (in_entry) {
                    invalid = 1
                }

                sections++
                in_entry = 1
                next
            }

            /^\[/ {
                in_entry = 0
                next
            }

            in_entry && /^[[:space:]]*#/ {
                next
            }

            in_entry && /^Type=/ {
                type_count++
                type_value = substr($0, 6)
                next
            }

            in_entry && /^Name=/ {
                name_count++
                name_value = substr($0, 6)
                next
            }

            in_entry && /^Exec=/ {
                exec_count++
                exec_value = substr($0, 6)
                next
            }

            in_entry && /^MimeType=/ {
                mime_count++
                mime_value = substr($0, 10)
                next
            }

            END {
                if (sections != 1 || invalid ||
                    type_count != 1 ||
                    name_count != 1 ||
                    exec_count != 1 ||
                    mime_count > 1 ||
                    type_value != "Application" ||
                    name_value == "" ||
                    exec_value == "") {
                    exit 1
                }

                print type_value
                print name_value
                print exec_value
                print mime_value
            }
        ' "$desktop_entry_path"
    )"; then
        error "Invalid or incomplete Thunar desktop entry: ${desktop_entry_path}"
        return 1
    fi

    {
        IFS= read -r desktop_type
        IFS= read -r desktop_name
        IFS= read -r desktop_exec
        IFS= read -r desktop_mime_types
    } <<< "$desktop_metadata"

    if [[ "$desktop_type" != "Application" ]]; then
        error "Thunar desktop entry is not an application."
        return 1
    fi

    info "Desktop entry: ${desktop_entry_path}"
    info "Application name: ${desktop_name}"
    info "Application command: ${desktop_exec}"

    for mime_type in "${MIME_TYPES[@]}"; do
        supported=0

        local -a supported_types=()
        local IFS=';'

        read -r -a supported_types <<< "$desktop_mime_types"

        local entry_type
        for entry_type in "${supported_types[@]}"; do
            if [[ "$entry_type" == "$mime_type" ]]; then
                supported=1
                break
            fi
        done

        if (( supported == 0 )); then
            error "The installed Thunar desktop entry does not advertise: ${mime_type}"
            error "Refusing to configure an association that Thunar may not handle."
            return 1
        fi

        success "Thunar advertises MIME support: ${mime_type}"
    done

    return 0
}

# ============================================================
# MIME association configuration
# ============================================================

configure_thunar_defaults() {
    local mime_type
    local current_default

    info "Setting Thunar as the default application."

    # xdg-mime accepts multiple MIME types in one invocation.
    # This avoids separate configuration calls for each association.

    if ! xdg-mime default "$DESKTOP_ENTRY" "${MIME_TYPES[@]}"; then
        error "xdg-mime failed to configure the requested associations."
        return 1
    fi

    for mime_type in "${MIME_TYPES[@]}"; do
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
    done

    return 0
}

# ============================================================
# Main
# ============================================================

main() {
    local argument_status=0
    local desktop_entry_path

    parse_arguments "$@" || argument_status=$?

    case "$argument_status" in
        0)
            ;;
        10)
            return 0
            ;;
        *)
            return "$argument_status"
            ;;
    esac

    printf '\n%s Configuring Thunar as the default file manager.\n' \
        "${NOTE:-[NOTE]}"

    validate_environment || return 1
    validate_mime_types || return 1

    if ! desktop_entry_path="$(find_thunar_desktop_entry)"; then
        return 1
    fi

    validate_thunar_desktop_entry "$desktop_entry_path" || return 1
    configure_thunar_defaults || return 1

    printf '\n'
    success "Thunar default MIME associations configured successfully."

    return 0
}

# The parent installer executes modules as separate Bash processes.
if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
    main "$@"
fi
