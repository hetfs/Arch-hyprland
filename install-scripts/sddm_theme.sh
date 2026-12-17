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
#   - zipinfo-compatible Info-ZIP utilities
#   - flock
#   - sha256sum
#   - systemd
#
# Responsibilities:
#   - Validate the installation environment.
#   - Download the pinned Catppuccin SDDM release.
#   - Validate the release metadata and archive.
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
#   - Does not silently overwrite existing themes.
#   - Does not automatically upgrade themes.
#   - Does not replace unrelated SDDM settings.
#   - Does not enable, start, stop, or restart SDDM.
#   - Uses temporary download and extraction directories.
#   - Uses an installation lock.
#   - Preserves recoverability of SDDM configuration.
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

readonly THEME_PARENT="/usr/share/sddm/themes"
readonly THEME_DIRECTORY="${THEME_PARENT}/${THEME_NAME}"

readonly SDDM_CONFIG="/etc/sddm.conf"

readonly THEME_MANIFEST=".hetfs-install-manifest"

readonly MAX_ARCHIVE_SIZE=$((50 * 1024 * 1024))
readonly MAX_EXTRACTED_SIZE=$((200 * 1024 * 1024))
readonly MAX_ARCHIVE_ENTRIES=10000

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
    grep
    stat
    mktemp
    install
    readlink
    sha256sum
    flock
    find
    du
    cp
    mv
    rm
    mkdir
    chmod
    chown
    id
)

TEMP_DIR=""
STAGING_DIRECTORY=""
CONFIG_BACKUP=""
CONFIG_TEMP=""
LOCK_FILE=""
LOCK_FD=""

ARCHIVE_SHA256=""
CONFIG_CHANGED=0
CONFIG_CREATED=0

# ============================================================
# Logging
# ============================================================

log_info() {
    printf '[INFO] %s\n' "$*" >&2
}

