HETFS Arch-Hyprland Module Design

Property| Value
Project| HETFS Arch-Hyprland
Document| Installation Module Design and Development Standards
Version| 1.0
Status| Proposed
Repository| "hetfs/Arch-hyprland" (https://github.com/hetfs/Arch-hyprland)
Baseline revision| "c504c275891010307587ece4f0f91f064a108cbc"
Last reviewed| 2026-12-20
Audience| Contributors, maintainers, and reviewers

---

1. Purpose

This document defines the design and development standards for installation modules maintained by HETFS Arch-Hyprland.

It establishes conventions for:

- Module responsibilities and ownership.
- Module interfaces and invocation.
- Shared library usage.
- Package management.
- Privilege escalation.
- Input and environment validation.
- Error handling and exit statuses.
- Idempotency and state verification.
- Temporary resources and cleanup.
- Dry-run support.
- Testing and maintenance.

The specification applies to core installation modules, optional feature modules, and final verification modules.

It does not replace the main installer's orchestration responsibilities or the documentation governing external configuration repositories.

2. Module Architecture

2.1 Module responsibilities

An installation module implements a bounded system-provisioning or integration task.

Examples include:

- Installing and configuring PipeWire.
- Configuring Pacman.
- Installing Hyprland dependencies.
- Installing and configuring NVIDIA drivers.
- Preparing Zsh runtime dependencies.
- Integrating external dotfiles through chezmoi.
- Verifying installed packages and executables.

A module must have one clearly defined primary responsibility.

It should not become a secondary installer orchestrator or duplicate functionality already owned by another module.

2.2 Parent-child relationship

The main installer owns the execution lifecycle.

install.sh
    |
    +-- Validate environment and installation state
    |
    +-- Resolve feature selection
    |
    +-- Validate module availability
    |
    +-- Execute required modules
    |       |
    |       +-- Core module
    |       +-- Core module
    |       +-- Core module
    |
    +-- Execute selected optional modules
    |       |
    |       +-- Feature module
    |       +-- Feature module
    |
    +-- Execute final verification
    |
    +-- Report overall result

The parent installer controls:

- Module execution order.
- Feature selection.
- Feature dependency handling.
- Parent-level logging and output capture.
- AUR helper selection.
- Installation state.
- Overall success and failure reporting.

Modules implement their assigned operations and return a status to the parent.

2.3 Module independence

Modules are executed as separate Bash processes by the main installer.

They must not depend on shell variables, functions, traps, or working-directory changes that exist only in the parent's shell process.

Required runtime information must be passed through:

- Command-line arguments.
- Explicit environment variables.
- Validated system state.
- Repository files resolved through the module's own path.

Modules must not assume that sourcing a file in the parent makes its functions available in the child process.

3. Module Classification

3.1 Core modules

Core modules provide the baseline environment required by the project.

Current core execution order:

Order| Module| Primary responsibility
1| "00-base.sh"| Base packages and prerequisites
2| "pacman.sh"| Pacman configuration
3| "yay.sh" or "paru.sh"| AUR helper installation
4| "01-hypr-pkgs.sh"| Hyprland package dependencies
5| "pipewire.sh"| Audio packages and user services
6| "fonts.sh"| Font installation
7| "hyprland.sh"| Hyprland installation

Core modules are invoked through the parent installer's required-module execution path.

A core module failure stops the installation.

3.2 Optional feature modules

Optional modules implement functionality selected by the user or enabled through an approved preset.

The parent installer maps feature keys to module paths.

A feature may require more than one module. For example, the Thunar feature currently maps to:

- "thunar.sh"
- "thunar_default.sh"

Optional module failures are recorded by the parent installer. The parent may continue with other eligible features.

3.3 Verification modules

Verification modules inspect system state and report whether required conditions are satisfied.

The current final verification module is:

install-scripts/02-Final-Check.sh

A verification module should avoid changing the state it is checking.

It must return a non-zero status when required checks fail.

3.4 Integration modules

Integration modules connect Arch-Hyprland to externally owned configuration or services.

The current example is:

install-scripts/dotfiles-main.sh

Integration modules must respect the ownership boundaries of the external system.

They may install required integration tools and coordinate deployment, but they must not duplicate or take ownership of external configuration content.

4. Module File Structure

4.1 Naming conventions

Module filenames should:

- Use descriptive names.
- Use ".sh" extensions.
- Preserve established filenames when they are referenced by the feature registry.
- Avoid ambiguous abbreviations.
- Reflect the module's responsibility.

Existing filenames such as "InputGroup.sh" and "02-Final-Check.sh" are part of the current repository interface. Renaming them requires updating every registry, test, and documentation reference.

4.2 Recommended structure

New modules should follow this logical organization:

#!/usr/bin/env bash
#
# Project and module description
#
# Minimum Bash:
#
# Responsibilities:
#
# Ownership:
#
# Parent installer contract:
#
# Requirements:
#
# Arguments:
#
# Usage:
#
# Exit codes:
#
# Safety:
#

set -Eeuo pipefail

# ============================================================
# Constants
# ============================================================

# ============================================================
# Runtime state
# ============================================================

# ============================================================
# Argument validation
# ============================================================

# ============================================================
# Path resolution
# ============================================================

# ============================================================
# Shared library
# ============================================================

# ============================================================
# Environment validation
# ============================================================

# ============================================================
# State detection
# ============================================================

# ============================================================
# Installation operations
# ============================================================

# ============================================================
# Verification
# ============================================================

# ============================================================
# Cleanup
# ============================================================

# ============================================================
# Main
# ============================================================

main() {
    :
}

if [[ ${BASH_SOURCE[0]} == "$0" ]]; then
    main "$@"
fi

This is a structural recommendation, not a requirement to add empty functions or sections to every module.

A small module should remain small.

5. Bash Runtime Standards

5.1 Minimum Bash version

Installation modules must support Bash 4.4 or newer.

A module must not introduce syntax or built-ins requiring a newer Bash version unless the project minimum is deliberately raised and all affected environments are updated.

5.2 Strict mode

New modules should enable:

set -Eeuo pipefail

This provides:

- Failure propagation.
- Detection of unset variables.
- Pipeline failure detection.
- Error and exit trap inheritance where applicable.

Strict mode does not replace explicit validation or error handling.

Functions must account for commands whose non-zero status is expected.

For example:

if command -v optional-tool >/dev/null 2>&1; then
    :
else
    printf '[INFO] Optional tool is unavailable.\n'
fi

Avoid relying on "set -e" as the sole mechanism for handling errors.

5.3 Internal field separator

Modules that process whitespace-sensitive command output should define an explicit "IFS" where needed.

A common safe setting is:

IFS=$' \t\n'

Do not modify "IFS" unnecessarily or rely on it to validate untrusted input.

5.4 Locale

Use a deterministic locale for parsing system command output when the command's output format is locale-sensitive.

For example:

export LC_ALL=C

Do not change locale globally unless the module requires deterministic parsing.

6. Path Resolution

6.1 Resolve paths from the module location

Modules must locate their own resources relative to "BASH_SOURCE", not the caller's current working directory.

Recommended pattern:

readonly SCRIPT_DIR="$(
    cd -- "$(dirname -- "${BASH_SOURCE[0]}")" &&
        pwd -P
)"

