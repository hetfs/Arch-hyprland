#!/usr/bin/env bash
#
# HETFS Arch-Hyprland
# Shared installation functions
#
# Minimum Bash: 4.4
#
# Responsibilities:
#   - Terminal message colors.
#   - Package and package-group validation.
#   - Package and package-group state checks.
#   - Pacman and AUR package installation.
#   - Package removal.
#   - AUR helper resolution.
#
# Ownership:
#   - Parent installer owns logging and orchestration.
#   - This library does not create log files.
#   - This library does not change shell options or traps.
#   - This library does not perform full system upgrades.
#
# API:
#   run_package_command "<verb>" "<package>" <command...>
#
# Dry-run:
#   - This library does not implement dry-run behavior.
#   - Callers must prevent package mutations during dry-run.
#   - No hidden environment-variable-based dry-run behavior exists.
#

# ============================================================
# Terminal colors
# ============================================================

# Plain-text defaults remain readable in logs and CI.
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
    [[ -n "${TERM:-}" && "${TERM}" != "dumb" ]] || return 0
    command -v tput >/dev/null 2>&1 || return 0

    local colors
    local green red yellow blue cyan magenta reset orange=""

    colors="$(tput colors 2>/dev/null)" || return 0

    [[ "${colors}" =~ ^[0-9]+$ ]] || return 0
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

    MAGENTA="${magenta}"
    ORANGE="${orange}"
    WARNING="${red}"
    YELLOW="${yellow}"
    GREEN="${green}"
    BLUE="${blue}"
    SKY_BLUE="${cyan}"
    RESET="${reset}"

    return 0
}

# Terminal capability detection only.
initialize_global_colors

# ============================================================
# Package validation
# ============================================================

validate_package_name() {
    local package="${1:-}"

    if [[ -z "${package}" ]]; then
        printf '%s\n' \
            "${ERROR} Package name cannot be empty." >&2
        return 1
    fi

    # Accept normal Arch package and group names.
    # Reject whitespace, options, paths, and shell metacharacters.
    if [[ ! "${package}" =~ ^[A-Za-z0-9][A-Za-z0-9@._+-]*$ ]]; then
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

    validate_package_name "${package}" || return 1

    pacman -Qq -- "${package}" >/dev/null 2>&1
}

is_group_installed() {
    local group="${1:-}"
    local members
    local member
    local member_count=0

    validate_package_name "${group}" || return 1

    # Query the existing sync databases.
    # This does not synchronize or refresh package databases.
    #
    # Group membership can therefore be stale if the local
    # sync databases have not been refreshed.
    members="$(pacman -Sgq "${group}" 2>/dev/null)" || return 1

    [[ -n "${members}" ]] || return 1

    # A group is considered installed only when every member
    # reported by pacman is installed locally.
    while IFS= read -r member; do
        [[ -n "${member}" ]] || continue

        # Reject unexpected output instead of passing it
        # to another package-manager query.
        if [[ ! "${member}" =~ ^[A-Za-z0-9][A-Za-z0-9@._+-]*$ ]]; then
            return 1
        fi

        (( member_count += 1 ))

        if ! pacman -Qq -- "${member}" >/dev/null 2>&1; then
            return 1
        fi
    done <<< "${members}"

    (( member_count > 0 ))
}

# Compatibility function for scripts using is_installed.
# It accepts either an installed package or a complete group.
is_installed() {
    local name="${1:-}"

    validate_package_name "${name}" || return 1

    if is_package_installed "${name}"; then
        return 0
    fi

    is_group_installed "${name}"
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

    if [[ -z "${command_name}" ]]; then
        printf '%s\n' \
            "${ERROR} Command name cannot be empty." >&2
        return 1
    fi

    if ! command -v "${command_name}" >/dev/null 2>&1; then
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

    if [[ -z "${helper}" ]]; then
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

    case "${helper}" in
        yay|paru)
            ;;
        *)
            printf '%s\n' \
                "${ERROR} Unsupported AUR helper: ${helper}" >&2
            return 1
            ;;
    esac

    require_command "${helper}" || return 1

    printf '%s\n' "${helper}"
}

# Compatibility variable for existing installation scripts.
#
# ISAUR is a snapshot taken when this library is sourced.
# It does not automatically update if an AUR helper is installed
# later in the same shell session.
#
# New scripts should use aur_helper_cmd instead.
ISAUR=""

case "${HETFS_AUR_HELPER:-}" in
    yay|paru)
        if command -v "${HETFS_AUR_HELPER}" >/dev/null 2>&1; then
            ISAUR="${HETFS_AUR_HELPER}"
        fi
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
# Progress messages are always printed, including when stdout
# is captured by the parent installer.
show_progress() {
    local verb="${1:-Working}"
    local package_name="${2:-}"

    printf '%s %s: %s%s%s ...\n' \
        "${NOTE}" "${verb}" "${YELLOW}" "${package_name}" "${RESET}"

    return 0
}

# ============================================================
# Package command execution
# ============================================================