log_success() {
    printf '[SUCCESS] %s\n' "$*" >&2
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

cleanup_privileged_files() {
    local cleanup_failed=0

    if [[ -n "${CONFIG_TEMP}" ]]; then
        if sudo test -e "${CONFIG_TEMP}"; then
            sudo rm -f -- "${CONFIG_TEMP}" || cleanup_failed=1
        fi
    fi

    if [[ -n "${STAGING_DIRECTORY}" ]]; then
        if sudo test -e "${STAGING_DIRECTORY}" ||
           sudo test -L "${STAGING_DIRECTORY}"; then

            sudo rm -rf -- "${STAGING_DIRECTORY}" ||
                cleanup_failed=1
        fi
    fi

    if (( cleanup_failed != 0 )); then
        log_error "Unable to clean up all privileged temporary files."
        return 1
    fi

    return 0
}

cleanup() {
    local exit_code=$?

    cleanup_privileged_files || exit_code=1

    if [[ -n "${TEMP_DIR}" && -d "${TEMP_DIR}" ]]; then
        rm -rf -- "${TEMP_DIR}" || {
            log_error "Unable to remove temporary workspace."
            exit_code=1
        }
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

    if [[ ! -d "${THEME_PARENT}" ]]; then
        die "SDDM theme directory does not exist: ${THEME_PARENT}"
    fi

    if ! sudo -v; then
        die "Unable to authenticate through sudo."
    fi

    log_success "Environment validated."
}

# ============================================================
# Installation Lock
# ============================================================

acquire_installation_lock() {
    log_info "Acquiring SDDM theme installation lock..."

    local runtime_directory="${XDG_RUNTIME_DIR:-/run/user/${UID}}"
    local runtime_owner=""
    local runtime_mode=""

    if [[ ! -d "${runtime_directory}" ||
          -L "${runtime_directory}" ]]; then
        die "A secure user runtime directory is required for installation locking."
    fi

    runtime_owner="$(stat -c '%u' "${runtime_directory}")" ||
        die "Unable to inspect runtime directory ownership."

    runtime_mode="$(stat -c '%a' "${runtime_directory}")" ||
        die "Unable to inspect runtime directory permissions."

    if [[ "${runtime_owner}" != "${UID}" ]]; then
        die "Runtime directory is not owned by the current user."
    fi

    if (( (8#${runtime_mode} & 0022) != 0 )); then
        die "Runtime directory must not be group-writable or world-writable."
    fi

    LOCK_FILE="${runtime_directory}/hetfs-sddm-theme.lock"

    if [[ -L "${LOCK_FILE}" ]]; then
        die "Installation lock file is a symbolic link."
    fi

    exec {LOCK_FD}>"${LOCK_FILE}" ||
        die "Unable to open installation lock."

    if ! flock -n "${LOCK_FD}"; then
        die "Another SDDM theme installation is already running for this user."
    fi

    log_success "Installation lock acquired."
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

    TEMP_DIR="$(mktemp -d "${TMPDIR:-/tmp}/hetfs-sddm-theme.XXXXXX")" ||
        die "Unable to create temporary workspace."

    chmod 0700 "${TEMP_DIR}" ||
        die "Unable to secure temporary workspace."

    log_success "Temporary workspace created."
}

# ============================================================
# Release Metadata
# ============================================================

get_release_asset_url() {
    log_info "Retrieving Catppuccin release metadata..."

    local metadata_file="${TEMP_DIR}/release.json"
    local asset_url=""
    local actual_tag=""
    local asset_count=""
    local asset_name=""
    local asset_size=""
    local asset_digest=""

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

    jq -e '
        (.tag_name | type == "string") and
        (.assets | type == "array")
    ' "${metadata_file}" >/dev/null ||
        die "Release metadata has an invalid structure."

    actual_tag="$(jq -er '.tag_name' "${metadata_file}")" ||
        die "Release metadata does not contain a valid tag."

    if [[ "${actual_tag}" != "${UPSTREAM_RELEASE}" ]]; then
        die "Unexpected release tag: ${actual_tag}"
    fi

    asset_count="$(
        jq \
            --arg name "${THEME_NAME}.zip" \
            '[.assets[] | select(.name == $name)] | length' \
            "${metadata_file}"
    )" || die "Unable to inspect release assets."

    if [[ "${asset_count}" != "1" ]]; then
        die "Expected exactly one ${THEME_NAME}.zip release asset."
    fi

    asset_name="$(
        jq -er \
            --arg name "${THEME_NAME}.zip" \
            '.assets[] | select(.name == $name) | .name' \
            "${metadata_file}"
    )" || die "Unable to identify release asset."

    asset_url="$(
        jq -er \
            --arg name "${THEME_NAME}.zip" \
            '.assets[] | select(.name == $name) | .browser_download_url' \
            "${metadata_file}"
    )" || die "Unable to identify release download URL."

    asset_size="$(
        jq -er \
            --arg name "${THEME_NAME}.zip" \
            '.assets[] | select(.name == $name) | .size' \
            "${metadata_file}"
    )" || die "Unable to identify release asset size."

    asset_digest="$(
        jq -r \
            --arg name "${THEME_NAME}.zip" \
            '.assets[] | select(.name == $name) | (.digest // "")' \
            "${metadata_file}"
    )" || die "Unable to read release asset digest."

    if [[ "${asset_name}" != "${THEME_NAME}.zip" ]]; then
        die "Unexpected release asset name."
    fi

    if [[ ! "${asset_size}" =~ ^[0-9]+$ ]] ||
       (( asset_size <= 0 || asset_size > MAX_ARCHIVE_SIZE )); then
        die "Release asset size is invalid or exceeds the allowed limit."
    fi

    case "${asset_url}" in
        "https://github.com/${UPSTREAM_REPOSITORY}/releases/download/"*)
            ;;
        *)
            die "Unexpected release asset URL."
            ;;
    esac

    if [[ ! "${asset_digest}" =~ ^sha256:[a-fA-F0-9]{64}$ ]]; then
        die "The pinned release does not provide a valid SHA-256 asset digest."
    fi

    printf '%s\n' "${asset_url}"
}

# ============================================================
# Theme Download
# ============================================================

