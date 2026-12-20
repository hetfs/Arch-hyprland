#!/usr/bin/env bash
#
# HETFS Arch-Hyprland Installer
# SDDM Display Manager Installation
#
# Repository:
#   https://github.com/hetfs/Arch-hyprland
#
# Minimum Bash: 4.4
#
# Requirements:
#   - Bash 4.4+
#   - Arch Linux
#   - Non-root execution
#   - sudo
#   - pacman
#   - systemd
#
# Responsibilities:
#   - Validate the installation environment.
#   - Load shared installer functions.
#   - Install SDDM and the HETFS greeter runtime.
#   - Enable the SDDM system service.
#   - Verify the installation.
#
# Ownership:
#   - Parent installer owns logging and log-file management.
#   - Parent installer owns installation orchestration.
#   - Parent installer owns display-manager selection.
#   - Parent installer owns final display-manager conflict handling.
#   - Parent installer owns error reporting and execution sequencing.
#   - Parent installer owns file-permission policy.
#   - Global_functions.sh owns package installation.
#   - This module does not change the caller's working directory.
#   - This module does not override the caller's umask.
#   - This module does not create log files.
#
# Important:
#   - Does not disable or stop another display manager.
#   - Does not start SDDM during installation.
#   - Does not install or configure SDDM themes; the
#     sddm_theme.sh module owns theme configuration.
#   - Does not modify existing SDDM configuration.
#   - Does not perform a full system upgrade.
#
# Package scope: HETFS greeter runtime
#   The module installs the SDDM daemon plus the runtime
#   packages needed by the HETFS greeter themes. The
#   package list is not a minimal SDDM install — it is
#   the set of packages the HETFS desktop expects to be
#   present when SDDM loads the greeter themes installed
#   by the separate sddm_theme.sh module.
#
#   Per-package justification:
#
#     sddm
#         The display manager itself. Provides sddm.service.
#         pacman resolves its required Qt dependencies
#         (qt6-base, qt6-declarative, ...) automatically;
#         they are not listed here.
#
#     qt6-declarative
#         Qt6 QML / Quick runtime. Required by the SDDM
#         greeter and by Qt6-based greeter themes. Listed
#         explicitly for clarity even though sddm pulls
#         it in as a dependency.
#
#     qt6-svg
#         Qt6 SVG image module. Required for the SDDM
#         greeter to render SVG icons and theme assets.
#         Without it, some themes fail to display.
#
#     qt6-virtualkeyboard
#         Qt6 Virtual Keyboard module. Provides the
#         on-screen keyboard used by the HETFS greeter
#         theme for touch and accessibility input.
#
#     qt6-multimedia-ffmpeg
#         Qt6 Multimedia backend. Provides audio and
#         video playback for animated greeter themes.
#
#     qt5-quickcontrols2
#         Qt5 Qt Quick Controls 2 runtime. Provides the
#         Qt5 QML Controls module required by Qt5-based
#         greeter themes. This is NOT a direct dependency
#         of the sddm package; it is present to support
#         Qt5 greeter themes the HETFS desktop may load.
#
#   None of these packages is AUR-only. All are in
#   official Arch repositories.
#
#   Package presence alone does not prove every supported
#   theme can load: Qt module compatibility depends on a
#   theme's Qt version, QML imports, and runtime
#   requirements. A companion theme-to-runtime dependency
#   manifest belongs in the sddm_theme.sh module or its
#   documentation, so this list can be pruned when a
#   theme dependency disappears.
#
# Display-manager conflict handling:
#   Before installing SDDM, the module inspects the
#   conventional `display-manager.service` alias using
#   systemd property queries. The properties LoadState,
#   ActiveState, and (when active) Id are the sole
#   source of truth; `systemctl is-active`'s exit status
#   is not used for classification.
#
#   Decision flow:
#
#     LoadState=not-found
#         No display-manager alias is configured. The
#         module proceeds. This is a deliberate scope
#         limitation: an active display-manager service
#         that is not aliased as display-manager.service
#         (for example, a manually started gdm.service
#         with no alias) is NOT detected by this check.
#         The parent installer owns comprehensive
#         conflict detection.
#
#     LoadState=loaded
#         ActiveState is queried next:
#
#           ActiveState=inactive
#               Alias exists but is not active. The
#               module proceeds.
#
#           ActiveState=active
#               Id is queried to identify the active
#               manager. If it is sddm.service, the
#               module proceeds (install and enable are
#               idempotent). If it is another manager,
#               the module exits non-zero without
#               installing SDDM or enabling sddm.service.
#
#           ActiveState=failed, activating, deactivating,
#             reloading, refreshing, maintenance, or any
#             other transitional / non-standard state
#               Fail closed: refuse to proceed with an
#               unverified or transitional display-manager
#               state.
#
#     LoadState=masked, error, bad-setting, merged, or
#       any other unexpected value
#         Fail closed: refuse to proceed with an
#         unexpected unit load state.
#
#     Any systemctl show query fails
#         Fail closed: refuse to proceed on an
#         unverifiable state.
#
#   The check is scoped to the alias. When it reports
#   "The display-manager alias is inactive." or
#   "No display-manager alias is configured." that is a
#   statement about the alias itself — not a guarantee
#   that no display manager is active anywhere on the
#   system. The parent installer owns the broader
#   selection and conflict-handling decision.
#
#   This is a defensive, point-in-time check. It does
#   NOT detect every possible conflict — for example, a
#   display manager that is installed and enabled but
#   currently inactive, or one that is active without
#   the display-manager.service alias. Another display
#   manager could also become active between this check
#   and the sddm.service enablement step; the check does
#   not attempt to prevent that race.
#
# Argument handling:
#   This module accepts --help / -h. Any other argument
#   causes an exit with code 2. --help exits 0.
#
#   Argument parsing runs after the Bash version check and
#   root check but before dirname availability, platform
#   detection, or library loading. --help works on systems
#   where dirname is missing, the script is run as root,
#   or the OS is not Arch Linux. Only Bash 4.4+ and
#   non-root execution are required before --help can run.
#
# Sudo note:
#   sudo -v is called in validate_environment(). It fails
#   early if credentials cannot be obtained and primes the
#   timestamp so the first sudo pacman -S call by
#   install_package_pacman() and the sudo systemctl enable
#   call do not prompt mid-pipeline. A second sudo -v is
#   issued before systemctl enable in case the timestamp
#   expired during the package install.
#
# Dry-run note:
#   This module does not implement a dry-run path. The
#   parent installer must not invoke it in dry-run mode.
#
# Usage:
#   bash install-scripts/sddm.sh
#   bash install-scripts/sddm.sh --help
#