# run_package_command <verb> <package> <command...>
#
# Runs the command in the foreground.
# Preserves its exit status.
run_package_command() {
    if (( $# < 3 )); then
        printf '%s\n' \
            "${ERROR} run_package_command requires a verb, package name, and command." >&2
        return 2
    fi

    local verb="$1"
    local package_name="$2"

    shift 2

    if [[ -z "${package_name}" ]]; then
        printf '%s\n' \
            "${ERROR} Command package name cannot be empty." >&2
        return 2
    fi

    show_progress "${verb}" "${package_name}"

    "$@"
}

# ============================================================
# Package installation: official repositories
# ============================================================

install_package_pacman() {
    local package="${1:-}"
    local rc

    validate_package_name "${package}" || return 1
    require_not_root || return 1
    require_command sudo || return 1
    require_command pacman || return 1

    if is_installed "${package}"; then
        printf '%s Package or group %s%s%s is already installed. Skipping.\n' \
            "${INFO}" "${MAGENTA}" "${package}" "${RESET}"
        return 0
    fi

    if run_package_command "Installing package or group" "${package}" \
        sudo pacman -S --needed --noconfirm "${package}"; then
        rc=0
    else
        rc=$?
    fi

    if (( rc != 0 )); then
        printf '%s Installation failed: %s (exit %s)\n' \
            "${ERROR}" "${package}" "${rc}" >&2
        return "${rc}"
    fi

    if ! is_installed "${package}"; then
        printf '%s Installation could not be verified: %s\n' \
            "${ERROR}" "${package}" >&2
        return 1
    fi

    printf '%s Installed and verified: %s\n' \
        "${OK}" "${package}"

    return 0
}

# ============================================================
# Package installation: AUR
# ============================================================

install_package() {
    local package="${1:-}"
    local helper
    local rc

    validate_package_name "${package}" || return 1
    require_not_root || return 1
    require_command pacman || return 1

    # AUR installation is for individual packages, not groups.
    if is_package_installed "${package}"; then
        printf '%s Package %s%s%s is already installed. Skipping.\n' \
            "${INFO}" "${MAGENTA}" "${package}" "${RESET}"
        return 0
    fi

    if ! helper="$(aur_helper_cmd)"; then
        return 1
    fi

    # Never pass -Syu or request a full system upgrade.
    #
    # AUR helpers can also resolve official repository packages.
    # Use install_package_pacman when the caller requires a package
    # specifically from the official repositories.
    if run_package_command "Installing package via ${helper}" "${package}" \
        "${helper}" -S --needed --noconfirm "${package}"; then
        rc=0
    else
        rc=$?
    fi

    if (( rc != 0 )); then
        printf '%s Package installation via %s failed: %s (exit %s)\n' \
            "${ERROR}" "${helper}" "${package}" "${rc}" >&2
        return "${rc}"
    fi

    if ! is_package_installed "${package}"; then
        printf '%s Package could not be verified after installation: %s\n' \
            "${ERROR}" "${package}" >&2
        return 1
    fi

    printf '%s Installed and verified: %s\n' \
        "${OK}" "${package}"

    return 0
}

# ============================================================
# Package reinstallation: AUR
# ============================================================

install_package_force() {
    local package="${1:-}"
    local helper
    local rc

    validate_package_name "${package}" || return 1
    require_not_root || return 1
    require_command pacman || return 1

    if ! helper="$(aur_helper_cmd)"; then
        return 1
    fi

    # --needed is deliberately omitted to request reinstallation.
    #
    # This does not guarantee a rebuild from AUR source when the
    # installed and repository versions match. Use the appropriate
    # helper-specific rebuild option when a source rebuild is needed.
    if run_package_command "Reinstalling package via ${helper}" "${package}" \
        "${helper}" -S --noconfirm "${package}"; then
        rc=0
    else
        rc=$?
    fi

    if (( rc != 0 )); then
        printf '%s Reinstallation failed: %s (exit %s)\n' \
            "${ERROR}" "${package}" "${rc}" >&2
        return "${rc}"
    fi

    if ! is_package_installed "${package}"; then
        printf '%s Reinstallation could not be verified: %s\n' \
            "${ERROR}" "${package}" >&2
        return 1
    fi

    printf '%s Reinstalled and verified: %s\n' \
        "${OK}" "${package}"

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

    validate_package_name "${package}" || return 1
    require_not_root || return 1
    require_command sudo || return 1
    require_command pacman || return 1

    # Removal accepts individual installed packages, not groups.
    if ! is_package_installed "${package}"; then
        printf '%s Package %s%s%s is not installed. Skipping.\n' \
            "${INFO}" "${MAGENTA}" "${package}" "${RESET}"
        return 0
    fi

    if run_package_command "Removing package" "${package}" \
        sudo pacman -R --noconfirm "${package}"; then
        rc=0
    else
        rc=$?
    fi

    if (( rc != 0 )); then
        printf '%s Package removal failed: %s (exit %s)\n' \
            "${ERROR}" "${package}" "${rc}" >&2
        return "${rc}"
    fi

    if is_package_installed "${package}"; then
        printf '%s Package removal could not be verified: %s\n' \
            "${ERROR}" "${package}" >&2
        return 1
    fi

    printf '%s Removed and verified: %s\n' \
        "${OK}" "${package}"

    return 0
}