Resolve the repository root when required:

readonly REPOSITORY_DIR="$(
    cd -- "${SCRIPT_DIR}/.." &&
        pwd -P
)"

This allows a module to locate its dependencies when invoked directly or through the parent installer.

6.2 Avoid changing the caller's directory

A module must not rely on changing the parent shell's working directory.

Because modules execute as child processes, any directory change remains local to that module. Nevertheless, avoid unnecessary directory changes and use absolute paths for filesystem operations.

When a command must execute from a particular directory, use a subshell:

(
    cd -- "${REPOSITORY_DIR}"
    command-that-requires-repository-root
)

6.3 Validate critical paths

Before reading or writing critical files, validate the relevant path.

Where appropriate, reject:

- Symbolic links.
- Unexpected file types.
- Missing required files.
- Unreadable files.
- Unexpected ownership or permissions.
- Paths outside the intended configuration directory.

Do not assume that a path is safe merely because it is inside the repository.

7. Shared Function Library

7.1 Canonical shared library

The canonical shared installation library is:

install-scripts/Global_functions.sh

Modules that need shared package-management or validation functions should source this file explicitly.

Recommended pattern:

readonly SHARED_FUNCTIONS="${SCRIPT_DIR}/Global_functions.sh"

if [[ -L "${SHARED_FUNCTIONS}" ||
      ! -f "${SHARED_FUNCTIONS}" ||
      ! -r "${SHARED_FUNCTIONS}" ]]; then
    printf '[ERROR] Shared functions file is missing or invalid.\n' >&2
    exit 1
