#!/usr/bin/env bash
#
# HETFS Arch-Hyprland Installer
# Hyprland package installation
#
# Responsibility:
# - Install the Hyprland compositor.
# - Install Hyprland ecosystem packages.
# - Verify package installation.
#
# The parent installer owns:
# - Execution order
# - Logging
# - User interaction
# - AUR helper selection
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
# Package Definitions
# ============================================================

hypr=(
  hyprland
)

hypr_eco=(
  hypridle
  hyprlock
)

# ============================================================
# Script Paths
# ============================================================

SCRIPT_DIR="$(
  cd -- "$(dirname -- "${BASH_SOURCE[0]}")" &&
    pwd -P
)"

GLOBAL_FUNCTIONS="$SCRIPT_DIR/Global_functions.sh"

# ============================================================
# Shared Functions
# ============================================================

if [[ ! -f "$GLOBAL_FUNCTIONS" ||
      -L "$GLOBAL_FUNCTIONS" ||
      ! -r "$GLOBAL_FUNCTIONS" ]]; then
  printf 'ERROR: Global_functions.sh is missing, unreadable, or a symlink.\n' >&2
  exit 1
fi

if ! source "$GLOBAL_FUNCTIONS"; then
  printf 'ERROR: Failed to load Global_functions.sh.\n' >&2
  exit 1
fi

# ============================================================
# Environment Validation
# ============================================================

if (( BASH_VERSINFO[0] < 4 ||
      (BASH_VERSINFO[0] == 4 && BASH_VERSINFO[1] < 4) )); then
  printf 'ERROR: Bash 4.4 or newer is required.\n' >&2
  exit 1
fi

if [[ ! -f /etc/arch-release ]]; then
  printf '%s This installer supports Arch Linux only.\n' \
    "${ERROR:-ERROR:}" >&2
  exit 1
fi

if ! require_not_root; then
  exit 1
fi

if ! require_command pacman; then
  exit 1
fi

# ============================================================
# Package List Validation
# ============================================================

declare -A seen_packages=()
declare -a all_packages=()
declare -a failed_packages=()

all_packages+=("${hypr[@]}")
all_packages+=("${hypr_eco[@]}")

if (( ${#all_packages[@]} == 0 )); then
  printf '%s No Hyprland packages were defined.\n' \
    "${ERROR:-ERROR:}" >&2
  exit 1
fi

for package in "${all_packages[@]}"; do
  if ! validate_package_name "$package"; then
    printf '%s Invalid package name: %s\n' \
      "${ERROR:-ERROR:}" "$package" >&2
    exit 1
  fi

  if [[ -n "${seen_packages[$package]:-}" ]]; then
    printf '%s Duplicate package entry: %s\n' \
      "${ERROR:-ERROR:}" "$package" >&2
    exit 1
  fi

  seen_packages["$package"]=1
done

# ============================================================
# Package Installation
# ============================================================

install_package_list() {
  local package

  for package in "$@"; do
    printf '\n%s Installing %s...\n' \
      "${NOTE:-INFO:}" "$package"

    if ! install_package "$package"; then
      printf '%s Installation failed: %s\n' \
        "${ERROR:-ERROR:}" "$package" >&2

      failed_packages+=("$package")
    fi
  done

  return 0
}

printf '\n%s Installing Hyprland compositor...\n' \
  "${NOTE:-INFO:}"

install_package_list "${hypr[@]}"

printf '\n%s Installing Hyprland ecosystem packages...\n' \
  "${NOTE:-INFO:}"

install_package_list "${hypr_eco[@]}"

# ============================================================
# Installation Verification
# ============================================================

printf '\n%s Verifying Hyprland packages...\n' \
  "${NOTE:-INFO:}"

for package in "${all_packages[@]}"; do
  if ! is_package_installed "$package"; then
    printf '%s Package verification failed: %s\n' \
      "${ERROR:-ERROR:}" "$package" >&2

    already_failed=false

    for failed_package in "${failed_packages[@]}"; do
      if [[ "$failed_package" == "$package" ]]; then
        already_failed=true
        break
      fi
    done

    if [[ "$already_failed" == false ]]; then
      failed_packages+=("$package")
    fi
  fi
done

# ============================================================
# Final Report
# ============================================================

if (( ${#failed_packages[@]} > 0 )); then
  printf '\n%s Hyprland installation completed with failures.\n' \
    "${ERROR:-ERROR:}" >&2

  printf '\nFailed or unverified packages:\n' >&2

  for package in "${failed_packages[@]}"; do
    printf '  - %s\n' "$package" >&2
  done

  exit 1
fi

printf '\n%s All %d Hyprland packages are installed and verified.\n' \
  "${OK:-SUCCESS:}" "${#all_packages[@]}"

exit 0
