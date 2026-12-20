#!/usr/bin/env bash
#
# HETFS Arch-Hyprland Installer
# AUR helper: Yay
#
# Package: yay-bin
# AUR repository: https://aur.archlinux.org/yay-bin.git
#
# Responsibilities:
# - Clone the yay-bin AUR repository.
# - Build yay-bin as the regular user.
# - Validate the generated package.
# - Install and verify yay-bin.
#
# Parent installer owns:
# - AUR helper selection
# - Logging and orchestration
# - System update policy
# - Noninteractive execution policy
#
# Requirements:
# - Bash 4.4+
# - Arch Linux
# - Non-root execution
# - Git, makepkg, pacman, sudo, mktemp, realpath
#
# Security:
# - AUR PKGBUILDs execute arbitrary code.
# - Review the PKGBUILD and its sources before building.
# - Never run makepkg as root.
# - Never perform a full system upgrade here.
#

set -Eeuo pipefail

IFS=$' \t\n'
umask 077

# ============================================================
# Bash version
# ============================================================

if (( BASH_VERSINFO[0] < 4 ||
      ( BASH_VERSINFO[0] == 4 && BASH_VERSINFO[1] < 4 ) )); then
    printf '[ERROR] Bash 4.4 or newer is required.\n' >&2
    exit 1
fi

# ============================================================
# Paths and constants
# ============================================================

readonly SCRIPT_DIR="$(
    cd -- "$(dirname -- "${BASH_SOURCE[0]}")" &&
        pwd -P
)"

readonly SHARED_FUNCTIONS="${SCRIPT_DIR}/Global_functions.sh"
readonly PACKAGE_NAME="yay-bin"
readonly EXECUTABLE_NAME="yay"
readonly AUR_REPOSITORY="https://aur.archlinux.org/yay-bin.git"

BUILD_DIR=""
AUR_DIR=""
PACKAGE_DIR=""
PACKAGE_DIR_REAL=""

# ============================================================
# Shared functions
# ============================================================

if [[ -L "${SHARED_FUNCTIONS}" ||
      ! -f "${SHARED_FUNCTIONS}" ||
      ! -r "${SHARED_FUNCTIONS}" ]]; then
    printf '[ERROR] Shared functions file is missing or invalid: %s\n' \
        "${SHARED_FUNCTIONS}" >&2
    exit 1
fi

# shellcheck source=install-scripts/Global_functions.sh
source "${SHARED_FUNCTIONS}"

# ============================================================
# Cleanup
# ============================================================

cleanup() {
    local status=$?

    trap - EXIT

    if [[ -n "${BUILD_DIR}" && -d "${BUILD_DIR}" ]]; then
        if ! rm -rf -- "${BUILD_DIR}"; then
            printf '%s Failed to remove temporary build directory: %s\n' \
                "${WARN}" "${BUILD_DIR}" >&2

            (( status != 0 )) || status=1
        fi
    fi

    exit "${status}"
}

trap cleanup EXIT

# ============================================================
# Environment validation
# ============================================================

validate_environment() {
    local command_name

    if (( EUID == 0 )); then
        printf '%s Do not run this module as root.\n' \
            "${ERROR}" >&2
        return 1
    fi

    if [[ ! -f /etc/arch-release ]]; then
        printf '%s This module requires Arch Linux.\n' \
            "${ERROR}" >&2
        return 1
    fi

    if [[ "${HETFS_AUR_HELPER:-}" != "yay" ]]; then
        printf '%s The parent installer must explicitly select yay.\n' \
            "${ERROR}" >&2
        return 1
    fi

    for command_name in \
        git \
        makepkg \
        pacman \
        sudo \
        mktemp \
        realpath \
        rm \
        mkdir \
        uname
    do
        require_command "${command_name}" || return 1
    done

    return 0
}

# ============================================================
# Existing installation
# ============================================================

verify_existing_installation() {
    local executable_path
    local package_owner

    if ! pacman -Qq -- "${PACKAGE_NAME}" >/dev/null 2>&1; then
        if command -v "${EXECUTABLE_NAME}" >/dev/null 2>&1; then
            printf '%s A yay executable exists, but %s is not installed.\n' \
                "${ERROR}" "${PACKAGE_NAME}" >&2
            return 1
        fi

        return 2
    fi

    executable_path="$(command -v "${EXECUTABLE_NAME}")" || {
        printf '%s %s is installed, but its executable is unavailable.\n' \
            "${ERROR}" "${PACKAGE_NAME}" >&2
        return 1
    }

    executable_path="$(realpath -e -- "${executable_path}")" || {
        printf '%s Could not resolve the yay executable.\n' \
            "${ERROR}" >&2
        return 1
    }

    package_owner="$(pacman -Qo -- "${executable_path}")" || {
        printf '%s Could not verify ownership of the yay executable.\n' \
            "${ERROR}" >&2
        return 1
    }

    if [[ "${package_owner}" != *"${PACKAGE_NAME}"* ]]; then
        printf '%s The yay executable is not owned by %s.\n' \
            "${ERROR}" "${PACKAGE_NAME}" >&2
        return 1
    fi

    if ! yay --version; then
        printf '%s Existing Yay installation failed verification.\n' \
            "${ERROR}" >&2
        return 1
    fi

    printf '%s %s is already installed and verified. Skipping.\n' \
        "${OK}" "${PACKAGE_NAME}"

    return 0
}

# ============================================================
# Build environment
# ============================================================

