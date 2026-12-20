#!/usr/bin/env bash
#
# HETFS Arch-Hyprland Installer
# Thunar file manager
#
# Repository:
#   https://github.com/hetfs/Arch-hyprland
#
# Minimum Bash: 4.4
#
# Responsibilities:
#   - Install Thunar and its supporting packages.
#   - Install thumbnail and archive integration.
#   - Provision GTK 3, Thunar, and XFCE configuration assets.
#   - Preserve existing user configuration files.
#
# Ownership:
#   - The parent installer owns orchestration and logging.
#   - Global_functions.sh owns package installation and verification.
#   - thunar_default.sh owns MIME/default-application associations.
#   - This module does not change the working directory or umask.
#   - This module does not create or manage installer logs.
#   - This module does not perform system upgrades.
#
# Usage:
#   ./thunar.sh
#   ./thunar.sh --help

set -Eeuo pipefail
IFS=$' \t\n'

# ============================================================
# Early runtime validation
# ============================================================

if (( BASH_VERSINFO[0] < 4 ||
      (BASH_VERSINFO[0] == 4 && BASH_VERSINFO[1] < 4) )); then
    printf '[ERROR] Bash 4.4 or newer is required.\n' >&2
    exit 1
fi

for early_command in dirname pwd; do
    if ! command -v "$early_command" >/dev/null 2>&1; then
        printf '[ERROR] Required command not found: %s\n' \
            "$early_command" >&2
        exit 1
    fi
done

# ============================================================
# Paths and package definitions
# ============================================================

readonly SCRIPT_NAME="${0##*/}"

readonly SCRIPT_DIR="$(
    cd -- "$(dirname -- "${BASH_SOURCE[0]}")" &&
        pwd -P
)"

readonly PROJECT_DIR="$(
    cd -- "${SCRIPT_DIR}/.." &&
        pwd -P
)"

readonly GLOBAL_FUNCTIONS="${SCRIPT_DIR}/Global_functions.sh"
readonly ASSETS_DIR="${PROJECT_DIR}/assets"

readonly -a REQUIRED_PACKAGES=(
    thunar
    thunar-volman
    tumbler
    ffmpegthumbnailer
    thunar-archive-plugin
    xarchiver
)

readonly -a CONFIG_DIRECTORIES=(
    gtk-3.0
    Thunar
    xfce4
)

FAILURES=0

TEMP_DIR=""
CONFIG_HOME=""

FILES_COPIED=0
FILES_PRESERVED=0
DIRECTORIES_CREATED=0
CONFIG_LINKS_SKIPPED=0

declare -A ASSET_LISTS=()

# ============================================================
# Output
# ============================================================

info() {
    printf '%s %s\n' "${INFO:-[INFO]}" "$*"
}

success() {
    printf '%s %s\n' "${OK:-[OK]}" "$*"
}

warning() {
    printf '%s %s\n' "${WARN:-[WARN]}" "$*" >&2
}

error() {
    printf '%s %s\n' "${ERROR:-[ERROR]}" "$*" >&2
}

print_usage() {
    cat <<EOF_USAGE
Usage:
  ${SCRIPT_NAME} [OPTIONS]

Install Thunar and its supporting packages from configured Arch repositories.

Packages:
  thunar
  thunar-volman
  tumbler
  ffmpegthumbnailer
  thunar-archive-plugin
  xarchiver

Configuration assets:
  assets/gtk-3.0/  -> \$XDG_CONFIG_HOME/gtk-3.0/
  assets/Thunar/   -> \$XDG_CONFIG_HOME/Thunar/
  assets/xfce4/    -> \$XDG_CONFIG_HOME/xfce4/

Options:
  -h, --help    Display this help message.

Only missing regular files are installed. Existing files and symlinks
are preserved. Destination directory symlinks are not traversed.

MIME defaults are configured separately by thunar_default.sh.
The parent installer owns logging and orchestration.
EOF_USAGE
}

# ============================================================
# Argument handling
# ============================================================

