#!/usr/bin/env bash
#
# HETFS Arch-Hyprland Installer
# Aylur's GTK Shell v1.9.0
#
# Repository:
#   https://github.com/hetfs/Arch-hyprland
#
# AGS source:
#   https://github.com/LinuxBeginnings/ags_v1.9.0
#
# Minimum Bash: 4.4
#
# Responsibilities:
#   - Install AGS build dependencies.
#   - Retrieve the pinned AGS v1.9.0 source.
#   - Build AGS.
#   - Install AGS under /usr/local.
#   - Verify the installed executable.
#
# Ownership:
#   - Parent installer owns execution order.
#   - Parent installer owns logging and output capture.
#   - Parent installer owns user interaction.
#   - Parent installer owns system update policy.
#   - Parent installer owns file-permission policy.
#   - This module does not change the caller's working directory.
#   - This module does not override the caller's umask.
#   - This module does not create log files.
#
# Package provenance note:
#   Build dependencies are installed via install_package(),
#   which invokes the selected AUR helper. Both yay and paru
#   resolve official-repository packages as well as AUR
#   packages with -S. Some AGS dependencies may be AUR-only,
#   so the AUR helper is used for the whole list. This module
#   does not guarantee that any installed package originates
#   from the AUR.
#
# Version verification note:
#   The module verifies the source version (the version file
#   in the fetched commit) and verifies that the installed
#   executable exists at the expected path. It does not
#   invoke the installed binary to confirm its runtime
#   version. The "built source version" reported at the end
#   reflects the pinned and verified source, not an
#   independently confirmed runtime version.
#
# Sudo note:
#   sudo -v is called at the start and again immediately
#   before sudo meson install. npm ci and meson compile can
#   take long enough to outlive the default sudo timestamp.
#
# Dry-run note:
#   This module does not implement a dry-run path. The
#   parent installer must not invoke it in dry-run mode.
#
# Requirements:
#   - Bash 4.4+
#   - Arch Linux
#   - Non-root execution
#   - Global_functions.sh alongside this script
#   - pacman, sudo, dirname, grep, mktemp
#   - A supported AUR helper (yay or paru), or HETFS_AUR_HELPER
#

set -Eeuo pipefail
IFS=$' \t\n'

# ============================================================
# Early runtime validation
# ============================================================

# dirname is used below to resolve SCRIPT_DIR before the
# shared library is sourced. Check it with command -v here
# because library helpers are not available yet.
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
# AGS Source Configuration
# ============================================================

readonly AGS_REPOSITORY="https://github.com/LinuxBeginnings/ags_v1.9.0.git"
readonly AGS_VERSION="1.9.0"

# Pin the source to a reviewed commit.
# Update this value deliberately when adopting a newer revision.
readonly AGS_COMMIT="2b6f6c6b32c30c3be012e3a0081b644cda5c1581"

readonly AGS_PREFIX="/usr/local"

# ============================================================
# Build Dependencies
# ============================================================

readonly -a ags_packages=(
    git
    nodejs
    npm
    typescript
    meson
    ninja
    glib2-devel
    gjs
    gtk3
    gtk-layer-shell
    upower
    networkmanager
    gobject-introspection
    libdbusmenu-gtk3
    libsoup3
)

# ============================================================
# Script Paths and Temporary Build Directory
# ============================================================

readonly SCRIPT_DIR="$(
    cd -- "$(dirname -- "${BASH_SOURCE[0]}")" &&
        pwd -P
)"

readonly GLOBAL_FUNCTIONS="${SCRIPT_DIR}/Global_functions.sh"

BUILD_ROOT=""
SOURCE_DIR=""
BUILD_DIR=""

# ============================================================
# Cleanup
# ============================================================

