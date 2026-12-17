#!/usr/bin/env bash
#
# HETFS Arch-Hyprland Installer
# Catppuccin SDDM Theme
#
# Repository:
#   https://github.com/hetfs/Arch-hyprland
#
# Upstream:
#   https://github.com/catppuccin/sddm
#
# Requirements:
#   - Bash 4.4+
#   - Arch Linux
#   - Non-root execution
#   - sudo
#   - pacman
#   - curl
#   - jq
#   - unzip
#   - zipinfo
#   - systemd
#
# Responsibilities:
#   - Validate the installation environment.
#   - Download the pinned Catppuccin SDDM release.
#   - Validate the release asset.
#   - Install the selected Catppuccin theme.
#   - Configure SDDM to use the selected theme.
#   - Verify the installation.
#
# The parent installer owns:
#   - Logging and log-file management.
#   - Installation orchestration.
#   - Error reporting and execution sequencing.
#
# Safety:
#   - Does not run as root.
#   - Does not install packages.
#   - Does not overwrite an existing theme directory.
#   - Does not replace unrelated SDDM settings.
#   - Does not restart or enable SDDM.
#   - Uses temporary download and extraction directories.
#
# Usage:
#   bash install-scripts/sddm_theme.sh
#

set -Eeuo pipefail
IFS=$'\n\t'

# ============================================================
# Constants
# ============================================================

readonly SCRIPT_NAME="sddm_theme.sh"

readonly UPSTREAM_REPOSITORY="catppuccin/sddm"
readonly UPSTREAM_RELEASE="v1.1.2"

readonly THEME_FLAVOUR="mocha"
readonly THEME_ACCENT="mauve"

readonly THEME_NAME="catppuccin-${THEME_FLAVOUR}-${THEME_ACCENT}"

readonly RELEASE_API_URL="https://api.github.com/repos/${UPSTREAM_REPOSITORY}/releases/tags/${UPSTREAM_RELEASE}"

readonly THEME_DIRECTORY="/usr/share/sddm/themes/${THEME_NAME}"
readonly SDDM_CONFIG="/etc/sddm.conf"

readonly REQUIRED_PACKAGES=(
    qt6-svg
    qt6-declarative
    qt5-quickcontrols2
)

readonly REQUIRED_COMMANDS=(
    sudo
    pacman
    systemctl
    curl
    jq
    unzip
    zipinfo
    awk
    mktemp
    install
    readlink
)

TEMP_DIR=""

# ============================================================
# Logging
# ============================================================

log_info() {
    printf '[INFO] %s\n' "$*"
}

log_success() {
    printf '[SUCCESS] %s\n' "$*"
}

log_warning() {
    printf '[WARNING] %s\n' "$*" >&2
}

log_error() {
    printf '[ERROR] %s\n' "$*" >&2
}

die() {
    log_error "$*"
    exit 1
}

# ============================================================
# Error Handling
# ============================================================

cleanup() {
    local exit_code=$?

    if [[ -n "${TEMP_DIR}" && -d "${TEMP_DIR}" ]]; then
        rm -rf -- "${TEMP_DIR}"
    fi

    return "${exit_code}"
}

on_error() {
    local exit_code=$?
    local line_number="${1:-unknown}"

    log_error \
        "${SCRIPT_NAME} failed at line ${line_number} (exit code: ${exit_code})."

    return "${exit_code}"
}

trap cleanup EXIT
trap 'on_error "${LINENO}"' ERR

# ============================================================
# Environment Validation
# ============================================================

validate_environment() {
    log_info "Validating installation environment..."

    if (( BASH_VERSINFO[0] < 4 ||
          (BASH_VERSINFO[0] == 4 && BASH_VERSINFO[1] < 4) )); then
        die "Bash 4.4 or newer is required."
    fi

    if (( EUID == 0 )); then
        die "Do not run this script as root."
    fi

    if [[ ! -r /etc/os-release ]]; then
        die "Cannot identify the operating system."
    fi

    # shellcheck disable=SC1091
    source /etc/os-release

    if [[ "${ID:-}" != "arch" ]]; then
        die "Arch Linux is required. Detected: ${ID:-unknown}."
    fi

    local command_name

    for command_name in "${REQUIRED_COMMANDS[@]}"; do
        if ! command -v "${command_name}" >/dev/null 2>&1; then
            die "Required command not found: ${command_name}"
        fi
    done

    if ! systemctl cat sddm.service >/dev/null 2>&1; then
        die "SDDM is not installed. Run sddm.sh first."
    fi

    if ! sudo -v; then
        die "Unable to authenticate through sudo."
    fi

    log_success "Environment validated."
}