parse_arguments() {
    while (($# > 0)); do
        case "$1" in
            -h|--help)
                print_usage
                exit 0
                ;;
            *)
                error "Unknown option: $1"
                print_usage >&2
                exit 2
                ;;
        esac
    done
}

# ============================================================
# Shared library
# ============================================================

load_global_functions() {
    if [[ -L "$GLOBAL_FUNCTIONS" ||
          ! -f "$GLOBAL_FUNCTIONS" ||
          ! -r "$GLOBAL_FUNCTIONS" ]]; then
        error "Global_functions.sh is missing, unreadable, or a symbolic link: ${GLOBAL_FUNCTIONS}"
        return 1
    fi

    # shellcheck source=Global_functions.sh
    if ! source "$GLOBAL_FUNCTIONS"; then
        error "Failed to load Global_functions.sh."
        return 1
    fi

    return 0
}

# ============================================================
# Environment validation
# ============================================================

validate_environment() {
    local command_name

    if [[ ! -f /etc/arch-release ]]; then
        if [[ ! -r /etc/os-release ]] ||
           ! grep -Eq '^ID="?arch"?$' /etc/os-release; then
            error "This module requires Arch Linux."
            return 1
        fi
    fi

    require_not_root || return 1

    for command_name in \
        pacman \
        grep \
        find \
        mkdir \
        cp \
        mktemp \
        mv \
        rm \
        chmod; do
        require_command "$command_name" || return 1
    done

    if [[ -z "${HOME:-}" || ! -d "$HOME" ]]; then
        error "A valid HOME directory is required."
        return 1
    fi

    if ! pacman --version >/dev/null 2>&1; then
        error "pacman is not usable."
        return 1
    fi

    return 0
}

# ============================================================
# Temporary workspace
# ============================================================

cleanup() {
    local status=$?

    trap - EXIT

    if [[ -n "$TEMP_DIR" && -d "$TEMP_DIR" ]]; then
        rm -rf -- "$TEMP_DIR" ||
            warning "Could not remove temporary workspace: ${TEMP_DIR}"
    fi

    exit "$status"
}

create_workspace() {
    local temporary_root="${TMPDIR:-/tmp}"

    if [[ ! -d "$temporary_root" || -L "$temporary_root" ]]; then
        error "Temporary directory is missing or unsafe: ${temporary_root}"
        return 1
    fi

    if ! TEMP_DIR="$(mktemp -d "${temporary_root%/}/hetfs-thunar.XXXXXX")"; then
        error "Could not create a private temporary workspace."
        return 1
    fi

    if ! chmod 0700 -- "$TEMP_DIR"; then
        error "Could not secure the temporary workspace."
        return 1
    fi

    return 0
}

# ============================================================
# Package validation
# ============================================================

validate_package_list() {
    local package
    local -A seen=()

    for package in "${REQUIRED_PACKAGES[@]}"; do
        if ! validate_package_name "$package"; then
            error "Invalid package entry: ${package}"
            return 1
        fi

        if [[ -n "${seen[$package]+present}" ]]; then
            error "Duplicate package entry: ${package}"
            return 1
        fi

        seen["$package"]=1
    done

    return 0
}

# ============================================================
# Package availability
# ============================================================

validate_package_availability() {
    local package
    local missing=0

    info "Checking required package availability."

    for package in "${REQUIRED_PACKAGES[@]}"; do
        if is_package_installed "$package"; then
            info "Package already installed: ${package}"
            continue
        fi

        if pacman -Si -- "$package" >/dev/null 2>&1; then
            success "Package available: ${package}"
        else
            error "Package unavailable in configured repositories: ${package}"
            missing=$((missing + 1))
        fi
    done

    if (( missing > 0 )); then
        error "${missing} required package(s) are unavailable."
        error "Check the configured repositories and package databases."
        return 1
    fi

    return 0
}

# ============================================================
# Package installation
# ============================================================

