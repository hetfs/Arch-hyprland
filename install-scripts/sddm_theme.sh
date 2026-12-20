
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
# Release:
#   v1.1.2
#
# Minimum Bash: 4.4
#
# Responsibilities:
#   - Download the pinned Catppuccin SDDM release asset.
#   - Verify the release metadata, archive size, and SHA-256 digest.
#   - Validate archive paths, entry types, and extraction limits.
#   - Install the theme without overwriting an unverified installation.
#   - Configure the SDDM theme in /etc/sddm.conf.
#   - Preserve and restore the previous SDDM configuration on failure.
#   - Verify the installed theme and resulting SDDM configuration.
#
# Does not:
#   - Install SDDM or its runtime dependencies.
#   - Enable, start, stop, or restart SDDM.
#   - Change the caller's working directory or umask.
#   - Create or manage installer logs.
#   - Perform a system upgrade.
#
# Usage:
#   bash install-scripts/sddm_theme.sh
#   bash install-scripts/sddm_theme.sh --help

# This script is safe to source: initialization and execution happen only
# when the file is executed directly.

print_usage() {
    cat <<'EOF'
Usage:
  sddm_theme.sh [--help]

Install the pinned Catppuccin Mocha Mauve SDDM theme and configure
/etc/sddm.conf.

Options:
  -h, --help    Display this help message.

Requirements:
  - Arch Linux
  - Bash 4.4+
  - Non-root user with sudo access
  - SDDM installed
  - Required Qt runtime packages installed
  - Internet access to GitHub
EOF
}

log_info() {
    printf '[INFO] %s\n' "$*" >&2
}

log_success() {
    printf '[OK] %s\n' "$*" >&2
}

log_warning() {
    printf '[WARN] %s\n' "$*" >&2
}

log_error() {
    printf '[ERROR] %s\n' "$*" >&2
}

die() {
    log_error "$*"
    return 1
}

parse_arguments() {
    local argument

    for argument in "$@"; do
        case "$argument" in
            -h|--help)
                return 10
                ;;
            *)
                log_error "Unknown argument: ${argument}"
                return 2
                ;;
        esac
    done

    return 0
}

require_command() {
    local command_name

    for command_name in "$@"; do
        if ! command -v "$command_name" >/dev/null 2>&1; then
            die "Required command not found: ${command_name}" || return 1
        fi
    done
}

file_sha256() {
    local file_path="$1"
    local output

    if ! output="$(sha256sum -- "$file_path")"; then
        die "Unable to calculate SHA-256: ${file_path}" || return 1
    fi

    printf '%s\n' "${output%% *}"
}

initialize_constants() {
    readonly UPSTREAM_REPOSITORY="catppuccin/sddm"
    readonly UPSTREAM_RELEASE="v1.1.2"

    readonly THEME_FLAVOUR="mocha"
    readonly THEME_ACCENT="mauve"
    readonly THEME_NAME="catppuccin-mocha-mauve"

    readonly ASSET_NAME="${THEME_NAME}.zip"

    readonly RELEASE_API_URL="https://api.github.com/repos/${UPSTREAM_REPOSITORY}/releases/tags/${UPSTREAM_RELEASE}"

    readonly THEME_PARENT="/usr/share/sddm/themes"
    readonly THEME_DIRECTORY="${THEME_PARENT}/${THEME_NAME}"
    readonly THEME_MANIFEST=".hetfs-install-manifest"

    readonly SDDM_CONFIG="/etc/sddm.conf"

    readonly MAX_ARCHIVE_SIZE=$((50 * 1024 * 1024))
    readonly MAX_EXTRACTED_SIZE=$((200 * 1024 * 1024))
    readonly MAX_ARCHIVE_ENTRIES=10000

    readonly REQUIRED_RUNTIME_PACKAGES=(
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
        cat
        cmp
        wc
        tee
        env
        id
    )
}

initialize_runtime_state() {
    TEMP_DIR=""
    ARCHIVE_FILE=""
    API_METADATA_FILE=""
    ARCHIVE_ENTRIES_FILE=""
    ARCHIVE_LISTING_FILE=""
    EXTRACT_ROOT=""
    EXTRACTED_THEME_DIRECTORY=""

    STAGING_DIRECTORY=""
    CONFIG_TEMP=""
    CONFIG_BACKUP=""

    LOCK_FILE=""
    LOCK_FD=""

    ASSET_URL=""
    EXPECTED_ARCHIVE_SHA256=""
    ARCHIVE_SHA256=""

    CONFIG_ORIGINAL_EXISTS=0
    CONFIG_CHANGED=0
    CONFIG_APPLIED_HASH=""
    CONFIG_ORIGINAL_HASH=""

    RUNTIME_UID="${EUID}"
}

