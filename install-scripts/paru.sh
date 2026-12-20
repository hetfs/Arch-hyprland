#!/usr/bin/env bash
#
# HETFS Arch-Hyprland Installer
# AUR helper: Paru
#
# Package: paru-bin
# AUR repository: https://aur.archlinux.org/paru-bin.git
#
# Minimum Bash: 4.4
#
# Responsibilities:
#   - Clone the paru-bin AUR repository.
#   - Build paru-bin as the regular user.
#   - Validate the generated package.
#   - Install and verify paru-bin.
#
# Ownership:
#   - Parent installer owns AUR helper selection.
#   - Parent installer owns logging and output capture.
#   - Parent installer owns system update policy.
#   - Parent installer owns installation orchestration.
#   - Parent installer owns file-permission policy.
#   - This module does not change the caller's working directory.
#   - This module does not override the caller's umask.
#   - This module does not create log files.
#
# Input:
#   - HETFS_AUR_HELPER (optional): must be "paru" or unset/empty.
#     Any other value aborts the module, since this script
#     builds paru-bin specifically.
#
# AUR repository tracking:
#   This module clones the current HEAD of the AUR repository
#   for paru-bin. It does not pin a specific commit, since AUR
#   maintainers may rebase, force-push, or amend history; a
#   pinned commit hash could break the installer unexpectedly.
#   The PKGBUILD is executed as the regular user under makepkg,
#   which is the same security posture as any AUR helper
#   install. Operators who want stricter supply-chain control
#   must review the PKGBUILD before running the installer.
#   This module does not pause for review; PKGBUILD review is
#   an operator prerequisite.
#
# Executable verification:
#   Both the "already installed" skip path and the post-
#   install verification path confirm that the paru
#   executable:
#     - exists in PATH,
#     - resolves via realpath -e,
#     - is owned by the paru-bin package (per pacman -Qlq),
#     - responds to --version.
#   Both the entry-point path (as returned by command -v)
#   and its resolved target are checked against the package
#   file list. This catches:
#     - a paru executable earlier in PATH that shadows the
#       package-managed binary,
#     - a symlink entry point whose target is package-managed
#       but whose entry point is not,
#     - a package-managed executable whose resolved target is
#       not owned by paru-bin.
#
# Sudo note:
#   sudo -v is called in main() after the existing-installation
#   check. On a re-run where paru-bin is already installed and
#   verified, no sudo prompt occurs. sudo -v only runs when
#   paru-bin needs to be built or installed.
#
# Argument handling:
#   This module accepts no command-line arguments. Any
#   argument causes an exit with code 2 before any other
#   validation, library load, or build work.
#
# Working directory:
#   All cd operations that need to reach the cloned AUR
#   repository or its generated packages are wrapped in
#   subshells. The module's own working directory is
#   preserved across the entire run, including cleanup.
#
# Dry-run note:
#   This module does not implement a dry-run path. The
#   parent installer must not invoke it in dry-run mode.
#
# Security:
#   - AUR PKGBUILDs are executable code.
#   - Review the PKGBUILD before running this installer.
#   - Never run makepkg as root.
#   - Never perform a full system upgrade here.
#
# Requirements:
#   - Bash 4.4+
#   - Arch Linux
#   - Non-root execution
#   - Global_functions.sh alongside this script
#   - git, makepkg, pacman, sudo, mktemp, realpath, mkdir,
#     rm, grep, dirname
#
# Usage:
#   bash install-scripts/paru.sh
#

set -Eeuo pipefail
IFS=$' \t\n'

# ============================================================
# Argument validation
# ============================================================