# ============================================================
# Dependency Verification
# ============================================================

verify_dependencies() {
    log_info "Checking Catppuccin theme dependencies..."

    local package

    for package in "${REQUIRED_PACKAGES[@]}"; do
        if ! pacman -Q "${package}" >/dev/null 2>&1; then
            die "Missing dependency: ${package}. Install it before continuing."
        fi
    done

    log_success "All theme dependencies are installed."
}

# ============================================================
# Temporary Workspace
# ============================================================

create_workspace() {
    log_info "Creating temporary workspace..."

    TEMP_DIR="$(mktemp -d "${TMPDIR:-/tmp}/hetfs-sddm-theme.XXXXXX")"

    chmod 0700 "${TEMP_DIR}"

    log_success "Temporary workspace created."
}

# ============================================================
# Release Metadata
# ============================================================

get_release_asset_url() {
    log_info "Retrieving Catppuccin release metadata..."

    local metadata_file="${TEMP_DIR}/release.json"
    local asset_url=""

    if ! curl \
        --fail \
        --silent \
        --show-error \
        --location \
        --retry 3 \
        --retry-delay 2 \
        --connect-timeout 15 \
        --max-time 120 \
        --header "Accept: application/vnd.github+json" \
        --header "X-GitHub-Api-Version: 2022-11-28" \
        "${RELEASE_API_URL}" \
        --output "${metadata_file}"; then

        die "Unable to retrieve Catppuccin release metadata."
    fi

    local actual_tag

    actual_tag="$(jq -er '.tag_name' "${metadata_file}")" ||
        die "Release metadata does not contain a valid tag."

    if [[ "${actual_tag}" != "${UPSTREAM_RELEASE}" ]]; then
        die "Unexpected release tag: ${actual_tag}"
    fi

    asset_url="$(
        jq -er \
            --arg theme "${THEME_NAME}" \
            '
            [
                .assets[]
                | select(
                    (.name | ascii_downcase)
                    | test("^" + $theme + "\\.zip$")
                )
            ]
            | if length == 1
              then .[0].browser_download_url
              else error("Expected exactly one theme ZIP asset")
              end
            ' \
            "${metadata_file}"
    )" || die "Unable to identify the Catppuccin theme release asset."

    case "${asset_url}" in
        "https://github.com/${UPSTREAM_REPOSITORY}/releases/download/"*)
            ;;
        *)
            die "Unexpected release asset URL."
            ;;
    esac

    printf '%s\n' "${asset_url}"
}

# ============================================================
# Theme Download
# ============================================================

download_theme() {
    log_info "Downloading ${THEME_NAME}..."

    local asset_url=""

    asset_url="$(get_release_asset_url)"

    local archive="${TEMP_DIR}/${THEME_NAME}.zip"

    if ! curl \
        --fail \
        --silent \
        --show-error \
        --location \
        --retry 3 \
        --retry-delay 2 \
        --connect-timeout 15 \
        --max-time 180 \
        "${asset_url}" \
        --output "${archive}"; then

        die "Failed to download the Catppuccin theme."
    fi

    if [[ ! -s "${archive}" ]]; then
        die "Downloaded theme archive is empty."
    fi

    if ! unzip -tq "${archive}" >/dev/null 2>&1; then
        die "Downloaded theme archive is invalid or corrupted."
    fi

    log_success "Theme archive downloaded and validated."
}

# ============================================================
# Archive Validation
# ============================================================