cleanup() {
    local exit_status=$?

    trap - EXIT

    if [[ -n "$BUILD_ROOT" &&
          -d "$BUILD_ROOT" &&
          "$BUILD_ROOT" == "${TMPDIR:-/tmp}"/hetfs-ags.* ]]; then
        rm -rf -- "$BUILD_ROOT" || {
            printf '[WARN] Could not remove temporary build directory: %s\n' \
                "$BUILD_ROOT" >&2
        }
    fi

    return "$exit_status"
}

trap cleanup EXIT

# ============================================================
# Output (used only before the shared library is sourced)
# ============================================================
#
# The library provides colorized or plain-tag versions of
# these labels once sourced. These helpers are used only in
# the early validation paths where the library is unavailable.

print_error() {
    printf '[ERROR] %s\n' "$1" >&2
}

# ============================================================
# Environment Validation
# ============================================================

validate_environment() {
    if [[ ! -f /etc/arch-release ]]; then
        # /etc/os-release fallback. grep is checked inline
        # because the shared library is not yet sourced.
        if ! command -v grep >/dev/null 2>&1; then
            print_error "Required command not found: grep"
            return 1
        fi

        if [[ ! -r /etc/os-release ]] ||
           ! grep -Eq '^ID="?arch"?$' /etc/os-release; then
            print_error "This installer supports Arch Linux only."
            return 1
        fi
    fi

    if [[ ! -f "$GLOBAL_FUNCTIONS" ||
          -L "$GLOBAL_FUNCTIONS" ||
          ! -r "$GLOBAL_FUNCTIONS" ]]; then
        print_error "Global_functions.sh is missing, unreadable, or a symlink."
        return 1
    fi

    # shellcheck source=Global_functions.sh
    if ! source "$GLOBAL_FUNCTIONS"; then
        print_error "Failed to load Global_functions.sh."
        return 1
    fi

    require_not_root || return 1

    require_command sudo || return 1
    require_command pacman || return 1

    # Validate that a supported AUR helper is available.
    # The library's aur_helper_cmd() enforces HETFS_AUR_HELPER
    # and the yay/paru restriction. Failing here prevents the
    # dependency loop from producing repeated failures on
    # every package when no helper exists.
    if ! aur_helper_cmd >/dev/null; then
        print_error "A supported AUR helper (yay or paru) is required."
        return 1
    fi

    if ! sudo -v; then
        print_error "sudo authentication failed."
        return 1
    fi

    return 0
}

# ============================================================
# Package Validation
# ============================================================

validate_packages() {
    local package
    local -A seen_packages=()

    for package in "${ags_packages[@]}"; do
        if ! validate_package_name "$package"; then
            printf '%s Invalid AGS dependency: %s\n' \
                "$ERROR" "$package" >&2
            return 1
        fi

        if [[ -n "${seen_packages[$package]:-}" ]]; then
            printf '%s Duplicate AGS dependency: %s\n' \
                "$ERROR" "$package" >&2
            return 1
        fi

        seen_packages["$package"]=1
    done

    return 0
}

# ============================================================
# Dependency Installation
# ============================================================

