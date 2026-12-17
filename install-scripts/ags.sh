
#!/usr/bin/env bash
#
# HETFS Arch-Hyprland Installer
# Aylur's GTK Shell v1.9.0
#
# Repository:
# https://github.com/hetfs/Arch-hyprland
#
# AGS source:
# https://github.com/LinuxBeginnings/ags_v1.9.0
#
# Responsibility:
# - Install AGS build dependencies.
# - Retrieve the pinned AGS v1.9.0 source.
# - Build AGS.
# - Install AGS under /usr/local.
# - Verify the installed executable.
#
# The parent installer owns:
# - Execution order
# - Logging and output capture
# - User interaction
# - System update policy
#
# Requirements:
# - Bash 4.4+
# - Arch Linux
# - Non-root execution
# - Global_functions.sh
#

set -Eeuo pipefail
IFS=$' \t\n'
umask 077

# ============================================================
# AGS Source Configuration
# ============================================================

AGS_REPOSITORY="https://github.com/LinuxBeginnings/ags_v1.9.0.git"
AGS_VERSION="1.9.0"

# Pin the source to a reviewed commit.
# Update this value deliberately when adopting a newer revision.
AGS_COMMIT="2b6f6c6b32c30c3be012e3a0081b644cda5c1581"

AGS_PREFIX="/usr/local"

# ============================================================
# Build Dependencies
# ============================================================

ags_packages=(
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

SCRIPT_DIR="$(
    cd -- "$(dirname -- "${BASH_SOURCE[0]}")" &&
        pwd -P
)"

GLOBAL_FUNCTIONS="$SCRIPT_DIR/Global_functions.sh"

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
            printf 'WARNING: Could not remove temporary build directory: %s\n' \
                "$BUILD_ROOT" >&2
        }
    fi

    return "$exit_status"
}

trap cleanup EXIT

# ============================================================
# Environment Validation
# ============================================================

validate_environment() {
    if (( BASH_VERSINFO[0] < 4 ||
          (BASH_VERSINFO[0] == 4 && BASH_VERSINFO[1] < 4) )); then
        printf 'ERROR: Bash 4.4 or newer is required.\n' >&2
        return 1
    fi

    if [[ ! -f /etc/arch-release ]]; then
        printf 'ERROR: This installer supports Arch Linux only.\n' >&2
        return 1
    fi

    if [[ ! -f "$GLOBAL_FUNCTIONS" ||
          -L "$GLOBAL_FUNCTIONS" ||
          ! -r "$GLOBAL_FUNCTIONS" ]]; then
        printf 'ERROR: Global_functions.sh is missing, unreadable, or a symlink.\n' >&2
        return 1
    fi

    if ! source "$GLOBAL_FUNCTIONS"; then
        printf 'ERROR: Failed to load Global_functions.sh.\n' >&2
        return 1
    fi

    require_not_root || return 1

    require_command sudo || return 1
    require_command pacman || return 1

    if ! sudo -v; then
        printf 'ERROR: sudo authentication failed.\n' >&2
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
            printf 'ERROR: Invalid AGS dependency: %s\n' \
                "$package" >&2
            return 1
        fi

        if [[ -n "${seen_packages[$package]:-}" ]]; then
            printf 'ERROR: Duplicate AGS dependency: %s\n' \
                "$package" >&2
            return 1
        fi

        seen_packages["$package"]=1
    done

    return 0
}

# ============================================================
# Dependency Installation
# ============================================================

