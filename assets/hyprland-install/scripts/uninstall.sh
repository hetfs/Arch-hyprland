#!/usr/bin/env bash
#
# HETFS Arch-Hyprland
# Hyprland package uninstaller
#
# Minimum Bash: 4.4
#
# Responsibilities:
#   - Detect installed Hyprland packages.
#   - Display the removal plan.
#   - Remove packages in one pacman transaction.
#   - Preserve normal pacman dependency checks.
#   - Verify the resulting package state.
#
# Usage:
#   ./uninstall.sh
#   ./uninstall.sh --dry-run
#   ./uninstall.sh --yes
#   ./uninstall.sh --non-interactive --yes
#
# Exit codes:
#   0  Success
#   1  Removal or environment failure
#   2  Invalid usage

set -Eeuo pipefail

readonly SCRIPT_NAME="${0##*/}"
readonly MIN_BASH_MAJOR=4
readonly MIN_BASH_MINOR=4

readonly -a PACKAGES=(
  aquamarine
  aquamarine-git
  hyprutils
  hyprutils-git
  hyprcursor
  hyprcursor-git
  hyprwayland-scanner
  hyprwayland-scanner-git
  hyprgraphics
  hyprgraphics-git
  hyprlang
  hyprlang-git
  hyprland-protocols
  hyprland-protocols-git
  hyprland-qt-support
  hyprland-qt-support-git
  hyprland-qtutils
  hyprland-qtutils-git
  hyprland
  hyprland-git
  hyprlock
  hyprlock-git
  hypridle
  hypridle-git
  xdg-desktop-portal-hyprland
  xdg-desktop-portal-hyprland-git
  hyprpolkitagent
  hyprpolkitagent-git
)

DRY_RUN=0
ASSUME_YES=0
NONINTERACTIVE=0

COLOR_RESET=""
COLOR_GREEN=""
COLOR_RED=""
COLOR_YELLOW=""
COLOR_BLUE=""
COLOR_CYAN=""

log() {
  local level="$1"
  shift

  local color=""

  case "$level" in
    OK)      color="$COLOR_GREEN" ;;
    ERROR)   color="$COLOR_RED" ;;
    WARN)    color="$COLOR_YELLOW" ;;
    INFO)    color="$COLOR_BLUE" ;;
    ACTION)  color="$COLOR_CYAN" ;;
    *)       color="" ;;
  esac

  printf '%b[%s]%b %s\n' \
    "$color" "$level" "$COLOR_RESET" "$*"
}

initialize_colors() {
  [[ -t 1 ]] || return 0
  [[ -n "${TERM:-}" && "$TERM" != "dumb" ]] || return 0
  command -v tput >/dev/null 2>&1 || return 0

  local reset green red yellow blue cyan

  reset=$(tput sgr0 2>/dev/null) || return 0
  green=$(tput setaf 2 2>/dev/null) || return 0
  red=$(tput setaf 1 2>/dev/null) || return 0
  yellow=$(tput setaf 3 2>/dev/null) || return 0
  blue=$(tput setaf 4 2>/dev/null) || return 0
  cyan=$(tput setaf 6 2>/dev/null) || return 0

  COLOR_RESET="$reset"
  COLOR_GREEN="$green"
  COLOR_RED="$red"
  COLOR_YELLOW="$yellow"
  COLOR_BLUE="$blue"
  COLOR_CYAN="$cyan"
}

usage() {
  cat <<EOF
Usage:
  $SCRIPT_NAME [OPTIONS]

Remove installed Hyprland packages, including their -git variants.

Options:
  -n, --dry-run          Display the removal plan without changing anything.
  -y, --yes              Skip the confirmation prompt.
      --non-interactive  Require --yes and never prompt.
  -h, --help             Display this help message.

Examples:
  $SCRIPT_NAME
  $SCRIPT_NAME --dry-run
  $SCRIPT_NAME --yes
  $SCRIPT_NAME --non-interactive --yes

Exit codes:
  0  Success
  1  Removal or environment failure
  2  Invalid usage
EOF
}

error() {
  log ERROR "$*"
}

