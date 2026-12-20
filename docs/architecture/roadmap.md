HETFS Arch-Hyprland — Engineering Roadmap

Version: 1.8
Status: Proposed
Repository: "hetfs/Arch-hyprland" (https://github.com/hetfs/Arch-hyprland)
Baseline revision: "aab637cb8a3647626062c16daf4b6f2babdb591e"
Baseline date: 2026-12-20
Roadmap revision date: 2026-12-20
Documentation specification: "docs/architecture/documents.md"
Current roadmap: "docs/architecture/roadmap.md"
Future canonical roadmap: "docs/roadmap.md"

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

The installer does not install Arch Linux itself.

1.1 Architectural boundaries

The project follows a separation-of-responsibilities architecture.

Component| Primary responsibility
Arch-Hyprland| System installation, package management, hardware configuration, services, and desktop deployment integration
archdotfiles| User-level dotfiles, configuration templates, chezmoi source management, and user configuration deployment
shell-config| Shell configuration and related shell tooling
nvim-config| Neovim configuration
wezterm-config| WezTerm configuration
External package repositories| Distribution and maintenance of their respective software

Arch-Hyprland consumes external configuration repositories. It must not independently maintain, duplicate, or replace their configuration assets.

The installer owns the integration and deployment workflow, not the external configuration itself.

1.2 Core engineering principles

The project follows these principles:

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

2. Repository Baseline

2.1 Baseline and verification policy

The original repository baseline is:

"aab637cb8a3647626062c16daf4b6f2babdb591e"

Baseline inspection date: 2026-12-20.

The initial inspection covered:

- Repository tree and tracked files.
- Main installer, bootstrap, and uninstaller.
- Tracked shell scripts.
- Preset files.
- Shared installation functions.
- Desktop configuration assets.
- Fastfetch and Zsh configuration.
- README and documentation specification.
- Existing roadmap.
- GitHub Actions and repository configuration.

The initial inspection established source-level findings. It did not establish that ShellCheck, Bash syntax validation, runtime tests, or installation tests passed.

Important: Subsequent implementation decisions must not be represented as findings from the original baseline. Each new finding must identify the revision on which it was verified.

2.2 Repository evidence register

Maintain the engineering findings register at:

"docs/development/engineering-findings.md"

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

Verification statuses:

- Confirmed.
- Requires investigation.
- Remediation proposed.
- Remediation implemented.
- Static verification passed.
- Dynamic verification passed.
- Accepted limitation.
- Closed.

2.3 Revised repository findings

Area| Current understanding| Required action
Main installer| "install.sh" uses a feature registry| Complete orchestration and failure-path audit
Bootstrap| "auto-install.sh" provides optional convenience installation| Verify update and trust behavior
Uninstaller| "uninstall.sh" uses explicit allowlists| Document behavior and develop manifest migration
Shared functions| "Global_functions.sh" is the existing canonical library| Correct inconsistent imports
Dotfiles integration| "dotfiles-main.sh" is registered in the optional workflow| Validate external source integration
Presets| Three preset files exist| Revalidate selections against actual feature availability
Zsh| "zsh.sh" and "zsh_pokemon.sh" exist| Verify shared-library imports and configuration boundaries
Fastfetch| Multiple configuration assets exist| Verify deployment and terminal compatibility
Terminal configuration| WezTerm is the active terminal| Identify and disposition legacy Kitty references
Legacy installer| Four scripts exist under "assets/hyprland-install/scripts/"| Establish support and maintenance status
Documentation| Architecture documents and roadmap exist| Complete documentation structure
CI| No established workflow was present in the original baseline| Introduce automated validation
Tests| No established tracked automated test suite was present in the original baseline| Establish test infrastructure
Git hygiene| Historical installation logs were tracked| Remove generated runtime artifacts safely
Branch protection| Not established in the original baseline| Configure after CI stabilizes

This table is a working assessment. Current file existence, implementation details, and CI status must be confirmed against the active repository revision before findings are closed.

2.4 Main installer execution model

The main installer uses a registry-based feature model.

Known feature keys include:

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

The established installation sequence is:

1. "00-base.sh"
2. "pacman.sh"
3. Selected AUR helper installer.
4. "01-hypr-pkgs.sh"
5. "pipewire.sh"
6. "fonts.sh"
7. "hyprland.sh"
8. Selected optional feature modules.
9. Fastfetch asset deployment.
10. "02-Final-Check.sh"

Optional features are resolved through the "OPTION_SCRIPTS" registry in "install.sh".

The parent installer owns:

- Orchestration.
- Logging.
- User interaction.
- Preset selection.
- Feature selection.
- System update policy.
- Dry-run coordination.
- Final status reporting.

Feature modules own their assigned installation and configuration operations.

These boundaries must remain explicit.

2.5 Shared library ownership

Canonical shared-library path:

"install-scripts/Global_functions.sh"

The existing implementation must remain the single source of shared installation functions unless a separately reviewed architectural decision establishes a replacement.

Previously identified inconsistent imports reference:

"install-scripts/00-functions.sh"

That path does not exist in the original inspected baseline.

Affected modules identified during the review:

- "install-scripts/yay.sh"
- "install-scripts/zsh.sh"
- "install-scripts/zsh_pokemon.sh"

Required remediation:

- Update imports to "Global_functions.sh".
- Verify all other shared-library consumers.
- Confirm the library is loaded from the repository-relative path.
- Verify execution permissions and error handling.
- Test direct module execution where supported.
- Remove obsolete references.

Do not create a duplicate compatibility library.

2.6 Dotfiles integration architecture

The dotfiles feature is an optional integration with:

"https://github.com/hetfs/archdotfiles"

The responsibilities are:

Responsibility| Owner
Install and verify chezmoi| Arch-Hyprland integration
Initialize external configuration source| Arch-Hyprland integration
Verify repository origin| Arch-Hyprland integration
Review pending changes| chezmoi workflow
Maintain templates and dotfiles| archdotfiles
Apply user configuration| Explicit user action
Update external configuration| archdotfiles and user-controlled chezmoi workflow

The expected deployment workflow is:

1. Verify chezmoi availability.
2. Initialize the approved external source when appropriate.
3. Verify the source repository and origin.
4. Display "chezmoi diff".
5. Allow the user to inspect proposed changes.
6. Require an explicit user decision before applying configuration.

The integration must not:

- Copy configuration assets into Arch-Hyprland.
- Replace an existing chezmoi source automatically.
- Silently overwrite user configuration.
- Automatically apply all external configuration.
- Claim ownership of files maintained by archdotfiles.
- Update and apply configuration in one implicit operation.

For subsequent updates, the intended workflow is:

"chezmoi git -- pull" → "chezmoi diff" → explicit "chezmoi apply" → verification.

Avoid using "chezmoi update" as the default update workflow because it combines source updates and application.

The "dots" feature remains optional and disabled by default in the default installation configuration.

Its availability does not establish that deployment is fully verified.

2.7 Terminal and desktop configuration

WezTerm is the active terminal emulator.

The project must:

- Treat WezTerm as the active terminal in relevant integration assets.
- Review terminal references in Fastfetch and desktop configuration.
- Identify remaining Kitty-specific configuration.
- Distinguish active dependencies from legacy assets.
- Avoid deleting legacy files without a documented disposition.
- Avoid maintaining duplicate user-level terminal configuration.

WezTerm configuration belongs to "wezterm-config".

Arch-Hyprland owns only the system installation and deployment integration necessary for the terminal to work.

2.8 Fastfetch and Zsh integration

Fastfetch deployment must account for:

- Existing configuration files.
- User configuration ownership.
- Terminal protocol compatibility.
- Image rendering requirements.
- Pokémon colorscript dependencies.
- Zsh startup behavior.

The deployment workflow must not assume that every configuration asset is successfully installed.

When an optional configuration deployment fails or is skipped, subsequent startup configuration must not reference an unavailable resource.

Zsh configuration remains an external configuration responsibility where managed through archdotfiles and shell-config.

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

- Establish CI early.
- Test failure paths.
- Use controlled shell fixtures.
- Use disposable virtual machines for privileged tests.
- Keep verification evidence traceable to repository revisions.

---

4. Development Milestones

Milestone| Name| Estimate| Status
M0| Repository baseline and architecture audit| M| In progress
M1| CI bootstrap and baseline validation| M| Not started
M2| Preset integrity and feature availability| S| Pending audit
M3| Static shell audit and integration remediation| L| In progress
M4| Preset schema and deterministic configuration loading| M| Not started
M5| Installer safety and failure handling| XL| Not started
M6| Hardware, display manager, and service reliability| L| Not started
M7| Installation manifest and safe uninstallation| XL| Not started
M8| Automated testing and dynamic verification| XL| Not started
M9| Documentation and recovery| L| In progress
M10| Release readiness| M| Not started

Effort estimates are relative planning estimates, not delivery commitments.

Milestone status describes the engineering workflow, not release readiness.

---

5. Milestone Specifications

M0 — Repository Baseline and Architecture Audit

Objective: Establish a verified understanding of repository structure, implementation, and ownership.

Scope:

- Inventory all tracked files.
- Identify every installer entry point.
- Map parent-to-child execution.
- Map every preset key to its implementation.
- Identify shared functions and callers.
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
- Every feature has a verified implementation or an explicit limitation.
- Shared library ownership is documented.
- Every tracked shell script is inventoried.
- Every tracked directory has a disposition.
- Findings reference the inspected revision.
- Static and dynamic verification remain distinct.

M1 — CI Bootstrap and Baseline Validation

Objective: Establish automated validation before large-scale remediation.

Introduce GitHub Actions for:

- Bash syntax validation.
- ShellCheck.
- Preset validation.
- Documentation linting.
- Whitespace and formatting validation.
- Repository hygiene checks.

Validation tools:

- "bash -n"
- ShellCheck
- Vale
- "markdownlint-cli2"
- EditorConfig checks.
- Relevant configuration validators.

Requirements:

- Least-privilege workflow permissions.
- Third-party actions pinned to reviewed commit SHAs.
- Clear separation of baseline defects and newly introduced defects.
- Reproducible local commands.
- Actionable failure output.
- Pull-request validation.

The HETFS documentation validation action is not a dependency until its source, ownership, maintenance responsibility, and validation contract are established.

Acceptance criteria:

- CI runs on pull requests.
- Validation commands are reproducible locally.
- Third-party actions are pinned.
- Legacy exceptions are documented.
- Required branch checks are enabled only after stable operation.

M2 — Preset Integrity and Feature Availability

Objective: Ensure presets accurately represent available and supported functionality.

Scope:

- Review every preset.
- Validate feature keys against the registry.
- Validate module availability.
- Correct inaccurate feature comments.
- Review optional feature defaults.
- Confirm "dots" remains disabled by default.
- Preserve unrelated user selections.

Important distinction:

The dotfiles feature is no longer classified as inherently unavailable. It is an optional integration with "archdotfiles".

Preset remediation must reflect the actual implementation and user-selection policy.

Requirements:

- No preset silently enables unavailable features.
- No preset claims functionality that its implementation cannot provide.
- Optional features remain explicitly selectable.
- The default installation remains conservative.

Acceptance criteria:

- All presets pass feature-availability validation.
- Comments match actual values.
- Unrelated selections are preserved.
- Dotfiles deployment remains optional.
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

Every tracked ".sh" file must receive a review result.

The original inventory contained 32 scripts. M3 must regenerate the inventory from the active Git revision rather than treating that number as permanent.

M3.1 — Shared-library integration

Priority remediation:

- Correct "yay.sh" imports.
- Correct "zsh.sh" imports.
- Correct "zsh_pokemon.sh" imports.
- Search all tracked files for obsolete "00-functions.sh" references.
- Standardize imports on "Global_functions.sh".
- Verify module execution and failure propagation.

No duplicate compatibility library should be introduced.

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

M3.3 — Dotfiles integration review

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

M3.5 — Legacy script disposition

Every script under "assets/hyprland-install/scripts/" must receive one disposition:

- Supported.
- Retained but isolated.
- Deprecated.
- Scheduled for removal.

The legacy workflow must not be presented as part of the main installer unless integration is verified.

M3.6 — Directory disposition

Review:

- "Install-Logs/"
- "assets/"
- "assets/hyprland-install/"
- "docs/"
- "install-scripts/"
- "presets/"

Remove generated runtime logs from version control when confirmed safe.

Add appropriate ignore rules.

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
- "assets/.zshrc"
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

Static validation

Integrate:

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

Phase 1 — Documentation foundation

Create and maintain:

- "docs/README.md"
- "docs/roadmap.md"
- "docs/architecture/overview.md"
- "docs/architecture/installer-flow.md"
- "docs/architecture/feature-module-map.md"

Use "feature-module-map.md" as the canonical feature mapping filename.

Roadmap migration

Migrate the canonical roadmap from:

"docs/architecture/roadmap.md"

to:

"docs/roadmap.md"

Requirements:

- Update internal references.
- Update documentation navigation.
- Update the documentation specification.
- Preserve one canonical roadmap.
- Remove the old roadmap only after reference migration is verified.
- Update roadmap metadata.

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

Recovery requirements

Recovery procedures must reflect verified implementation behavior.

NVIDIA recovery must account for installed drivers and kernel configuration.

Nouveau recovery must restore project-managed configuration and regenerate initramfs.

SDDM recovery must account for existing display-manager state.

Package recovery must avoid partial upgrades.

Backup restoration must validate both the target and backup contents.

Dotfiles recovery must distinguish external configuration ownership from system installation ownership.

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
M1| M0 validation scope| Can proceed alongside M2 and M3
M2| M0 feature mapping| Can proceed independently
M3| M0 inventory| Active implementation and static audit
M4| M2 and relevant M3 findings| Follows preset remediation
M5| M3 findings and M4 contracts| Establishes safety and dry-run contracts
M6| M3 findings and M5 safety primitives| Depends on safety foundations
M7| M5 ownership and backup foundations| Depends on resource-management design
M8| M1 CI and M4–M7 implementation| Grows throughout development
M9| Verified implementation and test results| Can begin earlier
M10| All required milestones| Final release verification

6.1 Parallel execution

The following work can proceed concurrently:

- CI bootstrap after M0 establishes validation scope.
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
Shared-library path inconsistency| Modules fail before performing their work| Standardize imports on "Global_functions.sh"
Dotfiles ownership confusion| User configuration may be duplicated or overwritten| Enforce archdotfiles ownership
Unsafe dotfiles application| Existing configuration may be replaced| Require explicit chezmoi application
Incomplete dry-run support| Unexpected side effects| Define M5 contract and verify in M8
Unsafe shell operations| System damage or data loss| Static audit and dynamic testing
Missing CI| Defects can reach release| Establish M1
Legacy installer ambiguity| Duplicate or uncontrolled installation paths| M3 disposition decisions
Tracked runtime logs| Repository pollution and possible disclosure| Repository hygiene remediation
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
- Maintaining or duplicating archdotfiles.
- Maintaining shell-config, nvim-config, or wezterm-config configuration inside Arch-Hyprland.
- Automatically applying external dotfiles.
- Enabling destructive installation behavior without explicit user selection.

---

10. Initial Implementation Sequence

PR| Scope| Milestone
PR 1| Verify repository baseline and publish engineering findings register| M0
PR 2| Introduce CI bootstrap and static validation| M1
PR 3| Revalidate preset selections and feature availability| M2
PR 4| Audit all tracked shell scripts and repository directories| M3
PR 5| Correct shared-library imports and integration inconsistencies| M3
PR 6| Document current uninstaller behavior and legacy script disposition| M3
PR 7| Verify dotfiles integration and external ownership boundaries| M3, M8
PR 8| Review WezTerm, Fastfetch, and Zsh integration| M3, M6
PR 9| Implement preset schema validation and deterministic loading| M4
PR 10| Improve installer preflight, logging, backup, and failure handling| M5
PR 11| Standardize and verify dry-run behavior| M5, M8
PR 12| Improve driver, display-manager, and service reliability| M6
PR 13| Design and implement manifest-backed resource tracking| M7
PR 14| Migrate uninstaller to conservative manifest-aware behavior| M7
PR 15| Complete unit, integration, and system verification| M8
PR 16| Complete documentation and recovery guidance| M9
PR 17| Perform release-readiness review| M10

A pull request may address multiple findings only when changes share a clear responsibility and can be independently reviewed and tested.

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

The next implementation work should follow this order.

Priority 1 — Shared-library integration

Correct the inconsistent imports in:

- "install-scripts/yay.sh"
- "install-scripts/zsh.sh"
- "install-scripts/zsh_pokemon.sh"

Use the existing canonical "install-scripts/Global_functions.sh".

Verify every other caller before considering this issue resolved.

Priority 2 — Installer integration tests

Review the existing installer tests for contradictory expectations.

The tests must reflect the actual architecture:

- Parent installer owns orchestration.
- Feature modules own their assigned operations.
- Optional features are resolved through the registry.
- Dotfiles deployment uses the external repository.
- External configuration application remains user-controlled.

Do not introduce duplicate tests for behavior already adequately covered.

Priority 3 — Dotfiles integration verification

Verify:

- "dots" registration.
- "dotfiles-main.sh" execution.
- chezmoi availability.
- External repository identity.
- Existing source handling.
- Diff review.
- Explicit application boundary.
- Failure handling.

Priority 4 — Complete M3 static audit

Continue reviewing remaining scripts and configuration assets.

Record findings before changing unrelated files.

Priority 5 — Refresh engineering documentation

Update the documentation specification, feature mapping, installer flow, findings register, and canonical roadmap consistently.

---

13. Final Engineering Principle

HETFS Arch-Hyprland must install only the configuration selected by the user, preserve existing system and user resources, and avoid modifying or removing resources without sufficient evidence of ownership.

External configuration must remain owned by its respective repositories.

Installation behavior must be predictable, changes must be verifiable, and recovery must be based on recorded evidence rather than assumptions.

Predictable installation. Explicit ownership. Verified changes. Safe recovery. Enforced by CI.
