HETFS Arch-Hyprland — Engineering Roadmap

Version: 1.6
Status: Proposed
Repository: "hetfs/Arch-hyprland"
Documentation specification: "docs/architecture/documents.md"
Current roadmap: "docs/architecture/roadmap.md"
Future canonical roadmap: "docs/roadmap.md"

---

1. Project Objective

HETFS Arch-Hyprland is a modular installer for configuring an existing Arch Linux installation with the Hyprland desktop environment.

The project aims to provide a predictable, maintainable, and safe installation process that:

- Installs only features explicitly selected by the user.
- Preserves existing system and user configuration wherever possible.
- Uses modular installation scripts with clearly defined responsibilities.
- Validates configuration and prerequisites before performing privileged operations.
- Handles failures without leaving the system in an undocumented or misleading state.
- Provides safe uninstallation based on verified resource ownership.
- Maintains accurate documentation and automated validation.

The installer does not install Arch Linux itself.

---

2. Current Repository Baseline

This section records the known implementation state. It distinguishes existing behavior from proposed improvements and unverified assumptions.

The baseline reflects previous repository inspections. Every statement must be revalidated during M0 and supported by evidence in the engineering findings register.

Area| Current state| Outstanding concern| Verified in
Default preset| Available| Requires continued validation| M0 findings register
Minimal preset| Enables "dots=ON"| Referenced dotfiles installer is missing| M0 findings register
Gaming preset| Enables "dots=ON"| Referenced dotfiles installer is missing| M0 findings register
Dotfiles module| "install-scripts/dotfiles-main.sh" is absent| Preset selections cannot be fulfilled| M0 findings register
Quickshell| Installer exists| Requires integration and failure-path review| M0 findings register
AGS| Installer exists| Requires integration and failure-path review| M0 findings register
Sudo preflight| "check_sudo()" and "sudo -v" are called early| Privilege boundaries and authorization requirements require review| M0 findings register
Installer CLI| Help and preset selection are implemented| Do not document unverified options such as "--dry-run" or "--verbose"| M0 findings register
Bootstrap| Validates Arch, installs Git if missing, clones or updates a clean checkout| Bootstrap modifies the system and may update repository files| M0 findings register
Installer logs| Session logs use mode "0600"; cleanup best-effort targets files older than 30 days| Deterministic rotation and broader permission guarantees are not established| M0 findings register
Uninstaller| Uses explicit package and directory allowlists| Not manifest-backed| M0 findings register
Configuration backups| Backups are created under "~/.config-backups/" by default| Backup integrity and restoration require stronger guarantees| M0 findings register
GitHub Actions| No ".github/workflows/" directory was found during the previous inspection| CI has not been established| M0 findings register
Documentation specification| "docs/architecture/documents.md"| Planned documentation remains outstanding| M0 findings register
Roadmap| "docs/architecture/roadmap.md"| Planned migration to "docs/roadmap.md"| M0 findings register
Other directories| "src/" and "static/" were identified for further examination| Their purpose, ownership, and continued relevance are not established| M0 findings register

Evidence policy: The M0 findings register must record the inspected path, relevant line or section, repository revision, finding, and verification date. A statement in this roadmap does not constitute verification by itself.

2.1 Preset limitations

The current presets contain the following dotfiles selections:

- "default.conf": "dots=OFF"
- "minimal.conf": "dots=ON"
- "gaming.conf": "dots=ON"

Because "install-scripts/dotfiles-main.sh" is missing, the minimal and gaming presets cannot currently be considered fully functional.

M2 addresses this limitation by disabling the unavailable feature in the affected presets while preserving all unrelated feature selections.

A future dotfiles implementation must satisfy the ownership, backup, restoration, and testing requirements established by M7 and M8 before the feature is enabled again.

2.2 Uninstaller limitations

The existing uninstaller uses explicit allowlists rather than an installation manifest.

Its currently identified capabilities include:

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

These capabilities must not be implied by the existing implementation or documentation.

M3 must verify and document the current behavior and limitations before the manifest-backed migration in M7 begins.

2.3 Bootstrap behavior

The bootstrap script is not read-only.

Its currently identified behavior includes:

- Validating the operating system.
- Installing Git when required.
- Cloning the repository when absent.
- Updating an existing clean checkout.
- Refusing to update a checkout containing local modifications or untracked files.
- Launching the main installer.

Bootstrap responsibilities must remain distinct from the main installer's responsibilities.

M5 establishes the installation trust policy. The primary installation instructions will use a manual clone-and-review workflow. Bootstrap convenience will remain available only as an explicit opt-in.

---

3. Engineering Principles

These principles govern implementation decisions across all milestones.

