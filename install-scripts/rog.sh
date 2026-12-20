#!/usr/bin/env bash
#
# HETFS Arch-Hyprland Installer
# ASUS ROG laptop support
#
# Repository:
#   https://github.com/hetfs/Arch-hyprland
#
# Upstream:
#   https://github.com/OpenGamingCollective/asusctl
#
# Minimum Bash: 4.4
#
# Responsibilities:
#   - Install ASUS ROG management utilities.
#   - Install the ROG Control Center graphical interface.
#   - Verify installed packages and executables.
#   - Detect potential power-profile daemon conflicts.
#
# Ownership:
#   - The parent installer owns orchestration and logging.
#   - Global_functions.sh owns package installation.
#   - Parent installer owns file-permission policy.
#   - This module does not configure pacman repositories.
#   - This module does not synchronize repositories.
#   - This module does not enable asusd manually.
#   - This module does not enable power-profiles-daemon.
#   - This module does not perform system upgrades.
#   - This module does not change the caller's working directory.
#   - This module does not override the caller's umask.
#   - This module does not create log files.
#
# Supported platform:
#   Arch Linux (x86_64) only. The platform check accepts
#   /etc/arch-release or ID=arch in /etc/os-release. Arch-
#   derived distributions that expose those markers may work
#   but are not supported by this module.
#
#   asusctl and rog-control-center are x86_64-only in both
#   the official Arch repositories and the OGC repository.
#   The module checks uname -m explicitly so that a non-
#   x86_64 system fails with a clear diagnostic instead of a
#   generic "package unavailable" message.
#
# Package provenance:
#   Both packages are available from the official Arch
#   [extra] repository and from the OGC repository. The
#   module accepts either source; the OGC repository is
#   optional.
#
#   The preflight reads the Repository field from
#   `pacman -Si` (run under LC_ALL=C because pacman
#   translates those labels) and accepts only these
#   repositories:
#
#     core, extra, multilib
#     core-testing, extra-testing, multilib-testing
#     ogc
#
#   A package available only from an unsupported third-party
#   repository is rejected.
#
#   pacman -Si reports the repository pacman would install
#   from, following pacman.conf repository order. pacman -S
#   resolves in the same order, so the repository verified by
#   the preflight is the repository the installation uses.
#   No repository prefix (ogc/pkg, extra/pkg) is passed to
#   pacman; that syntax is rejected by the shared library's
#   package-name validation.
#
#   This validates the repository of each directly requested
#   package only. It does not attempt to verify the
#   provenance of transitive dependencies.
#
# Argument handling:
#   This module accepts --help / -h. Any other argument
#   causes an exit with code 2. --help exits 0.
#
#   Argument parsing runs after the Bash version check but
#   before dirname availability, root check, platform
#   detection, or library loading. --help works on systems
#   where dirname is missing, the script is run as root, or
#   the OS is not Arch Linux. Only Bash 4.4+ is required
#   before --help can run.
#
# Executable verification:
#   Executables (asusctl, rog-control-center) are checked via
#   `type -P` rather than `command -v`. `type -P` returns
#   only external command paths (not functions, aliases, or
#   builtins), and the resolved path is additionally checked
#   with `[[ -x ]]`.
#
# Sudo note:
#   sudo -v is called in validate_environment(). It fails
#   early if credentials cannot be obtained and primes the
#   timestamp so the first sudo pacman -S call by
#   install_package_pacman() does not prompt mid-pipeline.
#
# Power-profile conflict note:
#   After installation and verification, the module checks
#   the state of power-profiles-daemon.service. The state
#   word reported by `systemctl is-active` is inspected.
#   The state word is the authoritative signal; exit
#   statuses vary across systemd versions for the same
#   state. The exit status is only used as a disambiguator
#   inside the `unknown` case to separate "unit may not
#   exist" from a query failure.
#
#     active | reloading | refreshing
#         conflict warning with suggested configuration
#     inactive
#         daemon is not active; asusd can manage profiles
#     unknown
#         unit may not exist; exit status 4 indicates
#         an unknown unit
#     failed
#         daemon is not running but the unit is failed;
#         advisory diagnostic, not treated as "inactive"
#     activating | deactivating
#         transitional state; advisory diagnostic
#     empty output
#         query failure or unavailable systemd state
#
#   The module never starts, stops, enables, disables, or
#   masks either service and never edits asusd.ron. The check
#   is advisory only and always returns 0.
#
# Dry-run note:
#   This module does not implement a dry-run path. The
#   parent installer must not invoke it in dry-run mode.
#
# Requirements:
#   - Arch Linux (x86_64)
#   - Bash 4.4+
#   - pacman, sudo, systemctl, uname, awk, dirname, grep
#   - A supported repository providing asusctl and
#     rog-control-center (official Arch repositories, or OGC)
#
# Usage:
#   ./rog.sh
#   ./rog.sh --help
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

