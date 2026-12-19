#!/usr/bin/env bash
#
# HETFS Arch-Hyprland Installer
# GTK themes and icons
#
# Repository:
#   https://github.com/hetfs/Arch-hyprland
#
# Catppuccin GTK:
#   https://github.com/catppuccin/gtk
#   Release: v1.0.3 (final official release)
#
# Additional GTK themes and icons:
#   https://github.com/JaKooLit/GTK-themes-icons
#   Commit: 1ee8d6bbe9745fd4be580a7621e2d611b00f4967
#
# Minimum Bash: 4.4
#
# Responsibilities:
#   - Install Catppuccin GTK (default: Mocha Mauve).
#   - Install additional GTK themes and icon collections.
#   - Validate downloads and archive contents before extraction.
#   - Support optional pinned SHA-256 verification.
#   - Preserve existing user files and theme directories.
#
# Ownership:
#   - Parent installer owns execution order.
#   - Parent installer owns logging and output capture.
#   - Parent installer owns user interaction.
#   - Parent installer owns system update policy.
#   - Parent installer owns file-permission policy.
#   - This script does not change the caller's working directory.
#   - This script does not override the caller's umask.
#   - This script does not configure the active GTK theme.
#   - This script does not modify GTK4/Libadwaita settings.
#   - This script does not perform system upgrades.
#   - This script does not create log files.
#
# Package provenance note:
#   All dependencies (curl, python) are available in official
#   Arch repositories. Installations use install_package_pacman()
#   rather than the AUR helper, so no yay/paru installation is
#   required. Extraction uses Python's tarfile and zipfile
#   modules; neither the tar nor the unzip binary is required.
#
# Strict mode note:
#   --strict requires the checksum pins in the
#   CATPPUCCIN_SHA256 map and the GTK_COLLECTION_SHA256
#   variable to be populated with verified hashes before
#   use. Both are shipped empty, so --strict fails closed
#   at the first checksum verification. This is intentional:
#   the option is not operational until the pins are
#   supplied. Regular (non-strict) invocations continue
#   under HTTPS with pinned upstream version/commit.
#
# Sudo note:
#   sudo -v is called in check_requirements(). It fails
#   early if credentials cannot be obtained and primes the
#   timestamp so the first install_package_pacman() sudo
#   call does not prompt mid-pipeline in the parent
#   installer's tee context.
#
# Entry-point note:
#   main is called in a conditional context so that
#   expected non-zero returns from main do not trigger the
#   ERR trap. This is paired with explicit status
#   forwarding in the entry-point block. All failure paths
#   inside main and its callees are handled explicitly;
#   set -e behavior inside main is not relied upon.
#
# Budget exhaustion on staging cleanup failure:
#   If a staging directory cannot be removed, the leftover
#   extracted data still occupies disk but the extracted
#   size has already been subtracted from the budget. To
#   keep the budget meaningful as an aggregate disk-usage
#   bound, the remaining budget is exhausted on cleanup
#   failure: subsequent archives cannot consume further
#   extraction allowance while the leftover data remains
#   on disk. The temporary directory tree itself is
#   removed at process exit by the cleanup trap.
#
# Dry-run note:
#   This script does not implement a dry-run path. The
#   parent installer must not invoke it in dry-run mode.
#
# Requirements:
#   - Bash 4.4+
#   - Arch Linux
#   - Non-root execution
#   - Global_functions.sh alongside this script
#   - pacman, sudo, dirname, grep
#   - Python 3.9+ (installed if missing; version checked after install)
#
# Usage:
#   ./gtk_themes.sh
#   ./gtk_themes.sh --flavor mocha --accent mauve
#   ./gtk_themes.sh --flavor frappe --accent blue
#   ./gtk_themes.sh --strict
#   ./gtk_themes.sh --no-collection
#   ./gtk_themes.sh --help
#
# Exit codes:
#   0 - Success
#   1 - Installation or runtime failure
#   2 - Invalid command-line usage

set -Eeuo pipefail
IFS=$' \t\n'

# ============================================================
# Early runtime validation
# ============================================================

# dirname is used below to resolve SCRIPT_DIR before the
# shared library is sourced.
if ! command -v dirname >/dev/null 2>&1; then
    printf '[ERROR] Required command not found: dirname\n' >&2
    exit 1
fi

if (( BASH_VERSINFO[0] < 4 ||
      (BASH_VERSINFO[0] == 4 && BASH_VERSINFO[1] < 4) )); then
    printf '[ERROR] Bash 4.4 or newer is required.\n' >&2
    exit 1
fi

if (( EUID == 0 )); then
    printf '[ERROR] Do not run this script as root.\n' >&2
    printf '[ERROR] Run it using your regular user account.\n' >&2
    exit 1
fi

# ============================================================
# Configuration
# ============================================================

readonly SCRIPT_NAME="${0##*/}"

readonly DEFAULT_FLAVOR="mocha"
readonly DEFAULT_ACCENT="mauve"

readonly CATPPUCCIN_RELEASE="v1.0.3"
readonly CATPPUCCIN_REPOSITORY="catppuccin/gtk"

readonly GTK_COLLECTION_REPOSITORY="JaKooLit/GTK-themes-icons"
readonly GTK_COLLECTION_COMMIT="1ee8d6bbe9745fd4be580a7621e2d611b00f4967"

readonly MAX_THEME_ARCHIVE_SIZE=$((16 * 1024 * 1024))
readonly MAX_THEME_EXTRACTED_SIZE=$((64 * 1024 * 1024))