download_theme() {
    log_info "Downloading ${THEME_NAME}..."

    local asset_url=""
    local archive="${TEMP_DIR}/${THEME_NAME}.zip"
    local expected_size=""
    local actual_size=""
    local expected_digest=""
    local actual_digest=""

    asset_url="$(get_release_asset_url)"

    expected_size="$(
        jq -er \
            --arg name "${THEME_NAME}.zip" \
            '.assets[] | select(.name == $name) | .size' \
            "${TEMP_DIR}/release.json"
    )" || die "Unable to read expected archive size."

    expected_digest="$(
        jq -er \
            --arg name "${THEME_NAME}.zip" \
            '.assets[] | select(.name == $name) | .digest' \
            "${TEMP_DIR}/release.json"
    )" || die "Unable to read expected archive digest."

    if ! curl \
        --fail \
        --silent \
        --show-error \
        --location \
        --retry 3 \
        --retry-delay 2 \
        --connect-timeout 15 \
        --max-time 180 \
        --max-filesize "${MAX_ARCHIVE_SIZE}" \
        "${asset_url}" \
        --output "${archive}"; then

        die "Failed to download the Catppuccin theme."
    fi

    if [[ ! -s "${archive}" ]]; then
        die "Downloaded theme archive is empty."
    fi

    actual_size="$(stat -c '%s' "${archive}")" ||
        die "Unable to inspect downloaded archive size."

    if [[ "${actual_size}" != "${expected_size}" ]]; then
        die "Downloaded archive size does not match release metadata."
    fi

    actual_digest="$(sha256sum "${archive}")" ||
        die "Unable to calculate archive checksum."

    actual_digest="${actual_digest%% *}"

    expected_digest="${expected_digest#sha256:}"

    if [[ "${actual_digest,,}" != "${expected_digest,,}" ]]; then
        die "Downloaded archive SHA-256 verification failed."
    fi

    ARCHIVE_SHA256="${actual_digest}"

    if ! unzip -tq "${archive}" >/dev/null 2>&1; then
        die "Downloaded theme archive is invalid or corrupted."
    fi

    log_success "Theme archive downloaded and checksum verified."
}

# ============================================================
# Archive Validation
# ============================================================

validate_archive() {
    log_info "Validating theme archive contents..."

    local archive="${TEMP_DIR}/${THEME_NAME}.zip"
    local entries="${TEMP_DIR}/archive-entries.txt"
    local permissions="${TEMP_DIR}/archive-permissions.txt"

    if ! unzip -Z1 "${archive}" > "${entries}"; then
        die "Unable to inspect archive entries."
    fi

    if [[ ! -s "${entries}" ]]; then
        die "Theme archive contains no entries."
    fi

    # Validate paths, duplicate entries and entry count.
    if ! awk \
        -v theme="${THEME_NAME}" \
        -v max_entries="${MAX_ARCHIVE_ENTRIES}" \
        '
        BEGIN {
            valid = 1
            count = 0
        }

        {
            path = $0
            count++

            if (count > max_entries) {
                valid = 0
                next
            }

            if (
                path == "" ||
                path ~ /^\// ||
                path ~ /\\/ ||
                path ~ /[^A-Za-z0-9._\/-]/
            ) {
                valid = 0
                next
            }

            if (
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
                next
            }

            if (seen[path]++) {
                valid = 0
            }
        }

        END {
            exit !valid
        }
        ' "${entries}"; then

        die "Theme archive contains duplicate, unexpected or unsafe paths."
    fi

    if ! zipinfo -l "${archive}" > "${permissions}"; then
        die "Unable to inspect archive entry types."
    fi

    # Only regular files and directories are allowed.
    # The fourth field in Info-ZIP long listings is uncompressed size.
    if ! awk \
        -v max_size="${MAX_EXTRACTED_SIZE}" \
        '
        BEGIN {
            total_size = 0
            entry_count = 0
            valid = 1
        }

        $1 ~ /^[dlcbps-]/ {
            entry_count++

            if ($1 !~ /^[-d]/) {
                valid = 0
            }

            if ($4 !~ /^[0-9]+$/) {
                valid = 0
            } else {
                total_size += $4
            }

            if (total_size > max_size) {
                valid = 0
            }
        }

        END {
            if (entry_count == 0) {
                valid = 0
            }

            exit !valid
        }
        ' "${permissions}"; then

        die "Archive contains unsupported file types or exceeds extraction limits."
    fi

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
    local extracted_theme="${extraction_dir}/${THEME_NAME}"
    local extracted_size=""

    mkdir -m 0700 -- "${extraction_dir}" ||
        die "Unable to create extraction directory."

    if ! unzip -q "${archive}" -d "${extraction_dir}"; then
        die "Failed to extract the theme archive."
    fi

    if [[ ! -d "${extracted_theme}" ||
          -L "${extracted_theme}" ]]; then
        die "Expected theme directory was not extracted safely."
    fi

    if [[ ! -f "${extracted_theme}/Main.qml" ||
          -L "${extracted_theme}/Main.qml" ||
          ! -f "${extracted_theme}/metadata.desktop" ||
          -L "${extracted_theme}/metadata.desktop" ]]; then

        die "Extracted theme is incomplete or contains unsafe files."
    fi

    # Reject unexpected extracted file types.
    if find "${extracted_theme}" ! -type d ! -type f -print -quit |
        grep -q .; then

        die "Extracted theme contains unsupported file types."
    fi

    extracted_size="$(du -sb "${extracted_theme}" | awk '{print $1}')" ||
        die "Unable to inspect extracted theme size."

    if [[ ! "${extracted_size}" =~ ^[0-9]+$ ]] ||
       (( extracted_size > MAX_EXTRACTED_SIZE )); then

        die "Extracted theme exceeds the allowed size."
    fi

    printf '%s\n' "${extracted_theme}"
}