set -Eeuo pipefail
IFS=$' \t\n'

# ============================================================
# Bash version check
# ============================================================

if (( BASH_VERSINFO[0] < 4 ||
      (BASH_VERSINFO[0] == 4 && BASH_VERSINFO[1] < 4) )); then
    printf '[ERROR] Bash 4.4 or newer is required.\n' >&2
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
# Output helpers
# ============================================================
#
# These work before the shared library is sourced (argument
# handling, dirname check) via the `${TAG:-[TAG]}` fallback.
# After the library is sourced, INFO/OK/WARN/ERROR become
# either colorized (TTY) or plain tags (non-TTY).

log_info() {
    printf '%s %s\n' "${INFO:-[INFO]}" "$*"
}

log_success() {
    printf '%s %s\n' "${OK:-[OK]}" "$*"
}

log_warning() {
    printf '%s %s\n' "${WARN:-[WARN]}" "$*" >&2
}

log_error() {
    printf '%s %s\n' "${ERROR:-[ERROR]}" "$*" >&2
}

# ============================================================
# Usage
# ============================================================

print_usage() {
    cat <<'EOF'
Usage:
  sddm.sh [OPTIONS]

Install SDDM display manager with the HETFS greeter
runtime and enable it for the next system boot.

Options:
  --help, -h    Display this help message.

Behavior:
  - Installs SDDM and the HETFS greeter runtime from
    official Arch repositories.
  - Enables sddm.service for the next system boot.
  - Does not start SDDM during installation.
  - Does not disable or stop another active display manager;
    if a different display manager is currently active
    through the display-manager.service alias, the script
    exits non-zero without installing SDDM.
  - Does not detect installed-but-inactive display managers
    or active display managers that are not aliased as
    display-manager.service; the parent installer owns the
    broader conflict check.
  - Does not modify SDDM configuration or themes.
  - Does not perform a full system upgrade.

Requirements:
  - Arch Linux
  - Bash 4.4+
  - Non-root execution
  - pacman, sudo, systemctl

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
                log_error "Unknown option: $1"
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
# Parsing happens now, before dirname check, platform
# detection, and library loading. --help works regardless
# of environment state (short of Bash 4.4 not being
# available or running as root, both of which were checked
# above).

parse_arguments "$@"

# ============================================================
# dirname availability check
# ============================================================

if ! command -v dirname >/dev/null 2>&1; then
    printf '[ERROR] Required command not found: dirname\n' >&2
    exit 1
fi

# ============================================================
# Constants
# ============================================================

readonly SCRIPT_DIR="$(
    cd -- "$(dirname -- "${BASH_SOURCE[0]}")" &&
        pwd -P
)"

