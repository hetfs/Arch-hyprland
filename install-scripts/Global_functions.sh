#!/usr/bin/env bash
#
# HETFS Arch-Hyprland
# Shared installation functions
#
# Minimum Bash: 4.4
#
# Responsibilities:
#   - Terminal message colors
#   - Package and package-group state checks
#   - Package installation and removal
#   - AUR helper resolution
#   - Installation progress reporting
#
# This file is a library. Sourcing it must not:
#   - Change shell options or traps
#   - Create directories or log files
#   - Install or remove packages
#   - Start background processes
#
# Logging and process orchestration are owned by the parent installer.
#

# ============================================================
# Terminal colors
# ============================================================

OK=""
ERROR=""
NOTE=""
INFO=""
WARN=""
CAT=""

MAGENTA=""
ORANGE=""
WARNING=""
YELLOW=""
GREEN=""
BLUE=""
SKY_BLUE=""
RESET=""

initialize_global_colors() {
    [[ -t 1 ]] || return 0
    [[ -n "${TERM:-}" && "${TERM}" != "dumb" ]] || return 0
    command -v tput >/dev/null 2>&1 || return 0

    local colors
    local green red yellow blue cyan magenta reset orange=""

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

    if (( colors >= 256 )); then
        orange="$(tput setaf 214 2>/dev/null)" || orange=""
    fi

    OK="${green}[OK]${reset}"
    ERROR="${red}[ERROR]${reset}"
    NOTE="${yellow}[NOTE]${reset}"
    INFO="${blue}[INFO]${reset}"
    WARN="${red}[WARN]${reset}"
    CAT="${cyan}[ACTION]${reset}"

    MAGENTA="$magenta"
    ORANGE="$orange"
    WARNING="$red"
    YELLOW="$yellow"
    GREEN="$green"
    BLUE="$blue"
    SKY_BLUE="$cyan"
    RESET="$reset"

    return 0
}

# Terminal capability detection only. No shell options, traps,
# filesystem changes, package operations, or background processes.
initialize_global_colors

# ============================================================
# AUR helper resolution
# ============================================================

aur_helper_cmd() {
    local helper="${HETFS_AUR_HELPER:-}"

    if [[ -z "$helper" ]]; then
        if command -v paru >/dev/null 2>&1; then
            helper="paru"
        elif command -v yay >/dev/null 2>&1; then
            helper="yay"
        else
            printf '%s\n' \
                "${ERROR} No supported AUR helper is installed." >&2
            return 1
        fi
    fi

    case "$helper" in
        yay|paru)
            ;;
        *)
            printf '%s\n' \
                "${ERROR} Unsupported AUR helper: ${helper}" >&2
            return 1
            ;;
    esac

    if ! command -v "$helper" >/dev/null 2>&1; then
        printf '%s\n' \
            "${ERROR} Selected AUR helper is not available: ${helper}" >&2
        return 1
    fi

    printf '%s\n' "$helper"
}

# Compatibility variable for existing scripts that reference ISAUR.
# New scripts should call aur_helper_cmd instead.
#
# This is a best-effort snapshot taken when the library is sourced.
# aur_helper_cmd resolves the helper again when called.

ISAUR="${HETFS_AUR_HELPER:-}"

if [[ -z "$ISAUR" ]]; then
    if command -v paru >/dev/null 2>&1; then
        ISAUR="paru"
    elif command -v yay >/dev/null 2>&1; then
        ISAUR="yay"
    fi
fi

# ============================================================
# Package validation
# ============================================================

validate_package_name() {
    local package="${1:-}"

    if [[ -z "$package" ]]; then
        printf '%s\n' \
            "${ERROR} Package name cannot be empty." >&2
        return 1
    fi

    # Accepts normal Arch package and group names.
    # Rejects whitespace, slashes, options, and shell metacharacters.
    if [[ ! "$package" =~ ^[A-Za-z0-9][A-Za-z0-9@._+-]*$ ]]; then
        printf '%s\n' \
            "${ERROR} Invalid package or group name: ${package}" >&2
        return 1
    fi

    return 0
}

# ============================================================
# Package state
# ============================================================

is_package_installed() {
    local package="${1:-}"

    validate_package_name "$package" || return 1

    pacman -Qq -- "$package" >/dev/null 2>&1
}

