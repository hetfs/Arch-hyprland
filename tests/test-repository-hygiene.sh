
#!/usr/bin/env bash
#
# HETFS Arch-Hyprland
# Repository hygiene regression tests
#
# Run:
#   bash tests/test-repository-hygiene.sh
#
# Requirements:
#   - Bash 4.4+
#   - Git
#
# These tests inspect repository metadata. They do not modify
# tracked files or execute installation modules.

set -Eeuo pipefail
IFS=$' \t\n'

readonly ROOT_DIR="$(
    cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." &&
        pwd -P
)"

fail() {
    printf '[FAIL] %s\n' "$1" >&2
    exit 1
}

pass() {
    printf '[PASS] %s\n' "$1"
}

cd -- "$ROOT_DIR"

command -v git >/dev/null 2>&1 ||
    fail "Git is required for repository hygiene tests."

# ------------------------------------------------------------
# Runtime log tracking
# ------------------------------------------------------------

while IFS= read -r -d '' tracked_file; do
    case "$tracked_file" in
        Install-Logs/*|*.log)
            fail "Generated log file is tracked: ${tracked_file}"
            ;;
    esac
done < <(git ls-files -z)

pass "No installer runtime logs or .log files are tracked."

# ------------------------------------------------------------
# Runtime log ignore policy
# ------------------------------------------------------------

git check-ignore \
    --quiet \
    --no-index \
    -- Install-Logs/ci-generated-test.log ||
    fail "Install-Logs/ does not ignore generated runtime logs."

pass "Installer runtime log directory is ignored by Git."

# ------------------------------------------------------------
# EditorConfig
# ------------------------------------------------------------

[[ -f "${ROOT_DIR}/.editorconfig" ]] ||
    fail "The repository .editorconfig file is missing."

pass "EditorConfig configuration exists."

# ------------------------------------------------------------
# Documentation lint configuration
# ------------------------------------------------------------

[[ -f "${ROOT_DIR}/.markdownlint-cli2.jsonc" ]] ||
    fail "The Markdown lint configuration is missing."

pass "Markdown lint configuration exists."

# ------------------------------------------------------------
# CI workflow
# ------------------------------------------------------------

[[ -f "${ROOT_DIR}/.github/workflows/ci.yml" ]] ||
    fail "The GitHub Actions CI workflow is missing."

pass "GitHub Actions CI workflow exists."

printf '\nAll repository hygiene tests passed.\n'
