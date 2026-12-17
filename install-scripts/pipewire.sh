#!/usr/bin/env bash
#
# HETFS Arch-Hyprland Installer
# PipeWire audio configuration
#
# Repository:
# https://github.com/hetfs/Arch-hyprland
#
# Responsibility:
# - Install the official PipeWire audio packages.
# - Activate PipeWire user services and sockets.
# - Verify the requested audio services.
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
# - A working user systemd session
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

pipewire_packages=(
  pipewire
  wireplumber
  pipewire-audio
  pipewire-alsa
  pipewire-pulse
  sof-firmware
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
  printf '%s Bash 4.4 or newer is required.\n' \
    "${ERROR:-[ERROR]}" >&2
  exit 1
fi

if [[ ! -f /etc/arch-release ]]; then
  printf '%s This module supports Arch Linux only.\n' \
    "${ERROR:-[ERROR]}" >&2
  exit 1
fi

require_not_root || exit 1
require_command pacman || exit 1
require_command systemctl || exit 1

# ============================================================
# Package configuration validation
# ============================================================

validate_pipewire_packages() {
  local package
  local -A seen=()

  for package in "${pipewire_packages[@]}"; do
    if ! validate_package_name "$package"; then
      printf '%s Invalid PipeWire package configuration.\n' \
        "${ERROR:-[ERROR]}" >&2
      return 1
    fi

    if [[ -n "${seen[$package]:-}" ]]; then
      printf '%s Duplicate PipeWire package: %s\n' \
        "${ERROR:-[ERROR]}" "$package" >&2
      return 1
    fi

    seen["$package"]=1
  done

  return 0
}

validate_pipewire_packages || exit 1

# ============================================================
# Package installation
# ============================================================

printf '\n%s Installing PipeWire packages.\n' \
  "${NOTE:-[INFO]}"

package_success=0
package_failed=0

for package in "${pipewire_packages[@]}"; do
  printf '\n%s Processing package: %s\n' \
    "${NOTE:-[INFO]}" "$package"

  if install_package_pacman "$package"; then
    package_success=$((package_success + 1))
  else
    rc=$?

    package_failed=$((package_failed + 1))

    printf '%s Failed to install %s (exit status: %s).\n' \
      "${ERROR:-[ERROR]}" "$package" "$rc" >&2
  fi
done

printf '\n'
printf '%s PipeWire package installation summary:\n' \
  "${NOTE:-[INFO]}"
printf '  Successful: %s\n' "$package_success"
printf '  Failed:     %s\n' "$package_failed"

if (( package_failed > 0 )); then
  printf '%s Service activation skipped because package installation failed.\n' \
    "${ERROR:-[ERROR]}" >&2
  exit 1
fi

# ============================================================
# User systemd session validation
# ============================================================

printf '\n%s Checking the user systemd session.\n' \
  "${NOTE:-[INFO]}"

if ! systemctl --user show-environment >/dev/null 2>&1; then
  printf '%s No usable user systemd session is available.\n' \
    "${ERROR:-[ERROR]}" >&2

  printf '%s PipeWire packages were installed, but services were not activated.\n' \
    "${WARN:-[WARN]}" >&2

  exit 1
fi

# ============================================================
# Legacy PulseAudio handling
# ============================================================

# pipewire-pulse provides PulseAudio compatibility.
# The package manager handles package conflicts during installation.
#
# Do not blindly disable PulseAudio user units:
# - They may not exist.
# - They may already be disabled.
# - They may belong to a different audio configuration.
#
# Existing PulseAudio packages or conflicting units should be
# handled explicitly if package installation or activation fails.

# ============================================================
# PipeWire service activation
# ============================================================

printf '\n%s Activating PipeWire user services and sockets.\n' \
  "${NOTE:-[INFO]}"

if ! systemctl --user enable --now \
  pipewire.socket \
  pipewire-pulse.socket \
  wireplumber.service; then

  printf '%s Failed to enable or start PipeWire user services.\n' \
    "${ERROR:-[ERROR]}" >&2
  exit 1
fi

# ============================================================
# Service verification
# ============================================================

verify_user_unit() {
  local unit="$1"

  if ! systemctl --user is-active --quiet "$unit"; then
    printf '%s Required user unit is not active: %s\n' \
      "${ERROR:-[ERROR]}" "$unit" >&2
    return 1
  fi

  printf '%s Active: %s\n' "${OK:-[OK]}" "$unit"
  return 0
}

printf '\n%s Verifying PipeWire services.\n' \
  "${NOTE:-[INFO]}"

service_failed=0

# The PipeWire daemon is socket-activated.
# Enabling the socket should start pipewire.service.
for unit in \
  pipewire.socket \
  pipewire.service \
  pipewire-pulse.socket \
  wireplumber.service; do

  if ! verify_user_unit "$unit"; then
    service_failed=1
  fi
done

if (( service_failed != 0 )); then
  printf '%s PipeWire service verification failed.\n' \
    "${ERROR:-[ERROR]}" >&2
  exit 1
fi

# ============================================================
# Final summary
# ============================================================

printf '\n'
printf '%s\n' '============================================================'
printf '%s\n' 'PipeWire installation summary'
printf '%s\n' '============================================================'

printf 'Packages installed or verified: %s\n' "$package_success"
printf 'Package failures:               %s\n' "$package_failed"
printf 'Service verification failures:  %s\n' "$service_failed"

printf '\n%s PipeWire installation and service activation completed successfully.\n' \
  "${OK:-[OK]}"

exit 0