readonly MAX_COLLECTION_ARCHIVE_SIZE=$((128 * 1024 * 1024))
readonly MAX_COLLECTION_EXTRACTED_SIZE=$((256 * 1024 * 1024))

readonly MAX_ARCHIVE_ENTRIES=8192
readonly DOWNLOAD_TIMEOUT=300
readonly EXTRACTION_TIMEOUT=300

# Optional SHA-256 pins.
#
# --strict requires the pins below to be populated with
# verified hashes. Both are shipped empty, so --strict
# fails closed at the first checksum verification. This
# is intentional: strict mode is not operational until
# the pins are supplied. Non-strict invocations continue
# under HTTPS with pinned upstream version/commit.
#
# Catppuccin key format:
#   flavor-accent
#
# Example:
#   [mocha-mauve]="64-character-hexadecimal-sha256"
#
# Do not use guessed or unverified hashes.

declare -A CATPPUCCIN_SHA256=(
    # [mocha-mauve]=""
)

GTK_COLLECTION_SHA256=""

# ============================================================
# Script paths
# ============================================================

readonly SCRIPT_DIR="$(
    cd -- "$(dirname -- "${BASH_SOURCE[0]}")" &&
        pwd -P
)"

readonly GLOBAL_FUNCTIONS="${SCRIPT_DIR}/Global_functions.sh"

# ============================================================
# Dependency packages
# ============================================================
#
# All of these are in official Arch repositories. The module
# installs them via install_package_pacman() rather than
# install_package(), so no AUR helper is required.
#
# Extraction uses Python's tarfile and zipfile libraries.
# Neither the tar binary nor the unzip binary is invoked.
# gtk-engine-murrine is AUR-only and is deliberately
# excluded; neither the Catppuccin release archive nor the
# JaKooLit collection requires it to install or load.

readonly -a DEPENDENCY_PACKAGES=(
    curl
    python
)

readonly -a DEPENDENCY_COMMANDS=(
    curl
    python3
    sha256sum
    find
    mktemp
    stat
    timeout
    mv
    realpath
)

# ============================================================
# Runtime state
# ============================================================

FLAVOR="$DEFAULT_FLAVOR"
ACCENT="$DEFAULT_ACCENT"

STRICT=false
INSTALL_COLLECTION=true

DATA_HOME=""
THEMES_DIRECTORY=""
LEGACY_THEMES_DIRECTORY=""
ICONS_DIRECTORY=""

TEMP_DIR=""
INSTALLED_THEME_NAME=""

CATPPUCCIN_STATUS="not run"
COLLECTION_STATUS="not run"

# Cumulative extracted-size budget for the collection.
# Shared across all nested archives so that multiple
# small archives cannot exceed the intended aggregate
# extraction limit even though each individually fits
# inside MAX_COLLECTION_EXTRACTED_SIZE.
COLLECTION_EXTRACTED_BUDGET=0

# ============================================================
# Output
# ============================================================
#
# These helpers use the shared library's color variables when
# available and fall back to plain-text labels when the
# library has not been sourced yet (argument handling and
# early validation paths). This keeps labels grep-consistent
# in logs and CI while honoring TTY coloring.

print_info() {
    printf '%s %s\n' "${INFO:-[INFO]}" "$*"
}

print_success() {
    printf '%s %s\n' "${OK:-[OK]}" "$*"
}

print_warning() {
    printf '%s %s\n' "${WARN:-[WARN]}" "$*" >&2
}

print_error() {
    printf '%s %s\n' "${ERROR:-[ERROR]}" "$*" >&2
}

# ============================================================
# Cleanup and traps
# ============================================================

cleanup() {
    local status=$?

    if [[ -n "$TEMP_DIR" && -d "$TEMP_DIR" ]]; then
        if ! rm -rf -- "$TEMP_DIR"; then
            print_warning "Unable to remove temporary directory: $TEMP_DIR"

            if (( status == 0 )); then
                status=1
            fi
        fi
    fi

    return "$status"
}

handle_error() {
    local status=$?
    local line="${1:-unknown}"
    local command="${2:-unknown}"

    print_error "Unexpected failure (exit $status) at line $line."
    print_error "Command: $command"

    exit "$status"
}

trap cleanup EXIT
trap 'handle_error "$LINENO" "$BASH_COMMAND"' ERR
trap 'print_warning "Installation interrupted."; exit 130' INT
trap 'print_warning "Installation terminated."; exit 143' TERM

# ============================================================
# Argument handling
# ============================================================

show_help() {
    cat <<EOF
${SCRIPT_NAME}

Install Catppuccin GTK and additional GTK themes/icons.

Usage:
  ./${SCRIPT_NAME} [OPTIONS]

Options:
  --flavor NAME      Catppuccin flavor (default: ${DEFAULT_FLAVOR})
  --accent NAME      Catppuccin accent (default: ${DEFAULT_ACCENT})
  --strict           Require a pinned SHA-256 for every downloaded archive
  --no-collection    Install only the Catppuccin GTK theme
  -h, --help         Display this help message

Available flavors:
  latte
  frappe
  macchiato
  mocha

Available accents:
  rosewater
  flamingo
  pink
  mauve
  red
  maroon
  peach
  yellow
  green
  teal
  sky
  sapphire
  blue
  lavender

Defaults:
  Flavor: ${DEFAULT_FLAVOR}
  Accent: ${DEFAULT_ACCENT}

Note:
  --strict requires the checksum pins in the configuration to
  be populated. With the shipped empty pins, every --strict
  run will fail at the first checksum verification. This is
  deliberate fail-closed behavior.

Examples:
  ./${SCRIPT_NAME}
  ./${SCRIPT_NAME} --flavor mocha --accent mauve
  ./${SCRIPT_NAME} --flavor frappe --accent blue
  ./${SCRIPT_NAME} --no-collection
  ./${SCRIPT_NAME} --strict

The installer does not change your active GTK theme.
EOF
}