# The library's install_package() prints its own per-package
# progress and completion messages. This function adds only
# the collection heading, counters, and failure reporting.
install_ags_dependencies() {
    local package
    local -a failed_packages=()

    printf '\n%s Installing AGS v%s build dependencies...\n' \
        "$NOTE" "$AGS_VERSION"

    for package in "${ags_packages[@]}"; do
        printf '\n'

        if ! install_package "$package"; then
            printf '%s Failed to install dependency: %s\n' \
                "$ERROR" "$package" >&2

            failed_packages+=("$package")
        fi
    done

    if (( ${#failed_packages[@]} > 0 )); then
        printf '\n%s AGS dependency installation failed.\n' \
            "$ERROR" >&2

        printf '\nFailed dependencies:\n' >&2

        for package in "${failed_packages[@]}"; do
            printf '  - %s\n' "$package" >&2
        done

        return 1
    fi

    printf '\n%s All AGS build dependencies are installed.\n' \
        "$OK"

    return 0
}

# ============================================================
# Build Tool Validation
# ============================================================

validate_build_tools() {
    local tool

    for tool in git node npm meson ninja; do
        if ! require_command "$tool"; then
            return 1
        fi
    done

    return 0
}

# ============================================================
# Temporary Build Environment
# ============================================================

create_build_environment() {
    if ! require_command mktemp; then
        return 1
    fi

    BUILD_ROOT="$(
        mktemp -d "${TMPDIR:-/tmp}/hetfs-ags.XXXXXXXX"
    )" || {
        printf '%s Could not create temporary build directory.\n' \
            "$ERROR" >&2
        return 1
    }

    SOURCE_DIR="$BUILD_ROOT/source"
    BUILD_DIR="$BUILD_ROOT/build"

    printf '%s Temporary build directory: %s\n' \
        "$INFO" "$BUILD_ROOT"

    return 0
}

# ============================================================
# Source Retrieval
# ============================================================

fetch_ags_source() {
    local actual_commit
    local actual_version

    printf '\n%s Retrieving AGS v%s source...\n' \
        "$NOTE" "$AGS_VERSION"

    if ! git init --quiet "$SOURCE_DIR"; then
        printf '%s Failed to initialize the AGS source directory.\n' \
            "$ERROR" >&2
        return 1
    fi

    if ! git -C "$SOURCE_DIR" remote add origin "$AGS_REPOSITORY"; then
        printf '%s Failed to configure the AGS Git remote.\n' \
            "$ERROR" >&2
        return 1
    fi

    if ! git -C "$SOURCE_DIR" fetch \
        --quiet \
        --depth=1 \
        origin \
        "$AGS_COMMIT"; then
        printf '%s Failed to fetch the pinned AGS source commit.\n' \
            "$ERROR" >&2
        return 1
    fi

    if ! git -C "$SOURCE_DIR" checkout \
        --quiet \
        --detach \
        FETCH_HEAD; then
        printf '%s Failed to check out the AGS source commit.\n' \
            "$ERROR" >&2
        return 1
    fi

    actual_commit="$(
        git -C "$SOURCE_DIR" rev-parse HEAD
    )" || {
        printf '%s Could not verify the AGS source revision.\n' \
            "$ERROR" >&2
        return 1
    }

    if [[ "$actual_commit" != "$AGS_COMMIT" ]]; then
        printf '%s AGS source commit verification failed.\n' \
            "$ERROR" >&2
        printf 'Expected: %s\nActual:   %s\n' \
            "$AGS_COMMIT" "$actual_commit" >&2
        return 1
    fi

    if [[ ! -f "$SOURCE_DIR/version" ||
          ! -r "$SOURCE_DIR/version" ]]; then
        printf '%s AGS version file is missing or unreadable.\n' \
            "$ERROR" >&2
        return 1
    fi

    actual_version="$(<"$SOURCE_DIR/version")"

    if [[ "$actual_version" != "$AGS_VERSION" ]]; then
        printf '%s Unexpected AGS source version.\n' \
            "$ERROR" >&2
        printf 'Expected: %s\nActual:   %s\n' \
            "$AGS_VERSION" "$actual_version" >&2
        return 1
    fi

    if [[ ! -f "$SOURCE_DIR/package-lock.json" ]]; then
        printf '%s AGS package-lock.json is missing.\n' \
            "$ERROR" >&2
        return 1
    fi

    if [[ ! -f "$SOURCE_DIR/meson.build" ]]; then
        printf '%s AGS meson.build is missing.\n' \
            "$ERROR" >&2
        return 1
    fi

    printf '%s Retrieved and verified AGS v%s.\n' \
        "$OK" "$AGS_VERSION"

    printf '%s Source commit: %s\n' \
        "$INFO" "$actual_commit"

    return 0
}

# ============================================================
# JavaScript Dependency Installation
# ============================================================

