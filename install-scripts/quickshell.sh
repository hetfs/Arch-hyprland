#!/usr/bin/env bash
#
# HETFS Arch-Hyprland Installer
# Quickshell installation
#
# Repository:
#   https://github.com/hetfs/Arch-hyprland
#
# Upstream:
#   https://git.outfoxxed.me/quickshell/quickshell
#
# Minimum Bash: 4.4
#
# Responsibilities:
#   - Install Quickshell from the official Arch repositories.
#   - Install qt6-5compat from the official Arch repositories.
#   - Verify the installed packages and executable.
#   - Optionally remove known legacy AGS installation files.
#
# Ownership:
#   - The parent installer owns orchestration and logging.
#   - Global_functions.sh owns package installation.
#   - Parent installer owns file-permission policy.
#   - This module does not perform system upgrades.
#   - This module does not change the caller's working directory.
#   - This module does not override the caller's umask.
#   - This module does not create log files.
#
# Package provenance note:
#   Both packages (qt6-5compat, quickshell) are in official
#   Arch repositories. Installations use
#   install_package_pacman(), so no AUR helper is required
#   and HETFS_AUR_HELPER does not need to be set.
#
# Argument handling:
#   This module accepts --remove-ags and --help/-h. Unknown
#   arguments cause an exit with code 2. --help exits 0.
#
#   Argument parsing runs after the Bash version check but
#   before every other validation: dirname availability,
#   root check, platform detection, and library loading.
#   This means --help and --help-style usage display work
#   even on systems where dirname is missing, the script is
#   run as root, or the OS is not Arch Linux.
#
#   Only Bash 4.4+ is required before --help can run. On
#   older shells, the Bash version diagnostic is emitted
#   before any argument inspection.
#
# Sudo note:
#   sudo -v is called in validate_environment(). It fails
#   early if credentials cannot be obtained and primes the
#   timestamp so the first sudo pacman -S call by
#   install_package_pacman() and the sudo rm calls in the
#   AGS cleanup path do not prompt mid-pipeline.
#
# Executable verification:
#   Quickshell is verified via `type -P` rather than
#   `command -v`. `type -P` returns only external command
#   paths (not functions, aliases, or builtins) and the
#   resolved path is additionally checked with `[[ -x ]]`.
#   This prevents a shell function named quickshell or qs
#   from falsely satisfying the verification.
#
# AGS cleanup note:
#   AGS cleanup is opt-in via --remove-ags. Only two paths
#   under /usr/local are targeted:
#     /usr/local/bin/ags
#     /usr/local/share/com.github.Aylur.ags
#   These paths are the documented legacy AGS layout. AGS
#   installed through pacman or an AUR helper is not
#   removed by this module; it does not enumerate package-
#   managed installations.
#
# Dry-run note:
#   This module does not implement a dry-run path. The
#   parent installer must not invoke it in dry-run mode.
#
# Usage:
#   ./quickshell.sh
#   ./quickshell.sh --remove-ags
#   ./quickshell.sh --help
#
# Requirements:
#   - Bash 4.4+
#   - Arch Linux
#   - Non-root execution
#   - Global_functions.sh alongside this script
#   - pacman, sudo, realpath, dirname, grep
#

set -Eeuo pipefail
IFS=$' \t\n'

# ============================================================
# Bash version check
# ============================================================
#
# Runs first. On older shells, exit before any other work
# so the diagnostic is unambiguous.

if (( BASH_VERSINFO[0] < 4 ||
      (BASH_VERSINFO[0] == 4 && BASH_VERSINFO[1] < 4) )); then
    printf '[ERROR] Bash 4.4 or newer is required.\n' >&2
    exit 1
fi

# ============================================================
# Minimal constants and output helpers
# ============================================================
#
# Defined before argument parsing so that --help and unknown-
# option handling can produce output. After the shared
# library is sourced, INFO/OK/WARN/ERROR become colorized
# (TTY) or plain tags (non-TTY); the fallback in ${TAG:-[TAG]}
# is only used on the pre-library argument and validation
# paths.