if (( $# > 0 )); then
    printf '[ERROR] This script does not accept arguments.\n' >&2
    exit 2
fi

# ============================================================
# Early runtime validation
# ============================================================

if ! command -v dirname >/dev/null 2>&1; then
    printf '[ERROR] Required command not found: dirname\n' >&2
    exit 1
fi

if (( BASH_VERSINFO[0] < 4 ||
      (BASH_VERSINFO[0] == 4 && BASH_VERSINFO[1] < 4) )); then
    printf '[ERROR] Bash 4.4 or newer is required.\n' >&2
    exit 1
fi

if (( EUID == 0 )); then
    printf '[ERROR] Do not run this script as root.\n' >&2
    printf '[ERROR] Run it using your regular user account.\n' >&2
    exit 1
fi

# ============================================================
# Script paths and constants
# ============================================================

readonly SCRIPT_DIR="$(
    cd -- "$(dirname -- "${BASH_SOURCE[0]}")" &&
        pwd -P
)"

readonly SHARED_FUNCTIONS="${SCRIPT_DIR}/Global_functions.sh"

readonly PACKAGE_NAME="paru-bin"
readonly AUR_REPOSITORY="https://aur.archlinux.org/paru-bin.git"

BUILD_DIR=""
PACKAGE_DIR=""
PACKAGE_DIR_REAL=""
PACKAGE_REPO_DIR=""

declare -a PACKAGES_TO_INSTALL=()

# ============================================================
# Output (used only before the shared library is sourced)
# ============================================================

print_error() {
    printf '%s %s\n' "${ERROR:-[ERROR]}" "$*" >&2
}

# ============================================================
# Cleanup
# ============================================================
#
# The module's own working directory is preserved across
# the entire run (all cd operations use subshells), so
# this rm -rf never runs from inside BUILD_DIR itself.
#
# Uses `return` rather than `exit`; the trap's return value
# does not change the script's exit status. Cleanup
# failures print a warning but do not convert a successful
# run into a failed one.

cleanup() {
    local status=$?

    trap - EXIT

    if [[ -n "${BUILD_DIR}" && -d "${BUILD_DIR}" ]]; then
        if ! rm -rf -- "${BUILD_DIR}"; then
            printf '%s Failed to remove temporary build directory: %s\n' \
                "${WARN:-[WARN]}" "${BUILD_DIR}" >&2
        fi
    fi

    return "${status}"
}

trap cleanup EXIT

# ============================================================
# Environment validation
# ============================================================

validate_environment() {
    if [[ -L "${SHARED_FUNCTIONS}" ||
          ! -f "${SHARED_FUNCTIONS}" ||
          ! -r "${SHARED_FUNCTIONS}" ]]; then
        print_error "Global_functions.sh is missing, unreadable, or a symbolic link."
        return 1
    fi

    # shellcheck source=install-scripts/Global_functions.sh
    if ! source "${SHARED_FUNCTIONS}"; then
        print_error "Failed to load Global_functions.sh."
        return 1
    fi

    local command_name
    for command_name in \
        git \
        makepkg \
        pacman \
        sudo \
        mktemp \
        realpath \
        mkdir \
        rm \
        grep
    do
        require_command "${command_name}" || return 1
    done

    require_not_root || return 1

    if [[ ! -f /etc/arch-release ]]; then
        if [[ ! -r /etc/os-release ]] ||
           ! grep -Eq '^ID="?arch"?$' /etc/os-release; then
            printf '%s This installer requires Arch Linux.\n' \
                "${ERROR}" >&2
            return 1
        fi
    fi

    # This module builds paru-bin specifically. If the parent
    # selected a different AUR helper, abort before doing any
    # build work.
    if [[ "${HETFS_AUR_HELPER:-paru}" != "paru" ]]; then
        printf '%s AUR helper selection is "%s", not "paru".\n' \
            "${ERROR}" "${HETFS_AUR_HELPER:-}" >&2
        return 1
    fi

    return 0
}

# ============================================================
# Paru binary verification
# ============================================================
#
# Verifies that a working paru binary is present and is
# managed by the paru-bin package. Prevents several failure
# modes:
#
#   1. Executable is present but not owned by paru-bin (for
#      example, an unmanaged manual build, or a paru binary
#      installed by a different package such as the source-
#      build paru).
#
#   2. Executable is present and owned by paru-bin, but a
#      different paru exists earlier in PATH and shadows it.
#
#   3. Entry point is a symlink whose target is package-
#      managed but whose entry point itself is not (for
#      example, /usr/local/bin/paru -> /usr/bin/paru where
#      only /usr/bin/paru is in paru-bin's file list).
#
#   4. Package-managed executable resolves to a target that
#      is not owned by paru-bin.
#
# Both the entry-point path (command -v output) and its
# resolved target (realpath -e output) are checked against
# the package file list returned by pacman -Qlq.
#
# The pacman -Qlq output is captured into a local variable
# and matched with grep -Fx against a here-string, rather
# than piped to grep -Fxq. With pipefail enabled, grep -q
# exits on the first match, causing pacman to receive
# SIGPIPE while still writing its output — which would make
# the pipeline report failure even when the path exists.
#
# Uses pacman -Qlq (package file list, quiet) rather than
# parsing pacman -Qo's human-readable output format, so the
# check does not depend on pacman's message wording.

verify_paru_binary() {
    local paru_path
    local resolved_path
    local package_files

    if ! paru_path="$(command -v paru 2>/dev/null)"; then
        printf '%s Paru executable is unavailable.\n' "${ERROR}" >&2
        return 1
    fi

    if [[ "${paru_path}" != /* ]]; then
        printf '%s Paru executable path is not absolute: %s\n' \
            "${ERROR}" "${paru_path}" >&2
        return 1
    fi

    if ! resolved_path="$(realpath -e -- "${paru_path}")"; then
        printf '%s Could not resolve the Paru executable.\n' "${ERROR}" >&2
        return 1
    fi

    if ! package_files="$(
        pacman -Qlq -- "${PACKAGE_NAME}"
    )"; then
        printf '%s Could not retrieve the %s package file list.\n' \
            "${ERROR}" "${PACKAGE_NAME}" >&2
        return 1
    fi

    if ! grep -Fx -- "${paru_path}" <<< "${package_files}" >/dev/null ||
       ! grep -Fx -- "${resolved_path}" <<< "${package_files}" >/dev/null; then
        printf '%s Paru executable or its resolved target is not owned by %s.\n' \
            "${ERROR}" "${PACKAGE_NAME}" >&2
        printf '%s Executable: %s\n' "${INFO}" "${paru_path}" >&2
        printf '%s Resolved: %s\n' "${INFO}" "${resolved_path}" >&2
        return 1
    fi

    if ! "${resolved_path}" --version; then
        printf '%s Paru version verification failed.\n' "${ERROR}" >&2
        return 1
    fi

    return 0
}

# ============================================================
# Existing installation
# ============================================================
#
# Return values:
#   0 - paru-bin is installed and verified (caller should skip)
#   1 - an error condition was detected (caller should fail)
#   2 - paru-bin is not installed and no conflicting paru
#       executable exists (caller should proceed to install)
#
# Status 2 is the only "proceed" value.

verify_existing_installation() {
    if pacman -Qq -- "${PACKAGE_NAME}" >/dev/null 2>&1; then
        if ! verify_paru_binary; then
            printf '%s Existing Paru installation failed verification.\n' \
                "${ERROR}" >&2
            return 1
        fi

        printf '\n%s %s is already installed and verified. Skipping.\n' \
            "${OK}" "${PACKAGE_NAME}"

        return 0
    fi

    if command -v paru >/dev/null 2>&1; then
        printf '%s A paru executable exists, but %s is not installed.\n' \
            "${ERROR}" "${PACKAGE_NAME}" >&2
        printf '%s Refusing to treat an unmanaged executable as a valid installation.\n' \
            "${ERROR}" >&2
        return 1
    fi

    return 2
}

# ============================================================
# Build environment
# ============================================================

create_build_environment() {
    BUILD_DIR="$(mktemp -d "${TMPDIR:-/tmp}/hetfs-paru.XXXXXX")" || {
        printf '%s Failed to create temporary build directory.\n' \
            "${ERROR}" >&2
        return 1
    }

    if [[ -L "${BUILD_DIR}" || ! -d "${BUILD_DIR}" ]]; then
        printf '%s Temporary build directory is invalid.\n' \
            "${ERROR}" >&2
        return 1
    fi

    BUILD_DIR="$(cd -P -- "${BUILD_DIR}" && pwd -P)" || {
        printf '%s Could not resolve temporary build directory.\n' \
            "${ERROR}" >&2
        return 1
    }

    PACKAGE_DIR="${BUILD_DIR}/packages"

    mkdir -m 700 -- "${PACKAGE_DIR}" || {
        printf '%s Failed to create package output directory.\n' \
            "${ERROR}" >&2
        return 1
    }

    PACKAGE_DIR_REAL="$(realpath -e -- "${PACKAGE_DIR}")" || {
        printf '%s Could not resolve package output directory.\n' \
            "${ERROR}" >&2
        return 1
    }

    return 0
}

# ============================================================
# Clone AUR repository
# ============================================================
#
# Does NOT change the module's working directory. The
# repository path is stored in PACKAGE_REPO_DIR and used
# by build_package and validate_generated_package via
# subshells.

clone_aur_repository() {
    local repository_directory="${BUILD_DIR}/${PACKAGE_NAME}"

    printf '\n%s Cloning AUR repository.\n' "${INFO}"
    printf '%s Repository: %s\n' "${INFO}" "${AUR_REPOSITORY}"

    GIT_TERMINAL_PROMPT=0 \
        git clone -- "${AUR_REPOSITORY}" "${repository_directory}" || {
            printf '%s Failed to clone %s.\n' \
                "${ERROR}" "${PACKAGE_NAME}" >&2
            return 1
        }

    if [[ -L "${repository_directory}" ||
          ! -d "${repository_directory}" ||
          ! -f "${repository_directory}/PKGBUILD" ]]; then
        printf '%s Cloned AUR repository is incomplete or invalid.\n' \
            "${ERROR}" >&2
        return 1
    fi

    PACKAGE_REPO_DIR="${repository_directory}"

    printf '%s AUR repository cloned successfully.\n' "${OK}"

    # Best-effort commit summary. Runs in a subshell so the
    # module's working directory is not affected.
    (
        cd -- "${PACKAGE_REPO_DIR}" || exit 1
        git log -1 --format='Commit: %h%nDate: %cI%nSubject: %s'
    ) || printf '%s Could not read AUR repository commit information.\n' \
        "${WARN}" >&2

    return 0
}

# ============================================================
# Build package
# ============================================================
#
# makepkg runs as the regular user. The cd into the cloned
# repository happens in a subshell so the module's cwd is
# preserved.
#
# --syncdeps:
#   Installs missing build dependencies through pacman.
#
# --noconfirm:
#   Prevents makepkg from waiting for package-manager input.
#
# --cleanbuild:
#   Removes previous source build artifacts.
#
# --clean:
#   Cleans build files after a successful build.
#
# PKGDEST:
#   Keeps generated packages inside the private build
#   directory.
#
# This does not perform a full system upgrade.

build_package() {
    printf '\n%s Building %s.\n' "${INFO}" "${PACKAGE_NAME}"

    if ! (
        cd -- "${PACKAGE_REPO_DIR}" || exit 1
        PKGDEST="${PACKAGE_DIR}" \
            makepkg --syncdeps --noconfirm --cleanbuild --clean
    ); then
        printf '%s Failed to build %s.\n' \
            "${ERROR}" "${PACKAGE_NAME}" >&2
        return 1
    fi

    printf '%s Package build completed.\n' "${OK}"

    return 0
}

# ============================================================
# Validate generated package
# ============================================================

validate_generated_package() {
    local package_list
    local package_file
    local resolved_file
    local package_name

    PACKAGES_TO_INSTALL=()

    printf '\n%s Validating generated package files.\n' "${INFO}"

    package_list="$(
        cd -- "${PACKAGE_REPO_DIR}" || exit 1
        PKGDEST="${PACKAGE_DIR}" makepkg --packagelist
    )" || {
        printf '%s Could not retrieve generated package list.\n' \
            "${ERROR}" >&2
        return 1
    }

    if [[ -z "${package_list}" ]]; then
        printf '%s No package files were reported by makepkg.\n' \
            "${ERROR}" >&2
        return 1
    fi

    while IFS= read -r package_file; do
        [[ -n "${package_file}" ]] || continue

        # Reject symbolic links and non-regular files.
        if [[ -L "${package_file}" ||
              ! -f "${package_file}" ||
              ! -r "${package_file}" ]]; then
            printf '%s Invalid generated package file: %s\n' \
                "${ERROR}" "${package_file}" >&2
            return 1
        fi

        resolved_file="$(realpath -e -- "${package_file}")" || {
            printf '%s Could not resolve package file: %s\n' \
                "${ERROR}" "${package_file}" >&2
            return 1
        }

        # Generated artifacts must remain inside our private
        # package output directory.
        case "${resolved_file}" in
            "${PACKAGE_DIR_REAL}/"*)
                ;;
            *)
                printf '%s Package file is outside the build output directory: %s\n' \
                    "${ERROR}" "${resolved_file}" >&2
                return 1
                ;;
        esac

        # Read package metadata from the archive.
        package_name="$(
            pacman -Qp --print-format '%n' -- "${resolved_file}"
        )" || {
            printf '%s Could not read package metadata: %s\n' \
                "${ERROR}" "${resolved_file}" >&2
            return 1
        }

        if [[ "${package_name}" == "${PACKAGE_NAME}" ]]; then
            PACKAGES_TO_INSTALL+=("${resolved_file}")

            printf '%s Validated target package: %s\n' \
                "${OK}" "${resolved_file}"
        else
            # Do not install unrelated split packages, such as
            # optional debug packages.
            printf '%s Ignoring additional package artifact: %s\n' \
                "${INFO}" "${package_name}"
        fi
    done <<< "${package_list}"

    if (( ${#PACKAGES_TO_INSTALL[@]} != 1 )); then
        printf '%s Expected exactly one %s package; found %s.\n' \
            "${ERROR}" "${PACKAGE_NAME}" \
            "${#PACKAGES_TO_INSTALL[@]}" >&2
        return 1
    fi

    return 0
}

# ============================================================
# Install package
# ============================================================

install_package() {
    printf '\n%s Installing %s.\n' "${INFO}" "${PACKAGE_NAME}"

    if ! sudo pacman -U --noconfirm "${PACKAGES_TO_INSTALL[@]}"; then
        printf '%s Failed to install %s.\n' \
            "${ERROR}" "${PACKAGE_NAME}" >&2
        return 1
    fi

    printf '%s Package installation command completed.\n' "${OK}"

    return 0
}

# ============================================================
# Verify installation
# ============================================================

verify_installation() {
    printf '\n%s Verifying Paru installation.\n' "${INFO}"

    if ! pacman -Qq -- "${PACKAGE_NAME}" >/dev/null 2>&1; then
        printf '%s Pacman does not report %s as installed.\n' \
            "${ERROR}" "${PACKAGE_NAME}" >&2
        return 1
    fi

    if ! verify_paru_binary; then
        printf '%s Installed Paru failed verification.\n' "${ERROR}" >&2
        return 1
    fi

    printf '\n%s %s installed and verified successfully.\n' \
        "${OK}" "${PACKAGE_NAME}"

    return 0
}

# ============================================================
# Main
# ============================================================

main() {
    local existing_status

    validate_environment || return 1

    printf '\n%s Starting %s installation.\n' \
        "${NOTE}" "${PACKAGE_NAME}"

    # Check for an existing package before creating build
    # files or prompting for sudo.
    if verify_existing_installation; then
        return 0
    else
        existing_status=$?
    fi

    # Status 2 means the package is not installed and no
    # conflicting paru executable exists. Any other status
    # is a real error.
    if (( existing_status != 2 )); then
        return 1
    fi

    # Authenticate before makepkg needs privileged package
    # dependency installation or pacman package installation.
    if ! sudo -v; then
        printf '%s Sudo authentication failed.\n' \
            "${ERROR}" >&2
        return 1
    fi

    create_build_environment || return 1

    clone_aur_repository || return 1

    build_package || return 1

    validate_generated_package || return 1

    install_package || return 1

    verify_installation || return 1

    printf '\n%s AUR helper installation completed.\n' "${OK}"

    return 0
}

# ============================================================
# Entry point
# ============================================================

main