install_node_dependencies() {
    printf '\n%s Installing locked Node.js dependencies...\n' \
        "$NOTE"

    # Subshell cd so the parent's working directory is
    # preserved regardless of what npm ci does.
    if ! (
        cd -- "$SOURCE_DIR"
        npm ci --no-audit --no-fund
    ); then
        printf '%s npm dependency installation failed.\n' \
            "$ERROR" >&2
        return 1
    fi

    printf '%s Node.js dependencies installed successfully.\n' \
        "$OK"

    return 0
}

# ============================================================
# AGS Build
# ============================================================

build_ags() {
    printf '\n%s Configuring AGS with Meson...\n' \
        "$NOTE"

    if ! meson setup \
        "$BUILD_DIR" \
        "$SOURCE_DIR" \
        "--prefix=$AGS_PREFIX"; then
        printf '%s Meson configuration failed.\n' \
            "$ERROR" >&2
        return 1
    fi

    printf '\n%s Compiling AGS...\n' \
        "$NOTE"

    if ! meson compile -C "$BUILD_DIR"; then
        printf '%s AGS compilation failed.\n' \
            "$ERROR" >&2
        return 1
    fi

    printf '%s AGS compilation completed successfully.\n' \
        "$OK"

    return 0
}

# ============================================================
# AGS Installation
# ============================================================

install_ags() {
    printf '\n%s Installing AGS under %s...\n' \
        "$NOTE" "$AGS_PREFIX"

    # Refresh sudo credentials before the privileged install.
    # npm ci and meson compile can outlive the sudo timestamp,
    # causing a mid-install prompt in piped execution.
    if ! sudo -v; then
        printf '%s sudo authentication failed.\n' \
            "$ERROR" >&2
        return 1
    fi

    if ! sudo meson install -C "$BUILD_DIR"; then
        printf '%s AGS installation failed.\n' \
            "$ERROR" >&2
        return 1
    fi

    printf '%s AGS installation command completed.\n' \
        "$OK"

    return 0
}

# ============================================================
# Installation Verification
# ============================================================
#
# Scope of this verification:
#   - The installed executable exists at the expected path.
#   - The installed executable has the executable bit set.
#
# Out of scope:
#   - Runtime version of the installed executable. The module
#     verifies the source version before building; it does not
#     invoke the installed binary to confirm its reported
#     version. If the AGS CLI gains a reliable version-report
#     flag, that check could be added here.
#   - Ownership of the installed path. AGS is installed into
#     /usr/local by meson, outside pacman's package database.
#     pacman -Qo will normally report that the file is not
#     package-owned; that is expected and is not checked here.

verify_ags_installation() {
    local installed_binary="$AGS_PREFIX/bin/ags"

    printf '\n%s Verifying AGS installation...\n' \
        "$NOTE"

    if [[ ! -x "$installed_binary" ]]; then
        printf '%s AGS executable was not found at the expected path:\n' \
            "$ERROR" >&2
        printf '  %s\n' "$installed_binary" >&2
        return 1
    fi

    printf '%s AGS executable is installed and executable:\n' \
        "$OK"
    printf '  %s\n' "$installed_binary"

    printf '\n%s Installed executable built from verified AGS source version: %s\n' \
        "$OK" "$AGS_VERSION"

    return 0
}

# ============================================================
# Main
# ============================================================

main() {
    # The library is sourced inside validate_environment(),
    # so the header banner uses plain text until then.
    printf '\n[NOTE] HETFS AGS v%s Installation\n' "$AGS_VERSION"

    validate_environment || return 1
    validate_packages || return 1

    install_ags_dependencies || return 1
    validate_build_tools || return 1

    create_build_environment || return 1
    fetch_ags_source || return 1

    install_node_dependencies || return 1
    build_ags || return 1
    install_ags || return 1
    verify_ags_installation || return 1

    printf '\n%s AGS v%s installation completed successfully.\n' \
        "$OK" "$AGS_VERSION"

    return 0
}

# ============================================================
# Entrypoint
# ============================================================

main "$@"