cleanup_privileged_files() {
    local cleanup_failed=0

    if [[ -n "${CONFIG_TEMP:-}" ]]; then
        if ! sudo -n rm -f -- "$CONFIG_TEMP"; then
            log_warning "Could not remove temporary SDDM configuration: ${CONFIG_TEMP}"
            cleanup_failed=1
        else
            CONFIG_TEMP=""
        fi
    fi

    if [[ -n "${STAGING_DIRECTORY:-}" ]]; then
        if ! sudo -n rm -rf -- "$STAGING_DIRECTORY"; then
            log_warning "Could not remove theme staging directory: ${STAGING_DIRECTORY}"
            cleanup_failed=1
        else
            STAGING_DIRECTORY=""
        fi
    fi

    if (( CONFIG_CHANGED == 0 )) && [[ -n "${CONFIG_BACKUP:-}" ]]; then
        if ! sudo -n rm -f -- "$CONFIG_BACKUP"; then
            log_warning "Could not remove SDDM configuration backup: ${CONFIG_BACKUP}"
            cleanup_failed=1
        else
            CONFIG_BACKUP=""
        fi
    fi

    return "$cleanup_failed"
}

rollback_sddm_configuration() {
    local current_hash
    local restore_temp=""

    (( CONFIG_CHANGED == 1 )) || return 0

    log_warning "Attempting to restore the previous SDDM configuration."

    if [[ ! -f "$SDDM_CONFIG" || -L "$SDDM_CONFIG" ]]; then
        log_error "The active SDDM configuration is no longer a regular file."
        log_error "Preserving recovery information: ${CONFIG_BACKUP:-not available}"
        return 1
    fi

    if ! current_hash="$(sudo -n sha256sum -- "$SDDM_CONFIG")"; then
        log_error "Unable to inspect the current SDDM configuration."
        return 1
    fi

    current_hash="${current_hash%% *}"

    if [[ "$current_hash" != "$CONFIG_APPLIED_HASH" ]]; then
        log_warning "SDDM configuration changed after installation."
        log_warning "Refusing to overwrite the newer configuration."
        log_warning "Recovery information: ${CONFIG_BACKUP:-not available}"
        CONFIG_CHANGED=0
        return 1
    fi

    if (( CONFIG_ORIGINAL_EXISTS == 1 )); then
        if [[ -z "$CONFIG_BACKUP" || ! -f "$CONFIG_BACKUP" ]]; then
            die "The original SDDM configuration backup is unavailable." || return 1
        fi

        if ! restore_temp="$(sudo -n mktemp /etc/.sddm.conf.restore.XXXXXX)"; then
            die "Unable to create a rollback file." || return 1
        fi

        if ! sudo -n cp -a -- "$CONFIG_BACKUP" "$restore_temp"; then
            sudo -n rm -f -- "$restore_temp" || true
            die "Unable to prepare the original SDDM configuration." || return 1
        fi

        if ! sudo -n mv -fT -- "$restore_temp" "$SDDM_CONFIG"; then
            sudo -n rm -f -- "$restore_temp" || true
            die "Unable to restore the original SDDM configuration." || return 1
        fi

        restore_temp=""

        if ! current_hash="$(sudo -n sha256sum -- "$SDDM_CONFIG")"; then
            die "Unable to verify the restored SDDM configuration." || return 1
        fi

        current_hash="${current_hash%% *}"

        if [[ "$current_hash" != "$CONFIG_ORIGINAL_HASH" ]]; then
            die "The restored SDDM configuration failed verification." || return 1
        fi
    else
        if ! sudo -n rm -f -- "$SDDM_CONFIG"; then
            die "Unable to remove the SDDM configuration created by this installer." || return 1
        fi
    fi

    CONFIG_CHANGED=0

    if [[ -n "$CONFIG_BACKUP" ]]; then
        sudo -n rm -f -- "$CONFIG_BACKUP" || \
            log_warning "Could not remove recovery backup: ${CONFIG_BACKUP}"

        CONFIG_BACKUP=""
    fi

    log_success "Previous SDDM configuration restored."
}

cleanup() {
    local original_status=$?

    trap - EXIT

    if (( CONFIG_CHANGED == 1 )); then
        if ! rollback_sddm_configuration; then
            log_error "Automatic configuration rollback was unsuccessful."
        fi
    fi

    cleanup_privileged_files || true

    if [[ -n "${TEMP_DIR:-}" && -d "$TEMP_DIR" ]]; then
        if ! rm -rf -- "$TEMP_DIR"; then
            log_warning "Could not remove temporary workspace: ${TEMP_DIR}"
        fi
    fi

    exit "$original_status"
}