# ============================================================
# Installation State
# ============================================================

get_installation_state() {
    local manifest="${THEME_DIRECTORY}/${THEME_MANIFEST}"

    if sudo test -L "${THEME_DIRECTORY}"; then
        printf '%s\n' "UNSAFE"
        return 0
    fi

    if ! sudo test -e "${THEME_DIRECTORY}"; then
        printf '%s\n' "NOT_INSTALLED"
        return 0
    fi

    if ! sudo test -d "${THEME_DIRECTORY}" ||
       ! sudo test -f "${THEME_DIRECTORY}/Main.qml" ||
       ! sudo test -f "${THEME_DIRECTORY}/metadata.desktop"; then

        printf '%s\n' "EXISTING_UNVERIFIED"
        return 0
    fi

    if ! sudo test -f "${manifest}" ||
       sudo test -L "${manifest}"; then

        printf '%s\n' "EXISTING_UNVERIFIED"
        return 0
    fi

    local recorded_release=""
    local recorded_digest=""

    recorded_release="$(
        sudo awk -F= '$1 == "release" {print $2}' "${manifest}"
    )" || die "Unable to read installed theme manifest."

    recorded_digest="$(
        sudo awk -F= '$1 == "sha256" {print $2}' "${manifest}"
    )" || die "Unable to read installed theme checksum."

    if [[ "${recorded_release}" == "${UPSTREAM_RELEASE}" &&
          "${recorded_digest}" == "${ARCHIVE_SHA256}" ]]; then

        printf '%s\n' "INSTALLED_AND_VERIFIED"
        return 0
    fi

    printf '%s\n' "UPGRADE_REQUIRED"
}

# ============================================================
# Theme Installation
# ============================================================