create_build_environment() {
    BUILD_DIR="$(mktemp -d "${TMPDIR:-/tmp}/hetfs-yay.XXXXXX")" || {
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

    AUR_DIR="${BUILD_DIR}/${PACKAGE_NAME}"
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
    printf '\n%s Cloning AUR repository.\n' "${INFO}"
    printf '%s Repository: %s\n' "${INFO}" "${AUR_REPOSITORY}"

    GIT_TERMINAL_PROMPT=0 \
        git clone -- "${AUR_REPOSITORY}" "${AUR_DIR}" || {
            printf '%s Failed to clone %s.\n' \
                "${ERROR}" "${PACKAGE_NAME}" >&2
            return 1
        }

    if [[ -L "${AUR_DIR}" ||
          ! -d "${AUR_DIR}" ||
          ! -f "${AUR_DIR}/PKGBUILD" ]]; then
        printf '%s Cloned AUR repository is incomplete or invalid.\n' \
            "${ERROR}" >&2
        return 1
    fi

    printf '\n%s AUR revision to review:\n' "${INFO}"

    git -C "${AUR_DIR}" log -1 \
        --format='Commit: %H%nDate: %cI%nSubject: %s' || {
            printf '%s Could not read AUR commit information.\n' \
                "${ERROR}" >&2
            return 1
        }

    printf '\n%s PKGBUILD checksum:\n' "${INFO}"

    sha256sum -- "${AUR_DIR}/PKGBUILD" || {
        printf '%s Could not calculate PKGBUILD checksum.\n' \
            "${ERROR}" >&2
        return 1
    }

    printf '\n%s Review the PKGBUILD and its referenced sources before building.\n' \
        "${WARN}"

    return 0
}

# ============================================================
# Build package
# ============================================================

build_package() {
    printf '\n%s Building %s as the regular user.\n' \
        "${INFO}" "${PACKAGE_NAME}"

    if ! (
        cd -- "${AUR_DIR}" &&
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
    local metadata
    local package_name
    local package_version
    local package_arch
    local target_arch

    local -a target_packages=()

    target_arch="$(uname -m)" || return 1

    printf '\n%s Validating generated package files.\n' "${INFO}"

    package_list="$(
        cd -- "${AUR_DIR}" &&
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

        case "${resolved_file}" in
            "${PACKAGE_DIR_REAL}/"*)
                ;;
            *)
                printf '%s Package file is outside the build output directory: %s\n' \
                    "${ERROR}" "${resolved_file}" >&2
                return 1
                ;;
        esac

        metadata="$(
            pacman -Qp --print-format '%n|%v|%a' -- "${resolved_file}"
        )" || {
            printf '%s Could not read package metadata: %s\n' \
                "${ERROR}" "${resolved_file}" >&2
            return 1
        }

        IFS='|' read -r \
            package_name \
            package_version \
            package_arch <<< "${metadata}"

        if [[ -z "${package_name}" ||
              -z "${package_version}" ||
              -z "${package_arch}" ]]; then
            printf '%s Package metadata is incomplete: %s\n' \
                "${ERROR}" "${resolved_file}" >&2
            return 1
        fi

        if [[ "${package_name}" != "${PACKAGE_NAME}" ]]; then
            printf '%s Ignoring additional package artifact: %s\n' \
                "${INFO}" "${package_name}"
            continue
        fi

        if [[ "${package_arch}" != "any" &&
              "${package_arch}" != "${target_arch}" ]]; then
            printf '%s Package architecture mismatch: %s\n' \
                "${ERROR}" "${package_arch}" >&2
            return 1
        fi

        target_packages+=("${resolved_file}")

        printf '%s Validated %s %s (%s).\n' \
            "${OK}" "${package_name}" "${package_version}" "${package_arch}"

    done <<< "${package_list}"

    if (( ${#target_packages[@]} != 1 )); then
        printf '%s Expected exactly one %s package; found %s.\n' \
            "${ERROR}" "${PACKAGE_NAME}" "${#target_packages[@]}" >&2
        return 1
    fi

    PACKAGES_TO_INSTALL=("${target_packages[@]}")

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
    local executable_path
    local package_owner

    printf '\n%s Verifying Yay installation.\n' "${INFO}"

    if ! pacman -Qq -- "${PACKAGE_NAME}" >/dev/null 2>&1; then
        printf '%s Pacman does not report %s as installed.\n' \
            "${ERROR}" "${PACKAGE_NAME}" >&2
        return 1
    fi

    executable_path="$(command -v "${EXECUTABLE_NAME}")" || {
        printf '%s Yay executable was not found after installation.\n' \
            "${ERROR}" >&2
        return 1
    }

    executable_path="$(realpath -e -- "${executable_path}")" || return 1

    package_owner="$(pacman -Qo -- "${executable_path}")" || {
        printf '%s Could not verify Yay executable ownership.\n' \
            "${ERROR}" >&2
        return 1
    }

    if [[ "${package_owner}" != *"${PACKAGE_NAME}"* ]]; then
        printf '%s Installed executable is not owned by %s.\n' \
            "${ERROR}" "${PACKAGE_NAME}" >&2
        return 1
    fi

    if ! yay --version; then
        printf '%s Yay version verification failed.\n' \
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

    local -a PACKAGES_TO_INSTALL=()

    if (( $# != 0 )); then
        printf '%s This module does not accept positional arguments.\n' \
            "${ERROR}" >&2
        return 2
    fi

    validate_environment || return 1

    printf '\n%s Starting %s installation.\n' \
        "${NOTE}" "${PACKAGE_NAME}"

    if verify_existing_installation; then
        return 0
    else
        existing_status=$?
    fi

    if (( existing_status != 2 )); then
        return 1
    fi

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
