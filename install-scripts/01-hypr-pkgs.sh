#!/usr/bin/env bash
#
# HETFS Arch-Hyprland Installer
# Hyprland package collections
#
# Repository:
#   https://github.com/hetfs/Arch-hyprland
#
# Responsibility:
#   - Define Hyprland package collections.
#   - Remove explicitly configured conflicting packages.
#   - Install required and optional package collections.
#   - Report per-package operation failures.
#
# The parent installer owns:
#   - Execution order and orchestration.
#   - Logging and output capture.
#   - AUR helper selection.
#   - Full system update policy.
#   - Final installation summary.
#
# Requirements:
#   - Bash 4.4+
#   - Arch Linux
#   - Global_functions.sh alongside this script
#   - pacman, sudo, grep, dirname
#   - A supported AUR helper (yay or paru), or HETFS_AUR_HELPER
#
# Contract:
#   - Never runs pacman -Syu or pacman -Sy.
#   - Never creates or manages log files.
#   - Never changes the caller's working directory.
#   - Never executes package operations as root.
#   - Never overrides the caller's umask; the parent installer
#     owns file-permission policy, including permissions of
#     files created during AUR builds.
#   - Progress output is always printed, including when stdout
#     is a pipe (the parent installer captures output via
#     `bash script 2>&1 | tee -a "$LOG"`).
#
# AUR helper note:
#   The library's aur_helper_cmd() resolves HETFS_AUR_HELPER or
#   falls back to an installed helper on every install_package
#   call. This module only validates that a helper is available
#   before starting the collection loop; it does not cache the
#   name.
#
# Package provenance note:
#   install_package() invokes the selected AUR helper. Both yay
#   and paru resolve official-repository packages as well as
#   AUR packages with -S. This module does not guarantee that
#   any installed package originates from the AUR. Official
#   repository installation is available through the library's
#   install_package_pacman() for callers that require strict
#   provenance.
#
# Dry-run note:
#   This module does not implement a dry-run path. The parent
#   installer must not invoke it in dry-run mode. Do not add a
#   silent skip based on an environment variable; keep dry-run
#   decisions at the caller.
#

set -Eeuo pipefail

IFS=$' \t\n'

# ============================================================
# Early runtime validation
# ============================================================

# Check Bash version first. On older shells, exit before the
# library is sourced so the diagnostic is unambiguous.
if (( BASH_VERSINFO[0] < 4 ||
      (BASH_VERSINFO[0] == 4 && BASH_VERSINFO[1] < 4) )); then
    printf '[ERROR] Bash 4.4 or newer is required.\n' >&2
    exit 1
fi

if (( EUID == 0 )); then
    printf '[ERROR] Do not run this script as root.\n' >&2
    printf 'Run it using your regular user account.\n' >&2
    exit 1
fi

# dirname is used to resolve SCRIPT_DIR before the shared
# library is sourced. grep is used by the platform validation
# below; without it, the /etc/os-release fallback would fail
# with a misleading "requires Arch Linux" message. Both must
# be checked with command -v here because library helpers are
# not yet available.
for early_command in dirname grep; do
    if ! command -v "$early_command" >/dev/null 2>&1; then
        printf '[ERROR] Required command not found: %s\n' \
            "$early_command" >&2
        exit 1
    fi
done

# ============================================================
# Package definitions
# ============================================================

# Additional user-selected packages.
Extra=(
    # Add additional packages here.
)

# Required Hyprland desktop packages.
hypr_package=(
    bc
    cliphist
    curl
    grim
    gvfs
    gvfs-mtp
    hyprpolkitagent
    imagemagick
    inxi
    jq
    kvantum
    libspng
    neovim
    network-manager-applet
    pamixer
    pavucontrol
    playerctl
    python-requests
    python-pyquery
    qt5ct
    qt6ct
    qt6-svg
    rofi-wayland
    slurp
    swappy
    swaync
    swww
    unzip
    wallust
    waybar
    wezterm
    wget
    wl-clipboard
    wlogout
    xdg-user-dirs
    xdg-utils
    yad
)

# Optional desktop utilities.
hypr_package_2=(
    brightnessctl
    bottom
    cava
    loupe
    fastfetch
    gnome-system-monitor
    mousepad
    mpv
    mpv-mpris
    nvtop
    nwg-look
    nwg-displays
    pacman-contrib
    qalculate-gtk
    yt-dlp
)

# Packages explicitly removed because they conflict with the
# selected Hyprland desktop configuration.
uninstall=(
    aylurs-gtk-shell
    dunst
    cachyos-hyprland-settings
    mako
    rofi
    wallust-git
    rofi-lbonn-wayland
    rofi-lbonn-wayland-git
)

# ============================================================
# Path resolution
# ============================================================

readonly SCRIPT_DIR="$(
    cd -- "$(dirname -- "${BASH_SOURCE[0]}")" &&
        pwd -P
)"

readonly GLOBAL_FUNCTIONS="${SCRIPT_DIR}/Global_functions.sh"

if [[ -L "$GLOBAL_FUNCTIONS" ||
      ! -f "$GLOBAL_FUNCTIONS" ||
      ! -r "$GLOBAL_FUNCTIONS" ]]; then
    printf '[ERROR] Global_functions.sh is missing, unreadable, or a symbolic link.\n' >&2
    exit 1
fi

# ============================================================
# Shared library
# ============================================================

# shellcheck source=Global_functions.sh
if ! source "$GLOBAL_FUNCTIONS"; then
    printf '[ERROR] Failed to load Global_functions.sh.\n' >&2
    exit 1