install_theme() {
    log_info "Checking existing ${THEME_NAME} installation..."

    local installation_state=""

    installation_state="$(get_installation_state)"

    case "${installation_state}" in
        INSTALLED_AND_VERIFIED)
            log_success "The requested Catppuccin theme is already installed and verified."
            return 0
            ;;

        NOT_INSTALLED)
            ;;

        EXISTING_UNVERIFIED)
            die "An existing unverified theme directory was found. Manual inspection is required."
            ;;

        UPGRADE_REQUIRED)
            die "A different HETFS-managed theme release is installed. Automatic upgrades are not supported."
            ;;

        UNSAFE)
            die "Theme destination is a symbolic link."
            ;;

        *)
            die "Unknown theme installation state: ${installation_state}"
            ;;
    esac

    log_info "Preparing atomic theme installation..."

    local extracted_theme=""
    local manifest_source="${TEMP_DIR}/${THEME_MANIFEST}"

    extracted_theme="$(extract_theme)"

    if sudo test -e "${THEME_DIRECTORY}" ||
       sudo test -L "${THEME_DIRECTORY}"; then
        die "Theme destination changed during installation. Refusing to continue."
    fi

    # The staging directory is created on the destination filesystem.
    STAGING_DIRECTORY="$(
        sudo mktemp -d \
            "${THEME_PARENT}/.${THEME_NAME}.hetfs.XXXXXX"
    )" || die "Unable to create privileged staging directory."

    if ! sudo cp -R \
        --no-preserve=ownership,mode \
        "${extracted_theme}/." \
        "${STAGING_DIRECTORY}/"; then

        die "Failed to copy theme files."
    fi

    # Normalize ownership and permissions.
    if ! sudo chown -R root:root "${STAGING_DIRECTORY}"; then
        die "Unable to normalize theme ownership."
    fi

    if ! sudo find "${STAGING_DIRECTORY}" \
        -type d \
        -exec chmod 0755 {} +; then

        die "Unable to normalize theme directory permissions."
    fi

    if ! sudo find "${STAGING_DIRECTORY}" \
        -type f \
        -exec chmod 0644 {} +; then

        die "Unable to normalize theme file permissions."
    fi

    if ! sudo test -f "${STAGING_DIRECTORY}/Main.qml" ||
       ! sudo test -f "${STAGING_DIRECTORY}/metadata.desktop"; then

        die "Staged theme failed verification."
    fi

    # Record HETFS ownership and the exact upstream release.
    {
        printf 'managed_by=hetfs\n'
        printf 'repository=%s\n' "${UPSTREAM_REPOSITORY}"
        printf 'release=%s\n' "${UPSTREAM_RELEASE}"
        printf 'flavour=%s\n' "${THEME_FLAVOUR}"
        printf 'accent=%s\n' "${THEME_ACCENT}"
        printf 'sha256=%s\n' "${ARCHIVE_SHA256}"
    } > "${manifest_source}" ||
        die "Unable to create installation manifest."

    if ! sudo install \
        -o root \
        -g root \
        -m 0644 \
        "${manifest_source}" \
        "${STAGING_DIRECTORY}/${THEME_MANIFEST}"; then

        die "Unable to install theme manifest."
    fi

    # Never replace an existing destination.
    if sudo test -e "${THEME_DIRECTORY}" ||
       sudo test -L "${THEME_DIRECTORY}"; then

        die "Theme destination already exists. Refusing to overwrite it."
    fi

    if ! sudo mv -T -- "${STAGING_DIRECTORY}" "${THEME_DIRECTORY}"; then
        die "Unable to finalize theme installation."
    fi

    STAGING_DIRECTORY=""

    log_success "Catppuccin theme installed successfully."
}

# ============================================================
# SDDM Configuration Parsing
# ============================================================

