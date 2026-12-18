HETFS Arch-Hyprland — Engineering Roadmap

Version: 1.4
Status: Proposed
Repository: "hetfs/Arch-hyprland" (https://github.com/hetfs/Arch-hyprland)
Documentation plan: "docs/architecture/documents.md"
Current roadmap: "docs/architecture/roadmap.md"
Future canonical roadmap: "docs/roadmap.md"

---

1. Project Objective

HETFS Arch-Hyprland is a modular installer for configuring an existing Arch Linux installation with the Hyprland desktop environment.

The project aims to provide a predictable, maintainable, and safe installation process that:

- Installs only the features selected by the user.
- Preserves existing system and user configuration wherever possible.
- Uses modular installation scripts with clearly defined responsibilities.
- Validates configuration before executing privileged operations.
- Handles failures without leaving the system in an undocumented state.
- Provides safe uninstallation based on verified ownership.
- Maintains accurate documentation and automated validation.

The installer does not install Arch Linux itself.

2. Current Repository Baseline

This section records the known implementation state. It distinguishes implemented behavior from proposed improvements.

Area| Current state| Outstanding concern
Default preset| Available| Requires continued validation
Minimal preset| Enables "dots=ON"| Referenced dotfiles installer is missing
Gaming preset| Enables "dots=ON"| Referenced dotfiles installer is missing
Dotfiles module| "install-scripts/dotfiles-main.sh" is absent| Preset selections cannot be fulfilled
Quickshell| Installer exists| Requires continued integration and failure-path review
AGS| Installer exists| Requires continued integration and failure-path review
Sudo preflight| "check_sudo()" and "sudo -v" are called early| Continue validating privilege boundaries
Installer CLI| Help and preset selection are implemented| Do not document unverified options such as "--dry-run" or "--verbose"
Bootstrap| Validates Arch, installs Git if missing, clones or updates a clean checkout| Bootstrap can modify the system and update repository files
Installer logs| Session logs use mode "0600"; best-effort cleanup targets files older than 30 days| Deterministic log rotation and broader permission guarantees are not established
Uninstaller| Uses explicit package and directory allowlists| Not manifest-backed
Configuration backups| Backups are created under "~/.config-backups/" by default| Backup integrity and restoration need stronger guarantees
GitHub Actions| No ".github/workflows/" directory was found during the previous inspection| CI has not been established
Documentation plan| "docs/architecture/documents.md"| Implementation of the planned documentation remains outstanding
Roadmap| "docs/architecture/roadmap.md"| Planned migration to "docs/roadmap.md"

2.1 Preset limitations

The current presets contain the following dotfiles selections:

- "default.conf": "dots=OFF"
- "minimal.conf": "dots=ON"
- "gaming.conf": "dots=ON"

Because "install-scripts/dotfiles-main.sh" is missing, the minimal and gaming presets cannot be considered fully functional.

This must be resolved explicitly. The project must either implement the intended dotfiles feature or disable the unavailable selection in affected presets. Other feature selections must remain unchanged.

2.2 Uninstaller limitations

The existing uninstaller uses explicit allowlists rather than an installation manifest.

Its current capabilities include:

- Interactive and command-line selection.
- Package and configuration-directory selection.
- "--list", "--dry-run", "--packages", "--directories", "--purge", and "--yes".
- A single "pacman -Rns" package-removal transaction.
- Configuration-directory backups by default.
- Symlink checks.

It does not currently provide:

- Verified package ownership through an installation manifest.
- Reliable attribution of every installed package.
- Automatic orphan removal.
- Complete restoration of system-wide driver configuration.
- Display-manager rollback.
- Bootloader restoration.
- Full transaction rollback.

These capabilities must not be implied by existing documentation.

2.3 Bootstrap behavior

The bootstrap script is not read-only.

Its current behavior includes:

1. Validating the operating system.
2. Installing Git when required.
3. Cloning the repository when absent.
4. Updating an existing clean checkout.
5. Refusing to update a checkout containing local modifications or untracked files.
6. Launching the main installer.

Documentation must clearly distinguish bootstrap behavior from the main installer's responsibilities.

3. Engineering Principles

All implementation work must follow these principles.

3.1 Preserve existing architecture

- Maintain the modular installer structure.
- Avoid unnecessary repository restructuring.
- Keep feature modules responsible for their own feature-specific operations.
- Keep shared operations in the appropriate common modules.
- Avoid duplicate implementations of existing functionality.

3.2 Fail safely

- Validate prerequisites before making changes.
- Use explicit error handling.
- Propagate meaningful exit codes.
- Stop dependent operations after critical failures.
- Avoid silently continuing after unsuccessful privileged operations.

3.3 Preserve user state

- Do not overwrite existing configuration without a defined ownership policy.
- Back up user-owned configuration when an operation requires modification and the policy permits it.
- Do not remove resources merely because their names resemble project-managed resources.
- Avoid destructive cleanup outside the selected feature's scope.

3.4 Establish clear ownership

Every managed resource must have a defined ownership policy.

The project must distinguish between:

- Project-owned files.
- Installer-managed configuration.
- User-owned configuration.
- Shared system resources.
- Resources whose ownership cannot be verified.

Unknown ownership must be treated conservatively.

3.5 Keep presets data-only

- Presets must use the documented "KEY=ON|OFF" format.
- Never source or evaluate preset files.
- Validate keys and values before execution.
- Reject unknown or malformed configuration.
- Do not silently enable unavailable features.

3.6 Verify before documenting

Documentation must describe verified implementation behavior.

- Do not document planned options as implemented.
- Do not promise rollback where only partial cleanup exists.
- Do not describe an operation as safe without corresponding validation.
- Update documentation when implementation behavior changes.

3.7 Test continuously

- Introduce automated checks early.
- Test failure paths as well as successful execution.
- Prefer isolated test environments.
- Validate privileged operations using controlled fixtures and virtual machines.
- Keep static analysis and integration testing within their defined scopes.

4. Development Milestones

M0 — Repository Baseline and Architecture Audit

Objective: Establish a verified understanding of the repository before making structural or behavioral changes.

Scope

1. Inspect the repository structure.
2. Identify installer entry points and execution flow.
3. Map feature modules to preset options.
4. Identify shared functions and their responsibilities.
5. Review configuration files and external dependencies.
6. Identify missing, duplicate, obsolete, or disconnected modules.
7. Compare current documentation with actual implementation.
8. Record existing defects and technical debt.

Deliverables

- Verified repository inventory.
- Installer execution-flow map.
- Feature-to-module mapping.
- Dependency inventory.
- Initial engineering findings register.
- Confirmed documentation gaps.

Acceptance criteria

- Every installer entry point is identified.
- Every preset option has an identified implementation or an explicit missing-feature record.
- Shared responsibilities are documented.
- Existing limitations are recorded.
- No architectural changes are made solely on assumptions.

---

M0.5a — CI Bootstrap and Baseline Validation

Objective: Establish the initial automated validation foundation.

Scope

1. Introduce GitHub Actions.
2. Establish a basic shell validation workflow.
3. Define the supported shell and Bash version requirements.
4. Introduce ShellCheck for the approved script scope.
5. Introduce formatting and whitespace checks where appropriate.
6. Validate repository documentation using the agreed documentation tooling.
7. Establish a controlled baseline for existing findings.

Validation tools

- ShellCheck.
- "bash -n".
- Vale.
- markdownlint-cli2.
- EditorConfig checks.
- HETFS documentation validation action, where applicable.

Acceptance criteria

- CI workflows run on pull requests.
- Workflow permissions follow the principle of least privilege.
- Third-party actions are pinned to reviewed commit SHAs.
- Existing baseline findings are distinguished from newly introduced defects.
- CI does not block unrelated work because of undocumented legacy findings.
- Required branch protection checks are enabled only after the corresponding workflow is consistently green.

---

M0.5b — Preset Baseline Remediation

Objective: Ensure every available preset refers only to supported and implemented features.

Scope

1. Validate all preset files.
2. Compare preset keys against the installer feature registry.
3. Verify that each enabled feature has an available implementation.
4. Resolve the missing dotfiles module.

Dotfiles decision

Choose one implementation path:

Option A — Implement dotfiles support

- Add the intended "install-scripts/dotfiles-main.sh".
- Define its installation responsibilities.
- Establish configuration ownership and backup behavior.
- Integrate it into the parent installer.
- Add tests for successful installation and failure handling.

Option B — Disable the unavailable feature

- Set "dots=OFF" in the minimal and gaming presets.
- Preserve every unrelated feature selection.
- Document the limitation.
- Re-enable the feature only after its implementation is complete.

Acceptance criteria

- Every preset passes schema validation.
- Every enabled feature maps to an available module.
- No preset references a missing installer.
- Invalid keys and values are rejected.
- Preset files remain data-only.

---

M0.6 — Shell Script Audit and Remediation

Objective: Complete a repository-wide audit of shell scripts and establish a verified remediation plan before the project advances to release-critical implementation.

The previous repository inspection identified 32 shell scripts. This inventory must be revalidated against the current repository before the audit begins.

4.6.1 Audit scope

Review every tracked ".sh" file, including:

- Root installer and bootstrap scripts.
- Root uninstaller.
- Main installation modules.
- Shared functions.
- Feature installers.
- Hardware and driver scripts.
- Theme and configuration scripts.
- Bundled legacy scripts under "assets/".

The audit must not exclude a script simply because it is considered legacy.

4.6.2 Audit dimensions

A. Execution flow and integration

- Confirm script entry points.
- Verify parent-to-child invocation.
- Check argument forwarding.
- Validate execution order and dependencies.
- Identify scripts that are present but disconnected.
- Identify duplicated responsibilities.

B. Privilege and security

- Review "sudo" usage.
- Identify commands that require root.
- Check privileged file writes.
- Inspect downloaded scripts and external resources.
- Validate archive extraction and temporary-file handling.
- Check unsafe variable expansion and command construction.
- Identify operations that could affect unrelated system resources.

C. Error handling

- Check command failure propagation.
- Review "set -e", "set -u", and "pipefail" behavior.
- Validate function and subshell exit statuses.
- Check background process handling.
- Ensure critical failures stop dependent operations.
- Review cleanup behavior after failure.

D. Filesystem and configuration management

- Identify created, modified, and removed files.
- Review existing configuration handling.
- Validate backup behavior.
- Check symlink and path handling.
- Review temporary directories and cleanup.
- Verify that operations stay within their intended scope.

E. Package management

- Review "pacman" usage.
- Check package synchronization and upgrade behavior.
- Review AUR helper installation and execution.
- Check package installation failures.
- Identify unsafe or unnecessary cache cleanup.
- Confirm that package operations follow the project's package-management policy.

F. Idempotency and recovery

- Run scripts repeatedly in controlled environments.
- Check for duplicate configuration entries.
- Verify safe behavior when resources already exist.
- Review rollback and recovery behavior.
- Identify operations that cannot be safely repeated.

G. Dry-run behavior

- Identify scripts that support "--dry-run".
- Verify that dry-run does not perform the operation it claims to simulate.
- Check for persistent filesystem changes during dry-run.
- Verify whether logging, temporary files, package operations, and service operations are affected.
- Record scripts that do not support dry-run.

Dry-run behavior must be documented per script. A script must not be described as supporting dry-run merely because it accepts the argument.

H. Documentation and maintainability

- Verify headers and usage instructions.
- Check required arguments and dependencies.
- Review naming conventions.
- Identify dead code and obsolete references.
- Confirm that documentation matches actual behavior.

4.6.3 Script inventory

The previous inspection identified the following 32 scripts.

Location| Scripts
Repository root| "install.sh", "auto-install.sh", "uninstall.sh"
"install-scripts/"| "00-base.sh", "01-hypr-pkgs.sh", "02-Final-Check.sh", "Global_functions.sh", "InputGroup.sh"
"install-scripts/"| "ags.sh", "bluetooth.sh", "fonts.sh", "gtk_themes.sh", "hyprland.sh", "nvidia.sh"
"install-scripts/"| "nvidia_nouveau.sh", "pacman.sh", "paru.sh", "pipewire.sh", "quickshell.sh", "rog.sh"
"install-scripts/"| "sddm.sh", "sddm_theme.sh", "thunar.sh", "thunar_default.sh", "xdph.sh", "yay.sh"
"install-scripts/"| "zsh.sh", "zsh_pokemon.sh"
"assets/hyprland-install/scripts/"| "actions.sh", "install-hyprland.sh", "install-hyprland-git.sh", "uninstall.sh"

This is a baseline inventory, not a permanent count. Newly added, renamed, or removed scripts must be reflected in the audit register.

4.6.4 Review priorities

The audit should follow this order:

1. Main installer and bootstrap.
2. Shared functions.
3. Base installation and final verification.
4. Main uninstaller.
5. NVIDIA and Nouveau configuration.
6. SDDM and SDDM theme installation.
7. Package management and AUR helpers.
8. Desktop and feature installers.
9. Zsh and Pokémon configuration.
10. Bundled legacy scripts.

This order prioritizes execution flow, shared behavior, destructive operations, and system recovery risks.

4.6.5 Findings classification

Classify findings using the following severity levels:

Severity| Meaning| Required response
Critical| Immediate risk of system damage, security compromise, or destructive unintended behavior| Block release and remediate before dependent work
High| Significant reliability, security, or data-preservation defect| Prioritize remediation within the responsible milestone
Medium| Functional defect, weak validation, or maintainability risk| Assign to an implementation milestone
Low| Minor consistency, documentation, or style issue| Resolve when practical
Informational| Design observation or improvement opportunity| Record without requiring immediate changes

Each finding must include:

- Script path.
- Relevant function or operation.
- Description of the issue.
- Severity.
- Reproduction or evidence.
- Expected behavior.
- Recommended correction.
- Affected milestone.
- Verification method.
- Resolution status.

4.6.6 Remediation strategy

The audit and remediation process must not duplicate the responsibilities of later milestones.

- Resolve critical defects immediately.
- Resolve low-risk defects when they do not require architectural changes.
- Assign installer safety defects to M2.
- Assign hardware, driver, and service defects to M3.
- Assign ownership and uninstallation defects to M4.
- Assign test infrastructure and broader automated coverage to M5.
- Assign documentation corrections to M6.

Scripts must not be rewritten simply to make them stylistically uniform. Preserve working behavior and established conventions unless a verified defect or architectural requirement justifies a change.

4.6.7 Legacy script policy

The bundled scripts under "assets/hyprland-install/scripts/" must receive explicit disposition decisions.

Each script must be classified as:

- Supported.
- Retained but isolated.
- Deprecated.
- Scheduled for removal.

Do not remove legacy scripts until their usage, references, and compatibility implications have been checked.

4.6.8 Deliverables

- Verified ".sh" file inventory.
- Script-by-script audit register.
- Severity-ranked findings.
- Dependency and execution-flow findings.
- Security and destructive-operation findings.
- Dry-run capability matrix.
- Idempotency and recovery findings.
- Legacy script disposition register.
- Remediation assignments by milestone.
- Tests or reproduction steps for confirmed defects.

4.6.9 Acceptance criteria

- Every tracked shell script has a documented review result.
- Critical findings are resolved before release-critical work proceeds.
- High-severity findings have explicit remediation assignments and release impact.
- All other findings have an owner or milestone assignment.
- Retained scripts follow the parent installer contract.
- Legacy scripts have an explicit disposition.
- No script is silently removed or excluded from the inventory.
- Static checks pass for the approved scope.
- Every remediated defect has a corresponding verification result.

---

M1 — Preset Integrity and Configuration Loading

Objective: Establish a reliable configuration-loading system.

Scope

1. Define the preset schema.
2. Validate preset keys and values.
3. Reject malformed input.
4. Reject unsupported feature selections.
5. Prevent arbitrary code execution through configuration loading.
6. Establish clear precedence between defaults, presets, and explicit user selections.
7. Improve configuration diagnostics.

Requirements

- Preset files remain data-only.
- No "source" or "eval" operations are permitted for preset loading.
- Unknown keys must fail validation.
- Missing optional values must have documented defaults.
- User selections must not be silently overridden.
- Configuration errors must be reported before installation begins.

Acceptance criteria

- All supported presets pass validation.
- Invalid presets fail safely.
- Unknown features are rejected.
- Preset resolution is deterministic.
- Configuration behavior is documented and tested.

---

M2 — Installer Safety and Failure Handling

Objective: Improve the reliability of the main installation process and establish consistent safety contracts.

Scope

A. Preflight validation

- Verify operating-system compatibility.
- Validate required commands.
- Validate network and repository requirements where applicable.
- Check available disk space where needed.
- Validate privileges before privileged operations.
- Check required configuration and module dependencies.

B. Package management

- Define consistent package installation behavior.
- Avoid partial system upgrades.
- Do not use "pacman -Sy" followed by isolated package installation.
- Avoid unnecessary package database modifications.
- Handle package manager failures explicitly.
- Keep AUR operations separate from official repository operations.

C. Logging

- Define log ownership and permissions.
- Preserve useful diagnostic information.
- Avoid exposing secrets.
- Improve cleanup and rotation.
- Ensure logging failures do not conceal installation failures.

D. Backup and recovery primitives

- Define reusable backup functions.
- Validate destination paths.
- Prevent accidental backup overwrites.
- Define restoration behavior.
- Preserve existing user configuration.

E. Failure handling

- Propagate meaningful exit codes.
- Stop dependent operations after critical failures.
- Avoid reporting success when a required operation fails.
- Provide useful recovery guidance.

F. Dry-run contract

Define dry-run behavior across the main installer and supported modules.

A strict dry-run must not:

- Install or remove packages.
- Modify persistent system configuration.
- Enable or disable services.
- Rebuild initramfs.
- Modify bootloader configuration.
- Create or update an installation manifest.
- Modify user configuration.

Temporary diagnostic files may be permitted only when explicitly documented and safely cleaned up.

Dry-run tests must verify actual side effects using controlled environments, command wrappers, filesystem snapshots, or tracing. Merely checking a small number of directories is insufficient.

G. CLI consistency

- Standardize help output.
- Validate command-line arguments.
- Define error behavior for invalid options.
- Document only verified options.
- Keep bootstrap options distinct from main installer options.

Acceptance criteria

- Preflight checks run before installation changes.
- Critical failures stop dependent execution.
- Package operations follow the documented policy.
- Backup and recovery functions are tested.
- Dry-run behavior matches its documented contract.
- CLI options have consistent behavior.
- Existing user configuration is preserved according to the ownership policy.

---

M3 — Hardware, Display Manager, and Service Reliability

Objective: Improve hardware detection, driver configuration, display-manager handling, and service management.

3.1 NVIDIA support

Review:

- GPU generation detection.
- Unknown hardware handling.
- Package availability.
- Kernel compatibility.
- Module build capability.
- Module loading verification.
- Bootloader detection.
- Initramfs integration.
- Recovery behavior.

Keep these concepts distinct:

1. GPU compatibility.
2. Package availability.
3. Kernel module build success.
4. Kernel module loading.
5. Successful graphical session startup.

A successful package installation does not prove that the NVIDIA driver is operational.

Use current upstream documentation as the basis for hardware compatibility decisions.

3.2 Nouveau configuration

Review:

- Existing modprobe configuration.
- Existing Nouveau blacklist entries.
- NVIDIA module availability.
- Installed kernel coverage.
- Initramfs tooling.
- Backup and restoration.
- Recovery after failed configuration.

The existing safety check in "nvidia_nouveau.sh" must be preserved and tested. Do not blacklist Nouveau unless the required NVIDIA modules are available for every applicable installed kernel.

Do not claim that module availability proves successful post-reboot loading.

3.3 SDDM and display-manager handling

Review:

- Installed display managers.
- Active display-manager services.
- Enabled but inactive display-manager services.
- Known service aliases.
- Existing display-manager configuration.
- Service enablement and verification.
- Conflict detection.

The current display-manager check focuses on the active "display-manager.service" and does not fully identify enabled-but-inactive services.

The parent installer remains responsible for global display-manager conflict handling.

3.4 Feature service management

Review:

- Bluetooth.
- PipeWire.
- Other enabled system services.
- Service enablement.
- Service startup failures.
- Existing user or system configuration.

Service changes must be explicit and reversible where the project owns the relevant configuration.

3.5 Zsh behavior

Preserve the current default:

"SET_DEFAULT_SHELL=false"

Installing Zsh must not change the user's login shell unless the user explicitly opts in.

Acceptance criteria

- Hardware detection handles unsupported and unknown devices safely.
- Driver installation and module verification are separate checks.
- Nouveau configuration has a tested recovery path.
- Display-manager conflicts are detected before conflicting changes.
- Service operations are idempotent.
- User login shell changes remain opt-in.
- Relevant hardware and service scripts pass their assigned tests.

---

M4 — Installation Manifest and Safe Uninstallation

Objective: Establish reliable resource ownership and support safer uninstallation.

4.1 Manifest location

Proposed system location:

"/var/lib/hetfs-arch-hyprland/"

The final layout must be established before implementation.

4.2 Manifest design

Define a versioned manifest containing:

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
- Installation status.

4.3 Transaction lifecycle

Support explicit transaction states:

- Started.
- In progress.
- Completed.
- Failed.
- Interrupted.

Manifest writes must be validated and atomic where supported.

The system must handle interrupted transactions without assuming that all operations succeeded.

4.4 Ownership policy

The manifest must distinguish:

- Resources created by the installer.
- Resources modified by the installer.
- Resources that existed before installation.
- Resources shared with other applications.
- Resources whose ownership is uncertain.

Package ownership must not be inferred solely from before-and-after package lists. Record transaction evidence and package installation reasons where available.

Preserve packages with uncertain ownership.

4.5 Uninstaller migration

Migrate from the current allowlist-only implementation to manifest-aware behavior.

Requirements:

- Preserve existing CLI functionality where appropriate.
- Validate manifest schema and integrity.
- Preview removal operations.
- Preserve unrelated packages and configuration.
- Back up managed user configuration according to policy.
- Avoid automatic orphan removal.
- Handle missing or invalid manifests conservatively.
- Report resources that cannot be safely attributed.

4.6 Backup integrity

Define:

- Backup location.
- Backup naming.
- File permissions.
- Checksums.
- Restoration validation.
- Collision handling.
- Interrupted backup recovery.

Acceptance criteria

- Manifest schema is versioned.
- Manifest writes are atomic where supported.
- Transaction states are recorded.
- Package ownership uses explicit evidence.
- Uninstaller previews match the actual planned operations.
- Unknown resources are preserved.
- Backup and restoration tests pass.
- Existing allowlist behavior has a defined migration path.

---

M5 — Automated Testing and CI Expansion

Objective: Establish a maintainable automated testing strategy covering configuration, installation logic, and recovery behavior.

Scope

A. Static validation

- ShellCheck.
- Bash syntax checks.
- Formatting checks.
- Documentation linting.
- Configuration validation.

B. Unit testing

- Preset parsing.
- Configuration validation.
- Shared utility functions.
- Argument parsing.
- Manifest schema validation.
- Path validation.
- Backup naming and collision handling.

C. Integration testing

- Installer execution flow.
- Feature selection.
- Package operation wrappers.
- Service operation wrappers.
- Manifest lifecycle.
- Uninstaller preview.
- Recovery paths.

D. System testing

Use disposable virtual machines or equivalent isolated environments for operations that affect:

- Packages.
- Services.
- Kernel modules.
- Initramfs.
- Display managers.
- System-wide configuration.

E. CI expansion

- Separate fast checks from integration tests.
- Keep privileged system tests out of ordinary untrusted pull-request execution.
- Use least-privilege workflow permissions.
- Pin third-party actions to reviewed commit SHAs.
- Publish useful test diagnostics.

Acceptance criteria

- Every critical shared function has test coverage.
- Preset validation is automated.
- Manifest behavior is tested.
- Critical failure paths are covered.
- System tests run in isolated environments.
- CI results are reproducible and actionable.

---

M6 — Documentation and Recovery

Objective: Deliver complete documentation that reflects the verified implementation.

Documentation must follow the responsibilities and structure defined in "docs/architecture/documents.md".

Phase 1 — Documentation foundation

Create and maintain:

- "docs/README.md"
- "docs/roadmap.md"
- "docs/architecture/overview.md"
- "docs/architecture/installer-flow.md"
- "docs/architecture/feature-map.md"

The roadmap migration must be deliberate:

1. Move the canonical roadmap from "docs/architecture/roadmap.md" to "docs/roadmap.md".
2. Update all references and links.
3. Remove the old roadmap file after confirming that references have been migrated.
4. Do not maintain two independent roadmap copies.

Phase 2 — User documentation

Create and maintain:

- Installation instructions.
- Prerequisites.
- Preset selection.
- Feature configuration.
- Hardware and driver guidance.
- Display-manager configuration.
- Troubleshooting.
- Uninstallation.
- Recovery procedures.

Phase 3 — Operations documentation

Document:

- Installer behavior.
- Package management policy.
- Configuration ownership.
- Backup and restoration.
- Logging.
- Manifest handling.
- Uninstaller behavior.
- Known limitations.

Phase 4 — Development and maintenance documentation

Document:

- Repository structure.
- Contribution workflow.
- Coding conventions.
- Shell script requirements.
- Testing procedures.
- CI workflows.
- Release process.
- Script audit findings and disposition.

Recovery documentation requirements

Recovery procedures must be based on verified implementation behavior.

In particular:

- Do not prescribe generic NVIDIA package removal commands without confirming the installed driver and kernel configuration.
- Nouveau recovery must restore the project-managed configuration and regenerate initramfs using the system's actual tooling.
- SDDM recovery must account for the existing display manager and service state.
- Package recovery must avoid partial upgrades.
- Backup restoration must validate the target and backup contents.

Documentation quality gates

All documentation must pass the approved project checks:

- Vale.
- markdownlint-cli2.
- EditorConfig.
- HETFS documentation validation.
- Link and reference checks where configured.

Acceptance criteria

- Every planned document has a clear responsibility.
- No document duplicates another document's source of truth.
- Installation and uninstallation instructions match implementation.
- Recovery procedures are tested or explicitly marked as unverified.
- Internal and external links resolve.
- Documentation checks pass.

---

M7 — Release Readiness

Objective: Establish a stable, documented, and verifiable release.

Scope

1. Review all completed milestones.
2. Confirm all release-blocking findings are resolved.
3. Validate every supported preset.
4. Run the complete test suite.
5. Verify installation and uninstallation in disposable environments.
6. Review hardware compatibility documentation.
7. Verify recovery instructions.
8. Review licensing and third-party attribution.
9. Confirm release notes and version metadata.
10. Prepare the release.

Release requirements

- No unresolved critical defects.
- No unresolved high-severity defects without an explicit, approved release decision.
- All supported presets pass validation.
- All retained scripts have a completed audit result.
- CI passes.
- Documentation is current.
- Known limitations are disclosed.
- Installation and uninstallation behavior is verified.
- Release artifacts are traceable to the source revision.

Acceptance criteria

The release is ready only when implementation, tests, documentation, and known limitations agree.

5. Dependency and Execution Order

The milestones have dependencies, but not every activity must be strictly sequential.

Order| Milestone| Dependency
1| M0 — Repository baseline| Starting point
2| M0.5a — CI bootstrap| M0 baseline
3| M0.5b — Preset baseline remediation| M0 feature mapping
4| M0.6 — Shell script audit and remediation| M0 inventory; CI checks can run in parallel
5| M1 — Preset integrity| M0.5b and relevant M0.6 findings
6| M2 — Installer safety| M0.6 findings and M1 configuration contracts
7| M3 — Hardware and service reliability| M0.6 findings and M2 safety primitives
8| M4 — Manifest and uninstaller| M2 ownership and backup foundations
9| M5 — Automated testing expansion| M0.5a foundation; grows throughout implementation
10| M6 — Documentation and recovery| Verified implementation from M1–M5
11| M7 — Release readiness| All required milestones

Parallel work

Some activities can proceed in parallel:

- CI bootstrap can begin after the baseline audit.
- Script audit can proceed while CI is being established.
- Manifest design can begin during M2 without prematurely changing the existing uninstaller.
- Test fixtures can be introduced alongside implementation.
- Documentation structure can be prepared before all implementation work is complete.

However, documentation must not describe unverified future behavior as implemented.

6. Cross-Cutting Requirements

These requirements apply to all milestones.

6.1 Security

- Validate external input.
- Avoid unsafe command construction.
- Validate downloaded resources.
- Avoid executing untrusted content without inspection and an explicit trust model.
- Use minimum required privileges.
- Protect sensitive logs and configuration.

6.2 Reliability

- Use explicit error handling.
- Validate prerequisites.
- Propagate exit codes.
- Keep operations idempotent where possible.
- Preserve enough state to diagnose failures.

6.3 Maintainability

- Follow established naming conventions.
- Avoid duplicate shared functionality.
- Keep scripts focused.
- Use clear function boundaries.
- Document non-obvious behavior.

6.4 Compatibility

- Support the declared Arch Linux environment.
- Detect unsupported conditions.
- Avoid assuming that every system uses the same kernel, bootloader, display manager, or initramfs tooling.
- Document hardware and software limitations.

6.5 User control

- Do not silently change the login shell.
- Do not silently enable unselected features.
- Do not overwrite unrelated configuration.
- Do not remove resources with uncertain ownership.
- Make destructive operations explicit.

7. Risk Register

Risk| Impact| Mitigation
Missing dotfiles module| Minimal and gaming presets cannot complete as configured| Resolve in M0.5b
Unsafe shell operations| System damage or data loss| M0.6 audit and M2 remediation
Incorrect package ownership| Uninstaller removes unrelated packages| Manifest evidence and conservative removal policy
Driver incompatibility| Failed graphical environment| M3 compatibility checks and recovery
Existing display-manager conflicts| Broken graphical login| Detect active and enabled services
Incomplete backup handling| Loss of user configuration| M2 backup primitives and M4 integrity checks
Interrupted installation| Inconsistent system state| M4 transaction lifecycle
Misleading dry-run| Unexpected system modifications| Define and test the dry-run contract
Legacy script behavior| Uncontrolled or duplicated installation paths| M0.6 disposition decisions
Inaccurate documentation| Unsafe or unsuccessful user operations| M6 implementation-based documentation
Incomplete CI coverage| Defects reach release| M0.5a and M5 automated validation

8. Explicit Non-Goals

The following are outside the current roadmap unless separately approved:

- Installing Arch Linux itself.
- Replacing the system package manager.
- Building a general-purpose Linux distribution installer.
- Automatically removing every package not listed in the manifest.
- Automatically restoring unrelated system configuration.
- Guaranteeing recovery from hardware failure.
- Supporting unverified distributions or operating systems.
- Rewriting every script solely for stylistic consistency.
- Removing legacy assets without a documented disposition decision.

9. Initial Implementation Sequence

The following pull-request sequence provides a practical implementation order.

PR| Scope| Milestone
PR 1| Establish repository baseline and findings register| M0
PR 2| Introduce CI bootstrap and static validation| M0.5a
PR 3| Resolve unavailable dotfiles preset selections| M0.5b
PR 4| Audit all tracked shell scripts and publish findings| M0.6
PR 5| Remediate critical and high-priority installer safety defects| M0.6 / M2
PR 6| Establish preset schema validation and deterministic loading| M1
PR 7| Improve installer preflight, logging, backup, and failure handling| M2
PR 8| Improve driver, display-manager, and service reliability| M3
PR 9| Design and implement the installation manifest and uninstaller migration| M4

Subsequent PRs should expand automated testing, complete documentation, and prepare release readiness.

A PR may address more than one finding only when the changes share a clear responsibility and can be reviewed and tested independently.

10. Definition of Done

A milestone is complete only when:

- Its scope has been implemented.
- Acceptance criteria have been verified.
- Relevant tests pass.
- Failure behavior has been reviewed.
- Security and ownership implications have been considered.
- Documentation reflects the implementation.
- Known limitations are recorded.
- No unresolved critical finding remains within its scope.

A merged pull request alone does not establish milestone completion.

11. Final Engineering Principle

HETFS Arch-Hyprland must install only the configuration selected by the user, preserve existing system and user resources, and avoid modifying or removing resources without sufficient evidence of ownership.

Predictable installation. Explicit ownership. Verifiable changes. Safe recovery.
