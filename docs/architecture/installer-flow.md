HETFS Arch-Hyprland Installer Flow

Property| Value
Project| HETFS Arch-Hyprland
Document| Installer Execution Flow
Version| 1.0
Status| Proposed
Repository| "hetfs/Arch-hyprland" (https://github.com/hetfs/Arch-hyprland)
Baseline revision| "e953c6c5a736727d876f2340e3bad1f1fcbbbcc1"
Last reviewed| 2026-12-20
Audience| Contributors, maintainers, and reviewers

---

1. Purpose

This document describes how HETFS Arch-Hyprland prepares, validates, and executes an installation.

It covers the execution responsibilities of:

- "auto-install.sh", the optional repository bootstrap.
- "install.sh", the main installation orchestrator.
- "install-scripts/Global_functions.sh", the shared installation library.
- Core installation modules.
- Optional feature modules.
- Final verification and status reporting.

The document describes the current implementation. It does not establish behavior that has not been implemented or verified.

2. Execution Entry Points

The project provides two installation entry points.

Entry point| Responsibility
"auto-install.sh"| Prepare or update the repository checkout and launch the main installer.
"install.sh"| Validate the environment, coordinate installation, execute modules, and report the outcome.

Both entry points require Bash 4.4 or newer and reject execution as root.

2.1 Direct installation

The recommended approach for users who have already cloned the repository is to review the source and invoke the main installer directly.

git clone https://github.com/hetfs/Arch-hyprland.git
cd Arch-hyprland

bash ./install.sh

A preset can be supplied explicitly:

bash ./install.sh --preset presets/default.conf

2.2 Bootstrap installation

The bootstrap provides a convenience path:

bash ./auto-install.sh

It prepares the repository under:

~/Arch-Hyprland

It then launches "install.sh" and forwards the supplied installer arguments without rewriting them.

The bootstrap does not own installation orchestration. That responsibility remains with "install.sh".

3. Bootstrap Execution Flow

3.1 Responsibilities

"auto-install.sh" is responsible for:

1. Validating the bootstrap environment.
2. Resolving the user's home directory.
3. Ensuring Git is available.
4. Preparing the repository checkout.
5. Validating the repository identity and branch.
6. Updating a clean existing checkout or cloning a new one.
7. Validating the main installer.
8. Launching "install.sh".

It does not implement the main installer's feature selection, module orchestration, or logging system.

3.2 Bootstrap sequence

The bootstrap follows this sequence:

1. Parse bootstrap arguments.
2. Validate the Bash version.
3. Initialize terminal output.
4. Validate the user, operating system, home directory, and required commands.
5. Resolve the repository destination.
6. Ensure Git is available.
7. Inspect an existing repository or prepare a fresh clone.
8. Validate "install.sh".
9. Clean up temporary bootstrap resources.
10. Execute the main installer from the repository root.
11. Return the installer result.

3.3 Git availability

When Git is missing, the bootstrap installs it using the official Arch package manager.

This operation can modify the host system. The bootstrap must not be described as read-only.

3.4 Existing repository validation

An existing checkout must pass repository identity and working-tree validation before an update is attempted.

The bootstrap refuses to update a checkout when it detects:

- An unexpected repository origin.
- An unexpected branch.
- Local modifications.
- Untracked files.
- A local commit that cannot be fast-forwarded to the remote branch.

The update process fetches the configured remote branch and uses a fast-forward-only merge.

It does not stash, reset, rebase, or discard user changes.

If the checkout cannot be updated safely, the bootstrap stops and reports the problem.

3.5 Fresh repository clone

When the destination does not exist, the bootstrap:

1. Creates a temporary directory under the user's home directory.
2. Clones the configured "main" branch.
3. Validates the cloned repository and its installer entry point.
4. Moves the validated checkout into the intended destination without overwriting an existing destination.
5. Validates the installed entry point again before execution.

3.6 Installer handoff

The bootstrap launches the main installer from the repository root:

cd "$REPOSITORY_DIR"
bash "$installer" "$@"

The original installer arguments are forwarded.

The bootstrap preserves the main installer's exit status, including status "3" when optional modules fail.

4. Main Installer Execution Flow

4.1 Orchestration responsibility

"install.sh" is the authoritative installation orchestrator.

It owns:

- Argument parsing.
- Environment validation.
- Installation logging and locking.
- Preset loading.
- System prerequisite checks.
- System update status checks.
- AUR helper resolution.
- Hardware and service detection.
- Feature selection.
- Feature dependency validation.
- Module availability validation.
- Core module ordering.
- Optional module execution.
- Fastfetch fallback deployment.
- Final verification and status reporting.

Installation modules perform their assigned operations. They do not replace the parent installer's orchestration responsibilities.

4.2 Main execution sequence

The main installer follows this high-level sequence:

Start
  |
  v
Validate Bash version
  |
  v
Parse command-line arguments
  |
  v
Initialize optional feature state
  |
  v
Validate user, Arch Linux, and required commands
  |
  v
Initialize logging and acquire installer lock
  |
  v
Load and validate optional preset
  |
  v
Validate terminal and sudo requirements
  |
  v
Check conflicting audio configuration
  |
  v
Check required installation utilities
  |
  v
Check system update status
  |
  v
Confirm installation policy
  |
  v
Resolve AUR helper
  |
  v
Detect display managers and hardware
  |
  v
Apply feature availability constraints
  |
  v
Select and validate optional features
  |
  v
Validate required module files
  |
  v
Execute core installation modules
  |
  v
Execute selected optional modules
  |
  v
Deploy Fastfetch fallback when applicable
  |
  v
Execute final verification
  |
  v
Report installation result

The following sections describe these stages in detail.

5. Argument Processing

The installer parses arguments before performing environment checks.

Supported arguments are:

Argument| Responsibility
"--preset FILE"| Load defaults from an approved preset.
"--aur-helper NAME"| Request "yay" or "paru" when no supported helper is already installed.
"--dry-run"| Run the restricted dry-run workflow.
"-y", "--yes", "--non-interactive"| Disable interactive selection and use preset state.
"--ignore-updates"| Allow a non-interactive run to continue when updates are pending.
"--help", "-h"| Display installer usage information.

Unknown arguments and invalid argument combinations produce a usage error.

The installer rejects duplicate "--preset" and "--aur-helper" arguments.

"--ignore-updates" is intended for use with non-interactive execution.

6. Preflight Validation

6.1 Runtime requirements

The main installer validates:

- Bash 4.4 or newer.
- Execution by a regular user rather than root.
- An Arch Linux environment.
- Availability of "pacman".
- Required system commands.

The installer must not proceed when the runtime environment fails these checks.

6.2 Logging initialization

The parent installer initializes logging before loading a preset or executing installation modules.

The default log directory is:

Install-Logs/

The directory can be overridden with the "HETFS_LOG_DIR" environment variable.

The configured path must:

- Be absolute.
- Not be a symbolic link.
- Resolve to a directory owned by the invoking user.
- Not be group-writable or world-writable.

The installer creates or validates a private lock file and uses "flock" to prevent concurrent installer execution.

Each session receives a separate log file. The session log is created with restrictive permissions.

Old installer logs may be removed on a best-effort basis when they exceed the configured age threshold. Log cleanup is disabled during dry-run execution.

The parent installer owns output capture. Modules must not create independent session logs.

6.3 Sudo validation

Normal installation validates sudo access and starts a keepalive process.

Dry-run execution does not perform the initial sudo validation or start the keepalive process.

The installer must not be launched as root to bypass this validation.

6.4 Audio conflict validation

The installer checks for an existing PulseAudio package because the core audio configuration uses PipeWire.

A detected conflict stops the installation and requires the user to resolve the existing audio configuration before continuing.

6.5 Required utilities

The installer checks or installs required utilities according to the execution mode.

The interactive workflow uses "whiptail" for dialogs. The installer also requires PCI utilities for hardware detection during normal execution.

Dry-run behavior differs: missing "lspci" causes NVIDIA detection to be skipped with a warning rather than triggering package installation.

7. Preset Loading and Feature State

7.1 Preset location

Approved presets are stored under:

presets/

The current allowlist is:

- "default.conf"
- "minimal.conf"
- "gaming.conf"

7.2 Preset validation

Presets are configuration data. They are never sourced or executed as shell scripts.

The installer validates:

- The requested preset name.
- Membership in the approved preset allowlist.
- The preset directory and file type.
- Symbolic-link restrictions.
- Path resolution and directory confinement.
- Assignment syntax.
- Supported feature keys.
- Accepted values.
- Duplicate assignments.

Only assignments in the following format are accepted:

feature_key=ON
feature_key=OFF

Blank lines and comment lines are ignored.

Malformed assignments, unknown keys, duplicate assignments, and unapproved paths cause validation to fail.

7.3 Feature defaults

Optional feature state is initialized by the main installer.

When a preset is supplied, its validated assignments update that state.

When no preset is supplied, optional features remain disabled unless selected through the interactive interface.

7.4 Presets do not bypass runtime checks

A valid preset does not guarantee that every selected feature can run.

The installer still checks:

- Whether the selected feature is available.
- Whether its module files exist.
- Whether its dependencies are satisfied.
- Whether the feature is applicable to the detected system.

Preset validation and feature execution validation are separate responsibilities.

8. System Update Policy

The installer checks for available system updates when "checkupdates" is available.

This check is informational. It does not perform a full system upgrade.

The project does not automatically execute:

sudo pacman -Syu

It also avoids standalone package database synchronization:

sudo pacman -Sy

When update information is unavailable, the installer reports that the status is unknown rather than assuming the system is current.

In non-interactive mode, pending updates stop the installation unless "--ignore-updates" is supplied.

Users remain responsible for system-wide package maintenance.

Dry-run execution skips the system update check.

9. AUR Helper Resolution

The installer supports:

- Yay.
- Paru.

Resolution follows this priority:

1. Use an installed "paru" helper when available.
2. Otherwise, use an installed "yay" helper when available.
3. If neither exists, use the requested helper from "--aur-helper".
4. If neither exists and execution is interactive, ask the user to select one.
5. If neither exists and execution is non-interactive without an explicit request, stop with an error.

An explicitly requested helper does not replace an already installed supported helper.

The resolved helper determines which AUR installation module is required:

Helper| Module
Yay| "yay.sh"
Paru| "paru.sh"

The main installer validates the selected helper module before beginning core installation.

10. Hardware and Service Detection

Before feature selection, the installer detects relevant system state.

Current checks include:

- Active or enabled display managers.
- NVIDIA GPU presence.
- Existing input-group membership.
- Existing NVIDIA driver packages where needed for dependency validation.

10.1 Display manager constraints

If another display manager is active or enabled, the installer marks SDDM as unavailable for the current selection.

The SDDM installation and its theme must not be treated as independent when SDDM installation has been skipped or failed.

10.2 NVIDIA detection

The installer detects NVIDIA hardware and informs the user about the supported driver generation.

Detection does not establish that the selected driver is compatible with every kernel or hardware configuration.

The NVIDIA module remains responsible for its own detailed compatibility checks.

10.3 Feature availability constraints

The installer applies constraints to preset and interactive feature state.

A selected feature is disabled when:

- Its required module is unavailable.
- It is not applicable to the detected system.

This stage prevents unavailable options from being treated as executable selections.

11. Optional Feature Selection

11.1 Interactive selection

Interactive execution presents a "whiptail" checklist.

The user can select optional features, review the selection, and confirm the installation.

Cancelling the selection exits without proceeding to installation.

When the user does not select optional dotfiles deployment, the installer explicitly explains that it will continue without "archdotfiles". The bundled Fastfetch fallback may still be considered separately.

11.2 Non-interactive selection

Non-interactive execution does not display selection dialogs.

It converts the validated preset state into the selected feature list.

Without a preset, the installation proceeds with core components only.

11.3 Dependency validation

The current dependency checks include:

Feature| Dependency
"sddm_theme"| SDDM must be selected or already installed.
"nouveau"| NVIDIA configuration must be selected or a supported NVIDIA driver must already be installed.
"pokemon"| Zsh must be selected or already available.

Invalid selections must be corrected before installation continues.

12. Module Availability Validation

Before core installation begins, the installer validates the required module files.

The required list includes:

- Core modules.
- The selected AUR helper module.
- Every module associated with the selected optional features.
- The final verification module.

The validation rejects missing, unreadable, non-regular, or symbolic-link module paths.

For the Thunar feature, both "thunar.sh" and "thunar_default.sh" are required.

This validation prevents the installer from starting a normal installation with an incomplete selected module set.

It does not prove that a module will complete successfully at runtime.

13. Core Installation

Core modules execute in a fixed order.

Order| Module| Responsibility
1| "00-base.sh"| Base system packages and prerequisites.
2| "pacman.sh"| Pacman-related configuration.
3| "yay.sh" or "paru.sh"| Selected AUR helper installation.
4| "01-hypr-pkgs.sh"| Hyprland package dependencies.
5| "pipewire.sh"| Audio configuration.
6| "fonts.sh"| Font installation.
7| "hyprland.sh"| Hyprland installation and configuration.

The main installer invokes each required module through "run_required()".

A required module failure stops the installation immediately and reports the failing module.

The core sequence is part of the installer's execution contract. Reordering modules requires reviewing their dependencies and updating the orchestration and documentation.

14. Optional Feature Execution

14.1 Feature registry

The main installer maintains the optional feature registry.

Feature key| Module or modules
"nvidia"| "nvidia.sh"
"nouveau"| "nvidia_nouveau.sh"
"input_group"| "InputGroup.sh"
"sddm"| "sddm.sh"
"sddm_theme"| "sddm_theme.sh"
"gtk_themes"| "gtk_themes.sh"
"bluetooth"| "bluetooth.sh"
"thunar"| "thunar.sh", "thunar_default.sh"
"quickshell"| "quickshell.sh"
"xdph"| "xdph.sh"
"zsh"| "zsh.sh"
"pokemon"| "zsh_pokemon.sh"
"rog"| "rog.sh"
"dots"| "dotfiles-main.sh"

The registry in "install.sh" is the current source of truth for feature-to-module relationships and execution order.

14.2 Execution ordering

Selected optional features execute in registry order.

The current order includes dependency-sensitive relationships:

- NVIDIA configuration precedes Nouveau configuration.
- SDDM installation precedes its theme.
- Zsh installation precedes Pokemon color scripts.

The installer also skips dependent operations when their prerequisite installation was skipped or failed.

14.3 Optional module failures

Optional feature failures do not immediately terminate the entire installation.

Instead, the parent installer:

1. Records the failing module.
2. Marks the corresponding feature as failed.
3. Reports the failure.
4. Continues with remaining eligible optional features.

Dependent features may be skipped when their prerequisites fail.

The final exit status reflects recorded optional failures.

14.4 Module invocation contract

The parent installer invokes modules using Bash from the repository root.

The execution environment includes:

Variable| Purpose
"HETFS_AUR_HELPER"| Resolved AUR helper.
"HETFS_LOG_DIR"| Parent-controlled log directory.
"HETFS_NONINTERACTIVE"| Non-interactive state, represented by "0" or "1".

The parent installer also:

- Closes the inherited installer lock file descriptor for the child process.
- Captures standard output and standard error.
- Appends module output to the session log.
- Checks the module exit status.
- Reports module execution results.

Modules must not create their own interactive dialogs or prompts. They must return zero on success and a non-zero status on failure.

15. Dry-Run Execution

15.1 Parent behavior

The main installer supports "--dry-run".

The documented dry-run contract permits filesystem changes only for the logging infrastructure required by the run.

It skips:

- Initial sudo validation and keepalive.
- System update checks.
- Log rotation.
- Normal package installation of missing prerequisites.
- Unsupported module execution.

The logging directory, lock file, and session log may still be created or updated.

15.2 Module allowlist

Only modules explicitly listed in "DRY_RUN_MODULES" are executed with "--dry-run".

The current allowlist is:

- "nvidia.sh"
- "nvidia_nouveau.sh"

Other modules are reported as skipped because they do not have verified dry-run support.

15.3 Dry-run limitations

A skipped module is not a successful preview of its implementation.

The presence of a "--dry-run" argument in a module is not sufficient evidence that it is safe.

A module must be independently tested for side effects before it is added to the parent installer's dry-run allowlist.

Dry-run results must be interpreted as a limited execution preview, not as proof that a complete installation would succeed.

16. Fastfetch Fallback Deployment

The installer has a separate Fastfetch fallback path.

It is considered only when the optional "dots" feature has not been selected.

The fallback requires:

- Fastfetch to be installed.
- The bundled Fastfetch asset directory to exist.
- A valid bundled "config.jsonc".
- A valid user configuration destination.
- No existing recognized Fastfetch configuration.

Recognized existing configuration formats include JSONC, JSON, YAML, and TOML.

The fallback preserves existing user configuration and copies only missing assets.

When "dots" is selected, the fallback is skipped because the external "archdotfiles" integration owns the selected user configuration deployment path.

During dry-run, the installer reports the intended fallback operation without creating the configuration.

17. Final Verification

After optional feature execution and Fastfetch handling, the main installer invokes:

install-scripts/02-Final-Check.sh

The final verification module is executed through the same parent-controlled output capture path.

A failure is recorded and reported, but it does not immediately abort the remaining final-status logic.

The final installer result also checks whether either "hyprland" or "hyprland-git" is installed.

Package presence is not a complete runtime test of a graphical session. Users should still verify their actual hardware, display manager, and desktop environment after installation.

18. Completion and Exit Status

The main installer uses the following exit statuses:

Status| Meaning
"0"| Installation completed successfully.
"1"| Installation failed.
"2"| Invalid command-line usage.
"3"| Installation completed, but one or more optional modules or verification steps failed.

A successful installation may display a reboot recommendation.

In interactive mode, the user can choose whether to reboot.

In non-interactive mode, the installer does not automatically reboot.

A non-zero optional-module result must not be reported as a completely successful installation.

19. Failure Handling

The parent installer uses strict Bash execution settings and error and exit handlers.

Its failure-handling responsibilities include:

- Reporting the failed command and location where available.
- Recording fatal errors in the session log.
- Stopping the sudo keepalive process.
- Preserving the relevant exit status.
- Reporting optional module failures separately from required module failures.
- Preventing concurrent installer sessions through the lock.

19.1 Required module failure

A required core module failure stops the installation.

The installer reports the failed module and directs the user to the session log.

19.2 Optional module failure

An optional module failure is recorded, and execution continues where dependencies permit.

The installer returns status "3" if one or more failures remain recorded at completion.

19.3 Interrupted execution

The parent installer handles interrupt and termination signals and attempts to record the interruption.

Signal handling does not guarantee rollback of system changes already performed by a module.

Users must treat an interrupted installation as potentially partially applied and inspect the relevant logs and system state before retrying.

20. Configuration Ownership During Execution

The installation flow must preserve the boundaries between system provisioning and user configuration.

Responsibility| Owner
System packages and dependencies| Arch-Hyprland
System services and hardware integration| Arch-Hyprland
Installation orchestration| Arch-Hyprland
User dotfiles and chezmoi source| "archdotfiles" (https://github.com/hetfs/archdotfiles)
Shell configuration| "shell-config" (https://github.com/hetfs/shell-config)
Neovim configuration| "nvim-config" (https://github.com/hetfs/nvim-config)
WezTerm configuration| "wezterm-config" (https://github.com/hetfs/wezterm-config)

The optional "dots" feature delegates user configuration deployment to "install-scripts/dotfiles-main.sh".

That module integrates with the external "hetfs/archdotfiles" source through chezmoi.

The integration must preserve an existing chezmoi source and must not automatically apply user configuration changes.

The user remains responsible for reviewing and applying proposed configuration changes.

21. Execution Invariants

The following invariants govern the installation flow.

1. The main installer must not run as root.
2. Presets must be validated as data and never sourced.
3. Only approved preset files may be loaded.
4. The parent installer owns logging and output capture.
5. Required core modules execute in their defined order.
6. Optional modules execute only when selected and available.
7. Dependent features must not run after prerequisite failures.
8. A missing selected module must be detected before core installation begins.
9. The installer must not perform automatic full system upgrades.
10. Existing user configuration must be preserved unless an explicit policy authorizes modification.
11. External configuration remains owned by its source repository.
12. Dry-run execution must not be treated as proof of complete installation safety.
13. A failure must not be reported as a successful installation.
14. Interrupted execution must not be represented as a complete rollback.

22. Testing Requirements

Changes to the execution flow require validation appropriate to the affected stage.

Area| Required validation
Argument parsing| Valid arguments, missing values, duplicate arguments, and unknown arguments.
Bootstrap| Missing Git, fresh clone, clean checkout update, and invalid checkout rejection.
Presets| Approved paths, malformed syntax, duplicate keys, unknown keys, and invalid values.
Preflight| Unsupported operating system, root execution, missing commands, and invalid logging paths.
Logging| Unsafe directory ownership, symbolic links, lock contention, and log creation failures.
AUR helper| Existing helper precedence, explicit selection, and missing helper behavior.
Feature selection| Interactive and non-interactive selection, invalid dependencies, and unavailable modules.
Core execution| Correct order, required module failure, and output capture.
Optional execution| Feature ordering, dependent feature skips, and failure continuation.
Dry-run| Filesystem side effects, skipped modules, and allowlisted module behavior.
Fastfetch| Existing configuration preservation and fallback deployment conditions.
Final verification| Missing Hyprland package and final-check failure.
Exit handling| Success, usage error, required failure, optional failure, and interruption.

Tests must use isolated fixtures or controlled environments. They must not execute destructive system provisioning against the CI host.

23. Authoritative Implementation References

The following files define the current execution behavior.

File| Responsibility
"auto-install.sh"| Bootstrap, repository validation, clone, update, and installer handoff.
"install.sh"| Main orchestration, arguments, presets, selection, module execution, and final status.
"install-scripts/Global_functions.sh"| Shared package and installation functions.
"install-scripts/00-base.sh"| First core installation stage.
"install-scripts/pacman.sh"| Pacman configuration stage.
"install-scripts/yay.sh"| Yay installation stage.
"install-scripts/paru.sh"| Paru installation stage.
"install-scripts/01-hypr-pkgs.sh"| Hyprland package stage.
"install-scripts/pipewire.sh"| Audio installation stage.
"install-scripts/fonts.sh"| Font installation stage.
"install-scripts/hyprland.sh"| Hyprland installation stage.
"install-scripts/dotfiles-main.sh"| External user-configuration integration.
"install-scripts/02-Final-Check.sh"| Final installation verification.
"presets/"| Approved installation selections.
"tests/"| Automated regression and repository hygiene tests.
".github/workflows/ci.yml"| Automated repository validation.

24. Related Documentation

Document| Responsibility
"Architecture Overview" (overview.md)| High-level architecture and ownership boundaries.
"Documentation Architecture" (documents.md)| Documentation structure and authoring standards.
"Engineering Roadmap" (roadmap.md)| Milestones and engineering progress.
"Engineering TODO" (TODO.md)| Actionable engineering backlog.

The architecture overview explains the system at a conceptual level. This document explains the execution sequence. Module-specific implementation conventions belong in a separate module-design document when that document is introduced.

25. Maintenance Requirements

Review this document whenever changes affect:

- Bootstrap behavior.
- Installer entry points or command-line arguments.
- Preflight requirements.
- Logging and locking.
- Preset validation.
- AUR helper resolution.
- Hardware or service detection.
- Feature dependencies or execution order.
- Module invocation contracts.
- Dry-run support.
- Fastfetch fallback deployment.
- Final verification.
- Exit statuses and failure handling.

Documentation changes must follow verified implementation changes.

Do not describe a planned execution stage as implemented until its behavior has been reviewed and tested.

---

HETFS LTD.
Code for a Brighter Future.
