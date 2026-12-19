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
# API note:
#   - run_package_command takes a leading action verb:
#       run_package_command "<verb>" "<package>" <command...>
#     This consolidates progress output in one place so callers
#     do not duplicate "Installing X" messages.
#
# Dry-run note:
#   - This library does not implement dry-run behavior.
#   - A module must not call install_* / uninstall_package during
#     dry-run unless the module itself implements a dry-run path.
#   - Do not add a hidden dry-run skip to these functions based on
#     an environment variable; keep the decision at the caller.
#

# ============================================================
# Terminal colors
# ============================================================

# Severity label defaults.
#
# These are plain-text tags so that labels remain visible in
# logs, CI, and non-interactive pipelines where color output
# is not emitted. initialize_global_colors() overrides them
# with colorized equivalents when the current stdout supports
# color.
OK="[OK]"
ERROR="[ERROR]"
NOTE="[NOTE]"
INFO="[INFO]"
WARN="[WARN]"
CAT="[ACTION]"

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
    #
    # Because group membership is read from the current sync
    # databases, results may reflect stale metadata if the
    # databases have not been refreshed. That is intentional:
    # this library never performs system upgrades or database
    # synchronization.
    #
    # Note: -Sgq outputs group members only, not the group name
    # itself. If a member happens to share the group's own name,
    # the pacman -Qq check below will still succeed for it.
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
#
# Note: ISAUR is resolved once at library load time and will NOT
# pick up an AUR helper installed later in the same shell session.
# Prefer aur_helper_cmd for anything that runs after bootstrap.
#
# ISAUR only ever holds a supported helper name (yay or paru), or
# the empty string. HETFS_AUR_HELPER values that are not supported
# are ignored here to stay consistent with aur_helper_cmd().
ISAUR=""

case "${HETFS_AUR_HELPER:-}" in
    yay|paru)
        ISAUR="$HETFS_AUR_HELPER"
        ;;
    "")
        if command -v paru >/dev/null 2>&1; then
            ISAUR="paru"
        elif command -v yay >/dev/null 2>&1; then
            ISAUR="yay"
        fi
        ;;
esac

# ============================================================
# Progress reporting
# ============================================================

# show_progress <verb> <package>
#
# <verb> is a short phrase such as "Installing package or group",
# "Installing AUR package via paru", or "Removing package".
#
# Progress messages are always printed, even when stdout is not a
# terminal. The parent installer runs modules through:
#
#   bash "$script_path" 2>&1 | tee -a "$LOG"
#
# where stdout is a pipe. Suppressing progress on non-TTY would
# silence it during normal installer execution. The parent already
# decides what to capture and where to send it.
show_progress() {
    local verb="${1:-Working}"
    local package_name="${2:-}"

    printf '%s %s: %s%s%s ...\n' \
        "$NOTE" "$verb" "$YELLOW" "$package_name" "$RESET"

    return 0
}

# ============================================================
# Package command execution
# ============================================================

# run_package_command <verb> <package> <command...>
#
# Runs the command in the foreground, printing a single progress
# line first. The parent installer captures child output using:
#
#   bash "$script" 2>&1 | tee -a "$LOG"
#
# Keeping the command in the foreground preserves its exit status
# and avoids background-process lifecycle bugs.
run_package_command() {
    if (( $# < 3 )); then
        printf '%s\n' \
            "${ERROR} run_package_command requires a verb, package name, and command." >&2
        return 2
    fi

    local verb="$1"
    local package_name="$2"
    shift 2

    if [[ -z "$package_name" ]]; then
        printf '%s\n' \
            "${ERROR} Command package name cannot be empty." >&2
        return 2
    fi

    show_progress "$verb" "$package_name"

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

    if run_package_command "Installing package or group" "$package" \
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
    require_command pacman || return 1

    # AUR packages are always single packages, not repo groups,
    # so is_package_installed is the correct check here.
    if is_package_installed "$package"; then
        printf '%s Package %s%s%s is already installed. Skipping.\n' \
            "$INFO" "$MAGENTA" "$package" "$RESET"
        return 0
    fi

    if ! helper="$(aur_helper_cmd)"; then
        return 1
    fi

    # Never pass -Syu or request a full system upgrade.
    #
    # Note: AUR helpers such as yay and paru resolve both AUR
    # packages and official repository packages with -S. This
    # function invokes the helper; it does not guarantee that
    # the package originates from the AUR. Use
    # install_package_pacman() when the caller knows the package
    # must come from an official repository.
    if run_package_command "Installing AUR package via ${helper}" "$package" \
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
    require_command pacman || return 1

    if ! helper="$(aur_helper_cmd)"; then
        return 1
    fi

    # --needed is deliberately omitted to request reinstallation.
    #
    # Note: AUR helpers may still skip a rebuild when the local
    # version matches the AUR version. If a forced rebuild is
    # required (e.g., after a build-flag change), pass the
    # helper-specific force/rebuild flag (paru --rebuild, yay
    # --rebuild, etc.) instead of relying on this function.
    if run_package_command "Reinstalling AUR package via ${helper}" "$package" \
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
    require_command pacman || return 1

    # Removal accepts installed packages, not package groups.
    if ! is_package_installed "$package"; then
        printf '%s Package %s%s%s is not installed. Skipping.\n' \
            "$INFO" "$MAGENTA" "$package" "$RESET"
        return 0
    fi

    if run_package_command "Removing package" "$package" \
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

    # Removal verification limitation:
    # is_package_installed() returns a simple Boolean based on
    # pacman -Qq. A nonzero result is treated as "package is no
    # longer installed". This cannot distinguish a genuinely
    # absent package from an unexpected pacman query failure.
    # For ordinary pacman -R operations that have just returned
    # success, the assumption holds. Full query-error reporting
    # would require a richer package-query abstraction, which is
    # deliberately out of scope for this library.
    if is_package_installed "$package"; then
        printf '%s Package removal could not be verified: %s\n' \
            "$ERROR" "$package" >&2
        return 1
    fi

    printf '%s Removed and verified: %s\n' "$OK" "$package"

    return 0
}