3.1 Preserve existing architecture

- Maintain the modular installer structure.
- Avoid unnecessary repository restructuring.
- Keep feature modules responsible for feature-specific operations.
- Keep shared operations in appropriate common modules.
- Avoid duplicate implementations of existing functionality.

3.2 Fail safely

- Validate prerequisites before making changes.
- Use explicit error handling.
- Propagate meaningful exit codes.
- Stop dependent operations after critical failures.
- Avoid silently continuing after unsuccessful privileged operations.

3.3 Preserve user state

- Do not overwrite existing configuration without a defined ownership policy.
- Back up user-owned configuration when modification is required and the ownership policy permits it.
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

Unknown ownership must be treated conservatively. The installer must preserve resources when there is insufficient evidence to establish that it owns them.

M7 defines the manifest-backed implementation of this policy.

3.5 Keep presets data-only

- Presets must use the documented "KEY=ON|OFF" format.
- Never source or evaluate preset files.
- Validate keys and values before execution.
- Reject unknown or malformed configuration.
- Do not silently enable unavailable features.

M4 establishes the complete schema and configuration-loading contract.

3.6 Verify before documenting

- Documentation must describe verified implementation behavior.
- Do not document planned options as implemented.
- Do not promise rollback where only partial cleanup exists.
- Do not describe an operation as safe without corresponding validation.
- Update documentation whenever implementation behavior changes.

3.7 Test continuously

- Introduce automated checks early.
- Test failure paths as well as successful execution.
- Prefer isolated test environments.
- Validate privileged operations using controlled fixtures and virtual machines.
- Keep static analysis and dynamic testing within their defined scopes.

---

4. Development Milestones

Milestone identifiers are unique and sequential. Each milestone has a defined objective, scope, deliverables, and acceptance criteria.

Effort estimates are relative planning estimates, not delivery commitments.

Milestone| Name| Estimate| Estimate rationale
M0| Repository baseline and architecture audit| M| Requires repository-wide inspection and evidence collection
M1| CI bootstrap and baseline validation| M| Requires workflow setup and initial validation configuration
M2| Preset baseline remediation| S| Limited to correcting unavailable preset selections
M3| Static shell script audit and remediation planning| L| Covers all tracked shell scripts and related directory disposition
M4| Preset integrity and configuration loading| M| Requires schema, validation, and deterministic resolution
M5| Installer safety and failure handling| XL| Requires cross-cutting changes to privileged operations and failure behavior
M6| Hardware, display manager, and service reliability| L| Requires hardware and system-service testing
M7| Installation manifest and safe uninstallation| XL| Requires ownership design, transaction tracking, and migration
M8| Automated testing and dynamic verification| XL| Requires test fixtures and isolated system-level testing
M9| Documentation and recovery| L| Requires implementation-based documentation across the project
M10| Release readiness| M| Requires complete validation and release preparation

---

M0 — Repository Baseline and Architecture Audit

Objective: Establish a verified understanding of the repository before making structural or behavioral changes.

Scope

- Inspect the repository structure.
- Identify installer entry points and execution flow.
- Map feature modules to preset options.
- Identify shared functions and their responsibilities.
- Review configuration files and external dependencies.
- Identify missing, duplicate, obsolete, or disconnected modules.
- Compare current documentation with actual implementation.
- Identify existing defects and technical debt.
- Identify directories whose purpose or ownership is unclear.

Deliverables

- Verified repository inventory.
- Installer execution-flow map.
- Feature-to-module mapping.
- Dependency inventory.
- Initial engineering findings register.
- Documentation gap inventory.
- Directory inventory.

Acceptance criteria

- Every installer entry point is identified.
- Every preset option has an identified implementation or an explicit missing-feature record.
- Shared responsibilities are documented.
- Existing limitations are recorded.
- Directory purposes are identified or explicitly marked unresolved.
- Baseline findings include supporting evidence and the inspected repository revision.
- No architectural changes are made solely on assumptions.

---

M1 — CI Bootstrap and Baseline Validation

Objective: Establish the initial automated validation foundation.

M1 depends on the repository validation scope and script inventory established in M0. It does not depend on completing the findings register or the static audit in M3.

Scope

- Introduce GitHub Actions.
- Establish a basic shell validation workflow.
- Define supported shell and Bash version requirements.
- Introduce ShellCheck for the approved script scope.
- Introduce formatting and whitespace checks where appropriate.
- Validate repository documentation using the approved documentation toolchain.
- Establish a controlled baseline for existing findings.

Validation tools

- ShellCheck.
- "bash -n".
- Vale.
- "markdownlint-cli2".
- EditorConfig checks.

