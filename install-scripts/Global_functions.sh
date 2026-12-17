#!/usr/bin/env bash
#
# HETFS Arch-Hyprland
# Shared installation functions
#
# Minimum Bash: 4.4
#
# Responsibilities:
#   - Terminal message colors
#   - Package and package-group validation
#   - Package and package-group state checks
#   - Pacman and AUR package installation
#   - Package removal
#   - AUR helper resolution
#
# Ownership:
#   - Parent installer owns logging and orchestration.
#   - This library does not create log files.
#   - This library does not change shell options or traps.
#   - This library does not perform full system upgrades.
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
    [[ -n "${TERM:-}" && "$TERM" != "dumb" ]] || return 0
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

# Terminal capability detection only.
initialize_global_colors

# ============================================================
# Package validation
# ============================================================

validate_package_name() {
    local package="${1:-}"

    if [[ -z "$package" ]]; then
        printf '%s\n' "${ERROR} Package name cannot be empty." >&2
        return 1
    fi

    # Accept normal Arch package and group names.
    # Reject whitespace, options, paths, and shell metacharacters.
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

    # Query existing sync databases.
    # This does not synchronize or refresh package databases.
    members="$(pacman -Sgq "$group" 2>/dev/null)" || return 1

    [[ -n "$members" ]] || return 1

    # A group is complete only when all current members
    # are installed locally.
    while IFS= read -r member; do
        [[ -n "$member" ]] || continue

        if ! pacman -Qq -- "$member" >/dev/null 2>&1; then
            return 1
        fi
    done <<< "$members"

    return 0
}

# Compatibility function for scripts using is_installed.
# It accepts either an installed package or a complete group.
is_installed() {
    local name="${1:-}"

    validate_package_name "$name" || return 1

    if is_package_installed "$name"; then
        return 0
    fi

    is_group_installed "$name"
}

# ============================================================
# Execution requirements
# ============================================================

require_not_root() {
    if (( EUID == 0 )); then
        printf '%s\n' \
            "${ERROR} This operation must run as a regular user." >&2
        return 1
    fi

    return 0
}

require_command() {
    local command_name="${1:-}"

    if [[ -z "$command_name" ]]; then
        printf '%s\n' "${ERROR} Command name cannot be empty." >&2
        return 1
    fi

    if ! command -v "$command_name" >/dev/null 2>&1; then
        printf '%s\n' \
            "${ERROR} Required command not found: ${command_name}" >&2
        return 1
    fi

    return 0
}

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

    require_command "$helper" || return 1

    printf '%s\n' "$helper"
}

# Compatibility variable for existing installation scripts.
# New scripts should call aur_helper_cmd.
ISAUR="${HETFS_AUR_HELPER:-}"

if [[ -z "$ISAUR" ]]; then
    if command -v paru >/dev/null 2>&1; then
        ISAUR="paru"
    elif command -v yay >/dev/null 2>&1; then
        ISAUR="yay"
    fi
fi

# ============================================================
# Progress reporting
# ============================================================

show_progress() {
    local package_name="${1:-package}"

    if [[ -t 1 && -n "${TERM:-}" && "$TERM" != "dumb" ]]; then
        printf '%s Installing %s%s%s ...\n' \
            "$NOTE" "$YELLOW" "$package_name" "$RESET"
    fi

    return 0
}

# ============================================================
# Package command execution
# ============================================================

run_package_command() {
    local package_name="${1:-}"

    if (( $# < 2 )); then
        printf '%s\n' \
            "${ERROR} run_package_command requires a package name and command." >&2
        return 2
    fi

    if [[ -z "$package_name" ]]; then
        printf '%s\n' \
            "${ERROR} Command package name cannot be empty." >&2
        return 2
    fi

    shift

    show_progress "$package_name"

    # Run in the foreground.
    #
    # The parent installer captures child output using:
    # bash "$script" 2>&1 | tee -a "$LOG"
    #
    # Keeping the command in the foreground preserves its
    # exit status and avoids background-process lifecycle bugs.
    "$@"
}

# ============================================================
# Package installation: official repositories
# ============================================================

install_package_pacman() {
    local package="${1:-}"
    local rc

    validate_package_name "$package" || return 1
    require_not_root || return 1
    require_command sudo || return 1
    require_command pacman || return 1

    if is_installed "$package"; then
        printf '%s Package or group %s%s%s is already installed. Skipping.\n' \
            "$INFO" "$MAGENTA" "$package" "$RESET"
        return 0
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
        printf '%s Installation failed: %s (exit %s)\n' \
            "$ERROR" "$package" "$rc" >&2
        return "$rc"
    fi

    if ! is_installed "$package"; then
        printf '%s Installation could not be verified: %s\n' \
            "$ERROR" "$package" >&2
        return 1
    fi

    printf '%s Installed and verified: %s\n' "$OK" "$package"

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
    require_not_root || return 1

    if is_package_installed "$package"; then
        printf '%s Package %s%s%s is already installed. Skipping.\n' \
            "$INFO" "$MAGENTA" "$package" "$RESET"
        return 0
    fi

    if ! helper="$(aur_helper_cmd)"; then
        return 1
    fi

    printf '%s Installing AUR package: %s using %s\n' \
        "$NOTE" "$package" "$helper"

    # Never pass -Syu or request a full system upgrade.
    if run_package_command "$package" \
        "$helper" -S --needed --noconfirm "$package"; then
        rc=0
    else
        rc=$?
    fi

    if (( rc != 0 )); then
        printf '%s AUR installation failed: %s (exit %s)\n' \
            "$ERROR" "$package" "$rc" >&2
        return "$rc"
    fi

    if ! is_package_installed "$package"; then
        printf '%s AUR package could not be verified: %s\n' \
            "$ERROR" "$package" >&2
        return 1
    fi

    printf '%s Installed and verified: %s\n' "$OK" "$package"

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
    require_not_root || return 1

    if ! helper="$(aur_helper_cmd)"; then
        return 1
    fi

    printf '%s Reinstalling AUR package: %s using %s\n' \
        "$NOTE" "$package" "$helper"

    # --needed is deliberately omitted to request reinstallation.
    if run_package_command "$package" \
        "$helper" -S --noconfirm "$package"; then
        rc=0
    else
        rc=$?
    fi

    if (( rc != 0 )); then
        printf '%s Reinstallation failed: %s (exit %s)\n' \
            "$ERROR" "$package" "$rc" >&2
        return "$rc"
    fi

    if ! is_package_installed "$package"; then
        printf '%s Reinstallation could not be verified: %s\n' \
            "$ERROR" "$package" >&2
        return 1
    fi

    printf '%s Reinstalled and verified: %s\n' "$OK" "$package"

    return 0
}

# Backward compatibility.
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
    require_not_root || return 1
    require_command sudo || return 1

    # Removal accepts installed packages, not package groups.
    if ! is_package_installed "$package"; then
        printf '%s Package %s is not installed. Skipping.\n' \
            "$INFO" "$package"
        return 0
    fi

    printf '%s Removing package: %s\n' "$NOTE" "$package"

    if run_package_command "$package" \
        sudo pacman -R --noconfirm "$package"; then
        rc=0
    else
        rc=$?
    fi

    if (( rc != 0 )); then
        printf '%s Package removal failed: %s (exit %s)\n' \
            "$ERROR" "$package" "$rc" >&2
        return "$rc"
    fi

    if is_package_installed "$package"; then
        printf '%s Package removal could not be verified: %s\n' \
            "$ERROR" "$package" >&2
        return 1
    fi

    printf '%s Removed and verified: %s\n' "$OK" "$package"

    return 0
}