is_group_installed() {
    local group="${1:-}"
    local members
    local member

    validate_package_name "$group" || return 1

    # Query the sync databases for the group's complete membership.
    # This does not refresh or synchronize repository databases.
    members="$(pacman -Sgq "$group" 2>/dev/null)" || return 1

    [[ -n "$members" ]] || return 1

    # A group is installed only when every current group member
    # is installed locally.
    while IFS= read -r member; do
        [[ -n "$member" ]] || continue

        if ! pacman -Qq -- "$member" >/dev/null 2>&1; then
            return 1
        fi
    done <<< "$members"

    return 0
}

is_installed() {
    local package="${1:-}"

    validate_package_name "$package" || return 1

    # First check whether this is an installed package.
    if is_package_installed "$package"; then
        return 0
    fi

    # Fall back to group verification. This supports groups such
    # as base-devel, which are not installed package records.
    is_group_installed "$package"
}

require_not_root() {
    if (( EUID == 0 )); then
        printf '%s\n' \
            "${ERROR} This operation must not run as root." >&2
        return 1
    fi

    return 0
}

# ============================================================
# Progress reporting
# ============================================================

show_progress() {
    local pid="${1:-}"
    local package_name="${2:-package}"

    if [[ ! "$pid" =~ ^[0-9]+$ ]]; then
        printf '%s\n' \
            "${ERROR} Invalid process ID for progress reporting." >&2
        return 1
    fi

    # This function reports that work has started.
    # It deliberately does not poll or wait for the process.
    # The caller owns process lifecycle and exit-status handling.
    if [[ -t 1 && -n "${TERM:-}" && "${TERM}" != "dumb" ]]; then
        printf '\r%s Installing %s%s%s ...\n' \
            "$NOTE" "$YELLOW" "$package_name" "$RESET"
    fi

    return 0
}

# ============================================================
# Command execution
# ============================================================