The HETFS documentation validation action is not a dependency for this milestone. It may be introduced later only if its source, ownership, maintenance responsibility, and validation contract are explicitly established.

Acceptance criteria

- CI workflows run on pull requests.
- Workflow permissions follow the principle of least privilege.
- Third-party actions are pinned to reviewed commit SHAs.
- Existing baseline findings are distinguished from newly introduced defects.
- CI does not block unrelated work because of undocumented legacy findings.
- Required branch protection checks are enabled only after the corresponding workflows run consistently and pass.
- Validation results are reproducible and provide actionable failure information.

---

M2 — Preset Baseline Remediation

Objective: Ensure every available preset references only features that have an available implementation.

Scope

- Inspect the existing preset files.
- Confirm the unavailable dotfiles selections.
- Set "dots=OFF" in affected presets.
- Preserve unrelated feature selections.
- Record the missing dotfiles implementation as a baseline limitation.

Dotfiles decision

Selected approach: Option B — Disable the unavailable feature.

- Set "dots=OFF" in "minimal.conf".
- Set "dots=OFF" in "gaming.conf".
- Preserve all unrelated feature selections.
- Document that dotfiles support is not currently available.
- Do not create a placeholder installer.
- Do not enable the feature until its ownership, backup, restoration, and testing requirements are satisfied.

M2 is limited to the immediate baseline correction. The permanent preset schema, validation rules, and configuration-loading architecture belong to M4.

A future dotfiles implementation must be planned as separate feature work after M7 establishes ownership requirements and M8 establishes the required test coverage.

Acceptance criteria

- The unavailable dotfiles selections are disabled in the affected presets.
- Unrelated preset selections remain unchanged.
- No preset references the missing dotfiles installer as an enabled feature.
- The missing feature is recorded in the engineering findings register.
- The existing preset structure is preserved pending M4.
- The dotfiles feature remains disabled until its ownership and testing requirements are satisfied.

---

M3 — Static Shell Script Audit and Remediation Planning

Objective: Complete a repository-wide static audit of shell scripts and establish an evidence-based remediation plan.

M3 covers source inspection, execution-flow tracing, dependency analysis, and static checks. It does not claim to complete dynamic idempotency or dry-run verification. Those activities belong to M8.

3.1 Audit scope

Review every tracked ".sh" file, including:

- Root installer and bootstrap scripts.
- Root uninstaller.
- Main installation modules.
- Shared functions.
- Feature installers.
- Hardware and driver scripts.
- Theme and configuration scripts.
- Bundled legacy scripts under "assets/".

Revalidate the script inventory against the current repository before starting the audit.

3.2 Script inventory

The previous inspection identified 32 shell scripts.

Location| Scripts
Repository root| "install.sh", "auto-install.sh", "uninstall.sh"
"install-scripts/"| "00-base.sh", "01-hypr-pkgs.sh", "02-Final-Check.sh", "Global_functions.sh", "InputGroup.sh"
"install-scripts/"| "ags.sh", "bluetooth.sh", "fonts.sh", "gtk_themes.sh", "hyprland.sh", "nvidia.sh"
"install-scripts/"| "nvidia_nouveau.sh", "pacman.sh", "paru.sh", "pipewire.sh", "quickshell.sh", "rog.sh"
"install-scripts/"| "sddm.sh", "sddm_theme.sh", "thunar.sh", "thunar_default.sh", "xdph.sh", "yay.sh"
"install-scripts/"| "zsh.sh", "zsh_pokemon.sh"
"assets/hyprland-install/scripts/"| "actions.sh", "install-hyprland.sh", "install-hyprland-git.sh", "uninstall.sh"

This is a baseline inventory, not a permanent count. Newly added, renamed, or removed scripts must be reflected in the audit register.

3.3 Static audit dimensions

A. Execution flow and integration

- Confirm script entry points.
- Trace parent-to-child invocation.
- Verify argument forwarding.
- Validate execution order and dependencies.
- Identify scripts that are present but disconnected.
- Identify duplicated responsibilities.

B. Privilege and security

- Review "sudo" usage.
- Identify commands that require root privileges.
- Check privileged file writes.
- Inspect downloaded scripts and external resources.
- Validate archive extraction and temporary-file handling.
- Check unsafe variable expansion and command construction.
- Identify operations that could affect unrelated system resources.

C. Error handling

- Review command failure propagation.
- Inspect "set -e", "set -u", and "pipefail" usage.
- Validate function and subshell exit statuses.
- Inspect background process handling.
- Identify critical operations that do not stop dependent execution.
- Review cleanup paths visible through source inspection.

Dynamic failure-path verification is deferred to M8.

D. Filesystem and configuration management

