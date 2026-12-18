HETFS Arch-Hyprland Roadmap

Version: 1.3
Status: Proposed
Project: HETFS Arch-Hyprland
Repository: "hetfs/Arch-hyprland" (https://github.com/hetfs/Arch-hyprland)

---

1. Project Objective

HETFS Arch-Hyprland is a modular installer for configuring an existing Arch Linux installation with the Hyprland desktop environment.

The project aims to provide a predictable, maintainable, and safe installation process while preserving existing system configuration and user data.

The roadmap defines the engineering work required to improve:

- Installation reliability and failure handling.
- Preset integrity and feature selection.
- Hardware and display-manager compatibility.
- Installation ownership and uninstallation.
- Automated testing and continuous integration.
- Documentation and recovery procedures.
- Release quality and maintainability.

The installer configures an existing Arch Linux installation. It does not install Arch Linux itself.

2. Current Project Baseline

The following table records the implementation state identified during the project review. These findings must be revalidated before implementation because repository changes may occur independently of this roadmap.

Area| Current state| Engineering implication
Default preset| Available and usable| Preserve its existing behavior.
Minimal preset| Enables "dots", but the corresponding module is missing| Preset is not currently fully usable.
Gaming preset| Enables "dots", but the corresponding module is missing| Preset is not currently fully usable.
Dotfiles installer| "install-scripts/dotfiles-main.sh" is missing| Resolve the missing feature before declaring affected presets usable.
Quickshell| Installer module exists| Preserve and validate its integration.
AGS| Installer module exists| Preserve and validate its integration.
Privilege checks| Main installer calls "check_sudo()" and "sudo -v" early| Preserve the existing preflight behavior.
Bootstrap| Can install Git, clone the repository, and update a clean checkout| Document its side effects accurately.
Main installer CLI| Help and preset selection are implemented| Verify additional options before documenting them.
Main installer dry-run| No verified implementation| Do not advertise "install.sh --dry-run" as available.
Logging| Session logs use restrictive file permissions ("0600"); old logs receive best-effort cleanup| Improve lifecycle handling without claiming deterministic rotation.
Uninstaller| Uses explicit package and directory allowlists| Manifest-backed ownership remains future work.
Uninstaller dry-run| Available| Preserve and expand its verification coverage.
GitHub Actions| No verified workflow directory| CI implementation remains planned.
Documentation| Documentation plan and roadmap exist under "docs/architecture/"| Establish the documentation foundation and canonical paths.

2.1 Preset Availability

Preset configuration is data-only. Preset files use "KEY=ON|OFF" entries and must never be executed or sourced as shell scripts.

The current default preset is usable.

The minimal and gaming presets require remediation because they enable the "dots" feature while its corresponding installer module is absent.

The project must resolve this inconsistency before declaring those presets supported.

Two acceptable approaches are:

1. Implement and integrate the intended dotfiles installer after defining its ownership and recovery behavior.
2. Disable "dots" in the affected presets until the implementation is available.

Do not silently remove unrelated feature selections or change preset behavior without documenting the decision.

3. Engineering Principles

All implementation work must follow these principles.

3.1 Preserve Existing Architecture

- Retain the modular installer structure.
- Keep feature-specific behavior in the appropriate installer modules.
- Avoid unnecessary file and directory reorganizations.
- Preserve established naming conventions unless a documented improvement requires a change.

3.2 Fail Safely

- Validate inputs before performing privileged operations.
- Stop when required dependencies or system conditions are unavailable.
- Avoid continuing after a critical installation failure.
- Provide actionable error messages.
- Never report success when verification has failed.

3.3 Preserve User State

- Do not overwrite unrelated user configuration.
- Make destructive operations explicit.
- Preserve recoverable configuration before modifying it.
- Never remove packages or files without a documented ownership basis.

3.4 Maintain Clear Ownership

Every managed resource must have a defined owner.

The project must distinguish between:

- Resources installed and managed by HETFS Arch-Hyprland.
- Resources installed by the operating system.
- Resources installed by other applications.
- User-created configuration.
- Resources whose ownership cannot be established.

Uncertain ownership must not be treated as project ownership.

3.5 Keep Presets Data-Only

- Accept only documented configuration keys.
- Validate values against the supported format.
- Reject malformed and unknown entries according to the documented policy.
- Never use "source", "eval", or equivalent execution mechanisms to load preset data.

3.6 Verify Before Documenting

Documentation must describe implemented behavior, not intended behavior.

Distinguish clearly between:

- Implemented functionality.
- Partially implemented functionality.
- Planned functionality.
- Unsupported functionality.

3.7 Test Continuously

Each milestone must include appropriate validation before the next dependent milestone begins.

Testing should cover normal operation, failure paths, invalid input, repeated execution, and recovery where applicable.

3.8 Avoid Unsupported Guarantees

Do not claim that an operation is:

- Fully reversible.
- Transactional.
- Idempotent.
- Safe for every hardware configuration.
- Compatible with every Arch Linux installation.

Such claims require implementation evidence and appropriate tests.

4. Development Milestones

M0 — Repository Baseline and Architecture Audit

Objective: Establish a verified understanding of the repository before changing implementation behavior.

Tasks:

- Review the complete repository structure.
- Identify installer entry points and module dependencies.
- Review all preset files.
- Map preset keys to their corresponding installer modules.
- Identify missing modules and broken references.
- Review package installation and synchronization behavior.
- Review privilege escalation and preflight checks.
- Review logging, locking, and cleanup behavior.
- Review the uninstaller and its resource allowlists.
- Identify existing tests and validation scripts.
- Verify current documentation against implementation.
- Record implementation gaps and architectural risks.

Acceptance criteria:

- Repository structure is documented.
- Installer execution flow is understood.
- Preset-to-module mapping is verified.
- Missing dependencies are recorded.
- Existing behavior is distinguished from planned behavior.
- No implementation changes are made without an identified requirement.

M0.5a — CI Bootstrap and Baseline Validation

Objective: Establish the initial automated validation environment.

Tasks:

- Introduce GitHub Actions workflows.
- Define the supported Bash version and shell validation scope.
- Add ShellCheck for applicable scripts.
- Add syntax validation using "bash -n".
- Validate preset formatting and supported keys.
- Check references to installer modules.
- Validate repository documentation formatting.
- Introduce markdownlint-cli2.
- Introduce Vale where appropriate.
- Define a consistent local validation procedure.
- Document how contributors run checks before submitting changes.

Acceptance criteria:

- CI workflows execute on pull requests.
- Shell syntax validation passes for supported scripts.
- Preset validation detects malformed configuration.
- Missing module references are detected.
- Documentation checks run consistently.
- Local validation instructions are available.
- CI permissions follow the principle of least privilege.
- Third-party GitHub Actions are pinned to reviewed commit SHAs.

Do not require a new status check through branch protection until the workflow is stable and consistently passing.

M0.5b — Preset Baseline Remediation

Objective: Ensure every published preset references available and supported features.

Tasks:

- Audit every preset key.
- Confirm that each enabled feature has an implementation.
- Verify module paths and executable permissions.
- Identify duplicate or conflicting feature selections.
- Resolve the missing "dots" implementation in minimal and gaming presets.
- Validate preset parsing without executing preset files.
- Add automated preset-to-module consistency checks.

Implementation decision:

Choose one of the following approaches for the missing "dots" feature:

1. Implement the intended dotfiles module and its integration.
2. Disable "dots" in minimal and gaming presets until the module is ready.

Preserve unrelated preset selections.

Acceptance criteria:

- Every enabled feature maps to an available installer module.
- All published presets pass validation.
- Invalid preset values are rejected.
- No preset is executed as shell code.
- Preset behavior is documented accurately.

M1 — Preset Integrity and Configuration Loading

Objective: Make preset handling deterministic, validated, and maintainable.

Tasks:

- Define the supported preset schema.
- Define required and optional configuration keys.
- Validate configuration values.
- Reject malformed entries.
- Handle missing preset files explicitly.
- Define behavior for duplicate keys.
- Define behavior for unknown keys.
- Ensure preset selection cannot execute arbitrary shell commands.
- Keep default behavior predictable.
- Add tests for valid and invalid preset files.

Acceptance criteria:

- Presets follow a documented schema.
- Invalid configuration is rejected before installation begins.
- Duplicate and unknown key handling is deterministic.
- Preset parsing is independent of shell execution.
- Existing valid preset behavior is preserved unless intentionally changed.

M2 — Installer Safety and Failure Handling

Objective: Improve installation safety, preflight validation, error handling, and operational recovery.

2.1 Preflight Validation

Tasks:

- Verify the operating system.
- Verify the expected Arch Linux environment.
- Validate required commands.
- Verify privilege availability.
- Check network availability where required.
- Validate selected preset configuration.
- Check required installer modules.
- Detect unsupported or conflicting system conditions.
- Report all actionable preflight failures before installation.

Preserve the existing early privilege checks.

2.2 Package Management Policy

Tasks:

- Review package installation commands.
- Avoid unsafe partial-upgrade workflows.
- Avoid "pacman -Sy" followed by isolated package installation.
- Define when a full system upgrade is required.
- Validate package names before installation.
- Report package installation failures accurately.
- Document AUR package installation boundaries.

The project must not imply that every package installation is risk-free.

2.3 Logging and Locking

Tasks:

- Preserve session-based logging.
- Preserve restrictive log file permissions.
- Validate concurrent installer protection.
- Improve log cleanup behavior.
- Define retention policy.
- Consider deterministic log rotation.
- Ensure logging failures do not silently conceal installation failures.

Current log cleanup is best-effort. Deterministic rotation remains a planned improvement.

2.4 Backup and Recovery Primitives

Tasks:

- Define which configuration files and directories may be modified.
- Identify resources requiring backup.
- Validate backup destinations.
- Preserve existing user configuration.
- Define recovery behavior when a modification fails.
- Avoid deleting backups automatically.
- Report incomplete recovery operations.

2.5 Dry-Run Contract

Define a formal dry-run contract before implementing or advertising a main-installer dry-run option.

A dry-run must not perform persistent system modifications.

It must not:

- Install or remove packages.
- Enable, disable, start, or stop services.
- Modify user or system configuration.
- Create persistent installation directories.
- Rebuild initramfs.
- Modify bootloader configuration.
- Write installation manifests.
- Perform destructive cleanup.

Temporary diagnostic output may be permitted if explicitly documented.

Testing must verify actual behavior using isolated environments, command wrappers, or system-call tracing where appropriate. Merely checking a few directories is insufficient.

2.6 CLI Consistency

Tasks:

- Document supported command-line options.
- Validate option combinations.
- Provide consistent help output.
- Return meaningful exit codes.
- Reject unsupported arguments.
- Ensure command-line behavior matches documentation.

Acceptance criteria:

- Preflight checks prevent avoidable partial installations.
- Package operations follow the documented synchronization policy.
- Logging and locking behavior is tested.
- Configuration changes have defined recovery behavior.
- Dry-run behavior has a documented and testable contract before release.
- CLI documentation reflects actual implementation.

M3 — Hardware, Display Manager, and Service Reliability

Objective: Improve compatibility checks and installation reliability for hardware-dependent and service-related features.

3.1 NVIDIA Compatibility

Tasks:

- Document supported NVIDIA driver options.
- Validate GPU compatibility requirements.
- Distinguish GPU support from package availability.
- Distinguish package installation from kernel module build success.
- Distinguish module build success from successful module loading.
- Validate installed kernel configurations.
- Verify required NVIDIA modules where applicable.
- Document recovery procedures.

Do not treat "modinfo" success as proof that the NVIDIA driver has loaded successfully after reboot.

Compatibility claims must be supported by authoritative upstream documentation.

3.2 Nouveau Handling

Tasks:

- Preserve existing NVIDIA availability checks.
- Validate the target configuration before modifying it.
- Avoid editing shared configuration files unnecessarily.
- Keep HETFS-managed configuration isolated.
- Validate initramfs tooling before rebuilding.
- Define recovery for failed configuration changes.
- Verify generated initramfs output where practical.

The existing Nouveau module writes a dedicated configuration file and checks NVIDIA module availability across installed kernels before blacklisting Nouveau.

Preserve this safety behavior.

3.3 SDDM and Display Manager Handling

Tasks:

- Improve display-manager detection.
- Identify installed, enabled, and active display-manager services.
- Detect known display-manager conflicts.
- Preserve parent-installer ownership of conflict handling.
- Validate SDDM dependencies.
- Verify service enablement.
- Document reboot requirements and recovery.

Detection must not rely exclusively on an active "display-manager.service" symlink or unit.

3.4 Service Reliability

Tasks:

- Review service installation and enablement behavior.
- Verify service states after configuration.
- Avoid unexpected service starts.
- Preserve user-selected service configuration.
- Ensure repeated execution does not produce unnecessary changes.
- Provide useful failure diagnostics.

3.5 Shell Configuration

Tasks:

- Preserve Zsh installation behavior.
- Keep default-shell changes opt-in.
- Verify the current default shell before changing it.
- Ensure the installer does not silently change the user's login shell.

The current Zsh installer defaults to "SET_DEFAULT_SHELL=false". Preserve that behavior.

Acceptance criteria:

- Hardware checks are explicit and testable.
- NVIDIA and Nouveau handling has documented recovery procedures.
- Display-manager conflicts are detected reliably.
- Service behavior is verified.
- User login-shell settings remain unchanged unless explicitly requested.

M4 — Installation Manifest and Safe Uninstallation

Objective: Introduce reliable installation ownership tracking and improve uninstallation safety.

The current uninstaller uses explicit package and directory allowlists. It is not manifest-backed.

Manifest support must be designed before changing uninstaller ownership behavior.

4.1 Manifest Location and Structure

Proposed system-wide location:

"/var/lib/hetfs-arch-hyprland/"

Define a versioned manifest schema.

The manifest should record:

- Schema version.
- Installation identifier.
- Transaction identifier.
- Installation timestamp.
- Selected preset.
- Enabled features.
- Installed packages.
- Managed configuration resources.
- Created directories.
- Service changes.
- Backup references.
- Installation status.
- Verification results.

Do not record secrets, tokens, private keys, or unrelated user data.

4.2 Transaction Lifecycle

Define explicit transaction states:

- Started.
- In progress.
- Completed.
- Failed.
- Recovery required.

Tasks:

- Generate unique transaction identifiers.
- Validate manifest structure.
- Write manifests atomically where supported.
- Preserve previous valid manifest state.
- Handle interrupted installations.
- Detect incomplete transactions.
- Provide recovery diagnostics.
- Define schema migration behavior.

A manifest must not be treated as trustworthy merely because it exists.

4.3 Resource Ownership

Define ownership rules for:

- Packages.
- Configuration files.
- Configuration directories.
- Services.
- System configuration.
- User configuration.

Package ownership must not be inferred solely from package presence or a before-and-after package list.

Record sufficient evidence about package installation transactions and preserve uncertainty where attribution is incomplete.

Do not remove packages that may have been installed independently by the user or another application.

4.4 Uninstaller Migration

Tasks:

- Preserve existing allowlist protections during migration.
- Introduce manifest validation.
- Define behavior for missing or corrupt manifests.
- Distinguish verified managed resources from uncertain resources.
- Preserve existing dry-run support.
- Preserve default configuration backups.
- Keep destructive purge behavior explicit.
- Validate symlinks and target paths.
- Avoid broad recursive deletion.
- Provide clear removal summaries.

The uninstaller must retain a conservative fallback when manifest ownership cannot be established.

4.5 Recovery and Rollback Boundaries

The project must distinguish between:

- Configuration restoration.
- Package removal.
- Service restoration.
- Display-manager recovery.
- Initramfs recovery.
- Bootloader recovery.

Do not claim complete system rollback unless every relevant operation has a verified restoration procedure.

Acceptance criteria:

- Manifest schema is documented and versioned.
- Manifest writes are validated and recoverable.
- Resource ownership is evidence-based.
- Uncertain resources are preserved.
- Existing uninstaller safeguards remain active.
- Destructive operations require explicit authorization.

M5 — Automated Testing and CI Expansion

Objective: Establish a maintainable testing system covering installer behavior and critical failure paths.

5.1 Static Validation

Tasks:

- Run Bash syntax checks.
- Run ShellCheck.
- Validate preset files.
- Validate installer module references.
- Validate executable permissions.
- Run Markdown linting.
- Run Vale.
- Check links and documentation references where practical.

5.2 Unit and Component Tests

Test:

- Preset parsing.
- Configuration validation.
- CLI argument handling.
- Package selection logic.
- Feature dependency resolution.
- Resource ownership decisions.
- Manifest validation.
- Exit-code behavior.

5.3 Integration Tests

Test:

- Main installer execution flow.
- Installer module integration.
- Logging and locking.
- Package command wrappers.
- Service operation wrappers.
- Backup creation.
- Uninstaller selection.
- Dry-run behavior.
- Failure propagation.

5.4 Failure and Recovery Tests

Test:

- Missing dependencies.
- Invalid presets.
- Missing installer modules.
- Package installation failure.
- Network failure.
- Permission failure.
- Interrupted installation.
- Corrupt manifest.
- Backup failure.
- Recovery failure.
- Concurrent execution.

5.5 Test Isolation

Tests must not modify the host operating system.

Use controlled fixtures, command wrappers, temporary directories, containers, or disposable virtual machines where appropriate.

Privileged integration tests must run only in explicitly isolated environments.

5.6 CI Expansion

Tasks:

- Separate fast validation from integration testing.
- Add test coverage for critical installer modules.
- Validate pull requests.
- Preserve useful test logs and failure output.
- Introduce release validation.
- Keep workflow permissions minimal.

Acceptance criteria:

- Critical installer paths have automated tests.
- Failure paths are covered.
- Tests are isolated from the developer's host system.
- CI runs the required validation checks.
- Release candidates pass the defined test suite.

M6 — Documentation and Recovery

Objective: Establish complete, accurate, and maintainable project documentation.

Documentation implementation must follow the approved specification in:

"docs/architecture/documents.md"

6.1 Documentation Foundation

Tasks:

- Establish the canonical documentation structure.
- Create "docs/README.md".
- Create the architecture overview.
- Document installer execution flow.
- Document preset architecture.
- Document feature dependencies.
- Add cross-links between related documents.
- Remove duplicate or conflicting explanations.

Move the roadmap from:

"docs/architecture/roadmap.md"

to:

"docs/roadmap.md"

The migration must be deliberate:

- Preserve the approved roadmap content.
- Update references to the old path.
- Update navigation and cross-links.
- Remove the old copy after the new canonical path is verified.
- Avoid maintaining two independent roadmap documents.

6.2 User Documentation

Tasks:

- Document system requirements.
- Document prerequisites.
- Document installation methods.
- Document preset selection.
- Document available features.
- Document post-installation verification.
- Document common installation failures.
- Document uninstallation.
- Document recovery procedures.

Manual installation should remain the primary documented installation path unless the project explicitly changes that policy.

Bootstrap behavior must be documented separately because it can install Git and update a clean existing checkout.

6.3 Architecture and Feature Documentation

Tasks:

- Document installer architecture.
- Document module responsibilities.
- Document preset-to-module mapping.
- Document feature dependencies.
- Document package installation behavior.
- Document hardware-dependent features.
- Document service configuration.
- Document resource ownership.

6.4 Operations and Recovery Documentation

Tasks:

- Document logging behavior.
- Document installer locking.
- Document backup locations.
- Document recovery procedures.
- Document uninstaller behavior.
- Document manifest structure when implemented.
- Document known limitations.
- Document unsupported recovery scenarios.

Recovery instructions must match actual implementation and supported system tooling.

6.5 Development and Maintenance Documentation

Tasks:

- Document contribution requirements.
- Document local validation.
- Document testing procedures.
- Document coding conventions.
- Document release procedures.
- Document CI workflows.
- Document maintenance responsibilities.

6.6 Documentation Quality

Apply the project's approved documentation standards:

- Consistent Markdown formatting.
- Descriptive headings.
- Valid internal and external links.
- Clear code examples.
- Accurate command-line examples.
- Vale validation.
- markdownlint-cli2 validation.
- Docusaurus-compatible Markdown structure.

Acceptance criteria:

- Every required document has one clear responsibility.
- Documentation reflects verified implementation.
- Cross-links are valid.
- The roadmap has one canonical location.
- Installation and recovery procedures are understandable.
- Documentation checks pass in CI.

M7 — Release Readiness

Objective: Prepare a stable and verifiable release.

Tasks:

- Review all milestone acceptance criteria.
- Validate all published presets.
- Verify installer module references.
- Run the complete test suite.
- Validate supported Arch Linux environments.
- Review package installation behavior.
- Review privilege escalation.
- Review logging and cleanup.
- Review uninstaller safety.
- Review documentation accuracy.
- Verify release scripts and metadata.
- Update the changelog.
- Prepare release notes.
- Tag the release.
- Publish known limitations.

Acceptance criteria:

- All release-blocking defects are resolved.
- Critical test suites pass.
- Published presets are usable.
- Documentation matches implementation.
- Known limitations are documented.
- Release artifacts and metadata are verified.
- The release can be reproduced using documented procedures.

5. Dependency and Execution Order

Milestones have dependencies, but some planning and scaffolding work can proceed in parallel.

Milestone| Depends on| Notes
M0| None| Establish the verified baseline.
M0.5a| M0| CI bootstrap and baseline checks.
M0.5b| M0| Resolve preset and module inconsistencies.
M1| M0.5b| Complete preset validation and loading rules.
M2| M0, M1| Improve installer safety and operational behavior.
M3| M2| Improve hardware and service reliability.
M4| M2| Design and implement ownership tracking and uninstaller migration.
M5| M0.5a, M1, M2| Expand automated testing as implementation becomes testable.
M6| M0, M1| Documentation can progress alongside implementation, with behavior claims verified before publication.
M7| M2, M3, M4, M5, M6| Final release validation.

5.1 Parallel Work

The following work can proceed in parallel when dependencies are satisfied:

- CI scaffolding and preset remediation.
- Manifest design and installer safety design.
- Test scaffolding and documentation planning.
- Architecture documentation and implementation review.

Do not postpone all testing until M5. Introduce tests alongside the implementation they validate.

6. Cross-Cutting Requirements

The following requirements apply to every milestone.

6.1 Security

- Minimize privileged operations.
- Validate external input.
- Avoid unsafe shell evaluation.
- Preserve restrictive file permissions.
- Avoid leaking sensitive data into logs.
- Validate filesystem paths before destructive operations.
- Use least-privilege CI permissions.

6.2 Reliability

- Validate prerequisites before modifying the system.
- Handle command failures explicitly.
- Avoid silent error suppression where it hides important failures.
- Verify important operations after execution.
- Make repeated execution predictable.
- Preserve recoverable state.

6.3 Maintainability

- Keep scripts modular.
- Avoid unnecessary dependencies.
- Use consistent naming conventions.
- Document non-obvious behavior.
- Keep implementation and documentation aligned.
- Prefer small, reviewable changes.

6.4 Compatibility

- Validate supported Arch Linux environments.
- Document hardware-specific limitations.
- Avoid assuming that every system uses the same kernel, display manager, or initramfs tooling.
- Use capability checks where practical.
- Separate detection from configuration changes.

6.5 Quality Gates

Each pull request should include:

- A clear description of the change.
- A reference to the relevant milestone or issue.
- Appropriate validation results.
- Documentation updates where behavior changes.
- Recovery considerations for system-modifying operations.

7. Risk Register

Risk| Impact| Mitigation
Missing installer modules| Presets fail or skip expected features| Validate every enabled preset feature against an available module.
Unsafe package synchronization| Partial upgrades or inconsistent package state| Enforce the documented Arch Linux package-management policy.
Incorrect package ownership| Uninstaller removes user-managed software| Use transaction evidence and preserve uncertain packages.
Configuration overwrite| User settings are lost| Define ownership and backup behavior before modifying files.
NVIDIA incompatibility| Failed graphical startup| Validate hardware, package, kernel, and module requirements separately.
Nouveau configuration failure| Boot or graphics problems| Preserve guarded changes and document recovery.
Display-manager conflict| Login manager fails to start| Detect installed, enabled, and active display managers.
Interrupted installation| Incomplete system configuration| Introduce transaction tracking and recovery procedures.
Corrupt manifest| Unsafe uninstallation decisions| Validate schema and use conservative fallback behavior.
Inadequate dry-run testing| Unexpected system modifications| Test command execution and persistent side effects in isolated environments.
Incomplete documentation| Users follow unsupported procedures| Verify documentation against implementation before release.
Unstable CI enforcement| Contributors cannot merge valid changes| Introduce checks gradually and require stable passing results before enforcement.

8. Explicit Non-Goals

The following are not objectives of this roadmap unless separately approved:

- Installing Arch Linux from scratch.
- Replacing the Arch Linux package manager.
- Automatically removing unrelated system packages.
- Guaranteeing complete rollback of every system modification.
- Supporting every NVIDIA GPU or kernel combination without validation.
- Managing arbitrary user configuration outside defined project ownership.
- Automatically changing the user's default shell.
- Introducing a complex framework where shell scripts are sufficient.
- Treating AUR packages as equivalent to official repository packages.
- Claiming that a dry-run is safe without verifying its side effects.

9. Initial Implementation Sequence

The following pull-request sequence provides a controlled implementation path.

PR| Scope| Expected result
PR 1| Repository baseline and audit| Verified implementation inventory and dependency map.
PR 2| CI bootstrap| Initial static validation and documentation checks.
PR 3| Preset remediation| Every published preset references available modules.
PR 4| Preset validation| Validated data-only configuration loading.
PR 5| Installer safety| Improved preflight, logging, error handling, and recovery primitives.
PR 6| Hardware and service reliability| Verified NVIDIA, Nouveau, SDDM, and service behavior.
PR 7| Manifest and uninstaller| Versioned ownership tracking and conservative removal.
PR 8| Automated testing| Expanded isolated tests and CI coverage.
PR 9| Documentation and release| Complete documentation, recovery guidance, and release validation.

The sequence is a planning guide, not permission to combine unrelated changes. Keep pull requests small enough to review and validate independently.

10. Definition of Done

A milestone is complete only when:

1. Its implementation requirements are satisfied.
2. Relevant tests pass.
3. Failure paths are considered and tested where practical.
4. Documentation is updated.
5. Existing behavior and compatibility implications are reviewed.
6. No unresolved release-blocking defects remain.
7. Acceptance criteria are demonstrably satisfied.

A feature is not complete merely because its installer script exists.

A feature must be integrated, validated, documented, and consistent with the project's ownership and recovery policies.

11. Final Engineering Principle

HETFS Arch-Hyprland must install only the configuration selected by the user, preserve existing system and user resources, and remove only resources whose ownership can be established.

Predictable installation. Explicit ownership. Verifiable behavior. Safe recovery.

---

Document status: Proposed
Version: 1.3
Last reviewed: 2026-12-18