run_package_command() {
    local package_name="${1:-}"
    local log_file="${LOG:-}"
    local pid
    local rc

    if (( $# < 2 )); then
        printf '%s\n' \
            "${ERROR} run_package_command requires a package name and command." >&2
        return 2
    fi

    shift

    if [[ -z "$package_name" ]]; then
        printf '%s\n' \
            "${ERROR} Command package name cannot be empty." >&2
        return 2
    fi

    if [[ -z "$log_file" ]]; then
        # Standalone use without a parent-managed log.
        # Run in the foreground and preserve the command's status.
        "$@"
        return $?
    fi

    # LOG must already refer to a log file created by the parent.
    # This library does not create directories or initialize logs.
    if [[ ! -f "$log_file" ]]; then
        printf '%s\n' \
            "${ERROR} Parent-managed log file does not exist: ${log_file}" >&2
        return 1
    fi

    # The parent owns the log. This function only appends command output.
    "$@" >> "$log_file" 2>&1 &
    pid=$!

    show_progress "$pid" "$package_name" || true

    if wait "$pid"; then
        return 0
    else
        rc=$?
        return "$rc"
    fi
}

# ============================================================
# Package installation: official repositories
# ============================================================

install_package_pacman() {
    local package="${1:-}"
    local rc

    validate_package_name "$package" || return 1

    if is_installed "$package"; then
        printf '%s Package %s%s%s is already installed. Skipping.\n' \
            "$INFO" "$MAGENTA" "$package" "$RESET"
        return 0
    fi

    if ! command -v sudo >/dev/null 2>&1; then
        printf '%s\n' "${ERROR} sudo is not available." >&2
        return 1
    fi

    printf '%s Installing package or group: %s%s%s\n' \
        "$NOTE" "$YELLOW" "$package" "$RESET"

    if run_package_command "$package" \
        sudo pacman -S --needed --noconfirm "$package"; then
        rc=0
    else
        rc=$?
    fi

    if (( rc != 0 )); then
        printf '\n%s Package installation failed: %s\n' \
            "$ERROR" "$package" >&2

        if [[ -n "${LOG:-}" ]]; then
            printf '%s Review the installation log: %s\n' \
                "$NOTE" "$LOG" >&2
        fi

        return "$rc"
    fi

    if ! is_installed "$package"; then
        printf '\n%s Package or group installation could not be verified: %s\n' \
            "$ERROR" "$package" >&2
        return 1
    fi

    printf '%s Package or group %s%s%s installed successfully.\n' \
        "$OK" "$YELLOW" "$package" "$RESET"

    return 0
}

# ============================================================
# Package installation: AUR
# ============================================================

install_package() {
    local package="${1:-}"
    local helper
    local rc

    validate_package_name "$package" || return 1

    if is_package_installed "$package"; then
        printf '%s Package %s%s%s is already installed. Skipping.\n' \
            "$INFO" "$MAGENTA" "$package" "$RESET"
        return 0
    fi

    if ! helper="$(aur_helper_cmd)"; then
        return 1
    fi

    printf '%s Installing AUR package: %s%s%s using %s\n' \
        "$NOTE" "$YELLOW" "$package" "$RESET" "$helper"

    if run_package_command "$package" \
        "$helper" -S --needed --noconfirm "$package"; then
        rc=0
    else
        rc=$?
    fi

    if (( rc != 0 )); then
        printf '\n%s AUR package installation failed: %s\n' \
            "$ERROR" "$package" >&2

        if [[ -n "${LOG:-}" ]]; then
            printf '%s Review the installation log: %s\n' \
                "$NOTE" "$LOG" >&2
        fi

        return "$rc"
    fi

    if ! is_package_installed "$package"; then
        printf '\n%s AUR package installation could not be verified: %s\n' \
            "$ERROR" "$package" >&2
        return 1
    fi

    printf '%s Package %s%s%s installed successfully.\n' \
        "$OK" "$YELLOW" "$package" "$RESET"

    return 0
}

# ============================================================
# Package reinstallation: AUR
# ============================================================

install_package_force() {
    local package="${1:-}"
    local helper
    local rc

    validate_package_name "$package" || return 1

    if ! helper="$(aur_helper_cmd)"; then
        return 1
    fi

    printf '%s Reinstalling AUR package: %s%s%s using %s\n' \
        "$NOTE" "$YELLOW" "$package" "$RESET" "$helper"

    # Deliberately omit --needed to request reinstallation.
    if run_package_command "$package" \
        "$helper" -S --noconfirm "$package"; then
        rc=0
    else
        rc=$?
    fi

    if (( rc != 0 )); then
        printf '\n%s Package reinstallation failed: %s\n' \
            "$ERROR" "$package" >&2

        if [[ -n "${LOG:-}" ]]; then
            printf '%s Review the installation log: %s\n' \
                "$NOTE" "$LOG" >&2
        fi

        return "$rc"
    fi

    if ! is_package_installed "$package"; then
        printf '\n%s Package reinstallation could not be verified: %s\n' \
            "$ERROR" "$package" >&2
        return 1
    fi

    printf '%s Package %s%s%s reinstalled successfully.\n' \
        "$OK" "$YELLOW" "$package" "$RESET"

    return 0
}

# ============================================================
# Backward-compatible function
# ============================================================

# Existing scripts may still call install_package_f.
# Preserve the function name and its reinstall semantics.
install_package_f() {
    install_package_force "$@"
}

# ============================================================
# Package removal
# ============================================================

uninstall_package() {
    local package="${1:-}"
    local rc

    validate_package_name "$package" || return 1

    # Removal accepts installed packages, not package groups.
    if ! is_package_installed "$package"; then
        printf '%s Package %s is not installed. Skipping.\n' \
            "$INFO" "$package"
        return 0
    fi

    if ! command -v sudo >/dev/null 2>&1; then
        printf '%s\n' "${ERROR} sudo is not available." >&2
        return 1
    fi

    printf '%s Removing package: %s%s%s\n' \
        "$NOTE" "$YELLOW" "$package" "$RESET"

    if run_package_command "$package" \
        sudo pacman -R --noconfirm "$package"; then
        rc=0
    else
        rc=$?
    fi

    if (( rc != 0 )); then
        printf '\n%s Package removal failed: %s\n' \
            "$ERROR" "$package" >&2

        if [[ -n "${LOG:-}" ]]; then
            printf '%s Review the installation log: %s\n' \
                "$NOTE" "$LOG" >&2
        fi

        return "$rc"
    fi

    if is_package_installed "$package"; then
        printf '\n%s Package removal could not be verified: %s\n' \
            "$ERROR" "$package" >&2
        return 1
    fi

    printf '%s Package %s%s%s removed successfully.\n' \
        "$OK" "$YELLOW" "$package" "$RESET"

    return 0
}