validate_archive() {
    log_info "Validating theme archive contents..."

    local archive="${TEMP_DIR}/${THEME_NAME}.zip"

    local entries="${TEMP_DIR}/archive-entries.txt"
    local permissions="${TEMP_DIR}/archive-permissions.txt"

    unzip -Z1 "${archive}" > "${entries}" ||
        die "Unable to inspect archive contents."

    if [[ ! -s "${entries}" ]]; then
        die "Theme archive contains no files."
    fi

    # Reject absolute paths, traversal and unexpected directories.
    if ! awk \
        -v theme="${THEME_NAME}" \
        '
        BEGIN {
            valid = 1
        }

        {
            path = $0

            if (
                path ~ /^\// ||
                path ~ /\\/ ||
                path ~ /(^|\/)\.\.($|\/)/ ||
                path ~ /(^|\/)\.($|\/)/
            ) {
                valid = 0
                next
            }

            if (
                path != theme "/" &&
                index(path, theme "/") != 1
            ) {
                valid = 0
            }
        }

        END {
            exit !valid
        }
        ' "${entries}"; then

        die "Theme archive contains unexpected or unsafe paths."
    fi

    # Reject symbolic links in the archive.
    zipinfo -l "${archive}" > "${permissions}" ||
        die "Unable to inspect archive permissions."

    if awk '$1 ~ /^l/ { found = 1 } END { exit !found }' \
        "${permissions}"; then

        die "Symbolic links are not permitted in the theme archive."
    fi

    # Require the expected SDDM theme files.
    if ! grep -Fxq "${THEME_NAME}/Main.qml" "${entries}"; then
        die "Theme archive does not contain Main.qml."
    fi

    if ! grep -Fxq "${THEME_NAME}/metadata.desktop" "${entries}"; then
        die "Theme archive does not contain metadata.desktop."
    fi

    log_success "Theme archive structure validated."
}

# ============================================================
# Theme Extraction
# ============================================================

extract_theme() {
    log_info "Extracting Catppuccin theme..."

    local archive="${TEMP_DIR}/${THEME_NAME}.zip"
    local extraction_dir="${TEMP_DIR}/extracted"

    mkdir -p -- "${extraction_dir}"

    if ! unzip -q "${archive}" -d "${extraction_dir}"; then
        die "Failed to extract the theme archive."
    fi

    local extracted_theme="${extraction_dir}/${THEME_NAME}"

    if [[ ! -d "${extracted_theme}" ]]; then
        die "Expected theme directory was not extracted."
    fi

    if [[ ! -f "${extracted_theme}/Main.qml" ||
          ! -f "${extracted_theme}/metadata.desktop" ]]; then
        die "Extracted theme is incomplete."
    fi

    printf '%s\n' "${extracted_theme}"
}

# ============================================================
# Theme Installation
# ============================================================

install_theme() {
    log_info "Installing ${THEME_NAME}..."

    local extracted_theme=""

    extracted_theme="$(extract_theme)"

    # Do not follow a pre-existing symlink.
    if sudo test -L "${THEME_DIRECTORY}"; then
        die "Theme destination is a symbolic link. Refusing installation."
    fi

    if sudo test -e "${THEME_DIRECTORY}"; then

        if ! sudo test -d "${THEME_DIRECTORY}"; then
            die "Theme destination exists but is not a directory."
        fi

        if ! sudo test -f "${THEME_DIRECTORY}/Main.qml" ||
           ! sudo test -f "${THEME_DIRECTORY}/metadata.desktop"; then
            die "Existing theme directory is incomplete. Refusing to overwrite it."
        fi

        log_warning "Theme already exists. Preserving the existing installation."

        return 0
    fi

    local staging_directory="/usr/share/sddm/themes/.${THEME_NAME}.hetfs-staging"

    if sudo test -e "${staging_directory}" ||
       sudo test -L "${staging_directory}"; then
        die "An unexpected staging directory already exists."
    fi

    if ! sudo install -d -m 0755 "${staging_directory}"; then
        die "Unable to create theme staging directory."
    fi

    if ! sudo cp -a \
        "${extracted_theme}/." \
        "${staging_directory}/"; then

        sudo rm -rf -- "${staging_directory}" || true

        die "Failed to copy theme files."
    fi

    if ! sudo test -f "${staging_directory}/Main.qml" ||
       ! sudo test -f "${staging_directory}/metadata.desktop"; then

        sudo rm -rf -- "${staging_directory}" || true

        die "Staged theme failed verification."
    fi

    if ! sudo mv -T -- "${staging_directory}" "${THEME_DIRECTORY}"; then
        sudo rm -rf -- "${staging_directory}" || true

        die "Unable to finalize theme installation."
    fi

    log_success "Catppuccin theme installed."
}

# ============================================================
# SDDM Configuration
# ============================================================

