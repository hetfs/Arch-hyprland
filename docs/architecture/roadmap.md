HETFS Arch-Hyprland — Engineering Roadmap

Version: 1.7
Status: Proposed
Repository: "hetfs/Arch-hyprland" (https://github.com/hetfs/Arch-hyprland)
Baseline revision: "aab637cb8a3647626062c16daf4b6f2babdb591e"
Baseline date: 2026-12-20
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
- Validates configuration and prerequisites before privileged operations.
- Handles failures without leaving the system in an undocumented or misleading state.
- Provides conservative uninstallation based on verified resource ownership.
- Maintains accurate documentation and automated validation.
- Supports repeatable installation and recovery workflows.

The installer does not install Arch Linux itself.

2. Repository Baseline

2.1 Baseline and verification policy

This roadmap uses the repository's "main" branch at:

"aab637cb8a3647626062c16daf4b6f2babdb591e"

The baseline was inspected on 2026-12-20.

The inspection covered:

- Repository tree and tracked files.
- Main installer, bootstrap, and uninstaller.
- All tracked shell scripts.
- Preset files.
- Shared installation functions.
- Desktop configuration assets.
- Fastfetch and Zsh configuration.
- README and documentation specification.
- Existing roadmap.
- GitHub Actions and repository configuration.

This inspection is a repository source review. It does not establish that ShellCheck, Bash syntax validation, runtime tests, or installation tests have passed.

M0 must convert these findings into a version-controlled evidence register. Each finding must include its repository revision, path, relevant function or line, verification date, severity, and disposition.

2.2 Verified repository inventory

Area| Verified state| Outstanding concern
Main installer| "install.sh" exists| Requires complete execution-flow and failure-path audit
Bootstrap| "auto-install.sh" exists| Installs Git when required and can update an existing checkout
Main uninstaller| "uninstall.sh" exists| Uses allowlists rather than an installation manifest
Shared functions| "install-scripts/Global_functions.sh" exists| Several modules reference a different, missing filename
Core modules| Base, package, audio, font, Hyprland, and final-check modules exist| Require integration and static audit
Optional modules| Hardware, display manager, themes, desktop utilities, and Zsh modules exist| Require feature-level verification
Dotfiles| No "dotfiles-main.sh" exists| Presets still enable the unavailable feature
Presets| Three preset files exist| Schema and feature availability need stronger validation
Legacy installer| Four scripts exist under "assets/hyprland-install/scripts/"| Support and maintenance status are unresolved
Fastfetch| Multiple configuration files and an image exist| Configuration compatibility and Pokémon integration require verification
Zsh| ".zshrc" and ".zprofile" assets exist| Integration with optional Pokémon installation requires testing
Thunar| GTK, Thunar, and XFCE configuration assets exist| Configuration ownership and special-character handling require review
Documentation| README and two architecture documents exist| Planned documentation structure is incomplete
CI| No ".github/workflows/" directory exists| Automated validation is not established
Tests| No tracked automated test suite exists| Dynamic verification is not established
Git configuration| ".gitignore" exists| Generated installer logs are not excluded
Historical logs| A tracked file exists under "Install-Logs/"| Runtime logs should not be committed
Branch protection| "main" is not protected| Required status checks are not enforced
Additional directories| No "src/" or "static/" directory exists| Previous roadmap references are stale

2.3 Main installer execution model

The main installer uses a registry-based feature model.

Current feature keys:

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

The core installation sequence is:

1. "00-base.sh"
2. "pacman.sh"
3. Selected AUR helper installer
4. "01-hypr-pkgs.sh"
5. "pipewire.sh"
6. "fonts.sh"
7. "hyprland.sh"
8. Selected optional feature modules
9. Fastfetch asset installation
10. "02-Final-Check.sh"

Optional modules are resolved through the "OPTION_SCRIPTS" registry in "install.sh".

The parent installer owns orchestration, logging, user interaction, system update policy, and final status reporting. Feature modules own their respective installation and configuration operations.

2.4 Confirmed feature-to-module mapping

Feature| Implementation
NVIDIA| "nvidia.sh"
Nouveau blacklist| "nvidia_nouveau.sh"
Input group| "InputGroup.sh"
SDDM| "sddm.sh"
SDDM theme| "sddm_theme.sh"
GTK themes| "gtk_themes.sh"
Bluetooth| "bluetooth.sh"
Thunar| "thunar.sh", "thunar_default.sh"
Quickshell| "quickshell.sh"
XDG portals| "xdph.sh"
Zsh| "zsh.sh"
Pokémon colorscripts| "zsh_pokemon.sh"
ASUS ROG| "rog.sh"
Dotfiles| "dotfiles-main.sh" — missing

A preset key is not proof that its feature is available. Availability must be determined from the actual module mapping and the module's verified implementation.

2.5 Shared library inconsistency

The tracked shared library is:

"install-scripts/Global_functions.sh"

The current repository also contains references to:

"install-scripts/00-functions.sh"

The latter file does not exist in the inspected revision.

The inconsistent references affect:

- "install-scripts/yay.sh"
- "install-scripts/zsh.sh"
- "install-scripts/zsh_pokemon.sh"

The project must establish one canonical shared-library path and update every caller consistently. The intended canonical path is "install-scripts/00-functions.sh"; the existing library and all references must be migrated together. No module should depend on a compatibility file that does not exist.

2.6 Preset limitations

Current dotfiles selections:

Preset| Current value| Availability
"default.conf"| "dots=OFF"| Safe default
"minimal.conf"| "dots=ON"| Unavailable module
"gaming.conf"| "dots=ON"| Unavailable module

The main installer currently checks whether selected feature scripts are available and disables unavailable options.

This runtime constraint prevents the missing module from being executed, but it does not make the presets accurate or fully functional.

M2 must set "dots=OFF" in "minimal.conf" and "gaming.conf", preserving all unrelated selections.

2.7 Dry-run behavior

The main installer supports "--dry-run".

The current registered dry-run modules are:

- "nvidia.sh"
- "nvidia_nouveau.sh"

Other modules are skipped by the parent installer when dry-run is active. The installer also creates logging infrastructure, which is an explicitly documented exception to its otherwise read-only behavior.

The existence of a "--dry-run" argument in an individual script is not proof that the script is safe to execute in dry-run mode.

M5 defines the normative dry-run contract. M8 verifies it.

2.8 Current uninstaller limitations

The main uninstaller uses explicit package and configuration-directory allowlists.

Its implemented interface includes:

- "--list"
- "--dry-run"
- "--packages"
- "--directories"
- "--purge"
- "--yes"

The implementation:

- Calculates a package-removal plan before execution.
- Removes selected packages in a pacman transaction.
- Uses configuration-directory backups by default.
- Supports permanent configuration deletion through "--purge".
- Rejects selected symbolic-link targets.
- Verifies resulting package state.

It is not manifest-backed.

The project must not imply that it can reliably attribute every installed package, restore all system configuration, roll back bootloader changes, or reverse every completed installation operation.

The "pacman -Rns" transaction uses pacman's dependency-resolution behavior. This must be distinguished from a separate global orphan-removal operation.

2.9 Bootstrap behavior

"auto-install.sh" is an optional convenience entry point.

It can:

- Validate the environment.
- Install Git when required.
- Clone the repository.
- Update an existing clean checkout.
- Launch the main installer.

It modifies the system when Git installation is necessary and can update repository files.

The primary installation method must remain manual clone-and-review. Bootstrap must be presented as an explicit convenience method.

2.10 Repository and documentation gaps

The inspected repository does not currently contain:

- ".github/workflows/"
- A tracked automated test suite
- "docs/README.md"
- "docs/roadmap.md"
- The complete documentation structure described in the documentation specification
- "src/"
- "static/"

The documentation specification uses "docs/architecture/feature-module-map.md" as the intended architecture document, while the roadmap has also referenced "feature-map.md". The project must select one canonical filename and use it consistently.

The ".gitignore" contains general Node.js and Docusaurus-related exclusions, but no corresponding documentation build configuration or package manifest was found in the inspected tree. A documentation framework must not be assumed from ignore patterns alone.

---

3. Engineering Principles

3.1 Preserve the modular architecture

- Keep the main installer responsible for orchestration.
- Keep feature modules focused on their assigned responsibilities.
- Maintain one shared implementation for common package operations.
- Avoid duplicate package, logging, and privilege-management logic.
- Do not restructure the repository without a documented architectural reason.

3.2 Fail safely

- Validate prerequisites before performing changes.
- Propagate meaningful exit codes.
- Stop dependent operations after critical failures.
- Never report success when required operations fail.
- Preserve the original failure status when cleanup also fails.

3.3 Preserve user state

- Never overwrite user configuration without a defined policy.
- Preserve unknown resources.
- Validate paths and symbolic links before modifying files.
- Use backups where the ownership policy requires them.
- Do not delete resources merely because their names resemble project-managed resources.

3.4 Establish resource ownership

Distinguish between:

- Project-owned files.
- Installer-created files.
- Installer-modified files.
- Existing user-owned files.
- Shared system resources.
- Resources with uncertain ownership.

Unknown ownership must be treated conservatively.

3.5 Keep configuration data-only

- Presets must never be sourced or evaluated.
- Validate every key and value.
- Reject unknown configuration.
- Do not silently enable unavailable features.
- Resolve configuration deterministically.

3.6 Verify before documenting

Documentation must describe verified behavior.

Do not:

- Document planned options as implemented.
- Promise rollback where only partial cleanup exists.
- Claim dry-run safety without dynamic evidence.
- Describe hardware as supported without compatibility evidence.
- Present an unavailable feature as operational.

3.7 Test continuously

- Establish CI early.
- Test failure paths as well as successful execution.
- Use controlled fixtures for shell-level tests.
- Use disposable virtual machines for privileged system tests.
- Keep static inspection separate from dynamic verification.

---

4. Development Milestones

Milestone| Name| Estimate| Current status
M0| Repository baseline and architecture audit| M| In progress
M1| CI bootstrap and baseline validation| M| Not started
M2| Preset baseline remediation| S| Not started
M3| Static shell script audit and remediation| L| Not started
M4| Preset integrity and configuration loading| M| Not started
M5| Installer safety and failure handling| XL| Not started
M6| Hardware, display manager, and service reliability| L| Not started
M7| Installation manifest and safe uninstallation| XL| Not started
M8| Automated testing and dynamic verification| XL| Not started
M9| Documentation and recovery| L| Not started
M10| Release readiness| M| Not started

Effort estimates are relative planning estimates, not delivery commitments.

M0 source inspection has begun, but the milestone is not complete until the evidence register and acceptance criteria are satisfied.

---

M0 — Repository Baseline and Architecture Audit

Objective: Establish a verified understanding of the repository before structural or behavioral changes.

Scope

- Inventory all tracked files.
- Identify every installer entry point.
- Map parent-to-child execution.
- Map every preset option to its module.
- Identify shared functions and callers.
- Review package and external dependencies.
- Inspect all configuration assets.
- Identify missing, duplicated, obsolete, and disconnected resources.
- Compare documentation with implementation.
- Identify security and reliability risks.
- Record repository directories and their ownership.

Deliverables

- Verified repository inventory.
- Installer execution-flow map.
- Feature-to-module mapping.
- Dependency inventory.
- Script inventory.
- Initial engineering findings register.
- Documentation gap inventory.
- Directory disposition register.
- Initial risk register.

The evidence register should be maintained as a version-controlled engineering document, proposed location:

"docs/development/engineering-findings.md"

Acceptance criteria

- Every installer entry point is identified.
- Every preset option has an implementation or an explicit missing-feature record.
- Shared library ownership and API are documented.
- Every tracked shell script is inventoried.
- Every repository directory has a disposition or unresolved status.
- Findings reference the inspected revision.
- Static and dynamic verification are clearly distinguished.
- No architectural changes are made solely on assumptions.

---

M1 — CI Bootstrap and Baseline Validation

Objective: Establish automated validation before large-scale remediation.

M1 depends on the validation scope and repository inventory established by M0. It can proceed alongside M2 and M3.

Scope

Introduce GitHub Actions for:

- Bash syntax validation.
- ShellCheck.
- Documentation linting.
- Whitespace and formatting validation.
- Preset configuration validation.
- Repository hygiene checks.

Validation tools

- "bash -n"
- ShellCheck
- Vale
- "markdownlint-cli2"
- EditorConfig checks
- Relevant configuration validators

The HETFS documentation validation action is not a dependency. Introduce it only after its source, ownership, maintenance responsibility, and validation contract are established.

Requirements

- Use least-privilege workflow permissions.
- Pin third-party actions to reviewed commit SHAs.
- Separate existing baseline findings from newly introduced failures.
- Avoid allowing unrelated legacy defects to block all development.
- Produce actionable validation output.
- Run workflows on pull requests.

Branch protection and required status checks should be enabled after workflows run consistently and their checks are stable.

Acceptance criteria

- CI runs on pull requests.
- Every approved validation command is reproducible locally.
- Workflow permissions follow least privilege.
- Third-party actions are pinned.
- Legacy exceptions are documented.
- New defects are distinguishable from existing findings.
- Required branch checks are enabled only after successful validation.

---

M2 — Preset Baseline Remediation

Objective: Ensure presets do not enable unavailable features.

Scope

- Set "dots=OFF" in "presets/minimal.conf".
- Set "dots=OFF" in "presets/gaming.conf".
- Preserve unrelated feature selections.
- Correct preset comments that claim dotfiles are enabled.
- Record the missing dotfiles module as an outstanding limitation.

Decision

The unavailable dotfiles feature remains disabled.

Do not create a placeholder installer or silently replace the missing feature with another installation method.

A future dotfiles implementation must follow the ownership, backup, restoration, and testing requirements established by M7 and M8.

Acceptance criteria

- All presets reference only available features as enabled.
- Unrelated selections remain unchanged.
- Preset comments match their actual values.
- The missing feature is recorded in the findings register.
- No placeholder implementation is introduced.

---

M3 — Static Shell Script Audit and Remediation

Objective: Complete a repository-wide static audit and assign every finding to an implementation milestone.

3.1 Audit scope

Review every tracked ".sh" file.

The current inventory contains 32 scripts.

Location| Files
Repository root| "install.sh", "auto-install.sh", "uninstall.sh"
"install-scripts/"| "00-base.sh", "01-hypr-pkgs.sh", "02-Final-Check.sh", "Global_functions.sh", "InputGroup.sh"
"install-scripts/"| "ags.sh", "bluetooth.sh", "fonts.sh", "gtk_themes.sh", "hyprland.sh", "nvidia.sh"
"install-scripts/"| "nvidia_nouveau.sh", "pacman.sh", "paru.sh", "pipewire.sh", "quickshell.sh", "rog.sh"
"install-scripts/"| "sddm.sh", "sddm_theme.sh", "thunar.sh", "thunar_default.sh", "xdph.sh", "yay.sh"
"install-scripts/"| "zsh.sh", "zsh_pokemon.sh"
"assets/hyprland-install/scripts/"| "actions.sh", "install-hyprland.sh", "install-hyprland-git.sh", "uninstall.sh"

This is a revision-specific inventory. M3 must regenerate it from tracked repository files.

3.2 Audit dimensions

A. Execution flow and integration

- Validate parent-to-child execution.
- Verify argument forwarding.
- Confirm execution order.
- Verify required module availability.
- Identify disconnected modules.
- Identify duplicated responsibilities.

B. Privilege and security

- Review "sudo" usage.
- Identify privileged file operations.
- Review downloaded resources.
- Validate archive extraction.
- Inspect temporary-file handling.
- Check path validation and symbolic-link handling.
- Identify unintended system-wide side effects.

C. Error handling

- Review "set -e", "set -u", and "pipefail".
- Inspect pipelines and subshells.
- Validate command status propagation.
- Review background processes.
- Inspect cleanup and trap behavior.
- Identify failures that allow dependent operations to continue.

D. Filesystem and configuration

- Identify every created, modified, and deleted path.
- Review backup and restoration behavior.
- Inspect configuration ownership.
- Validate destination paths.
- Identify configuration collisions.
- Review temporary directories and cleanup.

E. Package management

- Review pacman operations.
- Identify package synchronization and upgrade behavior.
- Review AUR helper installation.
- Verify package availability checks.
- Inspect package ownership assumptions.
- Review package removal and cache cleanup.

F. Idempotency and recovery

- Identify repeated-configuration risks.
- Detect duplicate configuration entries.
- Inspect backup collision handling.
- Review recovery behavior.
- Identify operations that are unsafe to repeat.

Dynamic idempotency verification belongs to M8.

G. Dry-run inventory

For every script, record:

- Whether "--dry-run" is accepted.
- Whether help advertises it.
- Whether persistent operations are gated.
- Whether temporary files are created.
- Whether privileged operations are skipped.
- Whether output distinguishes planned operations from completed operations.

This inventory does not establish dry-run correctness.

H. Maintainability

- Review script headers.
- Review help output.
- Identify obsolete references.
- Inspect naming conventions.
- Identify dead code.
- Review function boundaries.
- Record documentation mismatches.

3.3 Priority findings

The initial repository review identifies these areas for the audit:

1. Missing dotfiles implementation and incorrect preset selections.
2. Inconsistent shared-library filenames.
3. Incomplete dry-run coverage.
4. Legacy installer support and isolation.
5. Tracked historical installation logs.
6. Documentation path and filename inconsistencies.
7. Installer and module responsibility boundaries.
8. Backup and cleanup behavior.
9. Hardware-specific system configuration.
10. Configuration assets and external dependencies.

3.4 Legacy script disposition

Every script under "assets/hyprland-install/scripts/" must receive one disposition:

- Supported.
- Retained but isolated.
- Deprecated.
- Scheduled for removal.

The separate legacy workflow must not be presented as part of the main installer unless its integration is verified.

3.5 Directory disposition

Review every tracked directory.

The previous roadmap's references to "src/" and "static/" must be removed unless those directories are introduced later.

The audit must also review:

- "Install-Logs/"
- "assets/"
- "assets/hyprland-install/"
- "docs/"
- "install-scripts/"
- "presets/"

Runtime logs must not be treated as source assets. Add appropriate ignore rules and remove generated logs from version control when confirmed safe.

3.6 Acceptance criteria

- All 32 baseline scripts receive a static review result.
- Every finding has severity and milestone assignment.
- Shared-library references are consistent.
- Every legacy script has a disposition.
- Every directory has a recorded disposition.
- Dry-run capability is inventoried.
- The current uninstaller's behavior is documented.
- No dynamic verification is claimed without test evidence.

---

M4 — Preset Integrity and Configuration Loading

Objective: Establish deterministic and secure preset loading.

Scope

- Define the complete preset schema.
- Validate every supported key.
- Validate "ON" and "OFF" values.
- Reject malformed entries.
- Reject duplicate keys.
- Reject unknown keys.
- Reject unsupported feature selections.
- Define configuration precedence.
- Improve error reporting.

Requirements

- Presets remain data-only.
- Never source or evaluate preset files.
- Apply configuration only after complete validation.
- Do not silently override explicit user selections.
- Missing values have documented defaults.
- Unavailable features cannot remain enabled.
- Configuration errors must be detected before installation changes begin.

Acceptance criteria

- All supported presets pass schema validation.
- Invalid presets fail safely.
- Unknown and duplicate keys are rejected.
- Configuration resolution is deterministic.
- Feature dependencies are validated.
- Automated tests cover parsing and validation.

---

M5 — Installer Safety and Failure Handling

Objective: Establish consistent safety behavior across installation operations.

A. Preflight

- Validate the operating system.
- Validate required commands.
- Validate module dependencies.
- Validate package availability.
- Check disk space where required.
- Validate paths and configuration.
- Request privileges only when required.
- Review the current early sudo authentication and keepalive behavior.

B. Package management

- Keep official repository operations separate from AUR operations.
- Avoid standalone "pacman -Sy".
- Never perform an automatic full system upgrade.
- Handle package manager failures explicitly.
- Verify package state after successful installation.
- Preserve the user's control over system-wide maintenance.

C. Logging

- Define log ownership.
- Validate log-directory permissions.
- Protect session logs.
- Prevent symbolic-link log targets.
- Improve rotation and cleanup.
- Ensure logging failures do not conceal installation failures.
- Keep runtime logs out of version control.

D. Backup and restoration

Establish reusable backup primitives.

Requirements:

- Validate source and destination.
- Prevent accidental overwrite.
- Use collision-resistant naming.
- Preserve required file metadata.
- Record backup information where needed.
- Validate restoration targets.
- Preserve the original failure status if cleanup fails.

M5 establishes reusable backup mechanisms. M7 extends them with manifest references and integrity verification.

E. Failure handling

- Stop dependent operations after critical failures.
- Preserve meaningful exit codes.
- Report partial completion accurately.
- Provide useful recovery guidance.
- Avoid claiming rollback unless rollback is implemented and verified.

F. Normative dry-run contract

A dry-run must preview planned operations without performing persistent installation effects.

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

The main installer's existing logging infrastructure is a documented exception. The scope of that exception must remain limited.

Dry-run output must identify planned operations and must not report them as completed installations.

M3 inventories current support. M5 defines the contract. M8 verifies compliance.

G. CLI consistency

Verify and document the actual CLI behavior.

The current main installer exposes:

- "--preset"
- "--aur-helper"
- "--dry-run"
- "--yes"
- "--non-interactive"
- "--ignore-updates"
- "--help"

Do not document unimplemented options such as "--verbose".

Keep bootstrap, installer, module, and uninstaller options distinct.

H. Installation trust model

The recommended workflow must be:

1. Clone the repository.
2. Review the source and installation scripts.
3. Check out the intended revision.
4. Run "install.sh" explicitly.

Bootstrap remains optional.

Documentation must explain that bootstrap can install Git and update an existing clean checkout. It must not present remote script execution as the default installation method.

Acceptance criteria

- Preflight runs before system changes.
- Privilege requirements are documented and tested.
- Package operations follow the update policy.
- Backup and restoration behavior is tested.
- Dry-run follows the normative contract.
- CLI documentation matches implementation.
- Existing user configuration is preserved.
- Manual clone-and-review is the primary installation method.
- Failure messages support diagnosis and recovery.

---

M6 — Hardware, Display Manager, and Service Reliability

Objective: Improve hardware detection, driver configuration, display-manager handling, and service management.

6.1 NVIDIA

Review:

- GPU generation detection.
- Unsupported and unknown hardware.
- Package availability.
- Installed kernel coverage.
- Kernel module build capability.
- Module loading.
- Initramfs integration.
- Bootloader detection.
- Recovery after failed configuration.

Keep these concepts separate:

- Hardware compatibility.
- Package availability.
- Module build success.
- Module loading.
- Successful graphical session startup.

A successful package installation does not prove the driver works after reboot.

6.2 Nouveau

Review:

- Existing blacklist configuration.
- NVIDIA module availability.
- Installed kernel coverage.
- Initramfs tooling.
- Backup and restoration.
- Recovery after failed changes.

Never blacklist Nouveau without verifying that the replacement driver is available for the applicable kernels.

6.3 SDDM

Review:

- Installed display managers.
- Active services.
- Enabled but inactive services.
- "display-manager.service" alias resolution.
- Existing configuration.
- Service enablement and verification.
- Recovery after failed configuration.

The current parent installer already checks several known services for enabled and active states. M6 must test this behavior and extend it only where evidence demonstrates a gap.

6.4 Services

Review:

- Bluetooth.
- PipeWire.
- SDDM.
- Other system services managed by optional modules.
- User-level services and sockets.

Service changes must be explicit and reversible wherever the project owns the relevant configuration.

6.5 Zsh and desktop startup

Preserve:

"SET_DEFAULT_SHELL=false"

Installing Zsh must not change the user's login shell without explicit opt-in.

Review the integration between:

- "zsh.sh"
- "zsh_pokemon.sh"
- "assets/.zshrc"
- Fastfetch configuration assets
- External Pokémon colorscript dependencies

The Pokémon and compact Fastfetch startup paths must not conflict or leave the shell configuration partially modified.

Acceptance criteria

- Hardware detection handles unsupported devices safely.
- Driver installation and operational verification remain separate.
- Nouveau configuration has a tested recovery path.
- Display-manager conflicts are detected before conflicting changes.
- Service operations are idempotent.
- Login shell changes remain opt-in.
- Hardware and service modules pass assigned tests.

---

M7 — Installation Manifest and Safe Uninstallation

Objective: Establish reliable resource ownership and safer uninstallation through verifiable installation records.

7.1 Manifest location

Proposed location:

"/var/lib/hetfs-arch-hyprland/"

The final layout and permissions must be established before implementation.

7.2 Manifest contents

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

The manifest must distinguish intended operations from verified completed operations.

7.3 Transaction lifecycle

Support:

- Started.
- In progress.
- Completed.
- Failed.
- Interrupted.

Writes must be validated and atomic where supported.

Interrupted transactions must not be treated as completed installations.

7.4 Ownership policy

Distinguish:

- Installer-created resources.
- Installer-modified resources.
- Pre-existing resources.
- Shared resources.
- Resources with uncertain ownership.

Do not infer package ownership solely from before-and-after package lists.

Record transaction evidence and package installation reasons where available.

Preserve resources whose ownership cannot be established.

7.5 Uninstaller migration

Migrate from the current allowlist-only model to manifest-aware behavior.

Requirements:

- Preserve existing CLI functionality where appropriate.
- Validate manifest schema and integrity.
- Preview removal operations.
- Preserve unrelated resources.
- Back up managed user configuration.
- Avoid a global orphan-removal operation.
- Handle missing or invalid manifests conservatively.
- Report resources with uncertain ownership.
- Require explicit confirmation for destructive operations.
- Handle incomplete transaction records safely.

7.6 Backup integrity

Define:

- Backup location.
- Naming.
- Permissions.
- Checksums.
- Restoration validation.
- Collision handling.
- Interrupted backup recovery.

Acceptance criteria

- Manifest schema is versioned.
- Writes are atomic where supported.
- Transaction states are recorded.
- Intended, attempted, and verified operations are distinguishable.
- Package ownership uses explicit evidence.
- Unknown resources are preserved.
- Invalid manifests fail safely.
- Backup and restoration tests pass.
- Existing uninstaller behavior has a documented migration path.

---

M8 — Automated Testing and Dynamic Verification

Objective: Establish automated tests for configuration, installation logic, idempotency, dry-run behavior, and recovery.

A. Static validation

Integrate:

- ShellCheck.
- Bash syntax checks.
- Formatting checks.
- Documentation linting.
- Preset validation.
- Repository hygiene checks.

B. Unit testing

Test:

- Preset parsing.
- Configuration validation.
- Shared functions.
- Argument parsing.
- Manifest validation.
- Path validation.
- Backup naming.
- Collision handling.

Select the shell test framework during implementation planning. The selected framework must support isolated command and filesystem fixtures.

C. Dynamic shell audit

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

D. Dry-run verification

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

E. Integration testing

Test:

- Installer execution flow.
- Preset selection.
- Feature dependencies.
- Package wrappers.
- Service wrappers.
- Manifest lifecycle.
- Uninstaller preview.
- Recovery paths.

F. System testing

Use disposable virtual machines or equivalent isolated environments for operations affecting:

- Packages.
- Services.
- Kernel modules.
- Initramfs.
- Display managers.
- System-wide configuration.

G. CI expansion

- Run fast tests on pull requests.
- Separate unit, integration, and system tests.
- Keep privileged system tests out of ordinary untrusted pull-request execution.
- Use least-privilege permissions.
- Pin third-party actions.
- Publish actionable diagnostics.

H. Dotfiles feature gate

Dotfiles may be reconsidered only after:

- M7 defines resource ownership.
- M8 establishes test coverage.
- Backup and restoration policies are implemented.
- The feature can be tested without overwriting unrelated user configuration.

Until then, "dots=OFF" remains mandatory.

Acceptance criteria

- Critical shared functions have test coverage.
- Preset validation is automated.
- Manifest behavior is tested.
- Dynamic audit findings have verification results.
- Dry-run claims have test evidence.
- Critical failure paths are covered.
- System tests use isolated environments.
- CI results are reproducible.

---

M9 — Documentation and Recovery

Objective: Deliver documentation that accurately describes verified implementation behavior.

Documentation must follow "docs/architecture/documents.md".

Phase 1 — Documentation foundation

Create and maintain:

- "docs/README.md"
- "docs/roadmap.md"
- "docs/architecture/overview.md"
- "docs/architecture/installer-flow.md"
- "docs/architecture/feature-module-map.md"

Use "feature-module-map.md" as the canonical feature mapping filename unless a later approved decision changes it.

Roadmap migration

Migrate the canonical roadmap from:

"docs/architecture/roadmap.md"

to:

"docs/roadmap.md"

Requirements:

- Update all internal references.
- Update documentation navigation.
- Update the documentation specification.
- Preserve one canonical roadmap.
- Remove the old roadmap after reference migration is verified.
- Update roadmap metadata.

Phase 2 — User documentation

Create:

- Installation instructions.
- Requirements.
- First-run guidance.
- Preset documentation.
- Feature documentation.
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

Recovery procedures must be based on verified implementation behavior.

In particular:

- NVIDIA recovery must account for the installed driver and kernel configuration.
- Nouveau recovery must restore project-managed configuration and regenerate initramfs.
- SDDM recovery must account for existing display-manager state.
- Package recovery must avoid partial upgrades.
- Backup restoration must validate the target and backup contents.
- Recovery documentation must distinguish project-owned resources from unrelated system resources.

Acceptance criteria

- Every document has a distinct responsibility.
- Internal links resolve.
- Documentation reflects actual implementation.
- Recovery procedures are tested or explicitly marked unverified.
- CLI documentation matches the implementation.
- Documentation checks pass.

---

M10 — Release Readiness

Objective: Establish a stable, documented, and verifiable release.

Scope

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

Release requirements

- No unresolved critical findings.
- No unresolved high-severity findings without an explicit approved release decision.
- All supported presets pass validation.
- All retained scripts have a completed audit.
- CI passes.
- Documentation is current.
- Known limitations are disclosed.
- Installation and uninstallation are verified.
- Release artifacts are traceable to their source revision.

Acceptance criteria

A release is ready only when implementation, tests, documentation, and known limitations agree.

---

5. Dependency and Execution Order

Milestone| Dependency| Execution relationship
M0| Starting point| Establishes repository scope and evidence
M1| M0 validation scope| Can proceed alongside M2 and M3
M2| M0 feature mapping| Can proceed independently of M1 and M3
M3| M0 inventory| Can proceed alongside M1 and M2
M4| M2 and relevant M3 findings| Follows preset baseline remediation
M5| M3 findings and M4 contracts| Establishes safety and dry-run contracts
M6| M3 findings and M5 safety primitives| Depends on safety foundations
M7| M5 ownership and backup foundations| Depends on resource-management design
M8| M1 CI and M4–M7 implementation| Grows throughout development
M9| Verified implementation and test results| Can begin earlier; final claims depend on M8
M10| All required milestones| Final release verification

Parallel work

- CI bootstrap can begin after M0 defines the validation scope.
- Preset remediation can proceed independently.
- Static shell audit can proceed while CI is established.
- Manifest design can begin during M5.
- Test fixtures can be introduced alongside implementation.
- Documentation structure can be prepared before all implementation work is complete.

Required sequencing constraints

- M3 must not claim dynamic verification.
- M5 defines the normative dry-run contract.
- M8 verifies dry-run compliance.
- M7 must not replace the current uninstaller before its behavior is documented.
- Dotfiles remain disabled until ownership and testing requirements are met.
- M9 must not document unverified behavior as implemented.
- M10 cannot be completed while release-blocking findings remain.

---

6. Cross-Cutting Requirements

6.1 Security

- Validate external input.
- Avoid unsafe command construction.
- Validate downloaded resources.
- Avoid executing untrusted content without an explicit trust model.
- Use minimum required privileges.
- Protect logs and configuration.
- Follow the manual clone-and-review installation policy.

6.2 Reliability

- Validate prerequisites.
- Keep operations idempotent where possible.
- Preserve sufficient state to diagnose failures.
- Report partial completion accurately.
- Handle cleanup failures without concealing original errors.

6.3 Maintainability

- Follow established naming conventions.
- Avoid duplicate shared functionality.
- Keep modules focused.
- Use clear function boundaries.
- Document non-obvious behavior.

6.4 Compatibility

- Support the declared Arch Linux environment.
- Detect unsupported conditions.
- Avoid assuming every system uses the same kernel, bootloader, display manager, or initramfs tooling.
- Document hardware and software limitations.

6.5 User control

- Do not silently change the login shell.
- Do not silently enable unavailable features.
- Do not overwrite unrelated configuration.
- Do not remove resources with uncertain ownership.
- Make destructive operations explicit.

6.6 Evidence and traceability

- Record the repository revision for baseline findings.
- Link findings to affected files and milestones.
- Record test commands and results.
- Distinguish source inspection from dynamic verification.
- Keep implementation claims traceable to evidence.

---

7. Initial Risk Register

Risk| Impact| Mitigation
Missing dotfiles module| Presets advertise unavailable functionality| Disable dotfiles in M2
Shared-library path inconsistency| Modules fail before performing their work| Standardize the library path in M3
Incomplete dry-run support| Unexpected side effects may occur| Define M5 contract and verify in M8
Unsafe shell operations| System damage or data loss| Static audit and dynamic testing
Missing CI| Defects can reach release| Establish M1
Legacy installer ambiguity| Duplicate or uncontrolled installation paths| M3 disposition decisions
Tracked runtime logs| Repository pollution and potential disclosure| Repository hygiene remediation
Incorrect package ownership| Uninstaller removes unrelated packages| Manifest evidence in M7
Driver incompatibility| Failed graphical environment| Hardware checks and recovery in M6
Display-manager conflict| Broken graphical login| Test current detection and recovery
Incomplete backups| Loss of user configuration| M5 primitives and M7 integrity checks
Interrupted installation| Inconsistent system state| Manifest transaction lifecycle
Documentation drift| Unsafe or unsuccessful user operations| M0 evidence and M9 documentation
Unprotected main branch| Unvalidated changes can merge| Enable branch protection after CI stabilizes

---

8. Explicit Non-Goals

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
- Enabling dotfiles before ownership and testing requirements are satisfied.

---

9. Initial Implementation Sequence

PR| Scope| Milestone
PR 1| Verify repository baseline and publish engineering findings register| M0
PR 2| Introduce CI bootstrap and static validation| M1
PR 3| Disable unavailable dotfiles selections| M2
PR 4| Audit all tracked shell scripts and repository directories| M3
PR 5| Resolve shared-library naming and integration inconsistencies| M3
PR 6| Document current uninstaller behavior and legacy script disposition| M3
PR 7| Implement preset schema validation and deterministic loading| M4
PR 8| Improve installer preflight, logging, backup, and failure handling| M5
PR 9| Standardize and verify dry-run behavior| M5 and M8
PR 10| Improve driver, display-manager, and service reliability| M6
PR 11| Design and implement manifest-backed resource tracking| M7
PR 12| Migrate uninstaller to conservative manifest-aware behavior| M7
PR 13| Complete unit, integration, and system verification| M8
PR 14| Complete documentation and recovery guidance| M9
PR 15| Perform release-readiness review| M10

A pull request may address multiple findings only when the changes share a clear responsibility and can be independently reviewed and tested.

---

10. Definition of Done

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
- High-severity findings require resolution or an explicit approved release decision.
- Informational findings do not block release.
- All advertised safety and dry-run guarantees must have supporting verification evidence.
- All release artifacts must be traceable to the source revision.

A merged pull request alone does not establish milestone completion.

---

11. Final Engineering Principle

HETFS Arch-Hyprland must install only the configuration selected by the user, preserve existing system and user resources, and avoid modifying or removing resources without sufficient evidence of ownership.

Predictable installation. Explicit ownership. Verified changes. Safe recovery. Enforced by CI.