check_environment() {
    local runtime_directory
    local runtime_owner
    local runtime_mode
    local package_name
    local mode_value

    if (( BASH_VERSINFO[0] < 4 ||
          (BASH_VERSINFO[0] == 4 && BASH_VERSINFO[1] < 4) )); then
        die "Bash 4.4 or newer is required." || return 1
    fi

    if (( EUID == 0 )); then
        die "Run this installer as a regular user, not root." || return 1
    fi

    if [[ ! -f /etc/arch-release ]]; then
        die "This installer supports Arch Linux only." || return 1
    fi

    require_command "${REQUIRED_COMMANDS[@]}" || return 1

    if ! pacman -Qq -- sddm >/dev/null 2>&1; then
        die "SDDM must be installed before installing its theme." || return 1
    fi

    if ! systemctl cat sddm.service >/dev/null 2>&1; then
        die "The SDDM systemd service unit could not be found." || return 1
    fi

    for package_name in "${REQUIRED_RUNTIME_PACKAGES[@]}"; do
        if ! pacman -Qq -- "$package_name" >/dev/null 2>&1; then
            die "Required Qt runtime package is not installed: ${package_name}" || return 1
        fi
    done

    if [[ ! -d "$THEME_PARENT" || -L "$THEME_PARENT" ]]; then
        die "The SDDM theme directory is missing or unsafe: ${THEME_PARENT}" || return 1
    fi

    if ! sudo -v; then
        die "Sudo authentication failed." || return 1
    fi

    runtime_directory="${XDG_RUNTIME_DIR:-/run/user/${EUID}}"

    if [[ ! -d "$runtime_directory" || -L "$runtime_directory" ]]; then
        die "A valid user runtime directory is required: ${runtime_directory}" || return 1
    fi

    if ! runtime_owner="$(stat -c '%u' -- "$runtime_directory")"; then
        die "Unable to inspect the user runtime directory." || return 1
    fi

    if [[ "$runtime_owner" != "$EUID" ]]; then
        die "The user runtime directory is not owned by the current user." || return 1
    fi

    if ! runtime_mode="$(stat -c '%a' -- "$runtime_directory")"; then
        die "Unable to inspect runtime directory permissions." || return 1
    fi

    if [[ ! "$runtime_mode" =~ ^[0-7]{3,4}$ ]]; then
        die "Unexpected runtime directory permission format." || return 1
    fi

    mode_value=$((8#${runtime_mode}))

    if (( (mode_value & 0077) != 0 )); then
        die "The runtime directory must not allow group or world access." || return 1
    fi

    if ! TEMP_DIR="$(mktemp -d "${TMPDIR:-/tmp}/hetfs-sddm.XXXXXX")"; then
        die "Unable to create the temporary workspace." || return 1
    fi

    if ! chmod 0700 "$TEMP_DIR"; then
        die "Unable to secure the temporary workspace." || return 1
    fi

    ARCHIVE_FILE="${TEMP_DIR}/${ASSET_NAME}"
    API_METADATA_FILE="${TEMP_DIR}/release.json"
    ARCHIVE_ENTRIES_FILE="${TEMP_DIR}/archive-entries.txt"
    ARCHIVE_LISTING_FILE="${TEMP_DIR}/archive-listing.txt"
    EXTRACT_ROOT="${TEMP_DIR}/extracted"

    LOCK_FILE="${runtime_directory}/hetfs-sddm-theme.lock"

    if [[ -L "$LOCK_FILE" ]]; then
        die "The installer lock file must not be a symbolic link." || return 1
    fi

    if [[ -e "$LOCK_FILE" ]]; then
        if [[ ! -f "$LOCK_FILE" ]]; then
            die "The installer lock path is not a regular file." || return 1
        fi

        if [[ "$(stat -c '%u' -- "$LOCK_FILE")" != "$EUID" ]]; then
            die "The installer lock file is not owned by the current user." || return 1
        fi
    fi

    if ! ( set -o noclobber; : > "$LOCK_FILE" ) 2>/dev/null; then
        if [[ ! -f "$LOCK_FILE" || -L "$LOCK_FILE" ]]; then
            die "Unable to safely open the installer lock file." || return 1
        fi
    fi

    if ! chmod 0600 "$LOCK_FILE"; then
        die "Unable to secure the installer lock file." || return 1
    fi

    if ! exec {LOCK_FD}>"$LOCK_FILE"; then
        die "Unable to open the installer lock." || return 1
    fi

    if ! flock -n "$LOCK_FD"; then
        die "Another SDDM theme installation is already running." || return 1
    fi

    log_success "Environment checks passed."
}

download_release() {
    local metadata
    local asset_size
    local asset_digest
    local actual_size
    local actual_digest
    local digest_prefix="sha256:"

    log_info "Retrieving Catppuccin SDDM release metadata."

    if ! curl -q \
        --fail \
        --silent \
        --show-error \
        --location \
        --proto '=https' \
        --tlsv1.2 \
        --connect-timeout 15 \
        --max-time 60 \
        --max-filesize 1048576 \
        --output "$API_METADATA_FILE" \
        "$RELEASE_API_URL"; then
        die "Unable to retrieve the pinned GitHub release metadata." || return 1
    fi

    if ! jq -er \
        --arg tag "$UPSTREAM_RELEASE" \
        --arg name "$ASSET_NAME" '
            if .tag_name != $tag then
                error("Unexpected release tag")
            else
                [.assets[] | select(.name == $name)] as $assets
                | if ($assets | length) != 1 then
                    error("Expected exactly one release asset")
                  else
                    [
                        $assets[0].browser_download_url,
                        ($assets[0].size | tostring),
                        $assets[0].digest
                    ] | @tsv
                  end
            end
        ' "$API_METADATA_FILE" > "${TEMP_DIR}/asset-metadata.txt"; then
        die "The release metadata does not contain the expected asset." || return 1
    fi

    if [[ "$(wc -l < "${TEMP_DIR}/asset-metadata.txt")" -ne 1 ]]; then
        die "The release asset metadata is ambiguous." || return 1
    fi

    if ! IFS=$'\t' read -r ASSET_URL asset_size asset_digest \
        < "${TEMP_DIR}/asset-metadata.txt"; then
        die "Unable to parse the release asset metadata." || return 1
    fi

    if [[ "$ASSET_URL" != \
        "https://github.com/${UPSTREAM_REPOSITORY}/releases/download/${UPSTREAM_RELEASE}/"* ]]; then
        die "The release asset URL does not match the trusted release." || return 1
    fi

    if [[ ! "$asset_size" =~ ^[0-9]+$ ]]; then
        die "The release asset has an invalid size." || return 1
    fi

    if (( 10#$asset_size <= 0 || 10#$asset_size > MAX_ARCHIVE_SIZE )); then
        die "The release asset exceeds the permitted archive size." || return 1
    fi

    if [[ "$asset_digest" != "${digest_prefix}"* ]]; then
        die "GitHub did not provide a SHA-256 asset digest." || return 1
    fi

    EXPECTED_ARCHIVE_SHA256="${asset_digest#"$digest_prefix"}"

    if [[ ! "$EXPECTED_ARCHIVE_SHA256" =~ ^[a-fA-F0-9]{64}$ ]]; then
        die "The release SHA-256 digest is invalid." || return 1
    fi

    log_info "Downloading ${ASSET_NAME}."

    if ! curl -q \
        --fail \
        --silent \
        --show-error \
        --location \
        --proto '=https' \
        --tlsv1.2 \
        --connect-timeout 15 \
        --max-time 180 \
        --max-filesize "$MAX_ARCHIVE_SIZE" \
        --output "$ARCHIVE_FILE" \
        "$ASSET_URL"; then
        die "Unable to download the Catppuccin SDDM theme." || return 1
    fi

    if ! actual_size="$(stat -c '%s' -- "$ARCHIVE_FILE")"; then
        die "Unable to inspect the downloaded archive." || return 1
    fi

    if [[ "$actual_size" != "$asset_size" ]]; then
        die "The downloaded archive size does not match GitHub metadata." || return 1
    fi

    if ! actual_digest="$(file_sha256 "$ARCHIVE_FILE")"; then
        return 1
    fi

    actual_digest="${actual_digest,,}"
    EXPECTED_ARCHIVE_SHA256="${EXPECTED_ARCHIVE_SHA256,,}"

    if [[ "$actual_digest" != "$EXPECTED_ARCHIVE_SHA256" ]]; then
        die "The downloaded archive SHA-256 digest does not match." || return 1
    fi

    ARCHIVE_SHA256="$actual_digest"

    log_success "Release archive downloaded and verified."
}

validate_archive() {
    local entry_count
    local listing_count

    log_info "Validating archive structure."

    if ! env -u UNZIP -u UNZIPOPT \
        unzip -Z1 "$ARCHIVE_FILE" > "$ARCHIVE_ENTRIES_FILE"; then
        die "Unable to read the archive entry list." || return 1
    fi

    if ! entry_count="$(awk 'END { print NR }' "$ARCHIVE_ENTRIES_FILE")"; then
        die "Unable to count archive entries." || return 1
    fi

    if (( entry_count == 0 || entry_count > MAX_ARCHIVE_ENTRIES )); then
        die "The archive contains an invalid number of entries." || return 1
    fi

    if ! awk -v theme="$THEME_NAME" '
        BEGIN {
            prefix = theme "/"
            valid = 1
        }

        {
            name = $0

            if (name == "" || name ~ /[^A-Za-z0-9._\/-]/) {
                valid = 0
                exit
            }

            if (name !~ ("^" prefix)) {
                valid = 0
                exit
            }

            if (name ~ /^\// || name ~ /\/\// || name ~ /\\/) {
                valid = 0
                exit
            }

            path = name
            sub(/\/$/, "", path)

            count = split(path, components, "/")

            for (i = 1; i <= count; i++) {
                if (components[i] == "" ||
                    components[i] == "." ||
                    components[i] == "..") {
                    valid = 0
                    exit
                }
            }

            if (path == theme) {
                next
            }

            if (seen[name]++) {
                valid = 0
                exit
            }
        }

        END {
            if (!valid || NR == 0) {
                exit 1
            }
        }
    ' "$ARCHIVE_ENTRIES_FILE"; then
        die "The archive contains unsafe or unexpected paths." || return 1
    fi

    if ! env -u ZIPINFO -u ZIPINFOOPT \
        zipinfo -l "$ARCHIVE_FILE" > "$ARCHIVE_LISTING_FILE"; then
        die "Unable to inspect archive entry types and sizes." || return 1
    fi

    if ! awk -v maximum="$MAX_EXTRACTED_SIZE" '
        BEGIN {
            count = 0
            total = 0
            valid = 1
        }

        length($1) == 10 && $1 ~ /^[bcdlps-]/ {
            type = substr($1, 1, 1)

            if (type != "d" && type != "-") {
                valid = 0
                exit
            }

            if ($4 !~ /^[0-9]+$/) {
                valid = 0
                exit
            }

            total += $4
            count++

            if (total > maximum) {
                valid = 0
                exit
            }
        }

        END {
            if (!valid || count == 0) {
                exit 1
            }

            print count
        }
    ' "$ARCHIVE_LISTING_FILE" > "${TEMP_DIR}/archive-count.txt"; then
        die "The archive contains unsupported file types or exceeds the extraction limit." || return 1
    fi

    if ! listing_count="$(cat "${TEMP_DIR}/archive-count.txt")"; then
        die "Unable to read the validated archive entry count." || return 1
    fi

    if [[ "$listing_count" != "$entry_count" ]]; then
        die "Archive entry listings are inconsistent." || return 1
    fi

    if ! grep -Fxq "${THEME_NAME}/metadata.desktop" "$ARCHIVE_ENTRIES_FILE"; then
        die "The archive does not contain metadata.desktop." || return 1
    fi

    if ! grep -Fxq "${THEME_NAME}/Main.qml" "$ARCHIVE_ENTRIES_FILE"; then
        die "The archive does not contain Main.qml." || return 1
    fi

    log_success "Archive paths, file types, and size limits validated."
}

extract_theme() {
    local extracted_size
    local unsafe_entry

    log_info "Extracting the validated theme archive."

    if ! mkdir -m 0700 -- "$EXTRACT_ROOT"; then
        die "Unable to create the extraction directory." || return 1
    fi

    if ! env -u UNZIP -u UNZIPOPT \
        unzip -qq "$ARCHIVE_FILE" -d "$EXTRACT_ROOT"; then
        die "Theme archive extraction failed." || return 1
    fi

    EXTRACTED_THEME_DIRECTORY="${EXTRACT_ROOT}/${THEME_NAME}"

    if [[ ! -d "$EXTRACTED_THEME_DIRECTORY" ||
          -L "$EXTRACTED_THEME_DIRECTORY" ]]; then
        die "The extracted theme directory is missing or unsafe." || return 1
    fi

    if [[ ! -f "${EXTRACTED_THEME_DIRECTORY}/Main.qml" ||
          -L "${EXTRACTED_THEME_DIRECTORY}/Main.qml" ]]; then
        die "The extracted Main.qml file is missing or unsafe." || return 1
    fi

    if [[ ! -f "${EXTRACTED_THEME_DIRECTORY}/metadata.desktop" ||
          -L "${EXTRACTED_THEME_DIRECTORY}/metadata.desktop" ]]; then
        die "The extracted metadata.desktop file is missing or unsafe." || return 1
    fi

    if ! unsafe_entry="$(find -P "$EXTRACTED_THEME_DIRECTORY" \
        -mindepth 1 ! -type d ! -type f -print -quit)"; then
        die "Unable to inspect extracted file types." || return 1
    fi

    if [[ -n "$unsafe_entry" ]]; then
        die "The extracted theme contains an unsupported filesystem entry." || return 1
    fi

    if ! extracted_size="$(du -sb -- "$EXTRACTED_THEME_DIRECTORY" | awk '{print $1}')"; then
        die "Unable to calculate the extracted theme size." || return 1
    fi

    if [[ ! "$extracted_size" =~ ^[0-9]+$ ]] ||
       (( extracted_size > MAX_EXTRACTED_SIZE )); then
        die "The extracted theme exceeds the permitted size." || return 1
    fi

    log_success "Theme archive extracted and verified."
}

get_installation_state() {
    local manifest_path="${THEME_DIRECTORY}/${THEME_MANIFEST}"

    if sudo -n test -L "$THEME_DIRECTORY"; then
        printf '%s\n' "UNSAFE"
        return 0
    fi

    if ! sudo -n test -e "$THEME_DIRECTORY"; then
        printf '%s\n' "NOT_INSTALLED"
        return 0
    fi

    if ! sudo -n test -d "$THEME_DIRECTORY"; then
        printf '%s\n' "UNSAFE"
        return 0
    fi

    if sudo -n test -L "$manifest_path" ||
       ! sudo -n test -f "$manifest_path"; then
        printf '%s\n' "EXISTING_UNVERIFIED"
        return 0
    fi

    if ! sudo -n awk 'END { exit (NR == 2 ? 0 : 1) }' "$manifest_path"; then
        printf '%s\n' "EXISTING_UNVERIFIED"
        return 0
    fi

    if ! sudo -n grep -Fxq "release=${UPSTREAM_RELEASE}" "$manifest_path"; then
        printf '%s\n' "UPGRADE_REQUIRED"
        return 0
    fi

    if ! sudo -n grep -Fxq "sha256=${ARCHIVE_SHA256}" "$manifest_path"; then
        printf '%s\n' "UPGRADE_REQUIRED"
        return 0
    fi

    if sudo -n test -L "${THEME_DIRECTORY}/Main.qml" ||
       ! sudo -n test -f "${THEME_DIRECTORY}/Main.qml"; then
        printf '%s\n' "EXISTING_UNVERIFIED"
        return 0
    fi

    if sudo -n test -L "${THEME_DIRECTORY}/metadata.desktop" ||
       ! sudo -n test -f "${THEME_DIRECTORY}/metadata.desktop"; then
        printf '%s\n' "EXISTING_UNVERIFIED"
        return 0
    fi

    printf '%s\n' "INSTALLED_MATCHING"
}

install_theme() {
    local manifest_path

    manifest_path="${THEME_NAME}/${THEME_MANIFEST}"

    log_info "Preparing the SDDM theme installation."

    if ! STAGING_DIRECTORY="$(sudo -n mktemp -d \
        "${THEME_PARENT}/.hetfs-sddm-theme.XXXXXX")"; then
        die "Unable to create the privileged theme staging directory." || return 1
    fi

    if ! sudo -n cp -a -- "${EXTRACTED_THEME_DIRECTORY}/." "$STAGING_DIRECTORY/"; then
        die "Unable to copy the theme into its staging directory." || return 1
    fi

    if ! printf 'release=%s\nsha256=%s\n' \
        "$UPSTREAM_RELEASE" "$ARCHIVE_SHA256" |
        sudo -n tee "${STAGING_DIRECTORY}/${THEME_MANIFEST}" >/dev/null; then
        die "Unable to write the theme installation manifest." || return 1
    fi

    if ! sudo -n chown -R root:root -- "$STAGING_DIRECTORY"; then
        die "Unable to set theme ownership." || return 1
    fi

    if ! sudo -n chmod -R u=rwX,go=rX -- "$STAGING_DIRECTORY"; then
        die "Unable to set theme permissions." || return 1
    fi

    if ! sudo -n test -f "${STAGING_DIRECTORY}/Main.qml" ||
       ! sudo -n test -f "${STAGING_DIRECTORY}/metadata.desktop" ||
       ! sudo -n test -f "${STAGING_DIRECTORY}/${THEME_MANIFEST}"; then
        die "The staged theme failed structural verification." || return 1
    fi

    if sudo -n test -e "$THEME_DIRECTORY" ||
       sudo -n test -L "$THEME_DIRECTORY"; then
        die "The theme destination appeared during installation. Refusing to overwrite it." || return 1
    fi

    if ! sudo -n mv -Tn -- "$STAGING_DIRECTORY" "$THEME_DIRECTORY"; then
        die "Unable to move the staged theme into its destination." || return 1
    fi

    if sudo -n test -e "$STAGING_DIRECTORY"; then
        die "The theme installation was skipped because the destination already exists." || return 1
    fi

    STAGING_DIRECTORY=""

    log_success "Catppuccin SDDM theme installed."
}

generate_sddm_configuration() {
    local source_file="$1"
    local destination_file="$2"

    awk -v theme="$THEME_NAME" '
        function emit_current() {
            print "Current=" theme
            inserted = 1
        }

        {
            if ($0 ~ /^[[:space:]]*\[[^]]+\][[:space:]]*([#;].*)?$/) {
                if (in_theme && !inserted) {
                    emit_current()
                }

                section = $0
                sub(/^[[:space:]]*\[/, "", section)
                sub(/\].*$/, "", section)

                in_theme = (section == "Theme")

                if (in_theme) {
                    theme_sections++
                }

                print
                next
            }

            if (in_theme && $0 ~ /^[[:space:]]*Current[[:space:]]*=/) {
                current_entries++

                if (current_entries > 1) {
                    invalid = 1
                    exit 42
                }

                emit_current()
                next
            }

            print
        }

        END {
            if (invalid || theme_sections > 1 || current_entries > 1) {
                exit 42
            }

            if (theme_sections == 0) {
                if (NR > 0) {
                    print ""
                }

                print "[Theme]"
                emit_current()
            } else if (!inserted) {
                emit_current()
            }
        }
    ' "$source_file" > "$destination_file"
}

configure_sddm() {
    local original_file="${TEMP_DIR}/sddm.conf.original"
    local generated_file="${TEMP_DIR}/sddm.conf.generated"
    local current_hash
    local original_uid
    local original_gid
    local original_mode

    log_info "Preparing the SDDM configuration."

    if sudo -n test -L "$SDDM_CONFIG"; then
        die "The SDDM configuration must not be a symbolic link." || return 1
    fi

    if sudo -n test -e "$SDDM_CONFIG"; then
        if ! sudo -n test -f "$SDDM_CONFIG"; then
            die "The SDDM configuration is not a regular file." || return 1
        fi

        CONFIG_ORIGINAL_EXISTS=1

        if ! sudo -n cat -- "$SDDM_CONFIG" > "$original_file"; then
            die "Unable to read the existing SDDM configuration." || return 1
        fi

        if ! CONFIG_ORIGINAL_HASH="$(file_sha256 "$original_file")"; then
            return 1
        fi

        if ! read -r original_uid original_gid original_mode < <(
            sudo -n stat -c '%u %g %a' -- "$SDDM_CONFIG"
        ); then
            die "Unable to inspect the existing SDDM configuration metadata." || return 1
        fi
    else
        CONFIG_ORIGINAL_EXISTS=0
        : > "$original_file"
        original_uid=0
        original_gid=0
        original_mode=644
    fi

    if ! generate_sddm_configuration "$original_file" "$generated_file"; then
        die "The existing SDDM configuration contains duplicate Theme sections or Current entries." || return 1
    fi

    if cmp -s -- "$original_file" "$generated_file"; then
        log_success "SDDM configuration is already correct."
        return 0
    fi

    if (( CONFIG_ORIGINAL_EXISTS == 1 )); then
        if ! CONFIG_BACKUP="$(sudo -n mktemp /etc/.sddm.conf.hetfs-backup.XXXXXX)"; then
            die "Unable to create the SDDM configuration backup." || return 1
        fi

        if ! sudo -n cp -a -- "$SDDM_CONFIG" "$CONFIG_BACKUP"; then
            die "Unable to preserve the existing SDDM configuration." || return 1
        fi
    fi

    if ! CONFIG_TEMP="$(sudo -n mktemp /etc/.sddm.conf.hetfs.XXXXXX)"; then
        die "Unable to create a temporary SDDM configuration." || return 1
    fi

    if ! sudo -n install \
        -o "$original_uid" \
        -g "$original_gid" \
        -m "$original_mode" \
        -- "$generated_file" "$CONFIG_TEMP"; then
        die "Unable to prepare the new SDDM configuration." || return 1
    fi

    if (( CONFIG_ORIGINAL_EXISTS == 1 )); then
        if ! current_hash="$(sudo -n sha256sum -- "$SDDM_CONFIG")"; then
            die "Unable to recheck the existing SDDM configuration." || return 1
        fi

        current_hash="${current_hash%% *}"

        if [[ "$current_hash" != "$CONFIG_ORIGINAL_HASH" ]]; then
            die "The SDDM configuration changed during installation. Refusing to overwrite it." || return 1
        fi
    elif sudo -n test -e "$SDDM_CONFIG" || sudo -n test -L "$SDDM_CONFIG"; then
        die "An SDDM configuration appeared during installation. Refusing to overwrite it." || return 1
    fi

    if ! CONFIG_APPLIED_HASH="$(file_sha256 "$generated_file")"; then
        return 1
    fi

    if ! sudo -n mv -fT -- "$CONFIG_TEMP" "$SDDM_CONFIG"; then
        die "Unable to apply the SDDM configuration." || return 1
    fi

    CONFIG_TEMP=""
    CONFIG_CHANGED=1

    log_success "SDDM configuration updated."
}

verify_sddm_configuration() {
    if [[ -L "$SDDM_CONFIG" ]] || ! sudo -n test -f "$SDDM_CONFIG"; then
        die "The resulting SDDM configuration is missing or unsafe." || return 1
    fi

    if ! sudo -n awk -v theme="$THEME_NAME" '
        {
            if ($0 ~ /^[[:space:]]*\[[^]]+\][[:space:]]*([#;].*)?$/) {
                section = $0
                sub(/^[[:space:]]*\[/, "", section)
                sub(/\].*$/, "", section)

                in_theme = (section == "Theme")

                if (in_theme) {
                    theme_sections++
                }

                next
            }

            if (in_theme && $0 ~ /^[[:space:]]*Current[[:space:]]*=/) {
                current_entries++

                value = $0
                sub(/^[[:space:]]*Current[[:space:]]*=[[:space:]]*/, "", value)
                sub(/[[:space:]]*[#;].*$/, "", value)

                if (value != theme) {
                    invalid = 1
                }
            }
        }

        END {
            if (invalid ||
                theme_sections != 1 ||
                current_entries != 1) {
                exit 1
            }
        }
    ' "$SDDM_CONFIG"; then
        die "The resulting SDDM Theme configuration failed verification." || return 1
    fi

    log_success "SDDM configuration verified."
}

verify_theme_installation() {
    local manifest_path="${THEME_DIRECTORY}/${THEME_MANIFEST}"

    if sudo -n test -L "$THEME_DIRECTORY" ||
       ! sudo -n test -d "$THEME_DIRECTORY"; then
        die "The installed theme directory is missing or unsafe." || return 1
    fi

    if sudo -n test -L "${THEME_DIRECTORY}/Main.qml" ||
       ! sudo -n test -f "${THEME_DIRECTORY}/Main.qml"; then
        die "The installed Main.qml file is missing or unsafe." || return 1
    fi

    if sudo -n test -L "${THEME_DIRECTORY}/metadata.desktop" ||
       ! sudo -n test -f "${THEME_DIRECTORY}/metadata.desktop"; then
        die "The installed metadata.desktop file is missing or unsafe." || return 1
    fi

    if sudo -n test -L "$manifest_path" ||
       ! sudo -n test -f "$manifest_path"; then
        die "The installed theme manifest is missing or unsafe." || return 1
    fi

    if ! sudo -n awk 'END { exit (NR == 2 ? 0 : 1) }' "$manifest_path"; then
        die "The installed theme manifest has an invalid structure." || return 1
    fi

    if ! sudo -n grep -Fxq "release=${UPSTREAM_RELEASE}" "$manifest_path"; then
        die "The installed theme release does not match the pinned release." || return 1
    fi

    if ! sudo -n grep -Fxq "sha256=${ARCHIVE_SHA256}" "$manifest_path"; then
        die "The installed theme manifest digest does not match." || return 1
    fi

    log_success "Installed theme structure and manifest verified."
}

commit_configuration() {
    if (( CONFIG_CHANGED == 1 )); then
        if [[ -n "$CONFIG_BACKUP" ]]; then
            if sudo -n rm -f -- "$CONFIG_BACKUP"; then
                CONFIG_BACKUP=""
            else
                log_warning "The SDDM configuration backup could not be removed: ${CONFIG_BACKUP}"
            fi
        fi

        CONFIG_CHANGED=0
    fi
}

main() {
    local parse_status
    local installation_state

    parse_arguments "$@"
    parse_status=$?

    case "$parse_status" in
        10)
            print_usage
            return 0
            ;;
        2)
            print_usage >&2
            return 2
            ;;
        0)
            ;;
        *)
            return 2
            ;;
    esac

    set -Eeuo pipefail
    IFS=$' \t\n'

    initialize_constants
    initialize_runtime_state

    trap cleanup EXIT

    log_info "Starting the HETFS Catppuccin SDDM theme installer."

    if ! check_environment; then
        return 1
    fi

    if ! download_release; then
        return 1
    fi

    if ! validate_archive; then
        return 1
    fi

    if ! extract_theme; then
        return 1
    fi

    if ! installation_state="$(get_installation_state)"; then
        die "Unable to determine the existing theme installation state." || return 1
    fi

    case "$installation_state" in
        NOT_INSTALLED)
            log_info "No existing HETFS-managed theme installation found."

            if ! install_theme; then
                return 1
            fi
            ;;
        INSTALLED_MATCHING)
            log_success "The expected theme release is already installed."
            ;;
        EXISTING_UNVERIFIED)
            die "An existing theme installation cannot be verified. Refusing to overwrite it." || return 1
            ;;
        UPGRADE_REQUIRED)
            die "A different theme release or archive digest is installed. Manual replacement is required." || return 1
            ;;
        UNSAFE)
            die "The existing theme destination is unsafe." || return 1
            ;;
        *)
            die "Unexpected theme installation state: ${installation_state}" || return 1
            ;;
    esac

    if ! configure_sddm; then
        return 1
    fi

    if ! verify_theme_installation; then
        return 1
    fi

    if ! verify_sddm_configuration; then
        return 1
    fi

    commit_configuration

    log_success "Catppuccin SDDM theme installation completed."
    log_info "Theme: ${THEME_NAME}"
    log_info "Location: ${THEME_DIRECTORY}"
    log_info "Configuration: ${SDDM_CONFIG}"
    log_info "SDDM was not restarted or enabled."

    return 0
}

if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
    main "$@"
    exit $?
fi
