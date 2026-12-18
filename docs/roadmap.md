HETFS Arch-Hyprland Implementation Roadmap

Repository: "hetfs/Arch-hyprland" (https://github.com/hetfs/Arch-hyprland)
Version: 1.2
Status: Proposed
Scope: Installer architecture, safety, reliability, maintainability, testing, uninstallation, and documentation.

---

1. Project objective

Improve HETFS Arch-Hyprland into a reliable, maintainable, and testable modular installer for configuring an existing Arch Linux installation with the Hyprland desktop environment.

The project must provide predictable installation behavior, validate configuration before making system changes, preserve existing user state, and provide a clear recovery path when an operation fails.

The installer must not claim to provide full system rollback or install Arch Linux itself.

2. Engineering principles

1. Preserve the architecture. Improve existing modules and shared infrastructure rather than introducing unnecessary frameworks or replacing working components.
2. Fail safely. Validate inputs and dependencies before performing destructive or irreversible operations.
3. Trace installation state. Record what the installer changes and distinguish installer-owned resources from pre-existing user resources.
4. Verify before documenting. Documentation must describe implemented and tested behavior.
5. Do not ship broken artifacts. Every shipped preset must resolve to valid, implemented features.
6. Keep operations explicit. Privileged, destructive, and system-level changes must have clear ownership and predictable behavior.
7. Preserve user state. Never assume that a pre-existing package, configuration file, service, or directory belongs to this installer.

---

3. Implementation milestones

M0 — Repository baseline and architecture audit

Objective: Establish the actual repository state before modifying implementation.

Tasks

- [ ] Inspect the repository's top-level structure.
- [ ] Inventory all maintained shell scripts.
- [ ] Inventory all presets and their feature selections.
- [ ] Map every preset feature to its implementation module.
- [ ] Identify shared functions and libraries.
- [ ] Document installer execution order.
- [ ] Inspect package installation and removal logic.
- [ ] Inspect service management and display-manager handling.
- [ ] Inspect backup, logging, and error-handling mechanisms.
- [ ] Inspect existing dry-run support.
- [ ] Inspect GitHub Actions workflows.
- [ ] Identify unused or obsolete directories.
- [ ] Identify missing modules and broken feature references.
- [ ] Confirm whether "install-scripts/dotfiles-main.sh" exists or whether an equivalent implementation can be integrated.

Deliverables

- Repository inventory.
- Feature-to-module mapping.
- Installer execution flow.
- Existing safety-mechanism inventory.
- Confirmed defect list.
- Baseline implementation notes.

Acceptance criteria

- Every shipped preset has been inspected.
- Every enabled feature has an identified implementation or a documented defect.
- No implementation decision depends on an unverified assumption.
- Existing working behavior is documented before modification.

---

M0.5a — CI bootstrap and baseline validation

Objective: Establish automated checks before fixing the known preset defects.

This milestone introduces the minimum validation infrastructure. It does not require the final parser architecture to be complete.

Tasks

- [ ] Add ".github/workflows/validate.yml".
- [ ] Run "bash -n" against maintained shell scripts.
- [ ] Run ShellCheck against the explicitly maintained Bash script scope.
- [ ] Add an initial preset validation script.
- [ ] Validate preset syntax and feature names.
- [ ] Resolve enabled preset features against the current module mapping.
- [ ] Detect missing implementation modules.
- [ ] Add basic preset fixtures for malformed and valid configurations.
- [ ] Add "CONTRIBUTING.md" with local validation instructions.
- [ ] Use minimum required GitHub Actions permissions.
- [ ] Pin third-party GitHub Actions to reviewed commit SHAs.

Initial validation scope

The initial validator must detect:

- Invalid preset assignments.
- Unsupported feature keys.
- Duplicate feature keys.
- Invalid feature values.
- Enabled features without implementation modules.

The validator should report the preset filename, feature key, and reason for failure.

CI baseline policy

The initial workflow may demonstrate an existing repository defect by failing on the affected preset.

However:

- Do not configure a failing check as a required branch-protection check.
- Do not require branch protection before the baseline is green.
- Do not treat the initial failing workflow as a release-ready state.
- Enable required status checks only after remediation and successful validation.

Deliverables

- "validate.yml".
- Initial preset validator.
- Preset validation fixtures.
- "CONTRIBUTING.md".

Acceptance criteria

- CI detects the known missing-module reference.
- CI detects malformed preset files.
- CI produces actionable error messages.
- The workflow does not silently ignore invalid features.

---

M0.5b — Preset baseline remediation

Objective: Restore consistency between shipped presets and implemented modules.

Known issue

The current repository audit identified a missing "install-scripts/dotfiles-main.sh" implementation while some presets enable "dots=ON".

This makes those preset selections invalid unless an equivalent implementation exists and can be integrated.

Resolution

Choose one of the following approaches:

Option A — Implement the feature

Use this approach only if a genuine dotfiles implementation exists or can be integrated without introducing placeholder functionality.

Requirements:

- Define the module's responsibility.
- Preserve the existing installer architecture.
- Validate dependencies.
- Ensure safe handling of existing dotfiles.
- Add tests.
- Map the feature to the correct module.

Option B — Disable the unavailable feature

If no implementation exists:

- [ ] Set "dots=OFF" in "presets/minimal.conf".
- [ ] Set "dots=OFF" in "presets/gaming.conf".
- [ ] Preserve all unrelated feature selections.
- [ ] Update preset descriptions.
- [ ] Update README feature descriptions.
- [ ] Ensure the validator reports no missing enabled modules.

Do not add an empty placeholder module merely to make validation pass.

Additional tasks

- [ ] Expand preset fixtures.
- [ ] Validate every shipped preset.
- [ ] Test duplicate keys.
- [ ] Test unknown keys.
- [ ] Test unsupported values.
- [ ] Test enabled features with missing modules.
- [ ] Confirm the installer and CI use the same validation implementation.

Acceptance criteria

- Every shipped preset passes validation.
- No enabled feature points to a missing module.
- Existing unrelated preset selections remain unchanged.
- CI is green.
- Required branch-protection checks can now be configured.

---

M1 — Preset integrity and configuration loading

Objective: Establish one reliable configuration-loading path for the installer and CI.

Tasks

- [ ] Consolidate preset parsing into a shared implementation.
- [ ] Remove duplicated parsing logic where possible.
- [ ] Keep presets as data-only "KEY=ON|OFF" files.
- [ ] Never source or evaluate preset files.
- [ ] Validate the complete preset before applying any setting.
- [ ] Reject malformed assignments.
- [ ] Reject duplicate keys.
- [ ] Reject unknown feature keys.
- [ ] Reject unsupported values.
- [ ] Reject enabled features without implementation modules.
- [ ] Reject unreadable or missing preset files.
- [ ] Provide actionable validation errors.
- [ ] Ensure invalid presets cannot partially modify installer state.
- [ ] Preserve compatibility with the project's declared minimum Bash version.

Transactional configuration loading

Preset loading must follow this sequence:

1. Read the complete file.
2. Parse assignments.
3. Validate syntax.
4. Validate feature names.
5. Validate feature values.
6. Resolve enabled features to implementation modules.
7. Commit the validated configuration to installer state.

If validation fails, no partial configuration should be applied.

Deliverables

- Shared preset parser.
- Preset validation tests.
- Updated installer integration.
- Updated preset documentation.

Acceptance criteria

- The installer and CI use the same parser.
- No preset file is sourced or evaluated.
- Invalid configuration is rejected before installation begins.
- All shipped presets pass validation.

---

M2 — Installer safety and failure handling

Objective: Make installation operations predictable, recoverable, and safe.

2.1 Preflight validation

- [ ] Validate the operating system.
- [ ] Validate the required Bash version.
- [ ] Validate required commands.
- [ ] Validate package-manager availability.
- [ ] Preserve the existing "check_sudo()" and "sudo -v" preflight.
- [ ] Validate network availability where required.
- [ ] Validate required filesystem paths.
- [ ] Detect conflicting conditions before installation.
- [ ] Display a clear preflight summary.

Do not duplicate existing preflight checks inside modules without a specific reason.

2.2 Package database policy

The installer must avoid partial upgrades.

Requirements:

- Never use "pacman -Sy" followed by isolated package installation as a normal installation strategy.
- Prefer a full system upgrade where the project explicitly requires one and the user has approved the operation.
- Do not introduce automatic "pacman -Syu" behavior without an explicit project decision.
- Detect missing or unusable package databases.
- Check relevant synchronization database timestamps.
- Report potentially stale package metadata.
- Explain the recommended corrective action.

A fixed seven-day timestamp threshold may be used as a warning heuristic, not as proof that a database is valid or invalid.

Database freshness must not be treated as a substitute for package-manager validation.

2.3 Error handling

- [ ] Ensure critical command failures propagate.
- [ ] Avoid silently ignoring failed package installations.
- [ ] Use consistent exit codes.
- [ ] Include the failed operation in error messages.
- [ ] Preserve useful diagnostic output.
- [ ] Ensure cleanup handlers do not hide the original failure.
- [ ] Record failures in installer logs.

2.4 Backup and recovery primitives

Introduce reusable backup and recovery helpers.

Requirements:

- Detect existing files before modification.
- Preserve original file contents and relevant metadata where supported.
- Avoid overwriting existing backups.
- Validate backup paths.
- Report backup failures.
- Support restoration of installer-managed changes.
- Avoid claiming complete rollback when only selected files can be restored.

Broad automatic rollback must wait until the installation manifest can reliably identify installer-owned changes.

2.5 Dry-run contract

Provide a documented dry-run behavior.

A dry-run must not:

- Install or remove packages.
- Enable, disable, start, or stop services.
- Modify user configuration.
- Modify system configuration.
- Change bootloader configuration.
- Rebuild initramfs.
- Change kernel parameters.
- Create persistent installation state.
- Write an installation manifest.

Temporary diagnostic output may be permitted if clearly documented.

Dry-run output must identify the operations that would have been performed.

2.6 Top-level CLI

Introduce or complete:

./install.sh --help
./install.sh --dry-run
./install.sh --preset presets/default.conf
./install.sh --verbose

Requirements:

- Validate arguments before installation.
- Reject conflicting options.
- Reject missing option values.
- Display usage for invalid arguments.
- Preserve existing default behavior unless explicitly changed.

Acceptance criteria

- Preflight runs before system modifications.
- Critical failures propagate.
- Dry-run respects its side-effect contract.
- Package-management operations do not introduce partial upgrades.
- Backup failures are visible.
- Existing working installer behavior remains intact.

---

M3 — Hardware, display-manager, and service reliability

Objective: Improve hardware detection and service handling without making unsupported compatibility claims.

3.1 NVIDIA support

Separate the following checks:

1. GPU compatibility.
2. Driver package availability.
3. Kernel module build availability.
4. Kernel module loading.
5. Graphical-session operation.

Do not treat successful package installation as proof that the NVIDIA driver is operational.

Tasks:

- [ ] Document the supported NVIDIA driver families.
- [ ] Identify the relevant GPU compatibility boundaries.
- [ ] Distinguish proprietary and open kernel-module packages.
- [ ] Check installed kernels.
- [ ] Check required kernel headers.
- [ ] Check module availability for installed kernels.
- [ ] Provide clear failure messages.
- [ ] Document recovery steps.
- [ ] Record the source and review date of compatibility guidance.

Maintain the support matrix against authoritative upstream documentation. Do not hardcode compatibility claims without a maintenance strategy.

3.2 Nouveau handling

Preserve the existing safeguards in "nvidia_nouveau.sh".

Tasks:

- [ ] Preserve the NVIDIA replacement-driver availability guard.
- [ ] Keep "--force" as an explicit override.
- [ ] Explain the risks of bypassing the guard.
- [ ] Preserve managed configuration ownership.
- [ ] Validate the generated blacklist configuration.
- [ ] Regenerate initramfs using the detected supported tooling.
- [ ] Report initramfs failures.
- [ ] Document recovery using the actual previous configuration and installed driver state.

Recovery must restore the installer-managed blacklist configuration and regenerate initramfs as required.

Do not assume a universal NVIDIA package-removal command.

3.3 Display-manager handling

Improve display-manager detection.

Check:

- Installed display-manager packages.
- Known display-manager service units.
- Active services.
- Enabled services.
- "display-manager.service" aliases.
- The currently selected display-manager implementation where available.

The parent installer remains responsible for display-manager conflict policy.

Individual modules must not independently disable or replace another display manager unless explicitly required by the parent workflow.

3.4 SDDM

- [ ] Preserve the current SDDM installation flow.
- [ ] Detect conflicting active and enabled display managers.
- [ ] Validate required Qt dependencies.
- [ ] Validate service enablement.
- [ ] Avoid starting SDDM during installation unless explicitly required.
- [ ] Provide clear failure messages.
- [ ] Preserve parent-owned conflict handling.

3.5 Zsh

Preserve the non-destructive default behavior.

- [ ] Keep automatic login-shell replacement disabled by default.
- [ ] Require an explicit option to change the login shell.
- [ ] Validate the requested shell.
- [ ] Verify the shell exists in "/etc/shells".
- [ ] Explain that installing Zsh does not automatically make it the login shell.
- [ ] Provide the appropriate explicit command or installer option for users who want the change.

3.6 Idempotency

- [ ] Repeated execution must not duplicate configuration.
- [ ] Existing user configuration must be preserved according to ownership policy.
- [ ] Service operations must account for existing state.
- [ ] Modules must not claim success when required operations fail.

Acceptance criteria

- Hardware checks distinguish package availability from runtime operation.
- Nouveau handling preserves recovery information.
- Display-manager conflicts are detected before changes.
- Zsh does not replace the login shell without explicit user intent.
- Repeated module execution does not introduce duplicate configuration.

---

M4 — Installation manifest and safe uninstallation

Objective: Track installer-owned resources and provide a reliable uninstaller.

4.1 Manifest location

Use:

/var/lib/hetfs-arch-hyprland/

Suggested structure:

/var/lib/hetfs-arch-hyprland/
├── manifest.json
├── backups/
├── logs/
└── state/

Permissions:

- State directory: "0700".
- Manifest and sensitive state files: "0600".
- Backup files: restrictive permissions appropriate to their contents.

The installer must validate directory ownership and permissions before trusting stored state.

4.2 Manifest schema

Include:

- [ ] Schema version.
- [ ] Installer version.
- [ ] Transaction ID.
- [ ] Installation timestamp.
- [ ] Transaction status.
- [ ] Selected preset.
- [ ] Enabled features.
- [ ] Package transaction information.
- [ ] Installer-created configuration files.
- [ ] Modified pre-existing configuration files.
- [ ] Original file state.
- [ ] Backup paths and checksums.
- [ ] Created directories and symlinks.
- [ ] Service state before and after installation.
- [ ] AUR helper provenance and revision where available.
- [ ] Installation logs.
- [ ] Recovery metadata.

Never store credentials, tokens, passwords, or private keys in the manifest.

4.3 Transaction lifecycle

Support explicit transaction states:

in_progress
completed
failed
recovery_required
uninstall_in_progress
uninstalled

Requirements:

- Write manifest updates atomically.
- Validate the manifest schema before reading it.
- Use transaction identifiers.
- Preserve previous valid state until a new state is committed.
- Detect interrupted transactions.
- Provide a recovery path for incomplete operations.
- Reject corrupted or unsupported manifest versions safely.

A manifest must not be treated as reliable merely because the file exists.

4.4 Resource ownership

Use the following ownership model:

Resource state| Uninstaller behavior
Created by installer| Eligible for removal after verification
Modified by installer| Restore original state when backup is valid
Existed before installation| Preserve
Modified by user after installation| Warn and request confirmation
Ownership unknown| Preserve
Backup missing or invalid| Do not claim successful restoration

4.5 Package ownership

Package attribution must be based on installation evidence.

Record:

- Package transaction information.
- Packages explicitly requested by the installer.
- Whether a package was already installed.
- Relevant package-manager transaction results.
- Package provenance where available.

Do not infer package ownership from a simple before-and-after package list alone.

Dependencies may be shared by other software. Uninstalling a package must require sufficient evidence that its removal is safe.

4.6 Uninstaller

Provide:

./uninstall.sh --help
./uninstall.sh --dry-run

Requirements:

- Read and validate the manifest.
- Show the resources considered for removal.
- Preserve pre-existing resources.
- Restore valid backups.
- Detect user modifications.
- Report symlink targets before removal.
- Avoid deleting unknown files.
- Handle interrupted uninstall transactions.
- Record uninstall results.
- Require explicit confirmation for destructive operations.

Acceptance criteria

- Every managed change has traceable ownership evidence.
- Manifest writes are atomic.
- Corrupt manifests fail safely.
- The uninstaller preserves resources with uncertain ownership.
- User-modified files are not silently overwritten.
- Interrupted installation and uninstallation can be diagnosed.

---

M5 — Automated testing and CI expansion

Objective: Establish comprehensive regression coverage.

Testing infrastructure should begin in M0.5. This milestone expands it into a complete test strategy.

5.1 Static validation

- [ ] Bash syntax validation.
- [ ] ShellCheck.
- [ ] Preset validation.
- [ ] Feature-to-module resolution.
- [ ] CLI argument validation.
- [ ] Documentation consistency review.

Define the maintained shell-script scope explicitly. Do not blindly run ShellCheck against generated files, vendored scripts, or unrelated shell content.

5.2 Unit tests

Test:

- Preset parsing.
- Duplicate-key detection.
- Unknown-key detection.
- Invalid-value detection.
- Missing-module detection.
- Argument parsing.
- Manifest schema validation.
- Manifest atomic updates.
- Backup validation.
- Ownership decisions.

5.3 Integration tests

Test:

- Installer preflight.
- Module resolution.
- Dry-run behavior.
- Error propagation.
- Logging.
- Backup and restoration.
- Manifest creation and updates.
- Uninstaller decisions.
- Interrupted transaction recovery.

5.4 Dry-run regression testing

Do not test dry-run safety by checking only a few hardcoded directories.

Use isolated environments and command wrappers to detect prohibited operations.

Where practical, use filesystem tracing or disposable virtual machines to verify that dry-run does not perform system modifications.

5.5 Idempotency tests

Run eligible modules repeatedly and verify:

- No duplicated configuration.
- No unexpected file replacement.
- No unnecessary service changes.
- No repeated package installation when already satisfied.
- Stable manifest state.

5.6 VM testing

Use disposable Arch Linux virtual machines for integration testing.

Test relevant combinations of:

- Default preset.
- Minimal preset.
- Gaming preset.
- NVIDIA availability.
- Nouveau handling.
- SDDM installation.
- Existing display managers.
- Existing user configuration.
- Failed package operations.
- Interrupted transactions.

Hardware-dependent tests must be clearly distinguished from container-based tests.

5.7 CI workflows

Suggested workflows:

.github/workflows/
├── validate.yml
└── test.yml

"validate.yml" handles static checks and preset validation.

"test.yml" handles automated tests and supported integration checks.

Acceptance criteria

- Every shipped preset passes CI.
- Parser and manifest behavior have automated tests.
- Dry-run has behavioral regression coverage.
- Critical failure paths are tested.
- CI does not depend on privileged host modifications.
- VM testing is documented and reproducible.

---

M6 — Documentation and recovery

Objective: Ensure users can install, understand, troubleshoot, and recover from failures.

6.1 README

Update the README only after implementation and testing confirm the actual behavior.

Document:

- Project purpose.
- Supported environment.
- Requirements.
- Installation methods.
- Presets.
- Feature-to-module mapping.
- Installer options.
- Dry-run behavior.
- Uninstallation.
- Known limitations.
- Recovery guidance.
- Contribution instructions.

Preserve the existing project banner and image.

Prefer manual repository review and installation as the primary documented method.

If remote execution is supported, make it an explicit alternative and explain the trust implications of executing remote scripts.

6.2 Recovery guide

Create a dedicated recovery document.

Suggested path:

docs/recovery.md

Cover:

- Failed package installation.
- Failed NVIDIA driver setup.
- Nouveau blacklist recovery.
- Initramfs regeneration.
- Display-manager conflicts.
- SDDM recovery.
- Zsh login-shell recovery.
- Configuration restoration.
- Manifest corruption.
- Interrupted installation.
- Interrupted uninstallation.

Recovery instructions must inspect actual system state before recommending package removal or configuration replacement.

Do not publish universal recovery commands that assume a particular driver package, kernel, or initramfs implementation.

6.3 Module documentation

Document each maintained module:

- Responsibility.
- Required dependencies.
- Accepted arguments.
- Files modified.
- Packages installed.
- Services affected.
- Safety checks.
- Failure behavior.
- Recovery behavior.
- Dry-run support.

6.4 Logging

- [ ] Document log location.
- [ ] Document log permissions.
- [ ] Implement deterministic rotation only if supported by the actual logging implementation.
- [ ] Report rotation failures.
- [ ] Avoid silently discarding diagnostic information.

6.5 Contribution guidance

Document:

- Development environment.
- Required tools.
- Local validation commands.
- Preset conventions.
- Module conventions.
- Testing expectations.
- Pull-request requirements.

Acceptance criteria

- Documentation matches tested behavior.
- Every preset is accurately described.
- Recovery instructions are state-aware.
- Installation and uninstallation behavior is documented.
- Contributors can reproduce the validation process.

---

M7 — Release readiness

Objective: Prepare a verified release with a clear compatibility and maintenance policy.

Tasks

- [ ] Review all milestone acceptance criteria.
- [ ] Run the complete CI suite.
- [ ] Validate all shipped presets.
- [ ] Perform clean-install testing.
- [ ] Perform upgrade testing where supported.
- [ ] Perform uninstallation testing.
- [ ] Test recovery procedures.
- [ ] Review package ownership behavior.
- [ ] Review manifest compatibility.
- [ ] Review permissions and privileged operations.
- [ ] Remove obsolete code and documentation.
- [ ] Update release notes.
- [ ] Apply the project's versioning policy.
- [ ] Tag the verified release.

Release requirements

A release must not proceed when:

- A shipped preset references a missing module.
- CI has failing required checks.
- Critical installation failures are silently ignored.
- Dry-run performs prohibited operations.
- The uninstaller cannot preserve resources with uncertain ownership.
- Documentation describes unimplemented behavior.
- Known critical recovery defects remain unresolved.

Acceptance criteria

- All release gates pass.
- The release is reproducible from the repository.
- Compatibility limitations are documented.
- Release notes identify meaningful changes.
- The release tag points to the verified commit.

---

4. Dependency and execution order

The milestones are ordered by implementation dependency, not as isolated projects.

Milestone| Depends on| Notes
M0| None| Establish the baseline
M0.5a| M0| Bootstrap validation
M0.5b| M0.5a| Remediate broken presets
M1| M0.5b| Consolidate and harden parsing
M2| M0, M1| Improve installer safety
M3| M0, M2| Improve hardware and service handling
M4 design| M0, M2| Manifest design can begin during M2
M4 implementation| M2, M3| Requires reliable change and recovery primitives
M5| M0.5a onward| Testing expands throughout implementation
M6| Verified implementation| Documentation follows actual behavior
M7| All previous milestones| Release verification

Testing is continuous. It must not be postponed until M5.

Manifest design can begin while M2 is in progress, but full ownership-aware uninstallation depends on the backup, transaction, and service-state information established by earlier milestones.

---

5. Cross-cutting requirements

These requirements apply across all milestones.

Safety

- No preset sourcing or evaluation.
- No silent destructive operations.
- No unverified ownership assumptions.
- No automatic login-shell replacement.
- No automatic display-manager replacement outside parent policy.
- No partial package upgrades.
- No broad rollback claims.
- No secrets in persistent installation state.

Reliability

- Explicit error handling.
- Predictable exit codes.
- Idempotent module behavior.
- Atomic state updates where supported.
- Backup validation.
- Interrupted transaction detection.
- Clear recovery instructions.

Maintainability

- Reuse existing shared functions.
- Avoid duplicated parsing and validation.
- Keep modules focused.
- Keep presets data-only.
- Keep feature-to-module mapping explicit.
- Avoid unnecessary dependencies.

CI security

- Minimum GitHub Actions token permissions.
- Pin third-party actions to reviewed commit SHAs.
- Avoid privileged host operations in ordinary CI.
- Keep secrets out of test logs.
- Use disposable environments for system-level tests.

---

6. Risk register

Risk| Impact| Mitigation
Presets reference missing modules| Installation failure| Shared validator and CI
Invalid preset partially applies| Inconsistent installer state| Transactional parsing
Stale package metadata| Dependency and upgrade failures| Package database checks and clear guidance
NVIDIA compatibility assumptions| Boot or graphical-session failure| Documented support matrix and recovery
Nouveau blacklist remains active| NVIDIA driver unavailable| Managed configuration and recovery
Display-manager conflict| Login failure| Active and enabled service detection
User configuration overwritten| Data loss| Ownership checks and validated backups
Incorrect package attribution| Unintended package removal| Transaction evidence and conservative removal
Manifest corruption| Unsafe uninstallation| Schema validation and atomic writes
Interrupted installation| Inconsistent system state| Transaction lifecycle and recovery
Dry-run causes side effects| Unexpected system changes| Behavioral regression tests
Documentation becomes stale| User confusion| Verification before documentation updates

---

7. Explicit non-goals

The project will not:

- Install Arch Linux itself.
- Replace the Arch Linux package manager.
- Perform full-system snapshots or full-system rollback.
- Automatically run "pacman -Syu" without an explicit project decision.
- Remove packages whose ownership cannot be established.
- Overwrite user configuration without an ownership policy.
- Add empty placeholder modules.
- Guarantee NVIDIA compatibility for unsupported hardware.
- Automatically replace the user's login shell.
- Automatically replace an existing display manager.
- Store credentials or secrets in the installation manifest.

---

8. First implementation sequence

The first implementation cycle should remain small and verifiable.

PR 1 — Repository baseline and CI bootstrap

1. Complete M0.
2. Add "validate.yml".
3. Add the initial preset validator.
4. Add basic validation fixtures.
5. Add "CONTRIBUTING.md".
6. Confirm that CI detects the missing "dots" implementation reference.

PR 2 — Preset remediation

1. Confirm whether a real dotfiles implementation can be integrated.
2. If not, set "dots=OFF" in "minimal.conf" and "gaming.conf".
3. Preserve all unrelated feature selections.
4. Update preset descriptions.
5. Expand validation tests.
6. Confirm every shipped preset passes.

PR 3 — Shared parser

1. Consolidate preset parsing.
2. Remove duplicated parsing logic.
3. Implement complete validation before configuration application.
4. Add transactional parsing tests.
5. Verify installer and CI use the same implementation.

PR 4 — Installer safety

1. Review preflight.
2. Review package-management policy.
3. Implement the dry-run contract.
4. Improve failure propagation.
5. Add reusable backup and recovery primitives.
6. Test failure paths.

PR 5 — Hardware and service reliability

1. Improve NVIDIA checks.
2. Improve Nouveau recovery.
3. Improve display-manager detection.
4. Review SDDM behavior.
5. Improve Zsh installation feedback.
6. Test affected modules.

PR 6 — Manifest foundation

1. Define the manifest schema.
2. Implement atomic state updates.
3. Record transaction lifecycle.
4. Record resource ownership evidence.
5. Implement backup integrity checks.
6. Test interrupted transactions.

PR 7 — Uninstaller

1. Implement manifest validation.
2. Implement dry-run.
3. Implement conservative resource removal.
4. Implement backup restoration.
5. Implement user-modification detection.
6. Test interrupted uninstallation.

PR 8 — Documentation and release

1. Update README.
2. Add recovery documentation.
3. Document modules and presets.
4. Verify contribution instructions.
5. Complete release testing.
6. Publish release notes.

---

9. Definition of done

The roadmap is complete when:

- [ ] Every shipped preset is valid.
- [ ] Every enabled feature resolves to an implemented module.
- [ ] Preset parsing is shared between installer and CI.
- [ ] Invalid configuration is rejected before installation.
- [ ] Preflight checks run before system changes.
- [ ] Critical failures propagate.
- [ ] Dry-run respects its documented side-effect contract.
- [ ] Package operations avoid partial upgrades.
- [ ] Hardware and display-manager checks are reliable.
- [ ] Installer-managed changes are recorded.
- [ ] Manifest updates are atomic and validated.
- [ ] Uninstallation respects resource ownership.
- [ ] User-modified and unknown resources are preserved.
- [ ] Automated tests cover critical behavior.
- [ ] Recovery procedures are tested.
- [ ] Documentation matches the verified implementation.
- [ ] Release checks pass.

Final engineering principle: Install only what the selected configuration requires, preserve what the user already owns, and never remove or overwrite resources without sufficient evidence of installer ownership.