fi

# shellcheck source=install-scripts/Global_functions.sh
source "${SHARED_FUNCTIONS}"

The exact ShellCheck source directive should match the module's repository-relative location.

7.2 Library responsibilities

"Global_functions.sh" provides shared functionality for:

- Terminal message colors.
- Package-name validation.
- Package installation-state checks.
- Package-group state checks.
- Root and command validation.
- AUR helper resolution.
- Progress reporting.
- Official repository package installation.
- AUR package installation.
- AUR package reinstallation.
- Package removal.

7.3 Shared library ownership restrictions

The shared library does not own:

- Installer orchestration.
- Session log creation.
- Parent-level output capture.
- Shell option configuration.
- Signal or error traps.
- Full system upgrades.
- Hidden dry-run behavior.

The library does not change the caller's shell options or traps.

Modules must not assume that sourcing the library automatically enables strict mode or provides a logging framework.

7.4 Package helper interfaces

The current shared package helpers include:

Function| Responsibility
"validate_package_name"| Validate a package or group identifier.
"is_package_installed"| Check an individual installed package.
"is_group_installed"| Check whether all reported group members are installed.
"is_installed"| Check an installed package or complete group.
"require_not_root"| Reject root execution.
"require_command"| Validate command availability.
"aur_helper_cmd"| Resolve and validate the selected AUR helper.
"install_package_pacman"| Install from official repositories.
"install_package"| Install an individual package through the AUR helper.
"install_package_force"| Reinstall an individual package through the AUR helper.
"uninstall_package"| Remove an individual installed package.

Use the helper that matches the package's provenance and operation.

Do not use an AUR helper when the requirement explicitly calls for an official repository package.

7.5 Compatibility functions

The library currently retains compatibility interfaces such as:

- "ISAUR"
- "install_package_f"

New modules should prefer the current function interfaces.

Compatibility functions must not be removed until all existing callers have been migrated and regression tests have been updated.

8. Package Management

8.1 Package provenance

Modules must distinguish between:

- Official Arch repository packages.
- AUR packages.
- Locally available packages.
- External repositories.

Use "install_package_pacman" for packages that must come from official repositories.

Use "install_package" for packages that require the selected AUR helper.

Package provenance must not be assumed from a package name alone.

8.2 Package validation

Validate package names before passing them to package-management commands.

Do not accept arbitrary user-provided command fragments or shell expressions as package names.

Prefer arrays for package lists:

readonly -a REQUIRED_PACKAGES=(
    package-one
    package-two
    package-three
)

Iterate over arrays rather than constructing command strings.

8.3 Package installation

New modules should:

1. Validate the package identifier.
2. Validate required commands.
3. Check whether the package is already installed.
4. Install the package using the appropriate helper.
5. Check the command's exit status.
6. Verify the resulting package state.
7. Report failure accurately.

The shared installation functions already perform several of these checks. Avoid duplicating them without a specific module requirement.

8.4 Package database synchronization

The parent installer owns repository synchronization and system update policy.

Modules must not independently run a full system upgrade.

Do not introduce:

sudo pacman -Syu

Do not run standalone database synchronization:

sudo pacman -Sy

Package installation should use the existing synchronized package database and the established package helper functions.

A module that needs a package database refresh must request an architectural change rather than silently introducing its own synchronization policy.

9. Privilege Escalation

9.1 Regular-user execution

Installation modules must execute as the invoking regular user.