readonly GLOBAL_FUNCTIONS="${SCRIPT_DIR}/Global_functions.sh"

readonly SDDM_SERVICE="sddm.service"

# HETFS greeter runtime packages.
#
# All are in official Arch repositories. None is AUR-only,
# so no AUR helper is required.
#
# The list is NOT a minimal SDDM install. It is the set
# of packages the HETFS greeter expects to be present
# when the separate sddm_theme.sh module loads a theme.
# See the header's "Package scope" section for per-package
# justification.
readonly -a SDDM_GREETER_PACKAGES=(
    sddm
    qt6-declarative
    qt6-svg
    qt6-virtualkeyboard
    qt6-multimedia-ffmpeg
    qt5-quickcontrols2
)

# ============================================================
# Environment validation
# ============================================================
#
# Sources the shared library, verifies the platform, checks
# required commands, and primes sudo credentials. Must run
# after the early Bash and root checks above.

validate_environment() {
    log_info "Validating execution environment..."

    # grep availability check must precede the platform
    # check because the /etc/os-release fallback below
    # uses grep. Without this preflight, a missing grep
    # would be reported as an unsupported distribution
    # rather than a missing dependency.
    #
    # This uses the inline command -v form (rather than
    # require_command from the shared library) because
    # the shared library is not yet sourced at this point.
    if ! command -v grep >/dev/null 2>&1; then
        log_error "Required command not found: grep"
        return 1
    fi

    # Platform check: /etc/arch-release is the primary
    # signal. The /etc/os-release fallback handles systems
    # where the release marker is absent but the ID is
    # still arch. grep is guaranteed available here by the
    # preflight above.
    if [[ ! -f /etc/arch-release ]]; then
        if [[ ! -r /etc/os-release ]] ||
           ! grep -Eq '^ID="?arch"?$' /etc/os-release; then
            log_error "This installer supports Arch Linux only."
            return 1
        fi
    fi

    if [[ -L "${GLOBAL_FUNCTIONS}" ||
          ! -f "${GLOBAL_FUNCTIONS}" ||
          ! -r "${GLOBAL_FUNCTIONS}" ]]; then
        log_error "Global_functions.sh is missing, unreadable, or a symbolic link."
        return 1
    fi

    # shellcheck source=install-scripts/Global_functions.sh
    if ! source "${GLOBAL_FUNCTIONS}"; then
        log_error "Failed to load Global_functions.sh."
        return 1
    fi

    require_not_root || return 1
    require_command sudo || return 1
    require_command pacman || return 1
    require_command systemctl || return 1

    # sudo -v fails early if credentials cannot be obtained
    # and primes the timestamp so the first sudo pacman -S
    # call does not prompt mid-pipeline.
    if ! sudo -v; then
        log_error "sudo authentication failed."
        return 1
    fi

    log_success "Execution environment validated."
}

# ============================================================
# Display manager conflict check
# ============================================================
#
# Defensive, point-in-time check scoped to the conventional
# display-manager.service alias. The systemd properties
# LoadState and ActiveState are the sole source of truth;
# `systemctl is-active`'s exit status is not used for
# classification.
#
# Decision flow:
#
#   LoadState=not-found
#       alias absent; proceed
#   LoadState=loaded
#       ActiveState=inactive        -> proceed
#       ActiveState=active          -> identify via Id;
#                                      proceed only if it
#                                      is sddm.service
#       ActiveState=anything else   -> fail closed
#   LoadState=anything else         -> fail closed
#   any query failure               -> fail closed
#
# The success messages describe the alias itself, not the
# system-wide display-manager state:
#
#   "No display-manager alias is configured."
#   "The display-manager alias is inactive."
#
# Neither message claims that no display manager is
# active anywhere on the system. An active display-manager
# service without the alias (for example, a manually
# started gdm.service) is not detected by this check.
# The parent installer owns comprehensive conflict
# detection.

