#!/usr/bin/env bash
#
# HETFS Arch-Hyprland Installer
# Hyprland package collections
#
# Repository:
# https://github.com/hetfs/Arch-hyprland
#
# Responsibility:
# - Define Hyprland package collections.
# - Remove explicitly configured conflicting packages.
# - Install required and optional package collections.
# - Report individual operation failures.
#
# The parent installer owns:
# - Execution order and orchestration.
# - Logging and output capture.
# - AUR helper selection.
# - Full system update policy.
# - Final installation summary.
#
# Requirements:
# - Bash 4.4+
# - Arch Linux
# - Global_functions.sh
# - Selected AUR helper
#
# Important:
# - Never run pacman -Syu or pacman -Sy here.
# - Never create or manage log files here.
# - Never change the caller's working directory.
# - Never execute package operations as root.
#

set -Eeuo pipefail

IFS=$' \t\n'
umask 077

# ============================================================
# Package definitions
# ============================================================

# Additional user-selected packages.
Extra=(
  # Add additional packages here.
)

# Required Hyprland desktop packages.
hypr_package=(
  # aylurs-gtk-shell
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

# Packages explicitly removed because they conflict with
# the selected Hyprland desktop configuration.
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

SCRIPT_DIR="$(
  cd -- "$(dirname -- "${BASH_SOURCE[0]}")" &&
    pwd -P
)"

GLOBAL_FUNCTIONS="${SCRIPT_DIR}/Global_functions.sh"

if [[ -L "$GLOBAL_FUNCTIONS" ||
      ! -f "$GLOBAL_FUNCTIONS" ||
      ! -r "$GLOBAL_FUNCTIONS" ]]; then
  printf '[ERROR] Global_functions.sh is missing, unreadable, or a symbolic link.\n' >&2
  exit 1
fi

# ============================================================
# Shared functions
# ============================================================

# shellcheck source=Global_functions.sh
if ! source "$GLOBAL_FUNCTIONS"; then
  printf '[ERROR] Failed to load Global_functions.sh.\n' >&2
  exit 1
fi

# ============================================================
# Runtime validation
# ============================================================

if (( BASH_VERSINFO[0] < 4 ||
      (BASH_VERSINFO[0] == 4 && BASH_VERSINFO[1] < 4) )); then
  printf '%s Bash 4.4 or newer is required.\n' "${ERROR:-[ERROR]}" >&2
  exit 1
fi

if [[ ! -f /etc/arch-release ]]; then
  printf '%s This module supports Arch Linux only.\n' "${ERROR:-[ERROR]}" >&2
  exit 1
fi

require_not_root || exit 1
require_command pacman || exit 1

# Ensure the parent-selected AUR helper is available.
if ! AUR_HELPER="$(aur_helper_cmd)"; then
  printf '%s Unable to resolve the selected AUR helper.\n' \
    "${ERROR:-[ERROR]}" >&2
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
    if [[ ! "$package" =~ ^[[:alnum:]@._+-]+$ ]]; then
      printf '%s Invalid package name in %s: %s\n' \
        "${ERROR:-[ERROR]}" "$collection" "$package" >&2
      return 1
    fi

    if [[ -n "${seen[$package]:-}" ]]; then
      printf '%s Duplicate package in %s: %s\n' \
        "${ERROR:-[ERROR]}" "$collection" "$package" >&2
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
        "${ERROR:-[ERROR]}" "$package" >&2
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

printf '\n%s Removing configured conflicting packages.\n' \
  "${NOTE:-[INFO]}"

for package in "${uninstall[@]}"; do
  printf '\n%s Processing removal: %s\n' \
    "${NOTE:-[INFO]}" "$package"

  if uninstall_package "$package"; then
    removal_completed=$((removal_completed + 1))
  else
    rc=$?

    removal_failed=$((removal_failed + 1))
    overall_failed=1

    printf '%s Failed to remove %s (exit status: %s).\n' \
      "${ERROR:-[ERROR]}" "$package" "$rc" >&2
  fi
done

# ============================================================
# Package installation
# ============================================================

install_package_collection() {
  local collection_name="$1"
  shift

  local package
  local rc

  printf '\n%s Installing package collection: %s\n' \
    "${NOTE:-[INFO]}" "$collection_name"

  for package in "$@"; do
    printf '\n%s Processing package: %s\n' \
      "${NOTE:-[INFO]}" "$package"

    if install_package "$package"; then
      installation_completed=$((installation_completed + 1))
    else
      rc=$?

      installation_failed=$((installation_failed + 1))
      overall_failed=1

      printf '%s Failed to install %s (exit status: %s).\n' \
        "${ERROR:-[ERROR]}" "$package" "$rc" >&2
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
    "${ERROR:-[ERROR]}" >&2
  exit 1
fi

printf '%s All configured package operations completed successfully.\n' \
  "${OK:-[OK]}"

exit 0