generate_sddm_configuration() {
    local source_file="$1"
    local output_file="$2"

    awk \
        -v theme="${THEME_NAME}" \
        '
        BEGIN {
            in_theme = 0
            theme_found = 0
            current_found = 0
            current_written = 0
            valid = 1
        }

        /^[[:space:]]*\[/ {
            if ($0 !~ /^[[:space:]]*\[[^][]+\][[:space:]]*$/) {
                valid = 0
                next
            }

            if (in_theme && !current_written) {
                print "Current=" theme
                current_written = 1
            }

            section = $0
            sub(/^[[:space:]]*\[/, "", section)
            sub(/\][[:space:]]*$/, "", section)

            in_theme = (section == "Theme")

            if (in_theme) {
                theme_found++

                if (theme_found > 1) {
                    valid = 0
                }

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
                current_found++

                if (current_found > 1) {
                    valid = 0
                }

                if (!current_written) {
                    print "Current=" theme
                    current_written = 1
                }

                next
            }

            print
        }

        END {
            if (!valid) {
                exit 1
            }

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
        ' "${source_file}" > "${output_file}"
}

verify_sddm_configuration() {
    local config_file="$1"

    awk \
        -v theme="${THEME_NAME}" \
        '
        BEGIN {
            in_theme = 0
            section_count = 0
            current_count = 0
            valid = 1
        }

        /^[[:space:]]*\[/ {
            if ($0 !~ /^[[:space:]]*\[[^][]+\][[:space:]]*$/) {
                valid = 0
                next
            }

            section = $0
            sub(/^[[:space:]]*\[/, "", section)
            sub(/\][[:space:]]*$/, "", section)

            in_theme = (section == "Theme")

            if (in_theme) {
                section_count++
            }

            next
        }

        {
            if (
                in_theme &&
                $0 ~ /^[[:space:]]*Current[[:space:]]*=/
            ) {
                current_count++

                value = $0
                sub(/^[[:space:]]*Current[[:space:]]*=[[:space:]]*/, "", value)
                sub(/[[:space:]]*$/, "", value)

                if (value != theme) {
                    valid = 0
                }
            }
        }

        END {
            if (
                !valid ||
                section_count != 1 ||
                current_count != 1
            ) {
                exit 1
            }

            exit 0
        }
        ' "${config_file}"
}

# ============================================================
# SDDM Configuration
# ============================================================

configure_sddm() {
    log_info "Configuring SDDM theme..."

    local config_file="${SDDM_CONFIG}"
    local config_source="${TEMP_DIR}/sddm.conf.source"
    local config_updated="${TEMP_DIR}/sddm.conf.updated"

    local config_owner="0"
    local config_group="0"
    local config_mode="644"

    local config_metadata=""

    # Never follow or replace a configuration symlink.
    if sudo test -L "${config_file}"; then
        die "${config_file} is a symbolic link. Refusing to modify it."
    fi

    if sudo test -e "${config_file}"; then
        if ! sudo test -f "${config_file}"; then
            die "${config_file} is not a regular file."
        fi

        config_metadata="$(
            sudo stat -c '%u:%g:%a' "${config_file}"
        )" || die "Unable to inspect SDDM configuration metadata."

        IFS=: read -r config_owner config_group config_mode \
            <<< "${config_metadata}"

        if ! sudo cat "${config_file}" > "${config_source}"; then
            die "Unable to read existing SDDM configuration."
        fi

        # Keep a recoverable copy until verification completes.
        CONFIG_BACKUP="${TEMP_DIR}/sddm.conf.backup"

        if ! sudo cp -a -- "${config_file}" "${CONFIG_BACKUP}"; then
            die "Unable to create SDDM configuration backup."
        fi
    else
        CONFIG_CREATED=1
        : > "${config_source}"
    fi

    if ! generate_sddm_configuration \
        "${config_source}" \
        "${config_updated}"; then

        die "Existing SDDM configuration is malformed or ambiguous."
    fi

    if ! verify_sddm_configuration "${config_updated}"; then
        die "Generated SDDM configuration failed validation."
    fi

    # Avoid unnecessary writes.
    if sudo test -f "${config_file}" &&
       cmp -s "${config_source}" "${config_updated}"; then

        log_success "SDDM configuration already uses the selected theme."
        return 0
    fi

    CONFIG_TEMP="$(
        sudo mktemp "${config_file}.hetfs.XXXXXX"
    )" || die "Unable to create temporary SDDM configuration."

    if ! sudo install \
        -o "${config_owner}" \
        -g "${config_group}" \
        -m "${config_mode}" \
        "${config_updated}" \
        "${CONFIG_TEMP}"; then

        die "Unable to prepare SDDM configuration."
    fi

    if ! sudo mv -fT -- "${CONFIG_TEMP}" "${config_file}"; then
        die "Unable to atomically update SDDM configuration."
    fi

    CONFIG_TEMP=""
    CONFIG_CHANGED=1

    # Verify the actual committed configuration.
    if ! sudo cat "${config_file}" > "${config_source}"; then
        die "Unable to read committed SDDM configuration."
    fi

    if ! verify_sddm_configuration "${config_source}"; then
        die "Committed SDDM configuration failed verification."
    fi

    log_success "SDDM configuration updated."
}

# ============================================================
# Configuration Rollback
# ============================================================

rollback_configuration() {
    if (( CONFIG_CHANGED == 0 )); then
        return 0
    fi

    log_warning "Restoring previous SDDM configuration..."

    if (( CONFIG_CREATED == 1 )); then
        if ! sudo rm -f -- "${SDDM_CONFIG}"; then
            log_error "Unable to remove newly created SDDM configuration."
            return 1
        fi
    else
        if [[ -z "${CONFIG_BACKUP}" ||
              ! -f "${CONFIG_BACKUP}" ]]; then

            log_error "Previous SDDM configuration backup is unavailable."
            return 1
        fi

        local rollback_file=""

        rollback_file="$(
            sudo mktemp "${SDDM_CONFIG}.hetfs-rollback.XXXXXX"
        )" || {
            log_error "Unable to create rollback configuration."
            return 1
        }

        if ! sudo cp -a \
            "${CONFIG_BACKUP}" \
            "${rollback_file}"; then

            sudo rm -f -- "${rollback_file}" || true

            log_error "Unable to restore previous configuration metadata."
            return 1
        fi

        if ! sudo mv -fT -- "${rollback_file}" "${SDDM_CONFIG}"; then
            sudo rm -f -- "${rollback_file}" || true

            log_error "Unable to restore previous SDDM configuration."
            return 1
        fi
    fi

    CONFIG_CHANGED=0

    log_success "Previous SDDM configuration restored."
}