Install ASUS ROG laptop management utilities.

Packages:
  asusctl
  rog-control-center

Options:
  --help, -h    Display this help message.

Behavior:
  - Installs packages through pacman from a supported
    repository (official Arch repositories or OGC).
  - Verifies installed packages and commands.
  - Reports the state of power-profiles-daemon and warns
    when it conflicts with asusd.
  - Does not enable asusd manually.
  - Does not enable or disable power-profiles-daemon.
  - Does not configure GPU switching.

Requirements:
  - Arch Linux (x86_64)
  - asusctl and rog-control-center are available from the
    official Arch [extra] repository. The OGC repository is
    an optional alternative.

The parent installer owns logging and orchestration.
EOF
}

# ============================================================
# Argument handling
# ============================================================

parse_arguments() {
    while (( $# > 0 )); do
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
# Argument parsing
# ============================================================
#
# Parsing happens now, before dirname check, root check,
# platform detection, and library loading. --help works
# regardless of environment state (short of Bash 4.4 not
# being available, which was already checked above).
#
# parse_arguments exits on --help (exit 0) and unknown
# options (exit 2). It returns normally for empty argument
# lists.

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
    asusctl
    rog-control-center
)

# Repositories accepted as valid package sources.
#
# core, extra and multilib are the official Arch sync
# repositories; the -testing variants are their official
# testing counterparts. ogc is the OpenGamingCollective
# repository documented by the ASUS Linux project.
readonly -a SUPPORTED_REPOSITORIES=(
    core
    extra
    multilib
    core-testing
    extra-testing
    multilib-testing
    ogc
)

# ============================================================
# Repository helper
# ============================================================

repository_is_supported() {
    local repository="$1"
    local supported

    for supported in "${SUPPORTED_REPOSITORIES[@]}"; do
        if [[ "$repository" == "$supported" ]]; then
            return 0
        fi
    done

    return 1
}

# ============================================================
# Environment validation
# ============================================================
#
# Sources the shared library, then verifies platform,
# library availability, architecture, and required commands.
# Also calls sudo -v to prime credentials before any
# privileged operation is needed.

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
            error "This module supports Arch Linux only."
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
    require_command systemctl || return 1
    require_command uname || return 1
    require_command awk || return 1

    # asusctl and rog-control-center are x86_64-only in both
    # the official Arch repositories and the OGC repository.
    # Fail with a specific diagnostic rather than a generic
    # "package unavailable" message on other architectures.
    if [[ "$(uname -m)" != "x86_64" ]]; then
        error "asusctl and rog-control-center are available for x86_64 only."
        error "Detected architecture: $(uname -m)"
        return 1
    fi

    # sudo -v fails early if credentials cannot be obtained
    # and primes the timestamp so the first sudo pacman -S
    # call does not prompt mid-pipeline.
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
# Repository preflight and provenance check
# ============================================================
#
# Verifies that each required package is available from a
# supported repository, and records which repository pacman
# would install it from.
#
# `pacman -Si` reports the first configured repository that
# provides the package, following pacman.conf order.
# `pacman -S` resolves the same way, so the reported
# repository is also the installed repository. No repository
# prefix is needed on the install command.
#
# The pacman call runs under LC_ALL=C because pacman
# translates its field labels; parsing "Repository" requires
# the untranslated English output.
#
# This validates the repository of each directly requested
# package only. Transitive dependencies are not checked
# here.

validate_package_availability() {
    local package
    local package_info
    local repository
    local missing=0
    local unsupported=0

    printf '\n%s Checking package availability in configured repositories.\n' \
        "$INFO"

    for package in "${REQUIRED_PACKAGES[@]}"; do
        if ! package_info="$(
            LC_ALL=C pacman -Si -- "$package" 2>/dev/null
        )"; then
            printf '%s Package unavailable: %s\n' \
                "$ERROR" "$package" >&2
            missing=$((missing + 1))
            continue
        fi

        repository="$(
            printf '%s\n' "$package_info" |
                awk '
                    /^Repository[[:space:]]*:/ {
                        sub(/^Repository[[:space:]]*:[[:space:]]*/, "")
                        print
                        exit
                    }
                '
        )"

        if [[ -z "$repository" ]]; then
            printf '%s Could not determine the repository for: %s\n' \
                "$ERROR" "$package" >&2
            unsupported=$((unsupported + 1))
            continue
        fi

        if repository_is_supported "$repository"; then
            printf '%s Package available: %s (repository: %s)\n' \
                "$OK" "$package" "$repository"
        else
            printf '%s Package is available only from an unsupported repository: %s (repository: %s)\n' \
                "$ERROR" "$package" "$repository" >&2
            unsupported=$((unsupported + 1))
        fi
    done

    if (( missing > 0 )); then
        printf '\n%s One or more packages are unavailable.\n' \
            "$ERROR" >&2
        printf '%s asusctl and rog-control-center are available from the official Arch [extra] repository (x86_64) and from the OGC repository.\n' \
            "$ERROR" >&2
        printf '%s Ensure a supported repository is configured and its sync database is up to date.\n' \
            "$ERROR" >&2
        printf '%s Repository configuration and synchronization are owned by the parent installer.\n' \
            "$ERROR" >&2
        return 1
    fi

    if (( unsupported > 0 )); then
        printf '\n%s One or more packages come from an unsupported repository.\n' \
            "$ERROR" >&2
        printf '%s Supported repositories: %s\n' \
            "$ERROR" "${SUPPORTED_REPOSITORIES[*]}" >&2
        return 1
    fi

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

install_rog_packages() {
    local package
    local -a failed=()

    printf '\n%s Installing ASUS ROG packages.\n' "$NOTE"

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
# Verifies that each package is installed and its
# executable is present in PATH. Executables are resolved
# via `type -P` (external commands only, not shell
# functions/aliases/builtins) and checked for the executable
# bit.

verify_rog_installation() {
    local failed=0
    local asusctl_path
    local rog_cc_path

    printf '\n%s Verifying ASUS ROG installation.\n' "$INFO"

    if ! is_package_installed asusctl; then
        printf '%s asusctl is not installed.\n' "$ERROR" >&2
        failed=$((failed + 1))
    elif ! asusctl_path="$(type -P asusctl)" ||
         [[ ! -x "$asusctl_path" ]]; then
        printf '%s asusctl executable was not found as an executable in PATH.\n' \
            "$ERROR" >&2
        failed=$((failed + 1))
    else
        printf '%s asusctl is installed: %s\n' "$OK" "$asusctl_path"
    fi

    if ! is_package_installed rog-control-center; then
        printf '%s rog-control-center is not installed.\n' "$ERROR" >&2
        failed=$((failed + 1))
    elif ! rog_cc_path="$(type -P rog-control-center)" ||
         [[ ! -x "$rog_cc_path" ]]; then
        printf '%s rog-control-center executable was not found as an executable in PATH.\n' \
            "$ERROR" >&2
        failed=$((failed + 1))
    else
        printf '%s ROG Control Center is installed: %s\n' "$OK" "$rog_cc_path"
    fi

    if (( failed > 0 )); then
        printf '%s Installation verification failed.\n' "$ERROR" >&2
        return 1
    fi

    printf '%s ASUS ROG packages verified.\n' "$OK"

    return 0
}

# ============================================================
# Power-profile conflict detection
# ============================================================
#
# Advisory check only. Never starts, stops, enables,
# disables, or masks either service, and never edits
# asusd.ron.
#
# `systemctl is-active` prints the unit state word on
# stdout and exits with an LSB-mapped status. The exit
# status mapping varies across systemd versions for the
# same state, so the state word is the authoritative
# signal. The exit status is only used inside the
# `unknown` case to disambiguate "unit may not exist"
# (exit status 4) from a general query failure.
#
# States handled:
#   active, reloading, refreshing
#       unit is up; conflict warning when it is the
#       power-profiles-daemon service
#   inactive
#       unit is stopped; asusd can manage profiles
#   failed
#       unit is not running and has failed state; advisory
#       warning, not treated as inactive
#   activating, deactivating
#       transitional; advisory message
#   unknown or empty
#       unit may not exist (exit status 4) or systemd could
#       not be queried; advisory message
#
# Always returns 0. Advisory warnings are not installation
# failures.

check_power_profile_conflict() {
    local service="power-profiles-daemon.service"
    local state=""
    local rc=0

    state="$(systemctl is-active -- "$service" 2>/dev/null)" || rc=$?

    # Command substitution strips trailing newlines, so
    # $state is the bare state word (or empty on a query
    # failure).

    case "$state" in
        active|reloading|refreshing)
            printf '%s power-profiles-daemon is currently active.\n' "$WARN" >&2
            printf '%s asusd also manages platform profiles and CPU EPP settings.\n' "$WARN" >&2
            printf '%s Running both managers without configuration can cause conflicts.\n' "$WARN" >&2

            cat <<'EOF' >&2

Recommended configuration:

Option 1: Let asusd manage power profiles.

  sudo systemctl disable --now power-profiles-daemon.service
  sudo systemctl mask power-profiles-daemon.service

Option 2: Keep power-profiles-daemon.

  Configure /etc/asusd/asusd.ron so these settings are false:

    change_platform_profile_on_ac: false,
    change_platform_profile_on_battery: false,
    platform_profile_linked_epp: false,

Review the ASUS Linux documentation before changing power management.

EOF
            return 0
            ;;

        inactive)
            printf '%s power-profiles-daemon is not active.\n' "$INFO"
            printf '%s asusd can manage supported ASUS platform profiles.\n' \
                "$INFO"
            return 0
            ;;

        failed)
            printf '%s power-profiles-daemon is in a failed state.\n' \
                "$WARN" >&2
            printf '%s The daemon is not running; inspect: systemctl status %s\n' \
                "$WARN" "$service" >&2
            printf '%s asusd can manage supported ASUS platform profiles while the unit remains stopped.\n' \
                "$INFO"
            return 0
            ;;

        activating|deactivating)
            printf '%s power-profiles-daemon is currently %s.\n' \
                "$WARN" "$state" >&2
            printf '%s Re-run this check after the transition completes to evaluate conflicts.\n' \
                "$WARN" >&2
            return 0
            ;;

        unknown|"")
            if (( rc == 4 )); then
                printf '%s power-profiles-daemon is not installed (unit not found).\n' \
                    "$INFO"
                printf '%s asusd can manage supported ASUS platform profiles.\n' \
                    "$INFO"
            else
                printf '%s Could not determine the state of power-profiles-daemon.\n' \
                    "$WARN" >&2
                printf '%s systemctl is-active exited with status %s.\n' \
                    "$WARN" "$rc" >&2
                printf '%s Skipping the power-profile conflict analysis.\n' \
                    "$WARN" >&2
            fi
            return 0
            ;;

        *)
            printf '%s Unexpected power-profiles-daemon state: %s\n' \
                "$WARN" "$state" >&2
            printf '%s Skipping the power-profile conflict analysis.\n' \
                "$WARN" >&2
            return 0
            ;;
    esac
}

# ============================================================
# Main
# ============================================================
#
# Argument parsing was already performed at module level
# before dirname/root/platform/library checks. main() only
# performs the environment validation, provenance check,
# package installation, verification, and advisory check.

main() {
    validate_environment || return 1
    validate_package_list || return 1

    printf '\n%s Installing ASUS ROG laptop support.\n' "$NOTE"

    validate_package_availability || return 1

    if ! install_rog_packages; then
        printf '%s ASUS ROG package installation failed.\n' \
            "$ERROR" >&2
        return 1
    fi

    verify_rog_installation || return 1

    check_power_profile_conflict

    printf '\n'
    printf '%s ASUS ROG installation completed successfully.\n' "$OK"

    return 0
}

# ============================================================
# Entry point
# ============================================================

if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
    main
fi