- Identify files created, modified, and removed.
- Review existing configuration handling.
- Inspect backup behavior.
- Check symlink and path handling.
- Review temporary directories and cleanup.
- Verify that operations are scoped to their intended targets.

E. Package management

- Review "pacman" usage.
- Check package synchronization and upgrade behavior.
- Review AUR helper installation and execution.
- Inspect package installation failure handling.
- Identify unsafe or unnecessary cache cleanup.
- Confirm that package operations follow the project's package-management policy.

F. Idempotency and recovery design

- Inspect scripts for repeated-configuration risks.
- Identify operations that may create duplicate entries.
- Identify assumptions about existing files and directories.
- Inspect declared recovery behavior.
- Record operations that appear unsafe to repeat.

Actual repeated-execution verification is deferred to M8.

G. Dry-run capability inventory

- Identify scripts that accept "--dry-run".
- Record scripts that do not accept it.
- Record whether help text advertises dry-run support.
- Identify where dry-run behavior appears to be implemented.
- Record apparent side-effect risks for later testing.

This inventory does not establish that a script's dry-run implementation is correct. M5 defines the normative contract, and M8 verifies compliance.

H. In-script documentation and maintainability

- Review script headers.
- Review usage strings and help output definitions.
- Inspect inline comments.
- Identify dead code and obsolete references.
- Review naming and function boundaries.
- Record external documentation mismatches as findings.

M3 owns in-script documentation findings. External documentation corrections belong to M9.

3.4 Audit order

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

Audit order reflects dependencies and the need to understand shared foundations first.

Remediation order is determined by severity and risk, not audit order. A critical defect discovered in a later audit target must be addressed before a lower-severity issue discovered earlier.

3.5 Findings classification

Severity| Meaning| Required response
Critical| Immediate risk of system damage, security compromise, or destructive unintended behavior| Block release and remediate before dependent work
High| Significant reliability, security, or data-preservation defect| Prioritize remediation within the responsible milestone
Medium| Functional defect, weak validation, or maintainability risk| Assign to an implementation milestone
Low| Minor consistency, documentation, or style issue| Resolve when practical
Informational| Design observation or improvement opportunity| Record without requiring immediate changes

Each finding must include:

- Script or directory path.
- Relevant function, line, or operation.
- Description of the issue.
- Severity.
- Reproduction information or static evidence.
- Expected behavior.
- Recommended correction.
- Affected milestone.
- Verification method.
- Resolution status.

Informational findings do not block release. They remain in the findings register and may be deferred indefinitely or closed as by design, provided the rationale is recorded.

3.6 Legacy script and directory disposition

Every script under "assets/hyprland-install/scripts/" must receive an explicit disposition:

- Supported.
- Retained but isolated.
- Deprecated.
- Scheduled for removal.

The audit must also examine non-script directories whose purpose is unclear, including:

- "src/"
- "static/"
- Any other directory not referenced by the installer, scripts, or documentation.

Each directory must receive one disposition:

- Retain.
- Remove.
- Document.

Removal requires evidence that the directory is unused and that no supported workflow depends on it. Do not remove legacy assets based solely on their location or apparent age.

3.7 Baseline uninstaller documentation

Verify and publish the current uninstaller behavior and limitations recorded in Section 2.2.

The documentation must accurately cover:

- Supported command-line options.
- Package and directory selection behavior.
- Backup behavior.
- Symlink handling.
- Current package-removal behavior.
- Known limitations.
- Unsupported operations.
- Recovery expectations and limitations.

This documentation must be incorporated into the project's designated uninstallation documentation before M7 begins the manifest-backed migration.

It must describe the current implementation, not the proposed manifest design.

3.8 Deliverables

- Verified ".sh" file inventory.
- Script-by-script static audit register.
- Severity-ranked findings.
- Dependency and execution-flow findings.
- Security and destructive-operation findings.
- Dry-run capability inventory.
- Static idempotency and recovery findings.
- Legacy script disposition register.
- Non-script directory disposition register.
- Current uninstaller limitations documentation.
- Remediation assignments by milestone.
- Dynamic verification plan for M8.

3.9 Acceptance criteria

- Every tracked shell script has a documented static review result.
- Every relevant non-script directory has a recorded disposition.
- Critical findings are resolved before dependent work proceeds.
- High-severity findings have explicit remediation assignments and release impact.
- All other findings have an owner or milestone assignment.
- Retained scripts have documented responsibilities.
- Legacy scripts have explicit dispositions.
- The current uninstaller's behavior and limitations are documented.
- Static checks pass for the approved scope, or remaining baseline exceptions are explicitly recorded.
- No dynamic verification is claimed without an actual test result.

---

M4 — Preset Integrity and Configuration Loading

