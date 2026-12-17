#!/usr/bin/env bash
#
# HETFS Arch-Hyprland Installer
# AUR helper: Yay
#
# Package: yay-bin
# Responsibility: Build, install, and verify Yay.
#
# The parent installer owns:
# - AUR helper selection
# - Logging
# - System update policy
# - Installation orchestration
#
# Requirements:
# - Bash 4.4+
# - Non-root execution
# - Git
# - makepkg
# - pacman
# - sudo
#

set -Eeuo pipefail

readonly SCRIPT_DIR="$(
    cd -- "$(dirname -- "${BASH_SOURCE[0]}")" &&
        pwd
)"

readonly REPOSITORY_ROOT="$(
    cd -- "${SCRIPT_DIR}/.." &&
        pwd
)"

readonly PACKAGE_NAME="yay-bin"
readonly AUR_REPOSITORY="https://aur.archlinux.org/yay-bin.git"

BUILD_DIR=""

# ------------------------------------------------------------
# Shared functions
# ------------------------------------------------------------

if [[ ! -f "${SCRIPT_DIR}/Global_functions.sh" ]]; then
    printf '[ERROR] Global_functions.sh was not found.\n' >&2
    exit 1
fi

# shellcheck source=install-scripts/Global_functions.sh
source "${SCRIPT_DIR}/Global_functions.sh"

# ------------------------------------------------------------
# Cleanup
# ------------------------------------------------------------

cleanup() {
    local status=$?

    if [[ -n "${BUILD_DIR}" && -d "${BUILD_DIR}" ]]; then
        rm -rf -- "${BUILD_DIR}"
    fi

    return "${status}"
}

trap cleanup EXIT

# ------------------------------------------------------------
# Validation
# ------------------------------------------------------------

require_command() {
    local command_name="$1"

    if ! command -v "${command_name}" >/dev/null 2>&1; then
        printf '%s Required command not found: %s\n' \
            "${ERROR}" "${command_name}" >&2
        exit 1
    fi
}

if [[ "${EUID}" -eq 0 ]]; then
    printf '%s Do not run this script as root.\n' "${ERROR}" >&2
    exit 1
fi

if [[ "${BASH_VERSINFO[0]}" -lt 4 ||
      ( "${BASH_VERSINFO[0]}" -eq 4 &&
        "${BASH_VERSINFO[1]}" -lt 4 ) ]]; then
    printf '%s Bash 4.4 or newer is required.\n' "${ERROR}" >&2
    exit 1
fi

if [[ "${HETFS_AUR_HELPER:-yay}" != "yay" ]]; then
    printf '%s AUR helper selection is "%s", not "yay".\n' \
        "${ERROR}" "${HETFS_AUR_HELPER}" >&2
    exit 1
fi

for command_name in git makepkg pacman sudo mktemp; do
    require_command "${command_name}"
done

# ------------------------------------------------------------
# Existing installation
# ------------------------------------------------------------

if command -v yay >/dev/null 2>&1; then
    printf '\n%s Yay is already installed. Skipping installation.\n' \
        "${OK}"

    yay --version
    exit 0
fi

printf '\n%s Installing %s from the AUR.\n' \
    "${NOTE}" "${PACKAGE_NAME}"

# ------------------------------------------------------------
# Build environment
# ------------------------------------------------------------

BUILD_DIR="$(mktemp -d "${TMPDIR:-/tmp}/hetfs-yay.XXXXXX")"

if [[ ! -d "${BUILD_DIR}" ]]; then
    printf '%s Failed to create temporary build directory.\n' \
        "${ERROR}" >&2
    exit 1
fi

# ------------------------------------------------------------
# Clone AUR repository
# ------------------------------------------------------------

printf '\n%s Cloning AUR repository.\n' "${INFO}"

git clone -- "${AUR_REPOSITORY}" "${BUILD_DIR}/${PACKAGE_NAME}" || {
    printf '%s Failed to clone %s.\n' \
        "${ERROR}" "${PACKAGE_NAME}" >&2
    exit 1
}

cd -- "${BUILD_DIR}/${PACKAGE_NAME}"

# ------------------------------------------------------------
# Build package
# ------------------------------------------------------------

printf '\n%s Building %s.\n' "${INFO}" "${PACKAGE_NAME}"

# makepkg runs as the regular user.
# --syncdeps installs missing build dependencies.
# --cleanbuild starts with a clean build environment.
# --clean removes build artifacts after packaging.

makepkg --syncdeps --noconfirm --cleanbuild --clean || {
    printf '%s Failed to build %s.\n' \
        "${ERROR}" "${PACKAGE_NAME}" >&2
    exit 1
}

# ------------------------------------------------------------
# Validate generated packages
# ------------------------------------------------------------

printf '\n%s Validating generated package files.\n' "${INFO}"

package_list="$(makepkg --packagelist)" || {
    printf '%s Could not retrieve generated package list.\n' \
        "${ERROR}" >&2
    exit 1
}

packages=()

while IFS= read -r package_file; do
    [[ -n "${package_file}" ]] || continue

    if [[ ! -f "${package_file}" ]]; then
        printf '%s Expected package file not found: %s\n' \
            "${ERROR}" "${package_file}" >&2
        exit 1
    fi

    packages+=("${package_file}")
done <<< "${package_list}"

if [[ "${#packages[@]}" -eq 0 ]]; then
    printf '%s No installable package files were generated.\n' \
        "${ERROR}" >&2
    exit 1
fi

# ------------------------------------------------------------
# Install package
# ------------------------------------------------------------

printf '\n%s Installing generated package files.\n' "${INFO}"

sudo pacman -U --noconfirm "${packages[@]}" || {
    printf '%s Failed to install %s.\n' \
        "${ERROR}" "${PACKAGE_NAME}" >&2
    exit 1
}

# ------------------------------------------------------------
# Verify installation
# ------------------------------------------------------------

if ! command -v yay >/dev/null 2>&1; then
    printf '%s Yay installation could not be verified.\n' \
        "${ERROR}" >&2
    exit 1
fi

printf '\n%s Yay installed successfully.\n' "${OK}"

yay --version

printf '\n%s AUR helper installation completed.\n' "${OK}"