install_thunar_packages() {
    local package

    info "Installing Thunar and supporting packages."

    for package in "${REQUIRED_PACKAGES[@]}"; do
        if install_package_pacman "$package"; then
            :
        else
            error "Required package operation failed: ${package}"
            FAILURES=$((FAILURES + 1))
        fi
    done

    if (( FAILURES > 0 )); then
        error "${FAILURES} required package operation(s) failed."
        return 1
    fi

    return 0
}

# ============================================================
# Configuration path resolution
# ============================================================

resolve_config_home() {
    local config_home="${XDG_CONFIG_HOME:-${HOME}/.config}"

    if [[ "$config_home" != /* ]]; then
        error "XDG_CONFIG_HOME must be an absolute path."
        return 1
    fi

    # Remove trailing slashes without turning '/' into an empty path.
    while [[ "$config_home" != "/" && "$config_home" == */ ]]; do
        config_home="${config_home%/}"
    done

    if [[ "$config_home" == "/" ]]; then
        error "XDG_CONFIG_HOME must not be the filesystem root."
        return 1
    fi

    printf '%s\n' "$config_home"
}

prepare_config_home() {
    if ! CONFIG_HOME="$(resolve_config_home)"; then
        return 1
    fi

    if [[ -L "$CONFIG_HOME" ]]; then
        if [[ ! -d "$CONFIG_HOME" ]]; then
            error "XDG configuration path is a broken or non-directory symlink: ${CONFIG_HOME}"
            return 1
        fi

        warning "XDG_CONFIG_HOME is a symlink; following the explicitly configured location."

    elif [[ -e "$CONFIG_HOME" && ! -d "$CONFIG_HOME" ]]; then
        error "XDG configuration path exists but is not a directory: ${CONFIG_HOME}"
        return 1

    elif [[ ! -d "$CONFIG_HOME" ]]; then
        if ! mkdir -p -- "$CONFIG_HOME"; then
            error "Could not create configuration directory: ${CONFIG_HOME}"
            return 1
        fi
    fi

    return 0
}

# ============================================================
# Configuration asset validation
# ============================================================

validate_configuration_assets() {
    local directory
    local source_directory
    local list_file
    local entry
    local file_count

    info "Validating repository configuration assets."

    if [[ -L "$ASSETS_DIR" || ! -d "$ASSETS_DIR" ]]; then
        error "Repository assets directory is missing or unsafe: ${ASSETS_DIR}"
        return 1
    fi

    for directory in "${CONFIG_DIRECTORIES[@]}"; do
        source_directory="${ASSETS_DIR}/${directory}"
        list_file="${TEMP_DIR}/assets-${directory}.list"

        if [[ -L "$source_directory" || ! -d "$source_directory" ]]; then
            error "Configuration asset directory is missing or unsafe: ${source_directory}"
            return 1
        fi

        if ! find -P "$source_directory" -mindepth 1 -print0 > "$list_file"; then
            error "Could not enumerate configuration assets: ${source_directory}"
            return 1
        fi

        file_count=0

        while IFS= read -r -d '' entry; do
            if [[ -L "$entry" ]]; then
                error "Symbolic links are not permitted in configuration assets: ${entry}"
                return 1

            elif [[ -f "$entry" ]]; then
                file_count=$((file_count + 1))

            elif [[ ! -d "$entry" ]]; then
                error "Unsupported configuration asset type: ${entry}"
                return 1
            fi
        done < "$list_file"

        if (( file_count == 0 )); then
            error "Configuration asset directory contains no regular files: ${source_directory}"
            return 1
        fi

        ASSET_LISTS["$directory"]="$list_file"

        success "Validated configuration assets: ${directory} (${file_count} file(s))"
    done

    return 0
}

# ============================================================
# Destination directory handling
# ============================================================

# Ensure a relative directory exists below a known destination root.
#
# Return:
#   0 - directory is ready
#   1 - an error occurred
#   2 - an existing symlink was encountered; skip this subtree
#
# Existing directory symlinks are never followed.

