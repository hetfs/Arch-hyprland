#!/usr/bin/env bash
#
# HETFS Arch-Hyprland
# Shared installation functions
#
# Minimum Bash: 4.4
#
# Responsibilities:
#   - Terminal message colors
#   - Package-state checks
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
# Logging is owned by the parent installer.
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
    [[ -n "${TERM:-}" ]] || return 0
    command -v tput >/dev/null 2>&1 || return 0

    local colors

    colors="$(tput colors 2>/dev/null)" || return 0
    [[ "$colors" =~ ^[0-9]+$ ]] || return 0
    (( colors >= 8 )) || return 0

    local green red yellow blue cyan magenta reset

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
    CAT="${cyan}[ACTION]${reset}"

    MAGENTA="$magenta"
    YELLOW="$yellow"
    GREEN="$green"
    BLUE="$blue"
    SKY_BLUE="$cyan"
    WARNING="$red"
    RESET="$reset"

    if (( colors >= 256 )); then
        ORANGE="$(tput setaf 214 2>/dev/null)" || ORANGE=""
    fi

    return 0
}

# Initialize colors without changing shell options or traps.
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

# Compatibility variable for scripts that reference ISAUR.
# New scripts should call aur_helper_cmd instead.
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

    if [[ ! "$package" =~ ^[A-Za-z0-9][A-Za-z0-9@._+-]*$ ]]; then
        printf '%s\n' \
            "${ERROR} Invalid package name: ${package}" >&2
        return 1
    fi

    return 0
}

# ============================================================
# Package state
# ============================================================

is_installed() {
    local package="${1:-}"

    validate_package_name "$package" || return 1

    pacman -Q "$package" >/dev/null 2>&1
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

    [[ "$pid" =~ ^[0-9]+$ ]] || return 1

    # Do not render terminal animations in non-interactive sessions.
    if [[ ! -t 1 || -z "${TERM:-}" ]]; then
        return 0
    fi

    local -a spin_chars=(
        "●○○○○○○○○○"
        "○●○○○○○○○○"
        "○○●○○○○○○○"
        "○○○●○○○○○○"
        "○○○○●○○○○○"
        "○○○○○●○○○○"
        "○○○○○○●○○○"
        "○○○○○○○●○○"
        "○○○○○○○○●○"
        "○○○○○○○○○●"
    )

    local index=0

    printf '\r%s Installing %s%s%s ...' \
        "$NOTE" "$YELLOW" "$package_name" "$RESET"

    while kill -0 "$pid" 2>/dev/null; do
        printf '\r%s Installing %s%s%s %s' \
            "$NOTE" \
            "$YELLOW" \
            "$package_name" \
            "$RESET" \
            "${spin_chars[index]}"

        index=$(( (index + 1) % ${#spin_chars[@]} ))

        sleep 0.3
    done

    printf '\r%s Installing %s%s%s ... Finished.%-20s\n' \
        "$NOTE" "$YELLOW" "$package_name" "$RESET" ""

    return 0
}

# ============================================================
# Command execution
# ============================================================

run_package_command() {
    local package_name="$1"
    shift

    local log_file="${LOG:-}"
    local pid
    local rc

    if [[ -z "$log_file" ]]; then
        # Standalone use without a parent-managed log.
        "$@"
        return $?
    fi

    # The parent installer creates and initializes LOG.
    # This function only appends command output to that file.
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

    printf '%s Installing package: %s%s%s\n' \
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
        printf '\n%s Package installation could not be verified: %s\n' \
            "$ERROR" "$package" >&2
        return 1
    fi

    printf '%s Package %s%s%s installed successfully.\n' \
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

    if is_installed "$package"; then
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

    if ! is_installed "$package"; then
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

    # Deliberately omit --needed so the helper does not skip
    # an already installed package.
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

    if ! is_installed "$package"; then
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
# Preserve the function name while giving it explicit
# reinstall semantics.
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

    if ! is_installed "$package"; then
        printf '%s Package %s is not installed. Skipping.\n' \
            "$INFO" "$package"
        return 0
    fi

    if ! command -v sudo >/dev/null 2>&1; then
        printf '%s\n' "${ERROR} sudo is not available." >&2
        return 1
    fi

    printf '%s Removing package: %s\n' "$NOTE" "$package"

    if run_package_command "$package" \
        sudo pacman -R --noconfirm "$package"; then
        rc=0
    else
        rc=$?
    fi

    if (( rc != 0 )); then
        printf '\n%s Package removal failed: %s\n' \
            "$ERROR" "$package" >&2
        return "$rc"
    fi

    if is_installed "$package"; then
        printf '\n%s Package removal could not be verified: %s\n' \
            "$ERROR" "$package" >&2
        return 1
    fi

    printf '%s Package %s removed successfully.\n' \
        "$OK" "$package"

    return 0
}
