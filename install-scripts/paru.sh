#!/usr/bin/env bash
#
# HETFS Arch-Hyprland Installer
# AUR helper: Paru
#
# Package: paru-bin
# AUR repository: https://aur.archlinux.org/paru-bin.git
#
# Responsibility:
# - Clone the paru-bin AUR repository.
# - Build paru-bin as the regular user.
# - Validate the generated package.
# - Install and verify paru-bin.
#
# The parent installer owns:
# - AUR helper selection
# - Logging
# - System update policy
# - Installation orchestration
#
# Requirements:
# - Bash 4.4+
# - Arch Linux
# - Non-root execution
# - Git
# - makepkg
# - pacman
# - sudo
# - mktemp
# - realpath
#
# Security:
# - AUR PKGBUILDs are executable code.
# - Review the PKGBUILD before running this installer.
# - Never run makepkg as root.
# - Never perform a full system upgrade here.
#

set -Eeuo pipefail

IFS=$' \t\n'
umask 077

# ============================================================
# Script paths and constants
# ============================================================

readonly SCRIPT_DIR="$(
    cd -- "$(dirname -- "${BASH_SOURCE[0]}")" &&
        pwd -P
)"

readonly PACKAGE_NAME="paru-bin"
readonly AUR_REPOSITORY="https://aur.archlinux.org/paru-bin.git"

BUILD_DIR=""
PACKAGE_DIR=""
PACKAGE_DIR_REAL=""

declare -a PACKAGES_TO_INSTALL=()

# ============================================================
# Bash version
# ============================================================

if (( BASH_VERSINFO[0] < 4 ||
      ( BASH_VERSINFO[0] == 4 && BASH_VERSINFO[1] < 4 ) )); then
    printf '[ERROR] Bash 4.4 or newer is required.\n' >&2
    exit 1
fi

# ============================================================
# Shared functions
# ============================================================

readonly SHARED_FUNCTIONS="${SCRIPT_DIR}/Global_functions.sh"

if [[ -L "${SHARED_FUNCTIONS}" ||
      ! -f "${SHARED_FUNCTIONS}" ||
      ! -r "${SHARED_FUNCTIONS}" ]]; then
    printf '[ERROR] Global_functions.sh is missing or invalid.\n' >&2
    exit 1
fi

# shellcheck source=install-scripts/Global_functions.sh
source "${SHARED_FUNCTIONS}"

# ============================================================
# Cleanup
# ============================================================

cleanup() {
    local status=$?

    # Prevent recursive EXIT trap execution.
    trap - EXIT

    if [[ -n "${BUILD_DIR}" && -d "${BUILD_DIR}" ]]; then
        if ! rm -rf -- "${BUILD_DIR}"; then
            printf '%s Failed to remove temporary build directory: %s\n' \
                "${WARN}" "${BUILD_DIR}" >&2

            if (( status == 0 )); then
                status=1
            fi
        fi
    fi

    exit "${status}"
}

trap cleanup EXIT

# ============================================================
# Validation
# ============================================================

validate_environment() {
    local command_name

    if (( EUID == 0 )); then
        printf '%s Do not run this script as root.\n' \
            "${ERROR}" >&2
        return 1
    fi

    if [[ ! -f /etc/arch-release ]]; then
        printf '%s This installer requires Arch Linux.\n' \
            "${ERROR}" >&2
        return 1
    fi

    if [[ "${HETFS_AUR_HELPER:-paru}" != "paru" ]]; then
        printf '%s AUR helper selection is "%s", not "paru".\n' \
            "${ERROR}" "${HETFS_AUR_HELPER:-}" >&2
        return 1
    fi

    for command_name in \
        git \
        makepkg \
        pacman \
        sudo \
        mktemp \
        realpath \
        rm
    do
        require_command "${command_name}" || return 1
    done

    return 0
}

# ============================================================
# Existing installation
# ============================================================

verify_existing_installation() {
    if pacman -Qq -- "${PACKAGE_NAME}" >/dev/null 2>&1; then
        if ! command -v paru >/dev/null 2>&1; then
            printf '%s %s is installed, but the paru command is unavailable.\n' \
                "${ERROR}" "${PACKAGE_NAME}" >&2
            return 1
        fi

        if ! paru --version; then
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

    cd -- "${repository_directory}" || {
        printf '%s Failed to enter AUR repository directory.\n' \
            "${ERROR}" >&2
        return 1
    }

    printf '%s AUR repository cloned successfully.\n' "${OK}"

    git log -1 --format='Commit: %h%nDate: %cI%nSubject: %s' || {
        printf '%s Could not read AUR repository commit information.\n' \
            "${WARN}" >&2
    }

    return 0
}

# ============================================================
# Build package
# ============================================================

build_package() {
    printf '\n%s Building %s.\n' "${INFO}" "${PACKAGE_NAME}"

    # makepkg runs as the regular user.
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
    #   Keeps generated packages inside the private build directory.
    #
    # This does not perform a full system upgrade.

    if ! PKGDEST="${PACKAGE_DIR}" \
        makepkg --syncdeps --noconfirm --cleanbuild --clean; then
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

    if ! command -v paru >/dev/null 2>&1; then
        printf '%s Paru executable was not found after installation.\n' \
            "${ERROR}" >&2
        return 1
    fi

    if ! paru --version; then
        printf '%s Paru version verification failed.\n' \
            "${ERROR}" >&2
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

    # Check for an existing package before creating build files.
    if verify_existing_installation; then
        return 0
    else
        existing_status=$?
    fi

    # Status 2 means the package is not installed.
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

main "$@"