Objective: Establish a reliable, deterministic, and secure configuration-loading system.

Scope

- Define the preset schema.
- Validate preset keys and values.
- Reject malformed input.
- Reject unsupported feature selections.
- Prevent arbitrary code execution through configuration loading.
- Establish clear precedence between defaults, presets, and explicit user selections.
- Improve configuration diagnostics.

Requirements

- Preset files remain data-only.
- No "source" or "eval" operations are permitted for preset loading.
- Unknown keys must fail validation.
- Missing optional values must have documented defaults.
- User selections must not be silently overridden.
- Configuration errors must be reported before installation begins.
- Configuration resolution must produce the same result for the same valid inputs.

Acceptance criteria

- All supported presets pass validation.
- Invalid presets fail safely.
- Unknown features are rejected.
- Preset resolution is deterministic.
- Configuration precedence is documented.
- Configuration behavior is covered by automated tests.

---

M5 — Installer Safety and Failure Handling

Objective: Improve the reliability of the main installation process and establish consistent safety contracts across installer operations.

A. Preflight validation

- Verify operating-system compatibility.
- Validate required commands.
- Validate network and repository requirements where applicable.
- Check available disk space where necessary.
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
- Record backup metadata where required for verification.

M5 establishes the reusable backup and restoration mechanisms. M7 extends these mechanisms with manifest integration, checksums, and ownership evidence.

E. Failure handling

- Propagate meaningful exit codes.
- Stop dependent operations after critical failures.
- Avoid reporting success when a required operation fails.
- Provide useful recovery guidance.
- Ensure cleanup operations do not conceal the original failure.

F. Normative dry-run contract

This section is the single normative definition of dry-run behavior for the project.

A dry-run must simulate the planned operation without performing its persistent effects.

Unless a specific operation is explicitly exempted and documented, dry-run must not:

- Install or remove packages.
- Modify persistent system configuration.
- Modify user configuration.
- Enable or disable services.
- Rebuild initramfs.
- Modify bootloader configuration.
- Create or update an installation manifest.
- Perform the destructive operation being previewed.

Temporary diagnostic files may be permitted only when explicitly documented and safely cleaned up.

The contract applies to the main installer, supported feature modules, bootstrap operations where dry-run is offered, and uninstaller previews.

Each script may support different capabilities, but every advertised dry-run implementation must satisfy this contract.

Dry-run output must clearly identify the operations that would be performed. It must not report simulated operations as completed installations or successful system modifications.

Verification must use controlled environments, command wrappers, filesystem snapshots, or tracing. Merely checking a small number of directories is insufficient.

M3 records existing dry-run support. M8 verifies actual compliance.

G. CLI consistency

- Standardize help output.
- Validate command-line arguments.
- Define error behavior for invalid options.
- Document only verified options.
- Keep bootstrap options distinct from main installer options.
- Ensure advertised dry-run support follows the normative contract.

H. Installation trust model

Audit "auto-install.sh", the README, and all published installation instructions.

The primary documented installation method must be:

1. Clone the repository.
2. Review the repository and installation scripts.
3. Check out the intended revision.
4. Run the main installer explicitly.

The convenience bootstrap method may remain available as an opt-in.

Requirements:

- Clearly label the bootstrap method as trusting the repository and distribution channel.
- Explain that bootstrap can install Git and update a clean checkout.
- Do not present "curl | bash" as the default or recommended installation method.
- Do not imply that piping a remote script into Bash allows inspection before execution.
- Ensure the manual and bootstrap paths execute the same installer implementation.
- Avoid maintaining separate installation logic that can drift between entry points.

Acceptance criteria

- Preflight checks run before installation changes.
- Critical failures stop dependent execution.
- Package operations follow the documented policy.
- Backup and recovery functions are tested.
- Dry-run behavior follows the normative contract.
- CLI options have consistent and documented behavior.
- Existing user configuration is preserved according to the ownership policy.
- Manual clone-and-review is the primary documented installation method.
- The bootstrap trust model is explicit.
- Both installation paths invoke the same main installer.
- Failure messages provide sufficient information for diagnosis and recovery.

---

M6 — Hardware, Display Manager, and Service Reliability

Objective: Improve hardware detection, driver configuration, display-manager handling, and service management.

6.1 NVIDIA support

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

- GPU compatibility.
- Package availability.
- Kernel module build success.
- Kernel module loading.
- Successful graphical session startup.

A successful package installation does not prove that the NVIDIA driver is operational.

Use current upstream documentation as the basis for hardware compatibility decisions.

6.2 Nouveau configuration

Review:

- Existing modprobe configuration.
- Existing Nouveau blacklist entries.
- NVIDIA module availability.
- Installed kernel coverage.
- Initramfs tooling.
- Backup and restoration.
- Recovery after failed configuration.

The existing safety check in "nvidia_nouveau.sh" must be preserved and tested.

Do not blacklist Nouveau unless the required NVIDIA modules are available for every applicable installed kernel.

Do not claim that module availability proves successful post-reboot loading.

6.3 SDDM and display-manager handling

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

6.4 Feature service management

Review:

- Bluetooth.
- PipeWire.
- Other enabled system services.
- Service enablement.
- Service startup failures.
- Existing user or system configuration.

Service changes must be explicit and reversible wherever the project owns the relevant configuration.

6.5 Zsh behavior

Preserve the current default:

SET_DEFAULT_SHELL=false

Installing Zsh must not change the user's login shell unless the user explicitly opts in.

Acceptance criteria

- Hardware detection handles unsupported and unknown devices safely.
- Driver installation and module verification are separate checks.
- Nouveau configuration has a tested recovery path.
- Display-manager conflicts are detected before conflicting changes.
- Service operations are idempotent.
- User login shell changes remain opt-in.
- Relevant hardware and service scripts pass their assigned tests.
- Unsupported hardware conditions produce clear diagnostics rather than assumptions of compatibility.

---

M7 — Installation Manifest and Safe Uninstallation

Objective: Establish reliable resource ownership and support safer uninstallation through verifiable installation records.

7.1 Manifest location

Proposed system location:

/var/lib/hetfs-arch-hyprland/

The final layout must be established before implementation.

7.2 Manifest design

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

The manifest must distinguish recorded installation intent from operations verified as completed.

7.3 Transaction lifecycle

Support explicit transaction states:

- Started.
- In progress.
- Completed.
- Failed.
- Interrupted.

Manifest writes must be validated and atomic where supported.

The system must handle interrupted transactions without assuming that all operations succeeded.

Transaction records must provide sufficient evidence to determine which operations completed and which require investigation.

7.4 Ownership policy

The manifest must distinguish:

- Resources created by the installer.
- Resources modified by the installer.
- Resources that existed before installation.
- Resources shared with other applications.
- Resources whose ownership is uncertain.

Package ownership must not be inferred solely from before-and-after package lists.

Record transaction evidence and package installation reasons where available.

Preserve packages with uncertain ownership.

The manifest must not claim exclusive ownership of shared resources merely because the installer modified or used them.

7.5 Uninstaller migration

Migrate from the current allowlist-only implementation to manifest-aware behavior.

Requirements:

- Preserve existing CLI functionality where appropriate.
- Validate manifest schema and integrity.
- Preview removal operations using the M5 dry-run contract.
- Preserve unrelated packages and configuration.
- Back up managed user configuration according to policy.
- Avoid automatic orphan removal.
- Handle missing or invalid manifests conservatively.
- Report resources that cannot be safely attributed.
- Avoid treating incomplete transaction records as proof of successful installation.
- Require explicit confirmation for destructive operations.

7.6 Backup integrity

Define:

- Backup location.
- Backup naming.
- File permissions.
- Checksums.
- Restoration validation.
- Collision handling.
- Interrupted backup recovery.

M7 integrates these requirements with the backup and restoration primitives established in M5.

Acceptance criteria

- Manifest schema is versioned.
- Manifest writes are atomic where supported.
- Transaction states are recorded.
- Manifest entries distinguish intended, attempted, and verified operations where applicable.
- Package ownership uses explicit evidence.
- Uninstaller previews satisfy the M5 dry-run contract.
- Unknown resources are preserved.
- Backup and restoration tests pass.
- Existing allowlist behavior has a defined migration path.
- Invalid or incomplete manifests fail safely.
- Current uninstaller documentation is updated to match the new implementation.

---

M8 — Automated Testing and Dynamic Verification

Objective: Establish a maintainable automated testing strategy covering configuration, installation logic, idempotency, dry-run behavior, and recovery.

M8 provides the dynamic verification deferred from M3 and expands the validation foundation established in M1.

A. Static validation

Integrate the established static validation checks:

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

C. Dynamic shell script audit

Complete the dynamic audit plan produced by M3.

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

Tests must run in controlled environments and must not damage the developer's host system.

D. Dry-run verification

Verify all advertised dry-run implementations against the M5 normative contract.

Test:

- Package operations.
- Configuration changes.
- Service operations.
- Initramfs operations.
- Bootloader operations.
- Manifest operations.
- Uninstaller previews.
- Bootstrap behavior where dry-run is supported.

Record unsupported dry-run behavior as a limitation. Do not claim compliance without test evidence.

E. Integration testing