ensure_destination_directory() {
    local destination_root="$1"
    local relative_directory="$2"
    local current="$destination_root"
    local component

    local -a components=()
    local IFS='/'

    read -r -a components <<< "$relative_directory"

    for component in "${components[@]}"; do
        [[ -n "$component" ]] || continue

        if [[ "$current" == "/" ]]; then
            current="/${component}"
        else
            current="${current%/}/${component}"
        fi

        if [[ -L "$current" ]]; then
            warning "Preserving destination symlink and skipping its subtree: ${current}"
            CONFIG_LINKS_SKIPPED=$((CONFIG_LINKS_SKIPPED + 1))
            return 2
        fi

        if [[ -e "$current" ]]; then
            if [[ ! -d "$current" ]]; then
                error "Configuration destination conflicts with a directory: ${current}"
                return 1
            fi
        else
            if ! mkdir -- "$current"; then
                error "Could not create configuration directory: ${current}"
                return 1
            fi

            DIRECTORIES_CREATED=$((DIRECTORIES_CREATED + 1))
        fi
    done

    return 0
}

# ============================================================
# Configuration file provisioning
# ============================================================

copy_missing_configuration_file() {
    local source_file="$1"
    local destination_file="$2"
    local destination_parent="${destination_file%/*}"
    local temporary_file=""

    # Existing files, directories, and symlinks are user-owned state.
    # Never replace them or follow them.

    if [[ -L "$destination_file" || -e "$destination_file" ]]; then
        if [[ -d "$destination_file" && ! -L "$destination_file" ]]; then
            error "Configuration destination conflicts with a file: ${destination_file}"
            return 1
        fi

        FILES_PRESERVED=$((FILES_PRESERVED + 1))
        return 0
    fi

    if ! temporary_file="$(mktemp "${destination_parent%/}/.hetfs-thunar.XXXXXX")"; then
        error "Could not create a temporary configuration file in: ${destination_parent}"
        return 1
    fi

    if ! cp --preserve=timestamps -- "$source_file" "$temporary_file"; then
        rm -f -- "$temporary_file" || true
        error "Could not stage configuration file: ${source_file}"
        return 1
    fi

    # These are configuration data files, not executables.
    if ! chmod 0644 -- "$temporary_file"; then
        rm -f -- "$temporary_file" || true
        error "Could not set configuration file permissions: ${temporary_file}"
        return 1
    fi

    # Publish the complete staged file with a same-directory rename.
    # GNU mv -n refuses to replace an existing destination.

    if ! mv -nT -- "$temporary_file" "$destination_file"; then
        rm -f -- "$temporary_file" || true

        if [[ -L "$destination_file" || -e "$destination_file" ]]; then
            FILES_PRESERVED=$((FILES_PRESERVED + 1))
            return 0
        fi

        error "Could not publish configuration file: ${destination_file}"
        return 1
    fi

    # GNU mv -n may return success when it skips an existing target.
    # The staged path must disappear for the move to count as successful.

    if [[ -e "$temporary_file" ]]; then
        rm -f -- "$temporary_file" || true

        if [[ -L "$destination_file" || -e "$destination_file" ]]; then
            FILES_PRESERVED=$((FILES_PRESERVED + 1))
            return 0
        fi

        error "Configuration file was not published: ${destination_file}"
        return 1
    fi

    FILES_COPIED=$((FILES_COPIED + 1))
    return 0
}

