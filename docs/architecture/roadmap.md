HETFS Arch-Hyprland — Engineering Roadmap

Version: 1.9
Status: Proposed
Repository: "hetfs/Arch-hyprland" (https://github.com/hetfs/Arch-hyprland)
Historical baseline revision: "aab637cb8a3647626062c16daf4b6f2babdb591e"
Historical baseline date: 2026-12-20
Current verified revision: "92822732ce4c0e679ff22519f739bdfdcc78c9b1"
Current verification date: 2026-12-20
Roadmap revision date: 2026-12-20
Documentation specification: "docs/architecture/documents.md"
Canonical roadmap: "docs/architecture/roadmap.md"

---

1. Project Objective

HETFS Arch-Hyprland is a modular installer for configuring an existing Arch Linux installation with the Hyprland desktop environment.

The project aims to provide a predictable, maintainable, safe, and recoverable installation process that:

- Installs only features explicitly selected by the user.
- Preserves existing system and user configuration wherever possible.
- Uses modular installation scripts with clearly defined responsibilities.
- Validates configuration and prerequisites before privileged operations.
- Handles failures without leaving the system in an undocumented or misleading state.
- Establishes explicit resource ownership across installation components.
- Integrates external configuration repositories without duplicating their responsibilities.
- Provides conservative uninstallation based on verified resource ownership.
- Maintains accurate documentation and automated validation.
- Supports repeatable installation and recovery workflows.

The installer configures an existing Arch Linux installation. It does not install Arch Linux itself.

1.1 Architectural boundaries

The project follows a separation-of-responsibilities architecture.

Component| Primary responsibility
Arch-Hyprland| System installation, package management, hardware configuration, services, and desktop deployment integration
"archdotfiles"| User-level dotfiles, configuration templates, chezmoi source management, and user configuration deployment
"shell-config"| Shell configuration and related shell tooling
"nvim-config"| Neovim configuration
"wezterm-config"| WezTerm configuration
External package repositories| Distribution and maintenance of their respective software

Arch-Hyprland consumes external configuration repositories. It must not independently maintain, duplicate, or replace their configuration assets.

The installer owns the integration and deployment workflow, not the external configuration itself.

1.2 Core engineering principles

1. Explicit user selection.
2. Minimal system modification.
3. Clear resource ownership.
4. Modular implementation.
5. Predictable execution.
6. Safe failure handling.
7. Verifiable installation state.
8. Conservative uninstallation.
9. Reproducible testing.
10. Documentation backed by implementation evidence.

---

2. Repository Baseline and Evidence

2.1 Historical baseline

The original engineering baseline is:

"aab637cb8a3647626062c16daf4b6f2babdb591e"

The historical inspection was performed on 2026-12-20. It established source-level observations, not proof that static checks, tests, or installation workflows passed.

Subsequent changes must not be attributed to this historical revision.

2.2 Current verified baseline

The latest repository revision inspected for this roadmap is:

"92822732ce4c0e679ff22519f739bdfdcc78c9b1"

"View the verified repository revision" (https://github.com/hetfs/Arch-hyprland/commit/92822732ce4c0e679ff22519f739bdfdcc78c9b1).

The current inspection covered:

- Repository tree and tracked files.
- Main installer and bootstrap.
- Installation modules and shared functions.
- Preset files and feature registry.
- Uninstaller and existing tests.
- Desktop configuration assets.
- Fastfetch and Zsh integration.
- Dotfiles integration.
- Documentation and repository configuration.
- GitHub Actions workflow and its latest verified execution.

This revision is the reference point for the current engineering assessment. Findings must identify the exact revision on which they were verified.

2.3 Evidence register

Maintain the engineering findings register at:

"docs/development/engineering-findings.md"

This document is not present in the current verified repository tree. Its creation remains an M0 deliverable.

Every finding must contain:

- Finding identifier.
- Repository revision.
- Affected file or directory.
- Relevant function, section, or line.
- Verification date.
- Severity.
- Description.
- Expected behavior.
- Actual behavior.
- Recommended remediation.
- Assigned milestone.
- Verification status.
- Resolution reference.

Use these verification statuses:

- Confirmed.
- Requires investigation.
- Remediation proposed.
- Remediation implemented.
- Static verification passed.
- Dynamic verification passed.
- Accepted limitation.
- Closed.

A source inspection must not be reported as a successful runtime test.

2.4 Current repository findings

The following table records the current engineering assessment. It is not a substitute for the detailed evidence register.

Area| Verified state| Required action
Main installer| "install.sh" uses a feature registry and optional module dispatch| Continue orchestration, dependency, and failure-path audit
Bootstrap| "auto-install.sh" exists| Verify update, source trust, and execution behavior
Uninstaller| "uninstall.sh" uses explicit removal allowlists| Document current behavior and design manifest migration
Shared functions| "Global_functions.sh" is the canonical library| Verify all consumers and direct-execution assumptions
Dotfiles integration| "dotfiles-main.sh" is registered under "dots"| Complete controlled integration and recovery testing
Presets| Three approved presets exist| Correct parser incompatibility and verify feature selections
Zsh| Zsh and Pokémon modules exist| Audit configuration ownership and startup integration
Fastfetch| Multiple configuration assets exist| Verify deployment, rendering compatibility, and dependencies
Terminal| WezTerm is the active terminal| Review remaining Kitty-specific assets and references
AGS| "install-scripts/ags.sh" exists but is not registered in the feature registry| Decide whether to register it or retain it as an explicitly isolated module
Legacy installer| Four scripts exist under "assets/hyprland-install/scripts/"| Establish support and maintenance disposition
Documentation| Architecture documents exist| Correct Markdown structure, stale statements, links, and navigation
CI| ".github/workflows/ci.yml" exists| Remediate failing validation jobs
Tests| Preset and repository-hygiene test scripts exist| Correct failures and expand coverage
Git hygiene| Runtime log policy and hygiene test exist| Verify the test after the preset failure is resolved
Branch protection| Not verified as enabled| Review required checks after CI stabilizes

2.5 Current CI status

The repository has an established GitHub Actions workflow:

".github/workflows/ci.yml"

It currently contains two jobs:

1. Shell validation and regression tests.
2. Documentation and formatting validation.

The workflow uses least-privilege "contents: read" permissions and pins its third-party GitHub Actions by commit SHA.

The latest verified run is:

"GitHub Actions run 50651876243" (https://github.com/hetfs/Arch-hyprland/actions/runs/50651876243).

Validation| Latest result
Bash syntax validation| Passed
ShellCheck| Passed
Preset regression tests| Failed
Repository hygiene tests| Skipped
Markdown lint| Failed
EditorConfig validation| Skipped

The workflow exists, but CI is not yet healthy.

The current failure must be treated as a remediation task. Do not describe CI as passing or branch protection as ready until the required checks succeed consistently.

2.6 Preset validation defect

The approved preset files currently contain explanatory text and separators that are not valid entries under the strict parser in "install.sh".

The parser accepts supported "key=ON" and "key=OFF" assignments, blank lines, and comment lines. Other content is rejected.

Consequently, the approved presets fail regression validation.

The remediation must:

- Preserve explanatory content as comments.
- Preserve existing option values.
- Retain strict parsing.
- Avoid evaluating preset files as shell code.
- Keep path validation and preset allowlisting intact.

Do not weaken the parser to accommodate malformed preset files.

2.7 Feature registry and AGS

The current feature registry contains these 14 optional keys:

- "nvidia"
- "nouveau"
- "input_group"
- "sddm"
- "sddm_theme"
- "gtk_themes"
- "bluetooth"
- "thunar"
- "quickshell"
- "xdph"
- "zsh"
- "pokemon"
- "rog"
- "dots"

The existing "install-scripts/ags.sh" module is not registered in "OPTION_KEYS" or "OPTION_SCRIPTS".

Its existence does not make AGS an available installer feature.

An explicit architectural decision is required:

- Register AGS as an optional feature after reviewing dependencies, user selection, failure behavior, and testing; or
- Retain it as an isolated module and document that the main installer does not invoke it.

Do not silently add it to the feature registry or delete it without review.

2.8 Shared library ownership

Canonical shared-library path:

"install-scripts/Global_functions.sh"

This remains the single source of shared installation functions.

Earlier inconsistent imports referencing "00-functions.sh" have been corrected in the reviewed integration modules, including:

- "install-scripts/yay.sh"
- "install-scripts/zsh.sh"
- "install-scripts/zsh_pokemon.sh"
- "install-scripts/dotfiles-main.sh"

The remaining task is repository-wide verification of all shared-library consumers, including path resolution, failure propagation, and execution assumptions.

Do not introduce a duplicate compatibility library.

2.9 Dotfiles integration architecture

The optional dotfiles integration uses:

"hetfs/archdotfiles" (https://github.com/hetfs/archdotfiles)

The responsibilities are:

Responsibility| Owner
Install and verify chezmoi| Arch-Hyprland integration
Initialize the approved external source| Arch-Hyprland integration
Verify repository origin| Arch-Hyprland integration
Review proposed changes| User-controlled chezmoi workflow
Maintain templates and dotfiles| "archdotfiles"
Apply user configuration| Explicit user action
Maintain future dotfiles changes| "archdotfiles" and user-controlled chezmoi workflow

The integration must:

1. Verify chezmoi availability.
2. Initialize the approved external source when appropriate.
3. Verify the source repository and origin.
4. Preserve an existing chezmoi source.
5. Display the proposed changes with "chezmoi diff".
6. Leave configuration application to the user.

It must not:

- Copy dotfiles into Arch-Hyprland.
- Replace an existing chezmoi source automatically.
- Silently overwrite user configuration.
- Automatically apply external configuration.
- Claim ownership of resources maintained by "archdotfiles".

The preferred update workflow is:

"chezmoi git -- pull" → "chezmoi diff" → explicit "chezmoi apply" → verification.

The "dots" option is registered but remains disabled in all three approved presets. Its registration does not establish production readiness.

2.10 Terminal and desktop configuration

WezTerm is the active terminal emulator.

The project must:

- Treat WezTerm as the active terminal in relevant integration assets.
- Review remaining Kitty-specific configuration.
- Distinguish active dependencies from legacy assets.
- Avoid deleting legacy files without a documented disposition.
- Avoid maintaining duplicate user-level terminal configuration.

WezTerm configuration belongs to "wezterm-config".

Arch-Hyprland owns the system installation and deployment integration required for the terminal to work.

2.11 Fastfetch and Zsh integration

Fastfetch deployment must account for:

- Existing configuration files.
- User configuration ownership.
- Terminal protocol compatibility.
- Image rendering requirements.
- Pokémon colorscript dependencies.
- Zsh startup behavior.

A failed or skipped optional deployment must not leave startup configuration referencing unavailable resources.

Zsh configuration remains the responsibility of the external configuration ecosystem where managed through "archdotfiles" and "shell-config".

Arch-Hyprland owns package installation and the necessary integration.

---

3. Engineering Principles

3.1 Preserve modular architecture

- Keep orchestration in the main installer.
- Keep feature modules focused.
- Maintain one shared implementation for common operations.
- Avoid duplicate package, logging, and privilege-management logic.
- Preserve established repository boundaries.
- Avoid unnecessary structural changes.

3.2 Fail safely

- Validate prerequisites before modifications.
- Propagate meaningful exit codes.
- Stop dependent operations after critical failures.
- Preserve original failure status during cleanup.
- Report partial completion accurately.

3.3 Preserve user state

- Never overwrite user configuration without an explicit policy.
- Preserve unknown resources.
- Validate paths and symbolic links.
- Use backups where ownership requires them.
- Avoid deleting resources based only on filenames.

3.4 Establish resource ownership

Distinguish:

- Project-owned files.
- Installer-created files.
- Installer-modified files.
- External repository-managed files.
- Existing user-owned files.
- Shared system resources.
- Resources with uncertain ownership.

Unknown ownership must be treated conservatively.

3.5 Keep configuration data-only

- Never source or evaluate preset files.
- Validate every supported key and value.
- Reject unknown configuration.
- Reject duplicate keys.
- Resolve feature availability before installation.
- Do not silently enable unavailable features.

3.6 Verify before documenting

Separate:

- Source inspection.
- Static validation.
- Unit testing.
- Integration testing.
- Dynamic system verification.

A proposed implementation must never be described as a verified implementation.

3.7 Test continuously

- Maintain CI from the beginning of implementation.
- Test failure paths.
- Use controlled shell fixtures.
- Use disposable virtual machines for privileged tests.
- Keep verification evidence traceable to repository revisions.

---

4. Development Milestones

Effort estimates are relative planning estimates, not delivery commitments.

Milestone| Name| Estimate| Current status
M0| Repository baseline and architecture audit| M| In progress
M1| CI bootstrap and baseline validation| M| In progress
M2| Preset integrity and feature availability| S| In progress
M3| Static shell audit and integration remediation| L| In progress
M4| Preset schema and deterministic configuration loading| M| Pending
M5| Installer safety and failure handling| XL| Not started
M6| Hardware, display manager, and service reliability| L| Not started
M7| Installation manifest and safe uninstallation| XL| Not started
M8| Automated testing and dynamic verification| XL| In progress
M9| Documentation and recovery| L| In progress
M10| Release readiness| M| Not started

Milestone status describes engineering progress, not release readiness.

A milestone remains in progress until its acceptance criteria have supporting evidence.

---

5. Milestone Specifications

M0 — Repository Baseline and Architecture Audit

Objective: Establish a verified understanding of repository structure, implementation, and ownership.

Completed groundwork:

- Current repository revision identified.
- Main installer and feature registry inspected.
- Presets and shared library inspected.
- Dotfiles integration reviewed.
- CI workflow and existing tests inspected.
- Architecture documents and repository configuration inspected.

Remaining scope:

- Complete the tracked-file inventory.
- Map every installer entry point.
- Map parent-to-child execution.
- Map every preset key to its implementation.
- Identify all shared-function consumers.
- Review package and external dependencies.
- Inspect configuration assets.
- Identify missing, duplicated, obsolete, and disconnected resources.
- Review legacy installer boundaries.
- Compare documentation with implementation.
- Identify security and reliability risks.
- Record directory ownership and disposition.

Deliverables:

- "docs/development/engineering-findings.md"
- Verified repository inventory.
- Installer execution-flow map.
- Feature-to-module mapping.
- Dependency inventory.
- Script inventory.
- Directory disposition register.
- Documentation gap inventory.
- Initial risk register.

Acceptance criteria:

- Every installer entry point is identified.
- Every feature has a verified implementation or explicit limitation.
- Shared library ownership is documented.
- Every tracked shell script is inventoried.
- Every tracked directory has a disposition.
- Findings reference the inspected revision.
- Static and dynamic verification remain distinct.

M1 — CI Bootstrap and Baseline Validation

Objective: Establish reliable automated validation and remediate the existing CI failures.

Existing implementation:

- GitHub Actions workflow is present.
- Bash syntax validation is implemented.
- ShellCheck is implemented.
- Preset regression tests are integrated.
- Repository hygiene tests are integrated.
- Markdown lint is integrated.
- EditorConfig validation is integrated.

Remaining scope:

- Fix preset validation failures.
- Correct Markdown lint violations.
- Verify EditorConfig validation after preceding steps pass.
- Review test ordering and failure diagnostics.
- Establish reproducible local validation commands.
- Evaluate whether Vale should be integrated into CI.
- Review workflow maintenance and dependency pinning.
- Enable required branch checks only after stable operation.

Requirements:

- Least-privilege workflow permissions.
- Third-party actions pinned to reviewed commit SHAs.
- Clear separation of baseline defects and newly introduced defects.
- Reproducible local commands.
- Actionable failure output.
- Pull-request validation.

The HETFS documentation validation action is not a dependency until its source, ownership, maintenance responsibility, and validation contract are established.

Acceptance criteria:

- All required CI jobs pass.
- Validation commands are reproducible locally.
- Third-party actions are pinned.
- Legacy exceptions are documented.
- Required branch checks are enabled only after stable operation.

M2 — Preset Integrity and Feature Availability

Objective: Ensure presets accurately represent available and supported functionality.

Immediate remediation:

Correct the three approved preset files:

- "presets/default.conf"
- "presets/minimal.conf"
- "presets/gaming.conf"

Convert explanatory text and separators into comments without changing valid feature selections.

Scope:

- Review every preset.
- Validate feature keys against the registry.
- Validate module availability.
- Correct inaccurate feature comments.
- Review optional feature defaults.
- Confirm "dots" remains disabled by default.
- Resolve the AGS registration decision.
- Preserve unrelated user selections.

Current preset selections to preserve:

Feature| Default| Minimal| Gaming
"nvidia"| OFF| OFF| OFF
"nouveau"| OFF| OFF| OFF
"input_group"| OFF| OFF| ON
"sddm"| OFF| OFF| ON
"sddm_theme"| OFF| OFF| ON
"gtk_themes"| OFF| OFF| ON
"bluetooth"| OFF| OFF| ON
"thunar"| OFF| OFF| ON
"quickshell"| OFF| OFF| ON
"xdph"| OFF| ON| ON
"zsh"| OFF| OFF| ON
"pokemon"| OFF| OFF| OFF
"rog"| OFF| OFF| OFF
"dots"| OFF| OFF| OFF

The dotfiles feature is an optional integration, not an unavailable feature.

Acceptance criteria:

- All approved presets pass strict parser validation.
- Comments match actual values.
- Unrelated selections are preserved.
- Dotfiles deployment remains opt-in.
- Every enabled feature maps to an available module.
- Preset validation is automated.

M3 — Static Shell Audit and Integration Remediation

Objective: Audit all tracked shell scripts and correct architectural and implementation defects.

Audit dimensions:

1. Execution flow and integration.
2. Privilege and security.
3. Error handling.
4. Filesystem and configuration.
5. Package management.
6. Idempotency.
7. Dry-run inventory.
8. Maintainability.
9. Resource ownership.
10. External dependencies.

The script inventory must be regenerated from the active Git revision. The original count of 32 scripts is historical, not a permanent inventory.

M3.1 — Shared-library integration

- Verify all consumers use "Global_functions.sh".
- Search tracked files for obsolete "00-functions.sh" references.
- Validate repository-relative path resolution.
- Review import failure handling.
- Verify direct module execution assumptions.
- Test failure propagation.

Do not create a duplicate compatibility library.

M3.2 — Installer integration

Review:

- Feature registry consistency.
- Optional module availability.
- Parent-to-child execution.
- Argument forwarding.
- Exit-code handling.
- Logging ownership.
- Dependency ordering.
- Fastfetch deployment.
- Dotfiles integration.
- Final-check behavior.

The parent installer owns orchestration. Feature modules own their assigned installation and configuration operations.

M3.3 — Dotfiles integration

Verify:

- chezmoi installation and availability.
- Approved external repository URL.
- Existing source detection.
- Source origin verification.
- Existing user configuration preservation.
- "chezmoi diff" execution.
- Explicit application boundary.
- Error handling when initialization fails.

The module must not modify external configuration ownership.

M3.4 — Terminal and configuration assets

Review:

- WezTerm references.
- Legacy Kitty references.
- Fastfetch configuration compatibility.
- Zsh startup configuration.
- Pokémon colorscript dependencies.
- Thunar and XFCE integration.
- Configuration deployment ownership.

Do not remove existing configuration assets solely because they reference a legacy component.

M3.5 — AGS module disposition

Review "install-scripts/ags.sh".

Determine whether the module should be:

- Registered as a supported optional feature.
- Retained as an isolated, manually invoked module.
- Deprecated under an approved removal plan.

Any registration must include dependency validation, user selection, execution ordering, failure handling, and test coverage.

The module's current lack of a dry-run implementation must be respected.

M3.6 — Legacy script disposition

Every script under "assets/hyprland-install/scripts/" must receive one disposition:

- Supported.
- Retained but isolated.
- Deprecated.
- Scheduled for removal.

The legacy workflow must not be presented as part of the main installer unless integration is verified.

M3.7 — Directory disposition

Review:

- "Install-Logs/"
- "assets/"
- "assets/hyprland-install/"
- "docs/"
- "install-scripts/"
- "presets/"
- "tests/"

Generated runtime logs must remain outside version control when confirmed safe.

Preserve the existing runtime-log ignore policy and hygiene tests.

Do not introduce unsupported directory assumptions such as "src/" or "static/" without an approved architectural decision.

Acceptance criteria:

- Every tracked shell script has a static review result.
- Every finding has severity and milestone assignment.
- Shared-library references are consistent.
- Every legacy script has a disposition.
- Every directory has a disposition.
- Dry-run support is inventoried.
- Uninstaller behavior is documented.
- No dynamic verification is claimed without test evidence.

M4 — Preset Schema and Configuration Loading

Objective: Establish deterministic and secure preset loading.

Scope:

- Define the complete preset schema.
- Validate supported keys.
- Validate "ON" and "OFF".
- Reject malformed entries.
- Reject duplicate keys.
- Reject unknown keys.
- Reject unsupported feature selections.
- Define configuration precedence.
- Improve error reporting.

Requirements:

- Presets remain data-only.
- Never source or evaluate presets.
- Apply configuration only after complete validation.
- Preserve explicit user selections.
- Document defaults.
- Validate feature dependencies.
- Detect errors before system changes begin.

Acceptance criteria:

- Supported presets pass schema validation.
- Invalid presets fail safely.
- Unknown and duplicate keys are rejected.
- Configuration resolution is deterministic.
- Automated parsing tests pass.

M5 — Installer Safety and Failure Handling

Objective: Establish consistent safety behavior across installation operations.

Preflight

- Validate the operating system.
- Validate required commands.
- Validate module dependencies.
- Validate package availability.
- Check disk space where required.
- Validate configuration and paths.
- Request privileges only when required.
- Review sudo authentication and keepalive behavior.

Package management

- Keep official repository operations separate from AUR operations.
- Avoid standalone "pacman -Sy".
- Never perform an automatic full system upgrade.
- Handle package failures explicitly.
- Verify package state after installation.
- Preserve user control over system maintenance.

Logging

- Define log ownership.
- Validate directory permissions.
- Protect session logs.
- Reject symbolic-link log targets.
- Improve cleanup.
- Prevent logging failures from concealing installation failures.
- Keep runtime logs out of version control.

Backup and restoration

Establish reusable backup primitives.

Requirements:

- Validate source and destination.
- Prevent accidental overwrite.
- Use collision-resistant naming.
- Preserve required metadata.
- Record backup information.
- Validate restoration targets.
- Preserve original failure status during cleanup.

Failure handling

- Stop dependent operations after critical failures.
- Preserve meaningful exit codes.
- Report partial completion.
- Provide recovery guidance.
- Avoid claiming rollback without implementation and verification.

Normative dry-run contract

Dry-run must preview planned operations without performing persistent installation effects.

Unless explicitly documented as an exception, dry-run must not:

- Install or remove packages.
- Modify system configuration.
- Modify user configuration.
- Enable or disable services.
- Rebuild initramfs.
- Modify bootloader configuration.
- Update installation manifests.
- Perform destructive operations.

Temporary diagnostic files are permitted only when documented and safely cleaned up.

The parent installer's logging infrastructure remains a documented, limited exception.

Dry-run output must distinguish planned operations from completed operations.

CLI consistency

Verify and document actual CLI behavior.

The known main installer interface includes:

- "--preset"
- "--aur-helper"
- "--dry-run"
- "--yes"
- "--non-interactive"
- "--ignore-updates"
- "--help"

Do not document unimplemented options such as "--verbose".

Keep bootstrap, installer, module, and uninstaller options distinct.

Installation trust model

The recommended installation workflow:

1. Clone the repository.
2. Review source and installation scripts.
3. Check out the intended revision.
4. Run "install.sh" explicitly.

Bootstrap remains an optional convenience entry point.

Acceptance criteria:

- Preflight runs before system changes.
- Privilege requirements are documented and tested.
- Package operations follow the update policy.
- Backup and restoration are tested.
- Dry-run follows the normative contract.
- CLI documentation matches implementation.
- Existing user configuration is preserved.
- Manual clone-and-review is the primary method.

M6 — Hardware, Display Manager, and Service Reliability

Objective: Improve hardware detection, driver configuration, display-manager handling, and service management.

NVIDIA

Review:

- GPU generation detection.
- Unsupported hardware.
- Package availability.
- Installed kernel coverage.
- Kernel module build capability.
- Module loading.
- Initramfs integration.
- Bootloader detection.
- Recovery after failed configuration.

Keep hardware compatibility, package installation, module build, module loading, and graphical session startup as separate verification stages.

Nouveau

Review:

- Existing blacklist configuration.
- NVIDIA module availability.
- Installed kernel coverage.
- Initramfs tooling.
- Backup and restoration.
- Recovery after failed changes.

Never blacklist Nouveau without verifying that the replacement driver is available for the applicable kernels.

SDDM

Review:

- Installed display managers.
- Active services.
- Enabled but inactive services.
- "display-manager.service" alias resolution.
- Existing configuration.
- Service enablement.
- Recovery after failed configuration.

Preserve existing display-manager state unless the user explicitly selects a change.

Services

Review:

- Bluetooth.
- PipeWire.
- SDDM.
- Other managed system services.
- User-level services and sockets.

Service changes must be explicit and reversible wherever the project owns the configuration.

Zsh and desktop startup

Preserve:

"SET_DEFAULT_SHELL=false"

Installing Zsh must not change the login shell without explicit opt-in.

Review the integration among:

- "zsh.sh"
- "zsh_pokemon.sh"
- Existing Zsh assets
- Fastfetch assets
- External Pokémon colorscript dependencies
- External shell configuration repositories

Avoid duplicate user configuration and partially modified startup files.

Acceptance criteria:

- Unsupported hardware is handled safely.
- Driver installation and operational verification remain separate.
- Nouveau configuration has a tested recovery path.
- Display-manager conflicts are detected.
- Service operations are idempotent.
- Login shell changes remain opt-in.
- Hardware and service modules pass assigned tests.

M7 — Installation Manifest and Safe Uninstallation

Objective: Establish reliable resource ownership through verifiable installation records.

Proposed location:

"/var/lib/hetfs-arch-hyprland/"

Final layout and permissions must be established before implementation.

Manifest contents

The versioned manifest should record:

- Schema version.
- Installer version.
- Installation identifier.
- Transaction identifier.
- Installation timestamp.
- Selected preset.
- Enabled features.
- Installed packages.
- Managed configuration files.
- Managed directories.
- Service changes.
- Driver configuration changes.
- Backup references.
- Transaction status.

Distinguish intended operations from verified completed operations.

Transaction lifecycle

Support:

- Started.
- In progress.
- Completed.
- Failed.
- Interrupted.

Writes must be validated and atomic where supported.

Interrupted transactions must never be treated as completed installations.

Ownership policy

Distinguish:

- Installer-created resources.
- Installer-modified resources.
- Pre-existing resources.
- Shared resources.
- External repository-managed resources.
- Resources with uncertain ownership.

Do not infer package ownership solely from before-and-after package lists.

Record transaction evidence and package installation reasons where available.

Preserve resources whose ownership cannot be established.

Uninstaller migration

Migrate from the current allowlist-only model to manifest-aware behavior.

Requirements:

- Preserve existing CLI functionality where appropriate.
- Validate manifest schema and integrity.
- Preview removal operations.
- Preserve unrelated resources.
- Back up managed user configuration.
- Avoid global orphan-removal operations.
- Handle missing or invalid manifests conservatively.
- Report uncertain ownership.
- Require explicit confirmation for destructive operations.
- Handle incomplete transaction records safely.

Backup integrity

Define:

- Backup location.
- Naming.
- Permissions.
- Checksums.
- Restoration validation.
- Collision handling.
- Interrupted backup recovery.

Acceptance criteria:

- Manifest schema is versioned.
- Writes are atomic where supported.
- Transaction states are recorded.
- Intended, attempted, and verified operations are distinguishable.
- Package ownership uses explicit evidence.
- Unknown resources are preserved.
- Invalid manifests fail safely.
- Backup and restoration tests pass.
- Existing uninstaller migration is documented.

M8 — Automated Testing and Dynamic Verification

Objective: Establish automated tests for configuration, installation logic, idempotency, dry-run behavior, and recovery.

Existing test foundation

The repository currently contains:

- "tests/test-preset-validation.sh"
- "tests/test-repository-hygiene.sh"

Both are integrated into CI. The preset test currently fails against the approved preset files. The repository-hygiene test is skipped when the earlier shell job fails.

These tests must be corrected and executed successfully before their coverage is treated as established.

Static validation

Integrate and maintain:

- ShellCheck.
- Bash syntax checks.
- Formatting checks.
- Documentation linting.
- Preset validation.
- Repository hygiene checks.

Unit testing

Test:

- Preset parsing.
- Configuration validation.
- Shared functions.
- Argument parsing.
- Manifest validation.
- Path validation.
- Backup naming.
- Collision handling.

Select a shell test framework during implementation planning. It must support isolated command and filesystem fixtures.

Dynamic shell audit

Verify:

- Repeated execution.
- Idempotency.
- Failure propagation.
- Cleanup after failure.
- Background process handling.
- Filesystem side effects.
- Privilege boundaries.
- Temporary-file handling.
- Recovery behavior.

Dry-run verification

Test every advertised dry-run implementation.

Include:

- Package operations.
- Configuration changes.
- Service operations.
- Initramfs operations.
- Bootloader operations.
- Manifest operations.
- Uninstaller previews.
- Bootstrap behavior where applicable.

Use command wrappers, filesystem snapshots, tracing, and isolated environments.

Integration testing

Test:

- Installer execution flow.
- Preset selection.
- Feature dependencies.
- Package wrappers.
- Service wrappers.
- Dotfiles initialization and review.
- Manifest lifecycle.
- Uninstaller preview.
- Recovery paths.

System testing

Use disposable virtual machines or equivalent isolated environments for operations affecting:

- Packages.
- Services.
- Kernel modules.
- Initramfs.
- Display managers.
- System-wide configuration.

Dotfiles feature gate

The dotfiles feature may be considered production-ready only after:

- External ownership boundaries are verified.
- Source initialization is tested.
- Repository origin validation is tested.
- Existing user configuration is preserved.
- Application remains explicitly user-controlled.
- Failure and recovery paths are tested.

Until those conditions are satisfied, retain the optional feature with conservative deployment behavior.

CI expansion

- Run fast tests on pull requests.
- Separate unit, integration, and system tests.
- Keep privileged system tests out of ordinary untrusted pull-request execution.
- Use least-privilege permissions.
- Pin third-party actions.
- Publish actionable diagnostics.

Acceptance criteria:

- Critical shared functions have test coverage.
- Preset validation is automated.
- Dotfiles integration is tested.
- Manifest behavior is tested.
- Dynamic audit findings have verification results.
- Dry-run claims have supporting evidence.
- Critical failure paths are covered.
- System tests use isolated environments.
- CI results are reproducible.

M9 — Documentation and Recovery

Objective: Deliver documentation that accurately describes verified implementation behavior.

All documentation must follow:

"docs/architecture/documents.md"

The canonical roadmap remains:

"docs/architecture/roadmap.md"

Do not create "docs/roadmap.md" or plan a roadmap migration.

Phase 1 — Documentation foundation

Maintain and complete:

- "docs/architecture/documents.md"
- "docs/architecture/roadmap.md"
- "docs/architecture/overview.md"
- "docs/architecture/installer-flow.md"
- "docs/architecture/feature-module-map.md"
- "docs/architecture/module-design.md"
- "docs/development/engineering-findings.md"

The last document remains a required deliverable and must be created in its approved location.

Correct the documentation specification so that its canonical roadmap references, target directory structure, and navigation agree with the actual repository architecture.

Phase 2 — User documentation

Create:

- Installation instructions.
- Requirements.
- First-run guidance.
- Preset documentation.
- Feature documentation.
- Dotfiles integration guidance.
- Hardware guidance.
- Display-manager guidance.
- Troubleshooting.
- Uninstallation.
- Recovery procedures.

Phase 3 — Operations documentation

Document:

- Logging.
- Package management.
- Configuration ownership.
- External repository integration.
- Backup and restoration.
- Manifest handling.
- Uninstaller behavior.
- Known limitations.
- Dry-run behavior verified by M8.

Phase 4 — Development documentation

Document:

- Repository structure.
- Module design.
- Coding standards.
- Testing.
- CI.
- Contribution workflow.
- Release process.
- Script audit findings and disposition.

Documentation remediation

The current documentation has structural and lint defects.

The latest verified CI run reported 267 Markdown lint diagnostics across seven architecture documents:

Document| Diagnostics
"module-design.md"| 151
"documents.md"| 33
"installer-flow.md"| 24
"TODO.md"| 19
"feature-module-map.md"| 15
"overview.md"| 13
"roadmap.md"| 12
Total| 267

Remediation must correct the Markdown rather than weaken the lint rules.

Required corrections include:

- Use semantic headings instead of numbered pseudo-headings.
- Convert pipe-separated pseudo-tables into Markdown tables.
- Fence shell examples with the correct language.
- Fence architecture diagrams appropriately.
- Resolve duplicate headings and heading-spacing violations.
- Correct stale documentation claims.
- Resolve broken internal links.
- Align documentation navigation with the canonical file locations.

The README currently references documentation paths that are not present in the repository, including the proposed "docs/roadmap.md" and "docs/development/engineering-findings.md".

Update those references to the approved structure. Do not create a second roadmap to satisfy a stale link.

Recovery requirements

Recovery procedures must reflect verified implementation behavior.

- NVIDIA recovery must account for installed drivers and kernel configuration.
- Nouveau recovery must restore project-managed configuration and regenerate initramfs.
- SDDM recovery must account for existing display-manager state.
- Package recovery must avoid partial upgrades.
- Backup restoration must validate both the target and backup contents.
- Dotfiles recovery must distinguish external configuration ownership from system installation ownership.

Acceptance criteria:

- Every document has a distinct responsibility.
- Internal links resolve.
- Documentation reflects implementation.
- Recovery procedures are tested or explicitly marked unverified.
- CLI documentation matches implementation.
- Documentation checks pass.

M10 — Release Readiness

Objective: Establish a stable, documented, and verifiable release.

Scope:

- Review all completed milestones.
- Resolve release-blocking findings.
- Validate every supported preset.
- Run the complete test suite.
- Verify installation in disposable environments.
- Verify uninstallation in disposable environments.
- Review hardware compatibility.
- Verify recovery instructions.
- Review licensing and third-party attribution.
- Confirm release notes and version metadata.
- Prepare release artifacts.

Release requirements:

- No unresolved critical findings.
- No unresolved high-severity findings without an approved release decision.
- All supported presets pass validation.
- All retained scripts have completed audits.
- CI passes.
- Documentation is current.
- Known limitations are disclosed.
- Installation and uninstallation are verified.
- Release artifacts are traceable to their source revision.

A release is ready only when implementation, tests, documentation, and known limitations agree.

---

6. Dependency and Execution Order

Milestone| Dependency| Execution relationship
M0| Starting point| Establishes repository scope and evidence
M1| M0 validation scope| CI remediation can proceed alongside M2 and M3
M2| M0 feature mapping| Preset remediation is an immediate priority
M3| M0 inventory| Static audit and integration remediation
M4| M2 and relevant M3 findings| Follows preset remediation
M5| M3 findings and M4 contracts| Establishes safety and dry-run contracts
M6| M3 findings and M5 safety primitives| Depends on safety foundations
M7| M5 ownership and backup foundations| Depends on resource-management design
M8| M1 CI and M4–M7 implementation| Grows throughout development
M9| Verified implementation and test results| Can begin earlier
M10| All required milestones| Final release verification

6.1 Parallel execution

The following work can proceed concurrently:

- CI remediation.
- Preset remediation.
- Static shell audit.
- Documentation structure preparation.
- Manifest design during M5.
- Test fixtures alongside implementation.
- External configuration integration review.

6.2 Required sequencing constraints

- M3 must not claim dynamic verification.
- M5 defines the normative dry-run contract.
- M8 verifies dry-run compliance.
- M7 must not replace the current uninstaller before its behavior is documented.
- Dotfiles must preserve external ownership and explicit application.
- M9 must not document unverified behavior as implemented.
- M10 cannot be completed while release-blocking findings remain.

---

7. Cross-Cutting Requirements

7.1 Security

- Validate external input.
- Avoid unsafe command construction.
- Validate downloaded resources.
- Avoid executing untrusted content without an explicit trust model.
- Use minimum required privileges.
- Protect logs and configuration.
- Follow manual clone-and-review installation policy.
- Verify external repository identity before configuration deployment.

7.2 Reliability

- Validate prerequisites.
- Keep operations idempotent where possible.
- Preserve sufficient state to diagnose failures.
- Report partial completion accurately.
- Handle cleanup failures without concealing original errors.
- Avoid continuing dependent operations after critical failures.

7.3 Maintainability

- Follow established naming conventions.
- Avoid duplicate shared functionality.
- Keep modules focused.
- Use clear function boundaries.
- Document non-obvious behavior.
- Keep shared libraries consistent.

7.4 Compatibility

- Support the declared Arch Linux environment.
- Detect unsupported conditions.
- Avoid assuming every system uses the same kernel, bootloader, display manager, or initramfs tooling.
- Document hardware and software limitations.
- Verify terminal and desktop integration against the actual environment.

7.5 User control

- Do not silently change the login shell.
- Do not silently enable unavailable features.
- Do not overwrite unrelated configuration.
- Do not automatically apply external dotfiles.
- Do not remove resources with uncertain ownership.
- Make destructive operations explicit.

7.6 Evidence and traceability

- Record repository revisions for findings.
- Link findings to affected files and milestones.
- Record test commands and results.
- Distinguish source inspection from dynamic verification.
- Keep implementation claims traceable to evidence.
- Record the verification environment for system-level tests.

---

8. Initial Risk Register

Risk| Impact| Mitigation
Preset parser incompatibility| Approved presets cannot load| Correct preset syntax without weakening parser validation
CI failures| Defects can reach release| Remediate preset tests and Markdown lint
Dotfiles ownership confusion| User configuration may be duplicated or overwritten| Enforce "archdotfiles" ownership
Unsafe dotfiles application| Existing configuration may be replaced| Require explicit chezmoi application
Incomplete dry-run support| Unexpected side effects| Define M5 contract and verify in M8
Unsafe shell operations| System damage or data loss| Static audit and dynamic testing
AGS registry ambiguity| Module may be incorrectly treated as a supported feature| Establish explicit registration or isolation decision
Legacy installer ambiguity| Duplicate or uncontrolled installation paths| M3 disposition decisions
Incorrect package ownership| Uninstaller removes unrelated packages| Manifest evidence in M7
Driver incompatibility| Failed graphical environment| Hardware checks and recovery in M6
Display-manager conflict| Broken graphical login| Test detection and recovery
Incomplete backups| Loss of user configuration| M5 primitives and M7 integrity checks
Interrupted installation| Inconsistent system state| Manifest transaction lifecycle
Terminal configuration drift| Incorrect terminal startup or rendering| Standardize WezTerm integration
Fastfetch startup inconsistency| Missing assets or failed startup commands| Verify deployment outcomes and dependencies
Documentation drift| Unsafe or unsuccessful user operations| M0 evidence and M9 documentation
Unprotected main branch| Unvalidated changes can merge| Enable branch protection after CI stabilizes

---

9. Explicit Non-Goals

The following remain outside the roadmap unless separately approved:

- Installing Arch Linux itself.
- Replacing the system package manager.
- Building a general-purpose Linux distribution installer.
- Automatically removing every package not listed in a manifest.
- Automatically restoring unrelated system configuration.
- Guaranteeing recovery from hardware failure.
- Supporting unverified distributions or operating systems.
- Rewriting every script solely for stylistic consistency.
- Removing legacy assets without a documented disposition.
- Maintaining or duplicating "archdotfiles".
- Maintaining "shell-config", "nvim-config", or "wezterm-config" configuration inside Arch-Hyprland.
- Automatically applying external dotfiles.
- Enabling destructive installation behavior without explicit user selection.

---

10. Revised Implementation Sequence

The implementation sequence reflects the current repository state. Completed groundwork is not scheduled as new work.

PR| Scope| Milestone
PR 1| Complete current baseline inventory and publish engineering findings| M0
PR 2| Remediate approved preset syntax and preserve existing selections| M2
PR 3| Resolve preset regression tests and verify repository hygiene tests| M1, M2, M8
PR 4| Correct Markdown structure and resolve current lint diagnostics| M1, M9
PR 5| Correct documentation specification, canonical roadmap references, and README links| M9
PR 6| Complete feature registry and module availability audit, including AGS disposition| M2, M3
PR 7| Complete tracked shell-script audit and repository directory disposition| M3
PR 8| Verify shared-library imports and module integration| M3
PR 9| Complete dotfiles integration and external ownership verification| M3, M8
PR 10| Review WezTerm, Fastfetch, and Zsh integration| M3, M6
PR 11| Document current uninstaller behavior and legacy script disposition| M3
PR 12| Implement preset schema validation and deterministic loading| M4
PR 13| Improve installer preflight, logging, backup, and failure handling| M5
PR 14| Standardize and verify dry-run behavior| M5, M8
PR 15| Improve driver, display-manager, and service reliability| M6
PR 16| Design and implement manifest-backed resource tracking| M7
PR 17| Migrate uninstaller to conservative manifest-aware behavior| M7
PR 18| Complete unit, integration, and system verification| M8
PR 19| Complete user documentation and recovery guidance| M9
PR 20| Perform release-readiness review| M10

A pull request may address multiple findings only when changes share a clear responsibility and can be independently reviewed and tested.

Do not create duplicate tests for behavior already adequately covered.

---

11. Definition of Done

A milestone is complete only when:

- Its scope has been implemented.
- Acceptance criteria have been verified.
- Relevant tests pass.
- Failure behavior has been reviewed.
- Security and ownership implications have been considered.
- Documentation reflects implementation.
- Known limitations are recorded.
- No unresolved critical finding remains within its scope.

At release:

- Critical findings must be resolved.
- High-severity findings require resolution or an explicitly approved release decision.
- Informational findings do not block release.
- Advertised safety and dry-run guarantees have supporting verification evidence.
- All release artifacts are traceable to the source revision.

A merged pull request alone does not establish milestone completion.

---

12. Immediate Engineering Priorities

The next implementation work must follow this order.

Priority 1 — Restore preset validation

Correct:

- "presets/default.conf"
- "presets/minimal.conf"
- "presets/gaming.conf"

Preserve existing feature selections. Convert explanatory content to comments and keep the parser strict.

Run "tests/test-preset-validation.sh" and resolve any additional failures it exposes.

Priority 2 — Restore CI health

After preset remediation:

- Run the preset regression tests.
- Run repository hygiene tests.
- Correct all Markdown lint diagnostics.
- Run EditorConfig validation.
- Verify the complete workflow.

Do not mark M1 complete until the workflow passes.

Priority 3 — Resolve documentation authority

Correct "docs/architecture/documents.md" so that:

- "docs/architecture/roadmap.md" remains canonical.
- No migration to "docs/roadmap.md" is planned.
- The target documentation tree agrees with approved repository decisions.
- Historical observations are distinguished from current findings.

Update README links to resolve against actual repository paths.

Priority 4 — Complete the feature and module audit

- Verify every feature registry entry.
- Verify every registered module.
- Resolve the AGS disposition.
- Review dependencies and execution order.
- Verify optional failure behavior.

Priority 5 — Complete M3 integration audit

- Verify all shared-library consumers.
- Complete dotfiles integration review.
- Audit Fastfetch, WezTerm, and Zsh integration.
- Assign legacy script dispositions.
- Complete directory disposition.

Priority 6 — Establish the findings register

Create "docs/development/engineering-findings.md" and record verified findings with revision references, severity, remediation, and verification status.

Priority 7 — Continue safety and testing design

After the current validation baseline is healthy:

- Define the preset schema.
- Design the installer safety primitives.
- Establish controlled unit and integration fixtures.
- Plan manifest lifecycle and uninstaller migration.

---

13. Final Engineering Principle

HETFS Arch-Hyprland must install only the configuration selected by the user, preserve existing system and user resources, and avoid modifying or removing resources without sufficient evidence of ownership.

External configuration must remain owned by its respective repositories.

Installation behavior must be predictable, changes must be verifiable, and recovery must be based on recorded evidence rather than assumptions.

Predictable installation. Explicit ownership. Verified changes. Safe recovery. Enforced by CI.