parse_arguments() {
    while (( $# > 0 )); do
        case "$1" in
            --flavor)
                if (( $# < 2 )) || [[ -z "$2" ]]; then
                    print_error "--flavor requires a value."
                    return 2
                fi

                FLAVOR="$2"
                shift 2
                ;;

            --accent)
                if (( $# < 2 )) || [[ -z "$2" ]]; then
                    print_error "--accent requires a value."
                    return 2
                fi

                ACCENT="$2"
                shift 2
                ;;

            --strict)
                STRICT=true
                shift
                ;;

            --no-collection)
                INSTALL_COLLECTION=false
                shift
                ;;

            -h|--help)
                show_help
                exit 0
                ;;

            *)
                print_error "Unknown option: $1"
                show_help >&2
                return 2
                ;;
        esac
    done
}

contains() {
    local needle="$1"
    local item

    shift

    for item in "$@"; do
        if [[ "$item" == "$needle" ]]; then
            return 0
        fi
    done

    return 1
}

validate_selection() {
    local -a flavors=(
        latte
        frappe
        macchiato
        mocha
    )

    local -a accents=(
        rosewater
        flamingo
        pink
        mauve
        red
        maroon
        peach
        yellow
        green
        teal
        sky
        sapphire
        blue
        lavender
    )

    if ! contains "$FLAVOR" "${flavors[@]}"; then
        print_error "Invalid Catppuccin flavor: $FLAVOR"
        return 1
    fi

    if ! contains "$ACCENT" "${accents[@]}"; then
        print_error "Invalid Catppuccin accent: $ACCENT"
        return 1
    fi
}

# ============================================================
# Platform and shared library
# ============================================================

check_requirements() {
    if [[ ! -f /etc/arch-release ]]; then
        # /etc/os-release fallback. grep is checked inline
        # because the shared library is not yet sourced.
        if ! command -v grep >/dev/null 2>&1; then
            print_error "Required command not found: grep"
            return 1
        fi

        if [[ ! -r /etc/os-release ]] ||
           ! grep -Eq '^ID="?arch"?$' /etc/os-release; then
            print_error "This installer supports Arch Linux only."
            return 1
        fi
    fi

    if [[ -z "${HOME:-}" || ! -d "$HOME" ]]; then
        print_error "A valid user home directory is required."
        return 1
    fi

    if [[ -L "$GLOBAL_FUNCTIONS" ||
          ! -f "$GLOBAL_FUNCTIONS" ||
          ! -r "$GLOBAL_FUNCTIONS" ]]; then
        print_error "Global_functions.sh is missing, unreadable, or a symlink."
        return 1
    fi

    # shellcheck source=Global_functions.sh
    if ! source "$GLOBAL_FUNCTIONS"; then
        print_error "Failed to load Global_functions.sh."
        return 1
    fi

    require_not_root || return 1
    require_command pacman || return 1
    require_command sudo || return 1

    # sudo -v fails early if credentials cannot be obtained
    # and primes the timestamp so the first install_package_pacman
    # call does not prompt mid-pipeline.
    if ! sudo -v; then
        print_error "sudo authentication failed."
        return 1
    fi

    print_success "Platform and shared library validated."
}

# ============================================================
# Dependency validation
# ============================================================

validate_dependencies() {
    local package
    local -A seen=()

    for package in "${DEPENDENCY_PACKAGES[@]}"; do
        if ! validate_package_name "$package"; then
            printf '%s Invalid dependency package: %s\n' \
                "$ERROR" "$package" >&2
            return 1
        fi

        if [[ -n "${seen[$package]:-}" ]]; then
            printf '%s Duplicate dependency package: %s\n' \
                "$ERROR" "$package" >&2
            return 1
        fi

        seen["$package"]=1
    done

    return 0
}

# ============================================================
# Dependency management
# ============================================================

# install_package_pacman() prints its own per-package
# progress and completion messages, and skips packages
# already installed. This function adds only the collection
# heading and failure reporting.

ensure_dependencies() {
    local package
    local command_name
    local python_version

    print_info "Checking installation dependencies..."

    for package in "${DEPENDENCY_PACKAGES[@]}"; do
        if ! install_package_pacman "$package"; then
            print_error "Unable to install dependency: $package"
            return 1
        fi
    done

    for command_name in "${DEPENDENCY_COMMANDS[@]}"; do
        require_command "$command_name" || return 1
    done

    # Python 3.9+ is required. The check runs after the
    # python package has been installed, so on a fresh
    # system this is a sanity check against the repos.
    if ! python_version="$(python3 -c '
import sys
print(".".join(map(str, sys.version_info[:3])))
sys.exit(0 if sys.version_info >= (3, 9) else 1)
' 2>/dev/null)"; then
        print_error "Python 3.9 or newer is required. Found: ${python_version:-unknown}"
        return 1
    fi

    print_success "Dependencies verified."
}

# ============================================================
# Destination directories
# ============================================================