readonly SCRIPT_NAME="${0##*/}"
REMOVE_AGS=false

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

# ============================================================
# Usage
# ============================================================

print_usage() {
    cat <<EOF
Usage:
  ${SCRIPT_NAME} [OPTIONS]

Install Quickshell and its Qt compatibility dependency.

Options:
  --remove-ags  Remove known legacy AGS files under /usr/local.
  --help        Display this help message.

Default behavior:
  - Install quickshell and qt6-5compat.
  - Verify package installation.
  - Verify the Quickshell executable.
  - Leave existing AGS installations untouched.

The parent installer owns logging and orchestration.
EOF
}

# ============================================================
# Argument handling
# ============================================================

parse_arguments() {
    while (( $# > 0 )); do
        case "$1" in
            --remove-ags)
                REMOVE_AGS=true
                ;;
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
# Argument parsing
# ============================================================
#
# Parsing happens now, before dirname check, root check,
# platform detection, and library loading. --help works
# regardless of environment state (short of Bash 4.4 not
# being available, which was already checked above).
#
# parse_arguments exits on --help (exit 0) and unknown
# options (exit 2). It returns normally for --remove-ags
# and for empty argument lists.

parse_arguments "$@"

# ============================================================
# dirname availability check
# ============================================================

if ! command -v dirname >/dev/null 2>&1; then
    printf '[ERROR] Required command not found: dirname\n' >&2
    exit 1
fi

# ============================================================
# Root execution check
# ============================================================

if (( EUID == 0 )); then
    printf '[ERROR] Do not run this script as root.\n' >&2
    printf '[ERROR] Run it using your regular user account.\n' >&2
    exit 1
fi

# ============================================================
# Constants
# ============================================================
#
# SCRIPT_DIR is computed after the dirname check, so dirname
# is guaranteed available.

readonly SCRIPT_DIR="$(
    cd -- "$(dirname -- "${BASH_SOURCE[0]}")" &&
        pwd -P
)"

readonly GLOBAL_FUNCTIONS="${SCRIPT_DIR}/Global_functions.sh"

readonly -a REQUIRED_PACKAGES=(
    qt6-5compat
    quickshell
)

readonly AGS_EXECUTABLE="/usr/local/bin/ags"
readonly AGS_DATA_DIRECTORY="/usr/local/share/com.github.Aylur.ags"

# ============================================================
# Environment validation
# ============================================================
#
# Sources the shared library, then verifies platform,
# library availability, and required commands. Also calls
# sudo -v to prime credentials before any privileged
# operation is needed.

validate_environment() {
    if [[ ! -f /etc/arch-release ]]; then
        # /etc/os-release fallback. grep is checked inline
        # because the shared library is not yet sourced.
        if ! command -v grep >/dev/null 2>&1; then
            error "Required command not found: grep"
            return 1
        fi

        if [[ ! -r /etc/os-release ]] ||
           ! grep -Eq '^ID="?arch"?$' /etc/os-release; then
            error "This installer requires Arch Linux or an Arch-based system."
            return 1
        fi
    fi

    if [[ -L "$GLOBAL_FUNCTIONS" ||
          ! -f "$GLOBAL_FUNCTIONS" ||
          ! -r "$GLOBAL_FUNCTIONS" ]]; then
        error "Global_functions.sh is missing, unreadable, or a symbolic link."
        return 1
    fi

    # shellcheck source=Global_functions.sh
    if ! source "$GLOBAL_FUNCTIONS"; then
        error "Failed to load Global_functions.sh."
        return 1
    fi

    require_not_root || return 1
    require_command pacman || return 1
    require_command sudo || return 1
    require_command realpath || return 1

    # sudo -v fails early if credentials cannot be obtained
    # and primes the timestamp so privileged operations in
    # install_package_pacman() and remove_legacy_ags() do not
    # prompt mid-pipeline.
    if ! sudo -v; then
        printf '%s sudo authentication failed.\n' "$ERROR" >&2
        return 1
    fi

    return 0
}

# ============================================================
# Package validation
# ============================================================

validate_package_list() {
    local package
    local -A seen=()

    for package in "${REQUIRED_PACKAGES[@]}"; do
        if ! validate_package_name "$package"; then
            printf '%s Invalid package entry: %s\n' \
                "$ERROR" "$package" >&2
            return 1
        fi

        if [[ -n "${seen[$package]:-}" ]]; then
            printf '%s Duplicate package entry: %s\n' \
                "$ERROR" "$package" >&2
            return 1
        fi

        seen["$package"]=1
    done

    return 0
}

# ============================================================
# Package installation
# ============================================================
#
# install_package_pacman() prints its own per-package
# progress and completion messages, and its own failure
# message with the pacman exit code. This function adds
# only the collection heading and the aggregated failure
# summary.

install_quickshell_packages() {
    local package
    local -a failed=()

    printf '\n%s Installing Quickshell packages.\n' "$NOTE"

    for package in "${REQUIRED_PACKAGES[@]}"; do
        printf '\n'

        if ! install_package_pacman "$package"; then
            failed+=("$package")
        fi
    done

    if (( ${#failed[@]} > 0 )); then
        printf '\n%s Failed packages:\n' "$ERROR" >&2

        for package in "${failed[@]}"; do
            printf '  - %s\n' "$package" >&2
        done

        return 1
    fi

    return 0
}

# ============================================================
# Installation verification
# ============================================================
#
# Quickshell is verified with `type -P`, which returns only
# external command paths — not functions, aliases, or
# builtins. The resolved path is additionally checked for
# the executable bit. A shell function named quickshell or
# qs cannot falsely satisfy the verification.

verify_quickshell() {
    local quickshell_path

    printf '\n%s Verifying Quickshell installation.\n' "$INFO"

    if ! is_package_installed quickshell; then
        printf '%s Quickshell package is not installed.\n' "$ERROR" >&2
        return 1
    fi

    if ! is_package_installed qt6-5compat; then
        printf '%s qt6-5compat package is not installed.\n' "$ERROR" >&2
        return 1
    fi

    if quickshell_path="$(type -P quickshell)" &&
       [[ -x "$quickshell_path" ]]; then
        printf '%s Quickshell executable found: %s\n' \
            "$OK" "$quickshell_path"
    elif quickshell_path="$(type -P qs)" &&
         [[ -x "$quickshell_path" ]]; then
        printf '%s Quickshell executable found: %s\n' \
            "$OK" "$quickshell_path"
    else
        printf '%s Neither quickshell nor qs was found as an executable in PATH.\n' \
            "$ERROR" >&2
        return 1
    fi

    printf '%s Quickshell installation verified.\n' "$OK"

    return 0
}

# ============================================================
# Optional AGS cleanup
# ============================================================

remove_legacy_ags_executable() {
    if [[ ! -e "$AGS_EXECUTABLE" && ! -L "$AGS_EXECUTABLE" ]]; then
        printf '%s Legacy AGS executable not found. Nothing to remove.\n' \
            "$INFO"
        return 0
    fi

    if [[ -d "$AGS_EXECUTABLE" && ! -L "$AGS_EXECUTABLE" ]]; then
        printf '%s Expected an AGS executable, but found a directory: %s\n' \
            "$ERROR" "$AGS_EXECUTABLE" >&2
        return 1
    fi

    printf '%s Removing legacy AGS executable: %s\n' \
        "$INFO" "$AGS_EXECUTABLE"

    if ! sudo rm -- "$AGS_EXECUTABLE"; then
        printf '%s Failed to remove: %s\n' \
            "$ERROR" "$AGS_EXECUTABLE" >&2
        return 1
    fi

    if [[ -e "$AGS_EXECUTABLE" || -L "$AGS_EXECUTABLE" ]]; then
        printf '%s AGS executable still exists after removal.\n' \
            "$ERROR" >&2
        return 1
    fi

    printf '%s Removed legacy AGS executable.\n' "$OK"
    return 0
}

remove_legacy_ags_data() {
    local resolved_path

    if [[ ! -e "$AGS_DATA_DIRECTORY" && ! -L "$AGS_DATA_DIRECTORY" ]]; then
        printf '%s Legacy AGS data directory not found. Nothing to remove.\n' \
            "$INFO"
        return 0
    fi

    if [[ -L "$AGS_DATA_DIRECTORY" ]]; then
        printf '%s Refusing to remove a symlink at: %s\n' \
            "$ERROR" "$AGS_DATA_DIRECTORY" >&2
        return 1
    fi

    if [[ ! -d "$AGS_DATA_DIRECTORY" ]]; then
        printf '%s Expected an AGS data directory: %s\n' \
            "$ERROR" "$AGS_DATA_DIRECTORY" >&2
        return 1
    fi

    if ! resolved_path="$(realpath -e -- "$AGS_DATA_DIRECTORY")"; then
        printf '%s Could not resolve AGS data directory.\n' \
            "$ERROR" >&2
        return 1
    fi

    if [[ "$resolved_path" != "$AGS_DATA_DIRECTORY" ]]; then
        printf '%s Resolved AGS path does not match the expected location.\n' \
            "$ERROR" >&2
        return 1
    fi

    printf '%s Removing legacy AGS data directory: %s\n' \
        "$WARN" "$AGS_DATA_DIRECTORY" >&2

    if ! sudo rm -r -- "$AGS_DATA_DIRECTORY"; then
        printf '%s Failed to remove AGS data directory.\n' \
            "$ERROR" >&2
        return 1
    fi

    if [[ -e "$AGS_DATA_DIRECTORY" || -L "$AGS_DATA_DIRECTORY" ]]; then
        printf '%s AGS data directory still exists after removal.\n' \
            "$ERROR" >&2
        return 1
    fi

    printf '%s Removed legacy AGS data directory.\n' "$OK"
    return 0
}

remove_legacy_ags() {
    local cleanup_failures=0

    if [[ "$REMOVE_AGS" != true ]]; then
        printf '%s AGS cleanup was not requested. Existing AGS files are untouched.\n' \
            "$INFO"
        return 0
    fi

    printf '%s AGS cleanup was explicitly requested.\n' "$WARN" >&2
    printf '%s Only the two documented legacy paths will be targeted.\n' \
        "$WARN" >&2

    if ! remove_legacy_ags_executable; then
        cleanup_failures=$((cleanup_failures + 1))
    fi

    if ! remove_legacy_ags_data; then
        cleanup_failures=$((cleanup_failures + 1))
    fi

    if (( cleanup_failures > 0 )); then
        printf '%s AGS cleanup completed with %s failure(s).\n' \
            "$ERROR" "$cleanup_failures" >&2
        return 1
    fi

    printf '%s Legacy AGS cleanup completed.\n' "$OK"
    return 0
}

# ============================================================
# Main
# ============================================================
#
# Argument parsing was already performed at module level
# before dirname/root/platform/library checks. main() only
# performs the environment validation, package installation,
# verification, and optional AGS cleanup.

main() {
    validate_environment || return 1
    validate_package_list || return 1

    printf '\n%s Installing Quickshell for the desktop shell.\n' "$NOTE"

    if ! install_quickshell_packages; then
        printf '%s Quickshell package installation failed.\n' \
            "$ERROR" >&2
        return 1
    fi

    if ! verify_quickshell; then
        return 1
    fi

    if ! remove_legacy_ags; then
        return 1
    fi

    printf '\n'
    printf '%s Quickshell setup completed successfully.\n' "$OK"

    return 0
}

# ============================================================
# Entry point
# ============================================================

if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
    main
fi