parse_arguments() {
  while (($# > 0)); do
    case "$1" in
      -n|--dry-run)
        DRY_RUN=1
        ;;
      -y|--yes)
        ASSUME_YES=1
        ;;
      --non-interactive)
        NONINTERACTIVE=1
        ;;
      -h|--help)
        usage
        exit 0
        ;;
      *)
        error "Unknown option: $1"
        usage >&2
        exit 2
        ;;
    esac

    shift
  done

  if ((NONINTERACTIVE == 1 && ASSUME_YES == 0 && DRY_RUN == 0)); then
    error "--non-interactive requires --yes."
    return 2
  fi
}

validate_environment() {
  if ((BASH_VERSINFO[0] < MIN_BASH_MAJOR)) ||
     ((BASH_VERSINFO[0] == MIN_BASH_MAJOR &&
       BASH_VERSINFO[1] < MIN_BASH_MINOR)); then
    error "Bash ${MIN_BASH_MAJOR}.${MIN_BASH_MINOR} or newer is required."
    return 1
  fi

  if [[ ! -f /etc/arch-release ]]; then
    error "This script is intended for Arch Linux."
    return 1
  fi

  if ! command -v pacman >/dev/null 2>&1; then
    error "pacman is not installed or unavailable."
    return 1
  fi

  if ((EUID != 0)) && ! command -v sudo >/dev/null 2>&1; then
    error "sudo is required when running as a regular user."
    return 1
  fi

  return 0
}

get_installed_packages() {
  local package

  INSTALLED_PACKAGES=()

  for package in "${PACKAGES[@]}"; do
    if pacman -Q "$package" >/dev/null 2>&1; then
      INSTALLED_PACKAGES+=("$package")
    fi
  done
}

confirm_removal() {
  if ((ASSUME_YES == 1)); then
    return 0
  fi

  if ((NONINTERACTIVE == 1)) || [[ ! -t 0 ]]; then
    error "Confirmation is required. Use --yes to approve removal."
    return 1
  fi

  printf '\n'
  printf 'Remove the packages listed above? [y/N]: '

  local answer
  IFS= read -r answer || answer=""

  case "$answer" in
    y|Y|yes|YES|Yes)
      return 0
      ;;
    *)
      log WARN "Package removal cancelled."
      return 1
      ;;
  esac
}

prepare_privileges() {
  if ((EUID == 0)); then
    return 0
  fi

  log INFO "Requesting administrative privileges..."

  if ! sudo -v; then
    error "Could not obtain administrative privileges."
    return 1
  fi
}

remove_packages() {
  local -a pacman_command=()
  local package
  local failed=0

  if ((EUID == 0)); then
    pacman_command=(pacman)
  else
    pacman_command=(sudo pacman)
  fi

  log ACTION "Removing installed Hyprland packages..."

  # Do not use -dd. Pacman must retain normal dependency checks.
  if ! "${pacman_command[@]}" -Rns --noconfirm \
    "${INSTALLED_PACKAGES[@]}"; then
    error "Pacman reported a package removal failure."
    failed=1
  fi

  log INFO "Verifying package removal..."

  for package in "${INSTALLED_PACKAGES[@]}"; do
    if pacman -Q "$package" >/dev/null 2>&1; then
      log ERROR "$package is still installed."
      failed=1
    else
      log OK "$package is no longer installed."
    fi
  done

  if ((failed != 0)); then
    error "Package removal did not complete successfully."
    return 1
  fi

  log OK "All selected Hyprland packages were removed successfully."
  return 0
}

main() {
  initialize_colors

  parse_arguments "$@" || return $?

  validate_environment || return 1

  get_installed_packages

  printf '\n'
  log INFO "Hyprland package removal"
  printf '\n'

  if ((${#INSTALLED_PACKAGES[@]} == 0)); then
    log OK "No listed Hyprland packages are installed."
    return 0
  fi

  log ACTION "Packages selected for removal:"

  local package

  for package in "${INSTALLED_PACKAGES[@]}"; do
    printf '  - %s\n' "$package"
  done

  printf '\n'
  log INFO "Removal uses pacman -Rns with normal dependency checks."

  if ((DRY_RUN == 1)); then
    log OK "Dry run complete. No packages were removed."
    return 0
  fi

  if ! confirm_removal; then
    return 1
  fi

  prepare_privileges || return 1

  remove_packages
}

main "$@"