initialize_directories() {
    local directory

    DATA_HOME="${XDG_DATA_HOME:-$HOME/.local/share}"

    if [[ "$DATA_HOME" != /* ]]; then
        print_warning "XDG_DATA_HOME is not absolute. Using the default data directory."
        DATA_HOME="$HOME/.local/share"
    fi

    mkdir -p -- "$DATA_HOME" || {
        print_error "Unable to create data directory: $DATA_HOME"
        return 1
    }

    DATA_HOME="$(realpath -e -- "$DATA_HOME")" || {
        print_error "Unable to resolve data directory."
        return 1
    }

    THEMES_DIRECTORY="$DATA_HOME/themes"
    LEGACY_THEMES_DIRECTORY="$HOME/.themes"
    ICONS_DIRECTORY="$HOME/.icons"

    for directory in \
        "$THEMES_DIRECTORY" \
        "$LEGACY_THEMES_DIRECTORY" \
        "$ICONS_DIRECTORY"; do

        mkdir -p -- "$directory" || {
            print_error "Unable to create directory: $directory"
            return 1
        }

        directory="$(realpath -e -- "$directory")" || {
            print_error "Unable to resolve directory."
            return 1
        }

        if [[ ! -d "$directory" || ! -w "$directory" ]]; then
            print_error "Directory is not writable: $directory"
            return 1
        fi
    done

    # Resolve destination paths after directory creation.
    # initialize_directories() is called via `|| return 1`,
    # so the caller does not depend on set -e to catch
    # failures here. Handle each realpath explicitly.
    THEMES_DIRECTORY="$(realpath -e -- "$THEMES_DIRECTORY")" || {
        print_error "Unable to resolve themes directory."
        return 1
    }

    LEGACY_THEMES_DIRECTORY="$(realpath -e -- "$LEGACY_THEMES_DIRECTORY")" || {
        print_error "Unable to resolve legacy themes directory."
        return 1
    }

    ICONS_DIRECTORY="$(realpath -e -- "$ICONS_DIRECTORY")" || {
        print_error "Unable to resolve icons directory."
        return 1
    }

    # Keep the main staging directory on the same filesystem
    # as the Catppuccin destination.
    TEMP_DIR="$(
        mktemp -d "$DATA_HOME/.hetfs-gtk-themes.XXXXXXXX"
    )" || {
        print_error "Unable to create a temporary directory."
        return 1
    }

    chmod 700 "$TEMP_DIR" || return 1

    print_success "Destination directories initialized."
}

# ============================================================
# Download handling
# ============================================================

download_file() {
    local url="$1"
    local destination="$2"
    local maximum_size="$3"
    local size

    if [[ -e "$destination" || -L "$destination" ]]; then
        print_error "Download destination already exists: $destination"
        return 1
    fi

    if ! curl \
        --fail \
        --location \
        --silent \
        --show-error \
        --retry 3 \
        --connect-timeout 15 \
        --max-time "$DOWNLOAD_TIMEOUT" \
        --proto '=https' \
        --proto-redir '=https' \
        --tlsv1.2 \
        --max-filesize "$maximum_size" \
        --output "$destination" \
        "$url"; then

        print_error "Download failed: $url"
        return 1
    fi

    size="$(stat -c '%s' -- "$destination")" || {
        print_error "Unable to determine downloaded file size."
        return 1
    }

    if (( size == 0 )); then
        print_error "Downloaded file is empty."
        return 1
    fi

    if (( size > maximum_size )); then
        print_error "Downloaded file exceeds the size limit."
        return 1
    fi

    print_success "Download completed (${size} bytes)."
}

# ============================================================
# Checksum verification
# ============================================================

verify_checksum() {
    local file="$1"
    local expected="$2"
    local label="$3"

    local actual

    if [[ -z "$expected" ]]; then
        if [[ "$STRICT" == true ]]; then
            print_error "No pinned SHA-256 configured for: $label"
            return 1
        fi

        print_warning "No pinned SHA-256 configured for: $label"
        print_warning "Continuing with HTTPS and pinned upstream version/commit."
        return 0
    fi

    if [[ ! "$expected" =~ ^[[:xdigit:]]{64}$ ]]; then
        print_error "Invalid SHA-256 configuration for: $label"
        return 1
    fi

    expected="${expected,,}"

    actual="$(sha256sum -- "$file")" || {
        print_error "Unable to calculate SHA-256: $label"
        return 1
    }

    actual="${actual%% *}"
    actual="${actual,,}"

    if [[ "$actual" != "$expected" ]]; then
        print_error "SHA-256 verification failed: $label"
        print_error "Expected: $expected"
        print_error "Actual:   $actual"
        return 1
    fi

    print_success "SHA-256 verified: $label"
}

# ============================================================
# Safe archive extraction
# ============================================================

# Extract regular files and directories only.
#
# Rejected:
#   - Absolute paths
#   - Parent-directory traversal
#   - Backslash-based paths
#   - Duplicate entries
#   - File/directory path conflicts
#   - Symbolic links
#   - Hard links
#   - Device files
#   - Unsupported archive entries
#   - Excessive archive entry counts
#   - Excessive extracted size
#
# On success, prints the total extracted size in bytes
# to stdout. On failure, prints an error message to
# stderr and exits non-zero.
#
# Extraction occurs in a private staging directory.

safe_extract_archive() {
    local archive="$1"
    local destination="$2"
    local maximum_size="$3"

    timeout "$EXTRACTION_TIMEOUT" \
        python3 - "$archive" "$destination" "$maximum_size" "$MAX_ARCHIVE_ENTRIES" <<'PY'
import sys
import tarfile
import zipfile
from pathlib import Path, PurePosixPath

archive = Path(sys.argv[1])
destination = Path(sys.argv[2])
maximum_size = int(sys.argv[3])
maximum_entries = int(sys.argv[4])

destination.mkdir(parents=True, exist_ok=True)

seen = {}
total_size = 0

def normalize_path(name):
    if not name or "\x00" in name or "\\" in name:
        raise ValueError(f"Invalid archive path: {name!r}")

    path = PurePosixPath(name)

    if path.is_absolute() or ".." in path.parts:
        raise ValueError(f"Unsafe archive path: {name!r}")

    parts = tuple(part for part in path.parts if part not in ("", "."))

    if not parts:
        return None

    return PurePosixPath(*parts)

def register_path(path, kind):
    key = path.as_posix()

    if key in seen:
        raise ValueError(f"Duplicate archive entry: {key}")

    parent = path.parent

    while parent != PurePosixPath("."):
        parent_key = parent.as_posix()

        if seen.get(parent_key) == "file":
            raise ValueError(f"File used as a parent directory: {parent_key}")

        parent = parent.parent

    if kind == "file":
        prefix = key + "/"

        for existing in seen:
            if existing.startswith(prefix):
                raise ValueError(f"File conflicts with existing child path: {key}")

    seen[key] = kind

def output_path(path):
    target = destination.joinpath(*path.parts)

    if not target.resolve().is_relative_to(destination.resolve()):
        raise ValueError(f"Archive path escapes destination: {path}")

    return target

def account(size):
    global total_size

    total_size += size

    if total_size > maximum_size:
        raise ValueError("Archive exceeds the extraction size limit.")

def write_file(target, source, size):
    target.parent.mkdir(parents=True, exist_ok=True)

    with target.open("xb") as output:
        remaining = size

        while remaining:
            chunk = source.read(min(1024 * 1024, remaining))

            if not chunk:
                raise ValueError(f"Unexpected end of archive data: {target}")

            output.write(chunk)
            remaining -= len(chunk)

        if source.read(1):
            raise ValueError(f"Archive entry exceeds declared size: {target}")

def extract_zip():
    with zipfile.ZipFile(archive) as bundle:
        items = bundle.infolist()

        if len(items) > maximum_entries:
            raise ValueError("Archive contains too many entries.")

        prepared = []

        # Validate every entry before writing any content.
        for item in items:
            path = normalize_path(item.filename)

            if path is None:
                continue

            mode = (item.external_attr >> 16) & 0xFFFF
            file_type = mode & 0o170000

            if file_type not in (0, 0o040000, 0o100000):
                raise ValueError(f"Unsupported ZIP entry type: {path}")

            if item.flag_bits & 0x1:
                raise ValueError(f"Encrypted ZIP entry is not supported: {path}")

            kind = "directory" if item.is_dir() else "file"

            register_path(path, kind)

            if kind == "file":
                account(item.file_size)

            prepared.append((item, path, kind))

        for item, path, kind in prepared:
            target = output_path(path)

            if kind == "directory":
                target.mkdir(parents=True, exist_ok=True)
                continue

            with bundle.open(item) as source:
                write_file(target, source, item.file_size)

def extract_tar():
    with tarfile.open(archive, mode="r:*") as bundle:
        members = bundle.getmembers()

        if len(members) > maximum_entries:
            raise ValueError("Archive contains too many entries.")

        prepared = []

        # Validate every entry before writing any content.
        for item in members:
            path = normalize_path(item.name)

            if path is None:
                continue

            if item.isdir():
                kind = "directory"
            elif item.isfile():
                kind = "file"
            else:
                raise ValueError(f"Unsupported TAR entry type: {path}")

            register_path(path, kind)

            if kind == "file":
                account(item.size)

            prepared.append((item, path, kind))

        for item, path, kind in prepared:
            target = output_path(path)

            if kind == "directory":
                target.mkdir(parents=True, exist_ok=True)
                continue

            source = bundle.extractfile(item)

            if source is None:
                raise ValueError(f"Unable to read TAR entry: {path}")

            with source:
                write_file(target, source, item.size)

try:
    if zipfile.is_zipfile(archive):
        extract_zip()
    elif tarfile.is_tarfile(archive):
        extract_tar()
    else:
        raise ValueError("Unsupported or invalid archive format.")
    print(total_size)
except Exception as error:
    print(f"[ERROR] Archive extraction failed: {error}", file=sys.stderr)
    sys.exit(1)
PY
}

# ============================================================
# Directory inspection
# ============================================================

# List entries of a directory into a temporary file, then
# map that file into an array. This propagates find's
# exit status, which process-substitution would silently
# swallow. Returns non-zero on find failure, cleanup
# failure, or any unexpected layout condition.
#
# Temp file cleanup is checked: a leftover listing file
# under the private staging directory is worth reporting
# rather than silently ignoring. There is no accumulated
# state to preserve here, so a cleanup failure is treated
# as a function-level failure.

single_subdirectory() {
    local directory="$1"
    local list_file
    local -a entries=()

    list_file="$(mktemp "$TEMP_DIR/find.XXXXXXXX")" || {
        print_error "Unable to create temporary list file."
        return 1
    }

    if ! find "$directory" -mindepth 1 -maxdepth 1 -print0 > "$list_file"; then
        if ! rm -f -- "$list_file"; then
            print_warning "Unable to remove temporary listing file: $list_file"
        fi
        print_error "Failed to list directory: $directory"
        return 1
    fi

    mapfile -d '' -t entries < "$list_file"

    if ! rm -f -- "$list_file"; then
        print_warning "Unable to remove temporary listing file: $list_file"
        return 1
    fi

    if (( ${#entries[@]} != 1 )); then
        return 1
    fi

    if [[ ! -d "${entries[0]}" || -L "${entries[0]}" ]]; then
        return 1
    fi

    printf '%s' "${entries[0]}"
}

# ============================================================
# No-clobber installation
# ============================================================

# Return values:
#   0 = moved successfully
#   1 = operation failed
#   2 = destination already exists or appeared concurrently
#
# GNU mv -Tn prevents replacing an existing destination.
# The source existence check distinguishes a no-op from a move.

move_no_replace() {
    local source="$1"
    local destination="$2"

    if [[ -e "$destination" || -L "$destination" ]]; then
        return 2
    fi

    if ! mv -Tn -- "$source" "$destination"; then
        return 1
    fi

    if [[ -e "$source" || -L "$source" ]]; then
        return 2
    fi

    return 0
}

# Install every entry from a staging directory into the
# destination directory, preserving existing entries.
#
# The staging directory listing is captured to a file
# first so that find failures are detected rather than
# silently treated as an empty directory.
#
# Temp file cleanup failure increments the accumulated
# failures counter rather than returning early, so the
# per-entry failure tally from the loop above is preserved.

install_staged_entries() {
    local stage="$1"
    local destination="$2"

    local list_file
    local entry
    local name
    local result

    local failures=0

    list_file="$(mktemp "$TEMP_DIR/find.XXXXXXXX")" || {
        print_error "Unable to create temporary list file."
        return 1
    }

    if ! find "$stage" -mindepth 1 -maxdepth 1 -print0 > "$list_file"; then
        if ! rm -f -- "$list_file"; then
            print_warning "Unable to remove temporary listing file: $list_file"
        fi
        print_error "Failed to list staging directory: $stage"
        return 1
    fi

    while IFS= read -r -d '' entry; do
        name="${entry##*/}"

        if [[ -e "$destination/$name" || -L "$destination/$name" ]]; then
            print_info "Preserving existing entry: $name"
            continue
        fi

        if move_no_replace "$entry" "$destination/$name"; then
            print_success "Installed: $name"
        else
            result=$?

            if (( result == 2 )); then
                print_info "Destination appeared during installation; preserving: $name"
            else
                print_error "Unable to install: $name"
                failures=$((failures + 1))
            fi
        fi
    done < "$list_file"

    if ! rm -f -- "$list_file"; then
        print_warning "Unable to remove temporary listing file: $list_file"
        failures=$((failures + 1))
    fi

    (( failures == 0 ))
}

# ============================================================
# Catppuccin theme verification
# ============================================================

theme_is_complete() {
    local directory="$1"

    [[
        -d "$directory" &&
        ! -L "$directory" &&
        -d "$directory/gtk-3.0" &&
        ! -L "$directory/gtk-3.0" &&
        -d "$directory/gtk-4.0" &&
        ! -L "$directory/gtk-4.0" &&
        -f "$directory/gtk-3.0/gtk.css" &&
        ! -L "$directory/gtk-3.0/gtk.css" &&
        -f "$directory/gtk-4.0/gtk.css" &&
        ! -L "$directory/gtk-4.0/gtk.css"
    ]]
}

# ============================================================
# Catppuccin GTK installation
# ============================================================

install_catppuccin_theme() {
    local archive_base
    local expected_theme_name

    local download_url
    local archive
    local stage
    local extracted
    local destination
    local result

    # The v1.0.3 release archive unpacks to a directory named
    # catppuccin-<flavor>-<accent>-standard+default. There is
    # no -dark or -light suffix, regardless of flavor. The
    # same directory name is used by the official usage
    # documentation.
    archive_base="catppuccin-${FLAVOR}-${ACCENT}-standard+default"
    expected_theme_name="$archive_base"

    download_url="https://github.com/${CATPPUCCIN_REPOSITORY}/releases/download/${CATPPUCCIN_RELEASE}/${archive_base}.zip"

    archive="$TEMP_DIR/catppuccin.zip"
    stage="$TEMP_DIR/catppuccin-stage"
    destination="$THEMES_DIRECTORY/$expected_theme_name"

    print_info "Installing Catppuccin GTK..."
    print_info "Flavor: $FLAVOR"
    print_info "Accent: $ACCENT"
    print_info "Release: $CATPPUCCIN_RELEASE"

    if [[ -L "$destination" ]]; then
        print_error "Refusing to replace a symbolic link: $destination"
        return 1
    fi

    if [[ -e "$destination" ]]; then
        if theme_is_complete "$destination"; then
            INSTALLED_THEME_NAME="$expected_theme_name"
            print_success "Catppuccin theme already exists and passed verification."
            return 0
        fi

        print_error "Existing Catppuccin theme is incomplete."
        print_error "It will not be overwritten: $destination"
        return 1
    fi

    download_file \
        "$download_url" \
        "$archive" \
        "$MAX_THEME_ARCHIVE_SIZE" || return 1

    verify_checksum \
        "$archive" \
        "${CATPPUCCIN_SHA256[${FLAVOR}-${ACCENT}]:-}" \
        "Catppuccin ${FLAVOR}-${ACCENT}" || return 1

    # safe_extract_archive prints the extracted size to
    # stdout on success. This catppuccin path is a single
    # archive with its own fixed limit, so the size is
    # discarded; the collection path uses it for budget
    # tracking.
    if ! safe_extract_archive \
        "$archive" \
        "$stage" \
        "$MAX_THEME_EXTRACTED_SIZE" >/dev/null; then
        print_error "Catppuccin archive validation failed."
        return 1
    fi

    if [[ -d "$stage/$expected_theme_name" ]]; then
        extracted="$stage/$expected_theme_name"
    else
        extracted="$(single_subdirectory "$stage")" || {
            print_error "Unexpected Catppuccin archive layout."
            return 1
        }
    fi

    if [[ "${extracted##*/}" != "$expected_theme_name" ]]; then
        print_error "Unexpected Catppuccin theme directory name."
        print_error "Expected: $expected_theme_name"
        print_error "Found:    ${extracted##*/}"
        return 1
    fi

    if ! theme_is_complete "$extracted"; then
        print_error "Catppuccin archive is missing required GTK files."
        return 1
    fi

    if [[ ! -f "$extracted/gtk-4.0/gtk-dark.css" ]]; then
        print_warning "GTK4 dark stylesheet is not present in this release archive."
    fi

    if [[ -e "$destination" || -L "$destination" ]]; then
        if theme_is_complete "$destination"; then
            INSTALLED_THEME_NAME="$expected_theme_name"
            print_success "Catppuccin theme was installed by another process."
            return 0
        fi

        print_error "Theme destination appeared during installation."
        return 1
    fi

    if move_no_replace "$extracted" "$destination"; then
        :
    else
        result=$?

        if (( result == 2 )) && theme_is_complete "$destination"; then
            INSTALLED_THEME_NAME="$expected_theme_name"
            print_success "Catppuccin theme already installed."
            return 0
        fi

        print_error "Unable to install Catppuccin theme."
        return 1
    fi

    if ! theme_is_complete "$destination"; then
        print_error "Installed Catppuccin theme failed verification."
        return 1
    fi

    INSTALLED_THEME_NAME="$expected_theme_name"

    print_success "Installed Catppuccin theme: $expected_theme_name"
}

# ============================================================
# Additional GTK themes and icons
# ============================================================

# Each nested archive is extracted with the remaining
# cumulative budget (COLLECTION_EXTRACTED_BUDGET) rather
# than MAX_COLLECTION_EXTRACTED_SIZE independently. The
# budget is consumed immediately after successful
# extraction, before any installation attempt, so that an
# archive whose contents cannot be installed still counts
# against the aggregate limit.
#
# If staging cleanup fails, the extracted data remains
# on disk but the extracted size has already been
# subtracted from the budget. To keep the budget
# meaningful as an aggregate disk-usage bound, the
# remaining budget is exhausted on cleanup failure: no
# further archives can consume additional extraction
# allowance while the leftover data remains. The
# temporary directory tree itself is removed at process
# exit by the cleanup trap.
#
# Temp file cleanup failure for the listing file
# increments the accumulated failures counter, preserving
# the loop's finding tally.

install_archive_set() {
    local source_directory="$1"
    local pattern="$2"
    local destination="$3"
    local label="$4"

    local archive
    local stage
    local extracted_size
    local list_file

    local found=0
    local failures=0

    list_file="$(mktemp "$TEMP_DIR/find.XXXXXXXX")" || {
        print_error "Unable to create temporary list file."
        return 1
    }

    if ! find "$source_directory" \
        -maxdepth 1 \
        -type f \
        -name "$pattern" \
        -print0 > "$list_file"; then

        if ! rm -f -- "$list_file"; then
            print_warning "Unable to remove temporary listing file: $list_file"
        fi

        print_error "Failed to list $label archives in: $source_directory"
        return 1
    fi

    while IFS= read -r -d '' archive; do
        found=$((found + 1))

        if (( COLLECTION_EXTRACTED_BUDGET <= 0 )); then
            print_error "Collection extraction budget exhausted; skipping: ${archive##*/}"
            failures=$((failures + 1))
            continue
        fi

        stage="$(
            mktemp -d "$TEMP_DIR/stage.XXXXXXXX"
        )" || {
            print_error "Unable to create staging directory."
            failures=$((failures + 1))
            continue
        }

        print_info "Extracting $label: ${archive##*/}"

        if ! extracted_size="$(safe_extract_archive \
            "$archive" \
            "$stage" \
            "$COLLECTION_EXTRACTED_BUDGET")"; then

            print_error "Invalid $label archive: ${archive##*/}"
            failures=$((failures + 1))

        elif [[ "$extracted_size" =~ ^[0-9]+$ ]]; then

            # Consume the budget immediately after successful
            # extraction. Installation failures must not
            # return extraction credit to the budget, and the
            # cumulative total is what bounds the collection.
            # Python's account() enforces
            # extracted_size <= remaining budget, so the
            # subtraction cannot go negative.
            COLLECTION_EXTRACTED_BUDGET=$(( COLLECTION_EXTRACTED_BUDGET - extracted_size ))

            if ! install_staged_entries "$stage" "$destination"; then
                print_error "Some entries from ${archive##*/} could not be installed."
                failures=$((failures + 1))
            else
                print_success "Processed $label archive: ${archive##*/}"
            fi

        else
            print_error "Invalid extraction-size result: ${archive##*/}"
            COLLECTION_EXTRACTED_BUDGET=0
            failures=$((failures + 1))
        fi

        if ! rm -rf -- "$stage"; then
            print_warning "Unable to remove staging directory: $stage"
            # Leftover data still occupies disk. Exhaust the
            # remaining budget so subsequent archives cannot
            # consume additional extraction allowance while
            # this data remains.
            COLLECTION_EXTRACTED_BUDGET=0
            failures=$((failures + 1))
        fi
    done < "$list_file"

    if ! rm -f -- "$list_file"; then
        print_warning "Unable to remove temporary listing file: $list_file"
        failures=$((failures + 1))
    fi

    if (( found == 0 )); then
        print_warning "No $label archives found."
    fi

    (( failures == 0 ))
}