install_ags_dependencies() {
    local package
    local -a failed_packages=()

    printf '\n%s Installing AGS v%s build dependencies...\n' \
        "${NOTE:-INFO:}" "$AGS_VERSION"

    for package in "${ags_packages[@]}"; do
        printf '\n%s Installing %s...\n' \
            "${INFO:-INFO:}" "$package"

        if ! install_package "$package"; then
            printf '%s Failed to install dependency: %s\n' \
                "${ERROR:-ERROR:}" "$package" >&2

            failed_packages+=("$package")
        fi
    done

    if (( ${#failed_packages[@]} > 0 )); then
        printf '\n%s AGS dependency installation failed.\n' \
            "${ERROR:-ERROR:}" >&2

        printf '\nFailed dependencies:\n' >&2

        for package in "${failed_packages[@]}"; do
            printf '  - %s\n' "$package" >&2
        done

        return 1
    fi

    printf '\n%s All AGS build dependencies are installed.\n' \
        "${OK:-SUCCESS:}"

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
        printf 'ERROR: Could not create temporary build directory.\n' >&2
        return 1
    }

    SOURCE_DIR="$BUILD_ROOT/source"
    BUILD_DIR="$BUILD_ROOT/build"

    printf '%s Temporary build directory: %s\n' \
        "${INFO:-INFO:}" "$BUILD_ROOT"

    return 0
}

# ============================================================
# Source Retrieval
# ============================================================

fetch_ags_source() {
    local actual_commit
    local actual_version

    printf '\n%s Retrieving AGS v%s source...\n' \
        "${NOTE:-INFO:}" "$AGS_VERSION"

    if ! git init --quiet "$SOURCE_DIR"; then
        printf '%s Failed to initialize the AGS source directory.\n' \
            "${ERROR:-ERROR:}" >&2
        return 1
    fi

    if ! git -C "$SOURCE_DIR" remote add origin "$AGS_REPOSITORY"; then
        printf '%s Failed to configure the AGS Git remote.\n' \
            "${ERROR:-ERROR:}" >&2
        return 1
    fi

    if ! git -C "$SOURCE_DIR" fetch \
        --quiet \
        --depth=1 \
        origin \
        "$AGS_COMMIT"; then
        printf '%s Failed to fetch the pinned AGS source commit.\n' \
            "${ERROR:-ERROR:}" >&2
        return 1
    fi

    if ! git -C "$SOURCE_DIR" checkout \
        --quiet \
        --detach \
        FETCH_HEAD; then
        printf '%s Failed to check out the AGS source commit.\n' \
            "${ERROR:-ERROR:}" >&2
        return 1
    fi

    actual_commit="$(
        git -C "$SOURCE_DIR" rev-parse HEAD
    )" || {
        printf '%s Could not verify the AGS source revision.\n' \
            "${ERROR:-ERROR:}" >&2
        return 1
    }

    if [[ "$actual_commit" != "$AGS_COMMIT" ]]; then
        printf '%s AGS source commit verification failed.\n' \
            "${ERROR:-ERROR:}" >&2
        printf 'Expected: %s\nActual:   %s\n' \
            "$AGS_COMMIT" "$actual_commit" >&2
        return 1
    fi

    if [[ ! -f "$SOURCE_DIR/version" ||
          ! -r "$SOURCE_DIR/version" ]]; then
        printf '%s AGS version file is missing or unreadable.\n' \
            "${ERROR:-ERROR:}" >&2
        return 1
    fi

    actual_version="$(<"$SOURCE_DIR/version")"

    if [[ "$actual_version" != "$AGS_VERSION" ]]; then
        printf '%s Unexpected AGS source version.\n' \
            "${ERROR:-ERROR:}" >&2
        printf 'Expected: %s\nActual:   %s\n' \
            "$AGS_VERSION" "$actual_version" >&2
        return 1
    fi

    if [[ ! -f "$SOURCE_DIR/package-lock.json" ]]; then
        printf '%s AGS package-lock.json is missing.\n' \
            "${ERROR:-ERROR:}" >&2
        return 1
    fi

    if [[ ! -f "$SOURCE_DIR/meson.build" ]]; then
        printf '%s AGS meson.build is missing.\n' \
            "${ERROR:-ERROR:}" >&2
        return 1
    fi

    printf '%s Retrieved and verified AGS v%s.\n' \
        "${OK:-SUCCESS:}" "$AGS_VERSION"

    printf '%s Source commit: %s\n' \
        "${INFO:-INFO:}" "$actual_commit"

    return 0
}

# ============================================================
# JavaScript Dependency Installation
# ============================================================

install_node_dependencies() {
    printf '\n%s Installing locked Node.js dependencies...\n' \
        "${NOTE:-INFO:}"

    if ! (
        cd -- "$SOURCE_DIR"
        npm ci --no-audit --no-fund
    ); then
        printf '%s npm dependency installation failed.\n' \
            "${ERROR:-ERROR:}" >&2
        return 1
    fi

    printf '%s Node.js dependencies installed successfully.\n' \
        "${OK:-SUCCESS:}"

    return 0
}

# ============================================================
# AGS Build
# ============================================================

build_ags() {
    printf '\n%s Configuring AGS with Meson...\n' \
        "${NOTE:-INFO:}"

    if ! meson setup \
        "$BUILD_DIR" \
        "$SOURCE_DIR" \
        "--prefix=$AGS_PREFIX"; then
        printf '%s Meson configuration failed.\n' \
            "${ERROR:-ERROR:}" >&2
        return 1
    fi

    printf '\n%s Compiling AGS...\n' \
        "${NOTE:-INFO:}"

    if ! meson compile -C "$BUILD_DIR"; then
        printf '%s AGS compilation failed.\n' \
            "${ERROR:-ERROR:}" >&2
        return 1
    fi

    printf '%s AGS compilation completed successfully.\n' \
        "${OK:-SUCCESS:}"

    return 0
}

# ============================================================
# AGS Installation
# ============================================================

install_ags() {
    printf '\n%s Installing AGS under %s...\n' \
        "${NOTE:-INFO:}" "$AGS_PREFIX"

    if ! sudo meson install -C "$BUILD_DIR"; then
        printf '%s AGS installation failed.\n' \
            "${ERROR:-ERROR:}" >&2
        return 1
    fi

    printf '%s AGS installation command completed.\n' \
        "${OK:-SUCCESS:}"

    return 0
}

# ============================================================
# Installation Verification
# ============================================================

verify_ags_installation() {
    local installed_binary="$AGS_PREFIX/bin/ags"

    printf '\n%s Verifying AGS installation...\n' \
        "${NOTE:-INFO:}"

    if [[ ! -x "$installed_binary" ]]; then
        printf '%s AGS executable was not found at the expected path:\n' \
            "${ERROR:-ERROR:}" >&2
        printf '  %s\n' "$installed_binary" >&2
        return 1
    fi

    if ! pacman -Qo "$installed_binary" >/dev/null 2>&1; then
        printf '%s AGS executable is not owned by a pacman package.\n' \
            "${INFO:-INFO:}"
    fi

    printf '%s AGS executable is installed and executable:\n' \
        "${OK:-SUCCESS:}"
    printf '  %s\n' "$installed_binary"

    printf '\n%s Installed AGS version: %s\n' \
        "${OK:-SUCCESS:}" "$AGS_VERSION"

    return 0
}

# ============================================================
# Main
# ============================================================

main() {
    printf '\n%s HETFS AGS v%s Installation\n' \
        "${NOTE:-INFO:}" "$AGS_VERSION"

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
        "${OK:-SUCCESS:}" "$AGS_VERSION"

    return 0
}

main "$@"