check_display_manager() {
    log_info "Checking the active display manager..."

    local load_state=""
    local active_state=""
    local active_manager=""

    if ! load_state="$(
        systemctl show \
            --property=LoadState \
            --value \
            display-manager.service
    )"; then
        log_error "Unable to determine display-manager load state."
        return 1
    fi

    case "$load_state" in
        not-found)
            log_success "No display-manager alias is configured."
            return 0
            ;;

        loaded)
            if ! active_state="$(
                systemctl show \
                    --property=ActiveState \
                    --value \
                    display-manager.service
            )"; then
                log_error "Unable to determine display-manager activity."
                return 1
            fi
            ;;

        *)
            log_error "Unexpected display-manager load state: ${load_state:-unknown}."
            return 1
            ;;
    esac

    case "$active_state" in
        inactive)
            log_success "The display-manager alias is inactive."
            return 0
            ;;

        active)
            if ! active_manager="$(
                systemctl show \
                    --property=Id \
                    --value \
                    display-manager.service
            )"; then
                log_error "Unable to identify the active display manager."
                return 1
            fi

            if [[ -z "${active_manager}" ]]; then
                log_error "The active display manager could not be identified."
                return 1
            fi

            if [[ "${active_manager}" == "${SDDM_SERVICE}" ]]; then
                log_success "SDDM is already the active display manager."
                return 0
            fi

            log_error "Another display manager is active: ${active_manager}"
            log_error "Refusing to install SDDM alongside an active display manager."
            return 1
            ;;

        *)
            log_error "Display-manager state is '${active_state:-unknown}'."
            log_error "Refusing to proceed with an unverified display-manager state."
            return 1
            ;;
    esac
}

# ============================================================
# Package installation
# ============================================================
#
# install_package_pacman() from the shared library prints
# its own per-package progress and completion messages, and
# its own failure message with the pacman exit code. It
# verifies each successful install via is_installed() and
# treats already-installed packages as success. This
# function adds only the collection heading and the
# aggregated failure summary.

install_sddm_packages() {
    local package
    local -a failed=()

    log_info "Installing SDDM and the HETFS greeter runtime..."

    for package in "${SDDM_GREETER_PACKAGES[@]}"; do
        printf '\n'

        if ! install_package_pacman "$package"; then
            failed+=("$package")
        fi
    done

    if (( ${#failed[@]} > 0 )); then
        log_error "Failed packages:"

        for package in "${failed[@]}"; do
            printf '  - %s\n' "$package" >&2
        done

        log_error "SDDM greeter package installation failed."
        return 1
    fi

    log_success "SDDM and the greeter runtime are installed."
    return 0
}

# ============================================================
# SDDM service configuration
# ============================================================

enable_sddm_service() {
    log_info "Enabling SDDM system service..."

    # Refresh sudo credentials in case the timestamp
    # expired during the package install.
    if ! sudo -v; then
        log_error "sudo authentication failed."
        return 1
    fi

    # Enable at boot without starting the display manager
    # now. Starting SDDM would immediately replace the
    # current display manager and interrupt the session
    # this installer is running in.
    if ! sudo systemctl enable "${SDDM_SERVICE}"; then
        log_error "Failed to enable ${SDDM_SERVICE}."
        return 1
    fi

    log_success "SDDM service enabled."
    return 0
}

# ============================================================
# Service verification
# ============================================================

verify_sddm_service() {
    log_info "Verifying SDDM service configuration..."

    if ! systemctl cat "${SDDM_SERVICE}" >/dev/null 2>&1; then
        log_error "SDDM service unit is unavailable."
        return 1
    fi

    if ! systemctl is-enabled --quiet "${SDDM_SERVICE}"; then
        log_error "SDDM service is not enabled."
        return 1
    fi

    log_success "SDDM service is installed and enabled."
    return 0
}

# ============================================================
# Main
# ============================================================
#
# Argument parsing was already performed at module level
# before dirname/platform/library checks. main() only
# performs the environment validation, conflict check,
# installation, enablement, and verification.

main() {
    printf '\n'
    printf '%s\n' "============================================"
    printf '%s\n' " HETFS SDDM Installation"
    printf '%s\n' "============================================"
    printf '\n'

    validate_environment || return 1
    check_display_manager || return 1
    install_sddm_packages || return 1
    enable_sddm_service || return 1
    verify_sddm_service || return 1

    printf '\n'
    printf '%s\n' "============================================"
    log_success "SDDM installation completed successfully."
    printf '%s\n' "============================================"
    printf '\n'

    log_info "SDDM is enabled for the next system boot."
    log_info "SDDM was not started during this installation."
    log_info "SDDM theme configuration remains the responsibility of sddm_theme.sh."

    return 0
}

# ============================================================
# Entry point
# ============================================================

if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
    main
fi