install_gtk_collection() {
    local archive="$TEMP_DIR/gtk-themes-icons.tar.gz"
    local source_directory="$TEMP_DIR/gtk-themes-icons"
    local repository_url
    local root

    local failed=0

    repository_url="https://codeload.github.com/${GTK_COLLECTION_REPOSITORY}/tar.gz/${GTK_COLLECTION_COMMIT}"

    print_info "Downloading additional GTK themes and icons..."
    print_info "Pinned commit: $GTK_COLLECTION_COMMIT"

    download_file \
        "$repository_url" \
        "$archive" \
        "$MAX_COLLECTION_ARCHIVE_SIZE" || return 1

    verify_checksum \
        "$archive" \
        "$GTK_COLLECTION_SHA256" \
        "GTK themes and icons collection" || return 1

    # The outer collection archive is validated against its
    # own limit. The nested per-theme archives below are
    # additionally bounded by the cumulative budget.
    if ! safe_extract_archive \
        "$archive" \
        "$source_directory" \
        "$MAX_COLLECTION_EXTRACTED_SIZE" >/dev/null; then
        print_error "GTK collection archive validation failed."
        return 1
    fi

    root="$(single_subdirectory "$source_directory")" || {
        print_error "Unexpected GTK collection archive layout."
        return 1
    }

    if [[ ! -d "$root/theme" || ! -d "$root/icon" ]]; then
        print_error "GTK collection is missing its theme or icon directory."
        return 1
    fi

    # Initialize the shared cumulative budget for all nested
    # extractions in this collection pass.
    COLLECTION_EXTRACTED_BUDGET="$MAX_COLLECTION_EXTRACTED_SIZE"

    if ! install_archive_set \
        "$root/theme" \
        '*.tar.gz' \
        "$LEGACY_THEMES_DIRECTORY" \
        "GTK theme"; then

        failed=1
    fi

    if ! install_archive_set \
        "$root/icon" \
        '*.zip' \
        "$ICONS_DIRECTORY" \
        "icon theme"; then

        failed=1
    fi

    if (( failed != 0 )); then
        print_error "Some additional GTK themes or icons could not be installed."
        return 1
    fi

    print_success "Additional GTK themes and icons processed."
}