fi

# ============================================================
# Platform validation
# ============================================================

# /etc/arch-release is the primary signal. The /etc/os-release
# fallback handles environments where the release marker file
# is absent but the distribution identity is still clear.
# grep is guaranteed present by early runtime validation.
if [[ ! -f /etc/arch-release ]]; then
    if [[ ! -r /etc/os-release ]] ||
       ! grep -Eq '^ID="?arch"?$' /etc/os-release; then
        printf '%s This module supports Arch Linux only.\n' \
            "$ERROR" >&2
        exit 1
    fi
fi

# ============================================================
# Dependency validation
# ============================================================

require_not_root || exit 1
require_command pacman || exit 1
require_command sudo || exit 1

# Validate that a supported AUR helper is available. The
# library re-resolves the helper on every install_package
# call; this check only fails early if none is available.
if ! aur_helper_cmd >/dev/null; then
    exit 1
fi

# Verify sudo access upfront. This is defensive for standalone
# invocation and refreshes the credential timestamp when the
# parent installer has not done so recently.
if ! sudo -v; then
    printf '%s Could not authenticate with sudo.\n' \
        "$ERROR" >&2
    exit 1
fi

# ============================================================
# Package-list validation
# ============================================================

validate_package_list() {
    local collection="$1"
    shift

    local package
    local -A seen=()

    for package in "$@"; do
        # Match the library's validate_package_name pattern so
        # early validation agrees with per-call validation.
        if [[ ! "$package" =~ ^[A-Za-z0-9][A-Za-z0-9@._+-]*$ ]]; then
            printf '%s Invalid package name in %s: %s\n' \
                "$ERROR" "$collection" "$package" >&2
            return 1
        fi

        if [[ -n "${seen[$package]:-}" ]]; then
            printf '%s Duplicate package in %s: %s\n' \
                "$ERROR" "$collection" "$package" >&2
            return 1
        fi

        seen["$package"]=1
    done

    return 0
}

if ! validate_package_list \
    "removal collection" \
    "${uninstall[@]}"; then
    exit 1
fi

if ! validate_package_list \
    "installation collections" \
    "${hypr_package[@]}" \
    "${hypr_package_2[@]}" \
    "${Extra[@]}"; then
    exit 1
fi

# ============================================================
# Cross-collection validation
# ============================================================

validate_package_conflicts() {
    local package
    local -A installation_packages=()

    for package in \
        "${hypr_package[@]}" \
        "${hypr_package_2[@]}" \
        "${Extra[@]}"; do
        installation_packages["$package"]=1
    done

    for package in "${uninstall[@]}"; do
        if [[ -n "${installation_packages[$package]:-}" ]]; then
            printf '%s Package is configured for both removal and installation: %s\n' \
                "$ERROR" "$package" >&2
            return 1
        fi
    done

    return 0
}

validate_package_conflicts || exit 1

# ============================================================
# Package operation tracking
# ============================================================

overall_failed=0

removal_completed=0
removal_failed=0

installation_completed=0
installation_failed=0

# ============================================================
# Package removal
# ============================================================

# The library's uninstall_package() prints its own per-package
# progress and completion messages. This function only adds
# counters and failure reporting.
remove_package_collection() {
    local package
    local rc

    for package in "$@"; do
        printf '\n'

        if uninstall_package "$package"; then
            removal_completed=$((removal_completed + 1))
        else
            rc=$?

            removal_failed=$((removal_failed + 1))
            overall_failed=1

            printf '%s Failed to remove %s (exit status: %s).\n' \
                "$ERROR" "$package" "$rc" >&2
        fi
    done
}

printf '\n%s Removing configured conflicting packages.\n' "$NOTE"
remove_package_collection "${uninstall[@]}"

# ============================================================
# Package installation
# ============================================================

# The library's install_package() prints its own per-package
# progress and completion messages. This function only adds
# collection headings, counters, and failure reporting.
install_package_collection() {
    local collection_name="$1"
    shift

    local package
    local rc

    printf '\n%s Installing package collection: %s\n' \
        "$NOTE" "$collection_name"

    for package in "$@"; do
        printf '\n'

        if install_package "$package"; then
            installation_completed=$((installation_completed + 1))
        else
            rc=$?

            installation_failed=$((installation_failed + 1))
            overall_failed=1

            printf '%s Failed to install %s (exit status: %s).\n' \
                "$ERROR" "$package" "$rc" >&2
        fi
    done
}

install_package_collection \
    "Required Hyprland packages" \
    "${hypr_package[@]}"

install_package_collection \
    "Optional desktop utilities" \
    "${hypr_package_2[@]}"

install_package_collection \
    "Additional user packages" \
    "${Extra[@]}"

# ============================================================
# Installation summary
# ============================================================

printf '\n'
printf '%s\n' '============================================================'
printf '%s\n' 'Hyprland package installation summary'
printf '%s\n' '============================================================'

printf 'Package removals completed: %s\n' "$removal_completed"
printf 'Package removal failures:   %s\n' "$removal_failed"

printf '\n'

printf 'Package installations completed: %s\n' "$installation_completed"
printf 'Package installation failures:   %s\n' "$installation_failed"

printf '\n'

if (( overall_failed != 0 )); then
    printf '%s Some package operations failed.\n' \
        "$ERROR" >&2
    exit 1
fi

printf '%s All configured package operations completed successfully.\n' \
    "$OK"

exit 0