configure_sddm() {
    log_info "Configuring SDDM theme..."

    local config_file="${SDDM_CONFIG}"
    local config_source="${TEMP_DIR}/sddm.conf.source"
    local config_updated="${TEMP_DIR}/sddm.conf.updated"

    # Never follow or replace a configuration symlink.
    if sudo test -L "${config_file}"; then
        die "${config_file} is a symbolic link. Refusing to modify it."
    fi

    if sudo test -e "${config_file}"; then
        if ! sudo test -f "${config_file}"; then
            die "${config_file} is not a regular file."
        fi

        if ! sudo cat "${config_file}" > "${config_source}"; then
            die "Unable to read existing SDDM configuration."
        fi
    else
        : > "${config_source}"
    fi

    # Replace only [Theme] Current.
    # Preserve all unrelated sections and settings.
    if ! awk \
        -v theme="${THEME_NAME}" \
        '
        BEGIN {
            in_theme = 0
            theme_found = 0
            current_written = 0
        }

        /^[[:space:]]*\[/ {
            if (in_theme && !current_written) {
                print "Current=" theme
                current_written = 1
            }

            in_theme = ($0 ~ /^[[:space:]]*\[Theme\][[:space:]]*$/)

            if (in_theme) {
                theme_found = 1
                current_written = 0
            }

            print
            next
        }

        {
            if (
                in_theme &&
                $0 ~ /^[[:space:]]*Current[[:space:]]*=/
            ) {
                if (!current_written) {
                    print "Current=" theme
                    current_written = 1
                }

                next
            }

            print
        }

        END {
            if (in_theme && !current_written) {
                print "Current=" theme
                current_written = 1
            }

            if (!theme_found) {
                if (NR > 0) {
                    print ""
                }

                print "[Theme]"
                print "Current=" theme
            }
        }
        ' "${config_source}" > "${config_updated}"; then

        die "Failed to generate updated SDDM configuration."
    fi

    local config_temp=""

    config_temp="$(
        sudo mktemp "${config_file}.hetfs.XXXXXX"
    )" || die "Unable to create temporary SDDM configuration."

    if ! sudo install \
        -o root \
        -g root \
        -m 0644 \
        "${config_updated}" \
        "${config_temp}"; then

        sudo rm -f -- "${config_temp}" || true

        die "Unable to install temporary SDDM configuration."
    fi

    if ! sudo mv -fT -- "${config_temp}" "${config_file}"; then
        sudo rm -f -- "${config_temp}" || true

        die "Unable to atomically update SDDM configuration."
    fi

    log_success "SDDM configuration updated."
}

# ============================================================
# Installation Verification
# ============================================================

verify_installation() {
    log_info "Verifying Catppuccin SDDM installation..."

    if ! sudo test -d "${THEME_DIRECTORY}"; then
        die "Installed theme directory is missing."
    fi

    if ! sudo test -f "${THEME_DIRECTORY}/Main.qml"; then
        die "Theme Main.qml is missing."
    fi

    if ! sudo test -f "${THEME_DIRECTORY}/metadata.desktop"; then
        die "Theme metadata.desktop is missing."
    fi

    if ! sudo grep -Eq \
        "^[[:space:]]*Current[[:space:]]*=[[:space:]]*${THEME_NAME}[[:space:]]*$" \
        "${SDDM_CONFIG}"; then

        die "SDDM theme configuration verification failed."
    fi

    if ! systemctl cat sddm.service >/dev/null 2>&1; then
        die "SDDM service verification failed."
    fi

    log_success "Catppuccin SDDM installation verified."
}

# ============================================================
# Main
# ============================================================

main() {
    printf '\n'
    printf '%s\n' "============================================"
    printf '%s\n' " HETFS Catppuccin SDDM Theme"
    printf '%s\n' "============================================"
    printf '\n'

    log_info "Theme: ${THEME_NAME}"
    log_info "Upstream release: ${UPSTREAM_RELEASE}"

    validate_environment

    verify_dependencies

    create_workspace

    download_theme

    validate_archive

    install_theme

    configure_sddm

    verify_installation

    printf '\n'
    printf '%s\n' "============================================"
    log_success "Catppuccin SDDM setup completed."
    printf '%s\n' "============================================"
    printf '\n'

    log_info "Theme: ${THEME_NAME}"
    log_info "Location: ${THEME_DIRECTORY}"
    log_info "Configuration: ${SDDM_CONFIG}"
    log_info "SDDM was not restarted."
}

main "$@"