# ============================================================
# Installation summary
# ============================================================

show_summary() {
    printf '\n'
    printf '%s\n' "============================================================"
    printf '%s\n' "GTK THEMES INSTALLATION SUMMARY"
    printf '%s\n' "============================================================"

    printf 'Catppuccin flavor : %s\n' "$FLAVOR"
    printf 'Catppuccin accent : %s\n' "$ACCENT"
    printf 'Catppuccin theme  : %s\n' "${INSTALLED_THEME_NAME:-not installed}"
    printf 'Theme directory   : %s\n' "$THEMES_DIRECTORY"
    printf 'Additional themes : %s\n' "$LEGACY_THEMES_DIRECTORY"
    printf 'Icon directory    : %s\n' "$ICONS_DIRECTORY"

    printf 'Catppuccin status : %s\n' "$CATPPUCCIN_STATUS"
    printf 'Collection status : %s\n' "$COLLECTION_STATUS"

    printf '%s\n\n' "============================================================"

    print_info "The active GTK theme has not been changed."
    print_info "GTK4/Libadwaita configuration has not been modified."
}

# ============================================================
# Main
# ============================================================

main() {
    local failed=0

    parse_arguments "$@" || return $?

    validate_selection || return 2

    check_requirements || return 1
    validate_dependencies || return 1

    ensure_dependencies || return 1

    initialize_directories || return 1

    if install_catppuccin_theme; then
        CATPPUCCIN_STATUS="ok"
    else
        CATPPUCCIN_STATUS="FAILED"
        failed=1
    fi

    if [[ "$INSTALL_COLLECTION" == true ]]; then
        if install_gtk_collection; then
            COLLECTION_STATUS="ok"
        else
            COLLECTION_STATUS="FAILED"
            failed=1
        fi
    else
        COLLECTION_STATUS="skipped"
    fi

    show_summary || return 1

    if (( failed != 0 )); then
        print_error "GTK theme installation completed with errors."
        return 1
    fi

    print_success "GTK theme and icon installation completed."

    return 0
}

# ============================================================
# Entry point
# ============================================================
#
# main is called in a conditional context so that expected
# non-zero returns from main (usage errors, install
# failures) do not trigger the ERR trap with a misleading
# "Unexpected failure" message. The conditional context
# also suppresses set -e inside main; all failure paths
# inside main and its callees are handled explicitly with
# `|| return 1` and `if ... then ... fi` guards, so the
# suppression does not affect error handling here.
#
# The explicit exit_status forwarding preserves the
# distinction between exit code 1 (runtime failure) and
# exit code 2 (invalid usage).

if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
    if main "$@"; then
        exit 0
    else
        exit_status=$?
        trap - ERR
        exit "$exit_status"
    fi
fi