- Installer execution flow.
- Feature selection.
- Package operation wrappers.
- Service operation wrappers.
- Manifest lifecycle.
- Uninstaller preview.
- Recovery paths.

F. System testing

Use disposable virtual machines or equivalent isolated environments for operations that affect:

- Packages.
- Services.
- Kernel modules.
- Initramfs.
- Display managers.
- System-wide configuration.

G. CI expansion

- Integrate unit, integration, and approved system tests into the M1 CI foundation.
- Separate fast checks from integration tests.
- Keep privileged system tests out of ordinary untrusted pull-request execution.
- Use least-privilege workflow permissions.
- Pin third-party actions to reviewed commit SHAs.
- Publish useful test diagnostics.

H. Future dotfiles feature gate

The dotfiles feature may be reconsidered only after:

- M7 defines resource ownership and manifest requirements.
- M8 establishes the test framework.
- The implementation has a clear backup and restoration policy.
- The feature can be tested without overwriting unrelated user configuration.

Until those requirements are met, "dots=OFF" remains the supported preset configuration.

Acceptance criteria

- Every critical shared function has test coverage.
- Preset validation is automated.
- Manifest behavior is tested.
- Dynamic shell audit findings have recorded verification results.
- Dry-run claims are supported by test evidence.
- Critical failure paths are covered.
- System tests run in isolated environments.
- CI results are reproducible and actionable.
- The dotfiles feature remains disabled until its ownership and test requirements are satisfied.

---

M9 — Documentation and Recovery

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

- Move the canonical roadmap from "docs/architecture/roadmap.md" to "docs/roadmap.md".
- Update all references and links.
- Remove the old roadmap file after confirming that references have been migrated.
- Do not maintain two independent roadmap copies.
- Update roadmap metadata to identify the new canonical location.

Phase 2 — User documentation

Create and maintain:

- Installation instructions.
- Prerequisites.
- Manual clone-and-review installation.
- Optional bootstrap installation and its trust model.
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
- Dry-run behavior as verified by M8 tests and defined by the M5 contract.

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

- Do not prescribe generic NVIDIA package-removal commands without confirming the installed driver and kernel configuration.
- Nouveau recovery must restore project-managed configuration and regenerate initramfs using the system's actual tooling.
- SDDM recovery must account for the existing display manager and service state.
- Package recovery must avoid partial upgrades.
- Backup restoration must validate the target and backup contents.
- Recovery instructions must distinguish project-managed resources from unrelated system resources.

Documentation quality gates

All documentation must pass the approved project checks:

- Vale.
- "markdownlint-cli2".
- EditorConfig.
- Link and reference checks where configured.

Acceptance criteria

- Every planned document has a clear responsibility.
- No document duplicates another document's source of truth.
- Installation and uninstallation instructions match the verified implementation.
- Current and future uninstaller behavior are clearly distinguished during migration.
- Recovery procedures are tested or explicitly marked as unverified.
- Dry-run documentation reflects M8 test results.
- Internal and external links resolve.
- Documentation checks pass.

---

M10 — Release Readiness

Objective: Establish a stable, documented, and verifiable release.

Scope

- Review all completed milestones.
- Confirm all release-blocking findings are resolved.
- Validate every supported preset.
- Run the complete test suite.
- Verify installation and uninstallation in disposable environments.
- Review hardware compatibility documentation.
- Verify recovery instructions.
- Review licensing and third-party attribution.
- Confirm release notes and version metadata.
- Prepare the release.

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
- Informational findings are recorded and do not block release unless explicitly elevated.

Acceptance criteria

The release is ready only when implementation, tests, documentation, and known limitations agree.

---

5. Dependency and Execution Order

Milestones have explicit dependencies, but not every activity must be strictly sequential.

Milestone| Dependency| Execution relationship
M0 — Repository baseline| Starting point| Establishes scope and evidence
M1 — CI bootstrap| M0 validation scope and initial inventory| Can run in parallel with M3
M2 — Preset baseline remediation| M0 feature mapping| Can run in parallel with M1 and M3
M3 — Static shell audit| M0 script and directory inventory| Can run in parallel with M1 and M2
M4 — Preset integrity| M2 and relevant M3 findings| Follows baseline remediation
M5 — Installer safety| M3 findings and M4 configuration contracts| Defines the normative dry-run contract
M6 — Hardware and services| M3 findings and M5 safety primitives| Depends on installer safety foundations
M7 — Manifest and uninstaller| M5 ownership and backup foundations| Depends on verified resource-management behavior
M8 — Automated testing| M1 CI foundation and implementation from M4–M7| Grows throughout development; completes dynamic audit
M9 — Documentation| Verified implementation and test results| Can begin earlier, but final claims depend on M8
M10 — Release readiness| All required milestones| Final verification and release