They must not require the entire module to run as root.

Use:

require_not_root

when the shared library is loaded, or perform an equivalent explicit check before privileged operations.

9.2 Use sudo for privileged operations

Use "sudo" only for operations that require elevated privileges.

Examples include:

- Installing system packages.
- Writing system configuration files.
- Managing system services.
- Updating system-owned configuration.
- Rebuilding the initramfs.

Do not wrap user-owned configuration operations in unnecessary "sudo" calls.

9.3 Authentication

Modules should validate sudo availability before beginning operations that require it.

The parent installer performs its own authentication handling during normal installation. A module may still need to validate or refresh authentication when invoked independently.

The module must not assume that sudo credentials remain valid indefinitely.

9.4 Avoid unsafe privilege boundaries

Never pass unvalidated user input into privileged shell commands.

Prefer arrays and explicit arguments:

sudo install -m 0644 -- "${SOURCE_FILE}" "${DESTINATION_FILE}"

Avoid constructing privileged command strings and evaluating them with "eval".

10. Module Arguments and Environment

10.1 Argument contract

Every module must document its accepted arguments.

A module that accepts no arguments must reject unexpected arguments with a usage error.

For example:

if (( $# > 0 )); then
    printf '[ERROR] This module does not accept arguments.\n' >&2
    exit 2
fi

A module that accepts options must validate:

- Supported option names.
- Required option values.
- Duplicate options where relevant.
- Invalid combinations.
- Missing arguments.

Do not silently ignore unsupported arguments.

10.2 Environment contract

The parent installer currently provides:

Variable| Meaning
"HETFS_AUR_HELPER"| Selected AUR helper.
"HETFS_LOG_DIR"| Parent-controlled log directory.
"HETFS_NONINTERACTIVE"| Non-interactive execution state.

Modules should consume these variables only when relevant.

Do not infer execution mode from unrelated environment variables.

10.3 Non-interactive behavior

Modules invoked by the parent installer must not introduce unexpected interactive prompts.

They should use non-interactive package-management operations and explicit configuration.

If a module requires a user decision, that decision belongs in the parent installer's selection or confirmation stage.

A standalone module invocation must document any additional interaction it supports.

11. Logging and Output

11.1 Parent-owned output capture

The parent installer captures module standard output and standard error and appends them to the installation session log.

Modules should print useful progress and diagnostic messages to their standard streams.

They must not assume that standard output is connected directly to a terminal.

11.2 Shared-library output

The shared library provides progress and status output helpers.

It does not create or manage the parent session log.

Use consistent status labels where practical:

[INFO]
[OK]
[NOTE]
[WARN]
[ERROR]

Messages should identify the affected package, service, file, or operation.

11.3 Module-specific logs

A module must not create a separate log merely to duplicate the parent installer's captured output.

If a specialized tool produces a separate diagnostic log that is required for troubleshooting, document:

- Why the log is necessary.
- Its location.
- Its ownership.
- Its permissions.
- Its cleanup behavior.
- Whether the parent log records the path.

The NVIDIA module currently maintains its own diagnostic log. This is a module-specific implementation detail, not the default logging contract for new modules.

11.4 Error messages

Error messages must explain:

1. What operation failed.
2. Which resource was affected.
3. Whether the operation may have partially changed the system.
4. What diagnostic information is available.

Do not report a successful operation when only the command invocation succeeded but the resulting state was not verified.

12. Error Handling and Exit Status

12.1 Exit status contract

A module must return zero only when its documented operation completed successfully.

A non-zero status indicates failure or unsuccessful validation.

The parent installer distinguishes required-module failures from optional-module failures. It does not require every module to use identical internal exit codes.

Recommended conventions:

Status| Meaning
"0"| Success.
"1"| Operational failure or failed verification.
"2"| Invalid arguments or usage.
"130"| Interrupted by SIGINT, where explicitly handled.
"143"| Terminated by SIGTERM, where explicitly handled.

Existing modules may have additional documented status values. Preserve those interfaces until callers and tests are updated.

12.2 Preserve command exit status

When capturing command output or handling a failure, preserve the original exit status.

For example:

local status=0

if command-that-may-fail; then
    status=0
else
    status=$?
fi

if (( status != 0 )); then
    printf '[ERROR] Operation failed with status %s.\n' \
        "${status}" >&2
    return "${status}"
fi

Avoid replacing meaningful command failures with unconditional success.

12.3 Expected failures

Use conditional checks for expected states:

- Package already installed.
- Optional command unavailable.
- Configuration already applied.
- Service not currently active.
- Optional hardware absent.

An expected condition should not trigger an uncontrolled error trap.

12.4 Failure after partial modification

A module must report when an operation may have modified the system before failing.

It must not claim rollback unless rollback was implemented and verified.

Where safe recovery is possible, document the recovery procedure or the backup location.

13. Idempotency

13.1 Required behavior

Installation modules should be idempotent wherever the underlying operation permits it.

Repeated execution should not create unnecessary changes or duplicate configuration.

Examples include:

- Skipping already installed packages.
- Avoiding duplicate configuration directives.
- Preserving existing user configuration.
- Avoiding repeated service enablement when the desired state already exists.
- Avoiding unnecessary initramfs rebuilds.
- Reusing validated existing external configuration sources.

13.2 Detect before modifying

Before changing a system resource, inspect its current state.

A module should distinguish between:

- Resource absent.
- Resource already configured correctly.
- Resource present but requiring modification.
- Resource present but invalid or unsafe to modify.

Do not overwrite an unknown configuration merely to reach the desired state.

13.3 Verify after modifying

After an operation, verify the resulting state.

Examples:

- Check package installation through "pacman -Q".
- Check service state through "systemctl".
- Validate generated configuration syntax.
- Compare the applied configuration with the validated content.
- Confirm expected executables are available.

A successful command exit status is not always sufficient verification.

13.4 Preserve user configuration

User-owned configuration must not be replaced without an explicit and documented policy.

Use safe deployment boundaries:

- Do not overwrite existing files by default.
- Preserve user-managed files.
- Use managed blocks only where the owning system explicitly supports them.
- Keep external configuration repositories as the source of truth.

For Arch-Hyprland, user-level configuration ownership is delegated to the appropriate external repository.

14. Configuration File Operations

Modules that modify configuration files must use a controlled write process.

The recommended sequence is:

1. Validate the source and destination.
2. Inspect the existing configuration.
3. Create a temporary file on the same filesystem as the destination.
4. Generate the complete intended configuration.
5. Validate the staged content.
6. Preserve required ownership and permissions.
7. Check for unexpected concurrent changes where practical.
8. Replace the destination atomically.
9. Verify the applied configuration.
10. Clean up temporary resources.

Do not write partially generated configuration directly to a live system file.

Use same-filesystem replacement when atomic rename behavior is required.

Document concurrency limitations. A pre-write hash check does not provide complete protection against another process changing a file between the check and replacement.

If post-replacement verification fails, report the condition accurately. Do not assume that the original configuration was restored.

15. Temporary Resources and Cleanup

15.1 Temporary files

Use secure temporary-file creation.

Prefer:

mktemp

or an appropriate "mktemp" template in the intended filesystem.

Do not create predictable temporary filenames in shared directories.

15.2 Cleanup traps

When a module creates temporary resources, it should register cleanup behavior.

Example:

TEMP_FILE=""

cleanup() {
    local status=$?

    trap - EXIT

    if [[ -n "${TEMP_FILE}" ]]; then
        rm -f -- "${TEMP_FILE}" || true
    fi

    return "${status}"
}

trap cleanup EXIT

Cleanup must not replace the original failure status.

Use privileged cleanup only when the resource is system-owned and cannot be removed by the invoking user.

15.3 Backups

Backups must have a defined purpose and retention policy.

Document:

- The original resource.
- Backup destination.
- File ownership and permissions.
- Whether backups are created once or on every run.
- Restoration procedure.
- Behavior when a backup already exists.

Do not overwrite an existing recovery backup without an explicit policy.

16. Service Management

Modules that configure services must identify whether they manage:

- System services.
- User services.
- Socket-activated services.
- Static services.

Use the appropriate systemd scope.

Examples:

sudo systemctl enable --now service-name.service

systemctl --user enable --now service-name.service

Do not assume that a user systemd instance is available in every execution context.

A module that requires a graphical or user systemd session must validate that requirement and report when activation cannot proceed.

For socket-activated services, configure and verify the socket according to the service's activation model.

Do not attempt to enable a static unit merely because it is expected to run.

17. Dry-Run Support

17.1 Explicit support

Dry-run support must be implemented and tested by each module.

A module must not claim dry-run support merely because it accepts a "--dry-run" argument.

17.2 No hidden dry-run behavior

The shared library does not implement dry-run behavior.

Modules must not rely on hidden environment variables to suppress package or filesystem mutations.

The parent installer decides which modules may execute during dry-run.

17.3 Dry-run requirements

A dry-run-capable module should:

- Validate arguments and prerequisites.
- Inspect current system state.
- Describe intended operations.
- Avoid package installation and removal.
- Avoid service changes.
- Avoid configuration writes.
- Avoid destructive cleanup.
- Avoid external repository initialization.
- Avoid changing user or system state.

Any unavoidable side effects must be documented explicitly.

17.4 Parent allowlist

The main installer currently maintains an explicit dry-run module allowlist.

Only modules on that allowlist are executed with "--dry-run".

All other modules are skipped and reported as unsupported by the parent dry-run workflow.

Adding a module to the allowlist requires independent testing of its side-effect guarantees.

18. External Configuration Integration

18.1 Ownership boundaries

Arch-Hyprland owns system provisioning and deployment integration.

It does not own the contents of external configuration repositories.

Current ownership:

Repository| Responsibility
"hetfs/archdotfiles"| User dotfiles, templates, and chezmoi source management.
"hetfs/shell-config"| Shell configuration.
"hetfs/nvim-config"| Neovim configuration.
"hetfs/wezterm-config"| WezTerm configuration.

18.2 Integration module requirements

An integration module must:

1. Validate required tools.
2. Validate the external source identity.
3. Preserve an existing valid source.
4. Reject unexpected repository origins.
5. Avoid replacing external configuration.
6. Show proposed changes before application.
7. Require explicit user action for deployment when appropriate.

18.3 Dotfiles integration

"dotfiles-main.sh" integrates with "hetfs/archdotfiles" through chezmoi.

It may install chezmoi and initialize the approved source when no source exists.

It must not:

- Maintain copies of external dotfile contents.
- Replace an existing chezmoi source.
- Reinitialize an existing source automatically.
- Apply configuration changes automatically.
- Modify the user's shell configuration.
- Modify system services as part of dotfiles deployment.

The user reviews proposed changes using:

chezmoi status
chezmoi diff

Application remains an explicit user action:

chezmoi apply

19. Module Testing

Every new or modified module must have tests appropriate to its behavior.

19.1 Static validation

Run:

bash -n install-scripts/module-name.sh
shellcheck install-scripts/module-name.sh

Validate the shared-library source directive and all referenced files.

19.2 Argument tests

Test:

- Help output.
- Valid arguments.
- Missing argument values.
- Unsupported arguments.
- Duplicate arguments.
- Invalid argument combinations.

19.3 Environment tests

Test:

- Missing commands.
- Missing shared library.
- Invalid operating system.
- Root execution.
- Missing or invalid environment variables.
- Unavailable user systemd session where relevant.

19.4 State and idempotency tests

Test:

- Resource absent.
- Resource already installed.
- Resource already configured.
- Existing user configuration.
- Invalid existing configuration.
- Repeated execution.
- Verification failure.

19.5 Failure tests

Test:

- Package installation failure.
- Privilege escalation failure.
- Configuration validation failure.
- File replacement failure.
- Service activation failure.
- Temporary-file cleanup failure.
- Interrupted execution where signal handling exists.

19.6 Dry-run tests

For modules supporting dry-run, verify that the module does not perform prohibited mutations.

Use isolated fixtures, mocked commands, or disposable virtual machines.

Do not run destructive installation tests against the CI host.

19.7 Integration tests

Test the module through the parent installer's invocation path.

Standalone module tests alone do not verify:

- Parent-provided environment variables.
- Output capture.
- Exit-status propagation.
- Feature dependency handling.
- Execution ordering.

20. Current Implementation Considerations

The existing modules do not yet follow one perfectly uniform internal structure.

The following differences must be considered during maintenance.

Area| Current implementation consideration
Shared library| Modules source "Global_functions.sh" when they need its functions.
Argument handling| Some modules accept no arguments; others define their own options.
Logging| The parent captures module output, while selected modules maintain additional diagnostic logs.
Dry-run| Support is module-specific and controlled by the parent allowlist.
Privilege validation| Modules perform their own checks where required.
Idempotency| Each module must be reviewed according to the system resources it modifies.
Verification| Some modules verify packages, services, or generated configuration after modification.
Cleanup| Temporary-resource handling differs according to module requirements.

These differences are not permission to introduce inconsistent behavior without justification.

New modules should follow the conventions in this document. Existing modules should be migrated incrementally, with tests protecting their current behavior.

21. Prohibited Patterns

New modules must not:

1. Run a full system upgrade.
2. Run standalone package database synchronization.
3. Execute arbitrary shell strings through "eval".
4. Accept unvalidated package names or privileged command arguments.
5. Replace user configuration without an explicit ownership policy.
6. Duplicate external repository configuration.
7. Create independent installer orchestration.
8. Prompt unexpectedly during parent-controlled execution.
9. Claim dry-run support without verified side-effect protection.
10. Report success when required verification fails.
11. Hide failures behind unconditional success returns.
12. Delete existing recovery backups without authorization.
13. Assume that a successful command guarantees the intended system state.
14. Modify the parent's logging, traps, or shell options through shared-library sourcing.
15. Claim rollback when no verified rollback mechanism exists.

22. Module Change Checklist

Before submitting a new or modified module, verify the following:

- [ ] The module has one clearly defined responsibility.
- [ ] Its filename and feature registry entry are correct.
- [ ] Bash 4.4 compatibility is preserved.
- [ ] Arguments and environment variables are documented.
- [ ] Required paths are resolved relative to the module.
- [ ] Shared functions are sourced and validated where needed.
- [ ] Package provenance is explicit.
- [ ] Privileged operations use appropriate "sudo" boundaries.
- [ ] No full system upgrade or standalone database synchronization is introduced.
- [ ] Existing configuration is preserved.
- [ ] Operations are idempotent where practical.
- [ ] Resulting state is verified.
- [ ] Failure statuses are preserved.
- [ ] Temporary resources are cleaned up safely.
- [ ] Dry-run support is implemented and tested if claimed.
- [ ] Parent-level output capture works.
- [ ] Static validation passes.
- [ ] Relevant regression and integration tests pass.
- [ ] Related architecture and feature documentation is updated.

23. Related Documentation

Document| Responsibility
"Architecture Overview" (overview.md)| Project architecture and ownership boundaries.
"Installer Flow" (installer-flow.md)| Main installer execution sequence.
"Feature Module Map" (feature-module-map.md)| Feature keys, module relationships, and dependencies.
"Documentation Architecture" (documents.md)| Documentation structure and maintenance standards.
"Engineering Roadmap" (roadmap.md)| Engineering milestones and progress.
"Engineering TODO" (TODO.md)| Actionable engineering backlog.

24. Maintenance Requirements

Review this document whenever changes affect:

- Bash runtime requirements.
- Shared library interfaces.
- Module invocation.
- Package-management helpers.
- Privilege boundaries.
- Logging and output capture.
- Error handling and exit statuses.
- Configuration writes and backups.
- Service management.
- Dry-run behavior.
- External configuration integration.
- Module testing requirements.

When a shared interface changes, inspect every module that consumes it.

When a module's feature mapping changes, update the main installer, regression tests, feature documentation, and relevant architecture references.

Documentation must describe verified implementation behavior. Proposed standards must remain clearly distinguishable from existing implementation guarantees.

---

HETFS LTD.
Code for a Brighter Future.