# ============================================================
# Installation Verification
# ============================================================

verify_installation() {
    log_info "Verifying Catppuccin SDDM installation..."

    if ! sudo test -d "${THEME_DIRECTORY}" ||
       sudo test -L "${THEME_DIRECTORY}"; then

        rollback_configuration
        die "Installed theme directory is missing or unsafe."
    fi

    if ! sudo test -f "${THEME_DIRECTORY}/Main.qml" ||
       ! sudo test -f "${THEME_DIRECTORY}/metadata.desktop"; then

        rollback_configuration
        die "Required Catppuccin theme files are missing."
    fi

    if ! sudo test -f "${THEME_DIRECTORY}/${THEME_MANIFEST}"; then
        rollback_configuration
        die "HETFS installation manifest is missing."
    fi

    local installed_digest=""

    installed_digest="$(
        sudo awk -F= '$1 == "sha256" {print $2}' \
            "${THEME_DIRECTORY}/${THEME_MANIFEST}"
    )" || {
        rollback_configuration
        die "Unable to verify theme installation manifest."
    }

    if [[ "${installed_digest}" != "${ARCHIVE_SHA256}" ]]; then
        rollback_configuration
        die "Installed theme manifest checksum does not match."
    fi

    local config_check="${TEMP_DIR}/sddm.conf.verify"

    if ! sudo cat "${SDDM_CONFIG}" > "${config_check}"; then
        rollback_configuration
        die "Unable to read final SDDM configuration."
    fi

    if ! verify_sddm_configuration "${config_check}"; then
        rollback_configuration
        die "SDDM theme configuration verification failed."
    fi

    if ! systemctl cat sddm.service >/dev/null 2>&1; then
        rollback_configuration
        die "SDDM service verification failed."
    fi

    CONFIG_CHANGED=0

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
    log_info "Upstream repository: ${UPSTREAM_REPOSITORY}"
    log_info "Upstream release: ${UPSTREAM_RELEASE}"

    validate_environment

    acquire_installation_lock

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
    log_info "Release: ${UPSTREAM_RELEASE}"
    log_info "SDDM was not restarted or enabled."
}

main "$@"