Parallel work

- CI bootstrap can begin once M0 defines the validation scope.
- Preset remediation can proceed independently of the shell audit.
- Static shell audit can proceed while CI is being established.
- Manifest design can begin during M5 without prematurely replacing the existing uninstaller.
- Test fixtures can be introduced alongside implementation.
- Documentation structure can be prepared before all implementation work is complete.

Required sequencing constraints

- M3 does not claim dynamic verification.
- M5 defines the single normative dry-run contract.
- M8 verifies dry-run compliance and idempotency.
- M7 must not replace the current uninstaller before its existing behavior and limitations are documented.
- The dotfiles feature must remain disabled until ownership and testing requirements are met.
- M9 must not document unverified implementation behavior as completed.

---

6. Cross-Cutting Requirements

These requirements apply to all milestones.

6.1 Security

- Validate external input.
- Avoid unsafe command construction.
- Validate downloaded resources.
- Avoid executing untrusted content without inspection and an explicit trust model.
- Use minimum required privileges.
- Protect sensitive logs and configuration.
- Follow the manual clone-and-review installation policy established in M5.

6.2 Reliability

- Validate prerequisites.
- Keep operations idempotent where possible.
- Preserve sufficient state to diagnose failures.
- Handle errors without concealing unsuccessful operations.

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

6.6 Evidence and traceability

- Record the repository revision for baseline findings.
- Link findings to affected scripts and milestones.
- Record test commands and results.
- Distinguish inspected behavior from dynamically verified behavior.
- Keep implementation claims traceable to source and test evidence.

---

7. Risk Register

Risk| Impact| Mitigation
Missing dotfiles module| Minimal and gaming presets cannot complete as configured| Disable dotfiles in M2; reconsider only after M7 and M8
Unsafe shell operations| System damage or data loss| Static audit in M3 and remediation in responsible milestones
Dynamic defects missed by static review| Idempotency and failure-path defects remain| Dynamic verification in M8
Unsafe remote installation| Users execute code without reviewing it| Manual clone-and-review as primary method in M5 and M9
Incorrect package ownership| Uninstaller removes unrelated packages| Manifest evidence and conservative removal policy in M7
Driver incompatibility| Failed graphical environment| M6 compatibility checks and recovery
Existing display-manager conflicts| Broken graphical login| Detect active and enabled services in M6
Incomplete backup handling| Loss of user configuration| M5 backup primitives and M7 integrity checks
Interrupted installation| Inconsistent system state| M7 transaction lifecycle
Misleading dry-run| Unexpected system modifications| Normative M5 contract and M8 verification
Legacy script behavior| Uncontrolled or duplicated installation paths| M3 disposition decisions
Vestigial directories| Unnecessary or misleading repository structure| M3 directory disposition register
Inaccurate documentation| Unsafe or unsuccessful user operations| M3 baseline limitations record and M9 implementation-based documentation
Incomplete CI coverage| Defects reach release| M1 and M8 automated validation

---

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
- Enabling dotfiles installation before its ownership and testing requirements are satisfied.

---

9. Initial Implementation Sequence

The following pull-request sequence establishes the initial implementation path.

PR| Scope| Milestone
PR 1| Establish repository baseline, inventory, and evidence register| M0
PR 2| Introduce CI bootstrap and static validation| M1
PR 3| Disable unavailable dotfiles selections in affected presets| M2
PR 4| Audit all tracked shell scripts and repository directories| M3
PR 5| Publish current uninstaller limitations and script disposition findings| M3
PR 6| Establish preset schema validation and deterministic loading| M4
PR 7| Improve installer preflight, logging, backup, failure handling, and trust model| M5
PR 8| Improve driver, display-manager, and service reliability| M6
PR 9| Design and implement the installation manifest and uninstaller migration| M7

PR 10 and later cover M8–M10. They are intentionally not enumerated here because their detailed scope depends on findings from PRs 4–9 and the resulting test requirements.

A PR may address more than one finding only when the changes share a clear responsibility and can be reviewed and tested independently.

---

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

At release:

- Critical findings must be resolved.
- High-severity findings require resolution or an explicit, approved release decision.
- Informational findings do not block release and may remain deferred or be closed as by design.
- All advertised safety and dry-run guarantees must have supporting verification evidence.

A merged pull request alone does not establish milestone completion.

---

11. Final Engineering Principle

HETFS Arch-Hyprland must install only the configuration selected by the user, preserve existing system and user resources, and avoid modifying or removing resources without sufficient evidence of ownership.

Predictable installation. Explicit ownership. Verified changes. Safe recovery. Enforced by CI.