install_config_directory() {
    local directory="$1"
    local source_directory="${ASSETS_DIR}/${directory}"
    local destination_directory="$2"
    local list_file="${ASSET_LISTS[$directory]}"

    local source_entry
    local relative_path
    local destination_path
    local relative_parent
    local result
    local directory_failures=0

    if [[ -L "$destination_directory" ]]; then
        warning "Preserving configuration directory symlink: ${destination_directory}"
        CONFIG_LINKS_SKIPPED=$((CONFIG_LINKS_SKIPPED + 1))
        return 0
    fi

    if [[ -e "$destination_directory" ]]; then
        if [[ ! -d "$destination_directory" ]]; then
            error "Configuration destination exists but is not a directory: ${destination_directory}"
            return 1
        fi
    else
        if ! mkdir -p -- "$destination_directory"; then
            error "Could not create configuration directory: ${destination_directory}"
            return 1
        fi

        DIRECTORIES_CREATED=$((DIRECTORIES_CREATED + 1))
    fi

    info "Provisioning configuration directory: ${directory}"

    while IFS= read -r -d '' source_entry; do
        # Recheck source type immediately before using it.

        if [[ -L "$source_entry" ]]; then
            error "Configuration asset became a symbolic link: ${source_entry}"
            directory_failures=$((directory_failures + 1))
            continue
        fi

        relative_path="${source_entry#"${source_directory}/"}"

        if [[ -z "$relative_path" ||
              "$relative_path" == "$source_entry" ||
              ! "$relative_path" =~ ^[A-Za-z0-9._/-]+$ ]]; then
            error "Configuration asset has an invalid relative path: ${source_entry}"
            directory_failures=$((directory_failures + 1))
            continue
        fi

        destination_path="${destination_directory%/}/${relative_path}"

        if [[ -d "$source_entry" ]]; then
            if ensure_destination_directory "$destination_directory" "$relative_path"; then
                :
            else
                result=$?

                if (( result != 2 )); then
                    directory_failures=$((directory_failures + 1))
                fi
            fi

            continue
        fi

        if [[ ! -f "$source_entry" ]]; then
            error "Configuration asset is no longer a regular file: ${source_entry}"
            directory_failures=$((directory_failures + 1))
            continue
        fi

        relative_parent="${relative_path%/*}"

        if [[ "$relative_parent" != "$relative_path" ]]; then
            if ensure_destination_directory "$destination_directory" "$relative_parent"; then
                :
            else
                result=$?

                if (( result == 2 )); then
                    continue
                fi

                directory_failures=$((directory_failures + 1))
                continue
            fi
        fi

        if ! copy_missing_configuration_file "$source_entry" "$destination_path"; then
            directory_failures=$((directory_failures + 1))
        fi

    done < "$list_file"

    if (( directory_failures > 0 )); then
        error "${directory} configuration provisioning had ${directory_failures} failure(s)."
        return 1
    fi

    success "Configuration processed: ${directory}"

    return 0
}

install_thunar_configuration() {
    local directory
    local destination
    local config_failures=0

    prepare_config_home || return 1

    info "Using configuration directory: ${CONFIG_HOME}"

    for directory in "${CONFIG_DIRECTORIES[@]}"; do
        destination="${CONFIG_HOME%/}/${directory}"

        if install_config_directory "$directory" "$destination"; then
            :
        else
            config_failures=$((config_failures + 1))
        fi
    done

    if (( config_failures > 0 )); then
        error "Configuration provisioning completed with ${config_failures} failure(s)."
        return 1
    fi

    success "Thunar configuration provisioning completed."

    info "New files: ${FILES_COPIED}; existing files preserved: ${FILES_PRESERVED}; directories created: ${DIRECTORIES_CREATED}."

    if (( CONFIG_LINKS_SKIPPED > 0 )); then
        warning "Skipped ${CONFIG_LINKS_SKIPPED} destination symlink path(s)."
    fi

    return 0
}

# ============================================================
# Main
# ============================================================

main() {
    parse_arguments "$@"

    load_global_functions || return 1
    validate_environment || return 1
    validate_package_list || return 1
    create_workspace || return 1

    printf '\n%s Installing Thunar and supporting packages.\n' \
        "${NOTE:-[NOTE]}"

    # Validate repository assets before installing packages so a broken
    # checkout cannot leave the system partially modified.

    validate_configuration_assets || return 1
    validate_package_availability || return 1
    install_thunar_packages || return 1
    install_thunar_configuration || return 1

    printf '\n'
    success "Thunar installation and configuration completed."
    info "MIME defaults are handled separately by thunar_default.sh."

    return 0
}

# The parent installer executes modules in separate Bash processes.
if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
    trap cleanup EXIT
    main "$@"
fi
