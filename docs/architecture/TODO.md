HETFS Arch-Hyprland — Engineering TODO

Repository: ""hetfs/Arch-hyprland"" (https://github.com/hetfs/Arch-hyprland)
Document: "docs/architecture/TODO.md"
Status: Active engineering backlog
Version: 2.0
Last reviewed: 2026-12-20

---

1. Purpose

This document tracks the engineering work required to bring HETFS Arch-Hyprland to production stability.

It is the actionable implementation backlog for repository reliability, installer safety, configuration ownership, hardware support, automated testing, documentation, and release readiness.

The TODO complements the engineering roadmap. It does not replace the repository's architecture documentation, implementation specifications, or release criteria.

1.1 Completion policy

A task must not be marked complete merely because:

- Its implementation has been started.
- A replacement script has been written.
- A file has been reviewed.
- A command has been suggested.
- A test has been authored but not executed.

Completion requires evidence appropriate to the task.

Use the following distinctions:

Status| Meaning
Not started| No implementation or investigation has begun.
Under review| Existing implementation or design is being examined.
Implemented| Changes have been made but verification is incomplete.
Verified| Required checks have passed and evidence is available.
Blocked| Work cannot proceed because of an identified dependency.
Deferred| Work is intentionally postponed with a recorded reason.

Only Verified tasks count as completed engineering work.

---

2. Architecture and ownership boundaries

The repository must maintain clear ownership boundaries between system installation and external configuration repositories.

2.1 Repository responsibilities

Repository| Responsibility
"hetfs/Arch-hyprland"| Arch Linux installation, system packages, hardware integration, services, dependencies, installer orchestration, and deployment integration.
"hetfs/archdotfiles"| Arch-specific user dotfiles, configuration assets, templates, and chezmoi management.
"hetfs/shell-config"| Shell configuration for Bash, Zsh, Fish, and related shell tooling.
"hetfs/nvim-config"| Neovim configuration.
"hetfs/wezterm-config"| WezTerm configuration.

2.2 Ownership requirements

- [x] Establish "archdotfiles" as the source of truth for user-level Arch dotfiles.
- [x] Establish Arch-Hyprland as the system installation and integration layer.
- [x] Establish "shell-config" as the owner of shell configuration.
- [x] Establish "nvim-config" as the owner of Neovim configuration.
- [x] Establish "wezterm-config" as the owner of WezTerm configuration.
- [ ] Audit every installer module for ownership violations.
- [ ] Identify duplicated configuration assets.
- [ ] Remove obsolete deployment paths only after confirming they are no longer required.
- [ ] Ensure installation modules do not overwrite externally managed user configuration.
- [ ] Document the ownership contract for future contributors.

2.3 Configuration ownership rules

- Arch-Hyprland must not become another source of truth for user dotfiles.
- External configuration repositories must be consumed through their documented deployment mechanisms.
- Installer modules may install required packages and dependencies.
- Installer modules must not silently replace user-owned configuration.
- Existing configuration assets must not be deleted merely because their ownership has changed.
- Legacy assets must be reviewed and assigned a documented disposition before removal.

---

3. Priority overview

The following priorities determine the recommended engineering order.

Priority| Workstream| Objective
P0| Repository baseline| Establish a reliable, inspectable baseline.
P1| Shared-library consistency| Eliminate stale imports and inconsistent helper usage.
P1| Regression tests| Align tests with the current installer architecture.
P1| Preset integrity| Verify all presets against the actual option registry.
P1| Installer safety| Verify dry-run, failure handling, and user-data protection.
P1| Dotfiles integration| Verify external configuration deployment and ownership boundaries.
P2| CI foundation| Automate syntax, lint, and regression checks.
P2| Hardware and service reliability| Verify hardware-specific installation paths.
P2| Installation manifest| Design reliable installation-state tracking and removal.
P2| Automated testing| Expand isolated tests for critical installer behavior.
P2| Documentation| Align documentation with verified implementation.
P3| Release readiness| Establish release gates and production acceptance criteria.

---

4. M0 — Repository baseline

Objective: Establish the current repository state and identify implementation gaps before making further changes.

Tasks

- [ ] Record the current "main" commit SHA.
- [ ] Record the baseline date.
- [ ] Review the complete repository tree.
- [ ] Inventory all installer entry points.
- [ ] Inventory all installation modules.
- [ ] Inventory all presets.
- [ ] Inventory configuration assets.
- [ ] Inventory tests and test fixtures.
- [ ] Inventory documentation.
- [ ] Identify generated files accidentally tracked by Git.
- [ ] Identify obsolete scripts and duplicate implementations.
- [ ] Identify stale documentation references.
- [ ] Create an engineering findings register.

Required findings

The findings register must include:

- File or component.
- Observed problem.
- Engineering impact.
- Recommended correction.
- Priority.
- Verification method.
- Current status.

Acceptance criteria

- [ ] The baseline references an actual repository commit.
- [ ] Every installer module is accounted for.
- [ ] Every preset is accounted for.
- [ ] Known architectural inconsistencies are documented.
- [ ] Existing functionality is distinguished from proposed functionality.

---

5. M1 — CI foundation

Objective: Establish automated repository validation.

Tasks

- [ ] Create a GitHub Actions workflow.
- [ ] Run Bash syntax checks on tracked shell scripts.
- [ ] Integrate ShellCheck.
- [ ] Run preset validation tests.
- [ ] Run installer regression tests.
- [ ] Validate executable permissions where required.
- [ ] Check for stale shared-library references.
- [ ] Check for references to removed or renamed scripts.
- [ ] Validate workflow behavior on pull requests.
- [ ] Validate workflow behavior on pushes to the primary branch.

CI requirements

- CI must not execute the installer against the runner's host system.
- Tests must use isolated fixtures or controlled mocks.
- Tests must not install system packages.
- Tests must not modify the runner's user configuration.
- CI failures must identify the affected file or test.
- Optional dependencies must not cause unrelated tests to fail.

Acceptance criteria

- [ ] Workflow executes successfully on GitHub Actions.
- [ ] Syntax errors fail CI.
- [ ] ShellCheck errors fail CI according to the agreed policy.
- [ ] Regression failures fail CI.
- [ ] CI does not perform real system installation.
- [ ] CI results are available on pull requests.

---

6. M2 — Preset integrity

Objective: Ensure preset files accurately represent supported installer options.

Tasks

- [ ] Audit "default.conf".
- [ ] Audit "minimal.conf".
- [ ] Audit "gaming.conf".
- [ ] Compare preset keys against "OPTION_KEYS".
- [ ] Verify every preset assignment uses an approved option.
- [ ] Verify Boolean values are valid.
- [ ] Reject duplicate keys.
- [ ] Reject malformed assignments.
- [ ] Reject unsupported keys.
- [ ] Verify preset loading is atomic.
- [ ] Verify invalid presets do not partially modify installer state.
- [ ] Verify preset path validation prevents traversal.
- [ ] Verify only approved preset files can be loaded.
- [ ] Verify all presets work with the current option registry.

Dotfiles preset requirements

The optional "dots" feature is registered in the installer.

- [ ] Verify "dots" is accepted by preset validation.
- [ ] Verify "dots" is available through the option registry.
- [ ] Verify presets explicitly select the intended dotfiles behavior.
- [ ] Verify the default preset does not enable dotfiles unexpectedly.
- [ ] Verify the minimal preset does not enable dotfiles unless intentionally specified.
- [ ] Verify the gaming preset reflects its documented behavior.
- [ ] Ensure documentation describes the actual preset values.

Acceptance criteria

- [ ] All approved presets load successfully.
- [ ] Invalid presets are rejected.
- [ ] Unknown options are rejected.
- [ ] Duplicate assignments are rejected.
- [ ] Invalid input does not partially update installer state.
- [ ] Preset tests agree with the current option registry.

---

7. M3 — Static shell audit

Objective: Standardize shell scripts and eliminate implementation inconsistencies.

7.1 Shared-library consistency

The canonical shared library is:

"install-scripts/Global_functions.sh"

Tasks:

- [ ] Audit every script that imports shared functions.
- [ ] Replace stale references to nonexistent "00-functions.sh".
- [ ] Verify "yay.sh" imports the canonical shared library.
- [ ] Verify "zsh.sh" imports the canonical shared library.
- [ ] Verify "zsh_pokemon.sh" imports the canonical shared library.
- [ ] Search the entire repository for stale library references.
- [ ] Standardize import-path resolution.
- [ ] Ensure modules resolve shared files relative to their own location.
- [ ] Preserve the existing public helper API.
- [ ] Remove duplicate helper implementations where appropriate.
- [ ] Standardize error handling and return codes.
- [ ] Review ShellCheck suppressions and directives.

7.2 Installer entry points

Review:

- [ ] "install.sh"
- [ ] "auto-install.sh"
- [ ] "uninstall.sh"
- [ ] "install-scripts/Global_functions.sh"

Verify:

- [ ] Bash version requirements are documented and enforced.
- [ ] Shell options are intentional.
- [ ] Global variables have clear ownership.
- [ ] Functions return meaningful status codes.
- [ ] Errors are actionable.
- [ ] Cleanup handlers are reliable.
- [ ] Temporary files are removed safely.
- [ ] Paths are quoted correctly.
- [ ] Privileged operations are explicit.
- [ ] Scripts do not assume an interactive shell unless required.
- [ ] Source-safe behavior is preserved where intended.

7.3 Installation modules

- [ ] Audit all scripts in "install-scripts/".
- [ ] Verify module imports.
- [ ] Verify package names.
- [ ] Verify package-manager usage.
- [ ] Verify AUR helper usage.
- [ ] Verify dependencies.
- [ ] Verify idempotency.
- [ ] Verify failure propagation.
- [ ] Verify user configuration ownership.
- [ ] Verify logging consistency.
- [ ] Verify no module silently ignores critical failures.

Acceptance criteria

- [ ] No stale shared-library references remain.
- [ ] All imports resolve correctly.
- [ ] Shell scripts pass syntax validation.
- [ ] ShellCheck findings are resolved or explicitly justified.
- [ ] Shared helper behavior remains compatible with existing callers.
- [ ] Module failures are reported accurately.

---

8. M4 — Preset and module integrity

Objective: Ensure the installer registry, preset definitions, and module implementations remain consistent.

Tasks

- [ ] Audit "OPTION_KEYS".
- [ ] Audit "OPTION_SCRIPTS".
- [ ] Audit "OPTION_LABEL".
- [ ] Verify every registered module exists.
- [ ] Verify every module has a documented responsibility.
- [ ] Verify every module's dependencies are declared or validated.
- [ ] Verify module execution order.
- [ ] Verify option conflicts.
- [ ] Verify optional module behavior.
- [ ] Verify unavailable modules are handled explicitly.
- [ ] Verify no unregistered module can be executed through preset input.
- [ ] Verify preset values map to registered options.
- [ ] Verify module selection cannot bypass validation.

Dotfiles integration

- [ ] Verify "dots" maps to "dotfiles-main.sh".
- [ ] Verify the module is optional.
- [ ] Verify it is disabled by default.
- [ ] Verify it is excluded from unsupported dry-run execution.
- [ ] Verify its label accurately describes the deployment behavior.
- [ ] Verify module failures propagate to the installer result.
- [ ] Verify Fastfetch fallback behavior respects dotfiles ownership.

Acceptance criteria

- [ ] Registry and module files are consistent.
- [ ] All presets use supported options.
- [ ] Dependencies and conflicts are enforced.
- [ ] Optional modules cannot bypass validation.
- [ ] Dotfiles behavior is consistent with the documented architecture.

---

9. M5 — Installer safety and reliability

Objective: Prevent unintended system changes and protect existing user configuration.

9.1 Dry-run safety

- [ ] Audit the current dry-run implementation.
- [ ] Verify which modules genuinely support dry-run.
- [ ] Verify the dry-run allowlist contains only modules with implemented dry-run behavior.
- [ ] Verify unsupported modules are not executed in dry-run mode.
- [ ] Verify dry-run does not install packages.
- [ ] Verify dry-run does not modify system configuration.
- [ ] Verify dry-run does not modify user configuration.
- [ ] Verify dry-run does not initialize external repositories.
- [ ] Verify dry-run output identifies planned operations.
- [ ] Verify dry-run exit codes are meaningful.

Dry-run must not be treated as a generic wrapper around real installation commands. Each supported module must explicitly implement and validate its dry-run behavior.

9.2 Installation reliability

- [ ] Review package installation error handling.
- [ ] Review AUR helper availability checks.
- [ ] Review network failure handling.
- [ ] Review interrupted installation behavior.
- [ ] Review temporary-file cleanup.
- [ ] Review privilege escalation.
- [ ] Review command availability checks.
- [ ] Review retry behavior where appropriate.
- [ ] Review idempotency.
- [ ] Verify installation logs contain useful failure context.
- [ ] Verify critical failures are not reported as successful installations.

9.3 User configuration protection

- [ ] Identify every module that writes to "$HOME".
- [ ] Identify every module that writes to "/etc".
- [ ] Identify every module that changes shell configuration.
- [ ] Identify every module that changes default applications.
- [ ] Identify every module that changes the default shell.
- [ ] Verify existing files are not silently overwritten.
- [ ] Verify symlinks are handled safely.
- [ ] Verify ownership and permissions are preserved where required.
- [ ] Verify destructive operations require explicit intent.
- [ ] Verify configuration removal has an appropriate recovery strategy.

Acceptance criteria

- [ ] Dry-run behavior is explicit and verified per module.
- [ ] Unsupported modules cannot execute during dry-run.
- [ ] Critical failures propagate.
- [ ] Existing user configuration is protected.
- [ ] Installation behavior is repeatable.
- [ ] Cleanup is reliable after success and failure.

---

10. M6 — Dotfiles integration

Objective: Make Arch-Hyprland a safe integration layer for the canonical external dotfiles repository.

10.1 Ownership and deployment

- [x] Establish "hetfs/archdotfiles" as the canonical Arch dotfiles repository.
- [x] Register the optional "dots" installer feature.
- [x] Implement the dotfiles integration module.
- [x] Use chezmoi as the deployment mechanism.
- [x] Verify the expected Git origin.
- [x] Display proposed changes with "chezmoi diff".
- [x] Avoid automatic "chezmoi apply".

10.2 Remaining verification

- [ ] Verify fresh chezmoi initialization.
- [ ] Verify reuse of an existing valid source repository.
- [ ] Verify rejection of an unexpected Git origin.
- [ ] Verify rejection of an invalid source directory.
- [ ] Verify symlink and path handling.
- [ ] Verify behavior when Git is unavailable.
- [ ] Verify behavior when chezmoi is unavailable.
- [ ] Verify package installation failure handling.
- [ ] Verify network failure handling.
- [ ] Verify interrupted initialization behavior.
- [ ] Verify diff failures propagate.
- [ ] Verify the module never runs "chezmoi apply" automatically.
- [ ] Verify the module never replaces an existing conflicting source.
- [ ] Verify dry-run does not initialize or modify the source repository.
- [ ] Verify failure does not trigger bundled configuration fallback.

10.3 Deployment workflow documentation

Document the intended user-controlled workflow:

1. Enable the optional "dots" feature.
2. Allow the installer to verify required dependencies.
3. Initialize or reuse the approved "archdotfiles" source.
4. Verify the source repository and origin.
5. Inspect proposed changes with "chezmoi diff".
6. Review the changes.
7. Apply configuration explicitly using chezmoi.
8. Verify the deployed configuration.
9. Update the source through the documented Git workflow.

The installer must not silently apply changes.

For updates, document the controlled sequence:

chezmoi doctor
chezmoi source-path
chezmoi git -- pull
chezmoi diff
chezmoi apply

Users must review the proposed changes before applying them.

10.4 Configuration fallback

- [x] Establish the ownership rule for Fastfetch fallback configuration.
- [ ] Verify fallback deployment when "dots" is disabled.
- [ ] Verify fallback does not overwrite existing Fastfetch configuration.
- [ ] Verify external deployment owns Fastfetch when "dots" is enabled.
- [ ] Verify external deployment failure does not trigger fallback deployment.
- [ ] Verify unrelated bundled assets are not treated as external dotfiles.

Acceptance criteria

- [ ] Dotfiles deployment remains optional.
- [ ] "archdotfiles" remains the sole source of truth for its configuration.
- [ ] Existing user configuration is not silently overwritten.
- [ ] External source validation is reliable.
- [ ] No automatic apply occurs.
- [ ] Deployment failures are reported accurately.
- [ ] Fallback behavior respects ownership boundaries.

---

11. M7 — Hardware and service reliability

Objective: Verify hardware-specific installation and system service configuration.

11.1 NVIDIA and Nouveau

- [ ] Review NVIDIA hardware detection.
- [ ] Review NVIDIA package selection.
- [ ] Review kernel and driver compatibility.
- [ ] Review NVIDIA and Nouveau conflict handling.
- [ ] Verify Nouveau disablement behavior.
- [ ] Verify NVIDIA installation failure handling.
- [ ] Verify supported hardware combinations.
- [ ] Document recovery procedures.
- [ ] Test on supported NVIDIA hardware.

11.2 SDDM

- [ ] Review SDDM installation.
- [ ] Review SDDM service activation.
- [ ] Review display-manager conflict handling.
- [ ] Review Catppuccin SDDM theme installation.
- [ ] Verify theme asset ownership.
- [ ] Verify theme configuration paths.
- [ ] Verify missing asset handling.
- [ ] Verify rollback or recovery guidance.
- [ ] Test graphical login on a supported system.

11.3 ASUS ROG

- [ ] Review ASUS hardware detection.
- [ ] Review "asusctl" installation.
- [ ] Review ROG Control Center installation.
- [ ] Review required services.
- [ ] Review package availability.
- [ ] Verify unsupported hardware is handled safely.
- [ ] Verify optional installation failures are reported.
- [ ] Test on supported ASUS ROG hardware.

11.4 System services

- [ ] Audit every service enabled by installer modules.
- [ ] Verify service package dependencies.
- [ ] Verify service availability before activation.
- [ ] Verify service enablement and startup behavior.
- [ ] Avoid enabling services that are not required.
- [ ] Document why each service is enabled.
- [ ] Verify failure handling.
- [ ] Verify service state after installation.

11.5 Terminal and desktop integration

The active terminal direction is WezTerm.

- [ ] Audit terminal references across installer scripts.
- [ ] Remove unintended Kitty assumptions from active configuration.
- [ ] Review XFCE terminal helper configuration.
- [ ] Verify WezTerm integration is consistent with the external configuration architecture.
- [ ] Verify no duplicate WezTerm configuration is maintained in Arch-Hyprland.
- [ ] Review desktop application defaults.
- [ ] Review file-manager integration.
- [ ] Review GTK and desktop environment configuration ownership.

Legacy assets must be reviewed before removal. Their presence alone does not justify deletion.

Acceptance criteria

- [ ] Hardware detection is reliable.
- [ ] Unsupported hardware is handled safely.
- [ ] Driver conflicts are prevented.
- [ ] Services are enabled only when appropriate.
- [ ] Graphical login works on supported systems.
- [ ] WezTerm is the documented active terminal direction.

---

12. M8 — Installation manifest and uninstaller

Objective: Establish reliable installation-state tracking and safe removal.

12.1 Installation manifest

- [ ] Define the manifest purpose.
- [ ] Define the manifest schema.
- [ ] Define the manifest location.
- [ ] Define schema versioning.
- [ ] Record installer version.
- [ ] Record installation timestamp.
- [ ] Record selected preset.
- [ ] Record selected modules.
- [ ] Record packages installed by the installer.
- [ ] Record managed system configuration.
- [ ] Record deployment metadata where appropriate.
- [ ] Define manifest update behavior.
- [ ] Define manifest validation.
- [ ] Define behavior when the manifest is missing or corrupted.

12.2 Uninstaller

- [ ] Audit "uninstall.sh".
- [ ] Verify package removal allowlists.
- [ ] Verify configuration removal allowlists.
- [ ] Verify user-owned files are protected.
- [ ] Verify external dotfiles are not removed.
- [ ] Verify shared dependencies are not removed indiscriminately.
- [ ] Verify removal confirmation.
- [ ] Verify backup and recovery behavior.
- [ ] Verify partial installation handling.
- [ ] Verify missing manifest handling.
- [ ] Verify corrupted manifest handling.
- [ ] Verify repeated uninstallation.
- [ ] Verify removal failures are reported accurately.

Acceptance criteria

- [ ] Manifest schema is documented and versioned.
- [ ] Installation state is recorded reliably.
- [ ] Uninstaller acts only on explicitly owned resources.
- [ ] User configuration is protected.
- [ ] External repository configuration is not removed.
- [ ] Uninstallation is safe when installation is incomplete.

---

13. M9 — Automated testing

Objective: Build a test suite that validates critical behavior without modifying the host system.

13.1 Existing test remediation

- [ ] Review "tests/test-preset-validation.sh".
- [ ] Remove obsolete expectations that "dots" is unavailable.
- [ ] Remove references to nonexistent functions.
- [ ] Align test assertions with the current option registry.
- [ ] Verify approved preset loading.
- [ ] Verify invalid preset rejection.
- [ ] Verify duplicate-key rejection.
- [ ] Verify unsupported-option rejection.
- [ ] Verify atomic preset loading.
- [ ] Verify temporary fixtures are cleaned up.
- [ ] Verify cleanup traps work when scripts are sourced.
- [ ] Avoid redundant tests for behavior already covered.

13.2 Shared-library tests

- [ ] Test canonical library imports.
- [ ] Test module-relative path resolution.
- [ ] Test missing library behavior.
- [ ] Test helper return codes.
- [ ] Test invalid package names.
- [ ] Test package installation failure handling.
- [ ] Test AUR helper selection.

13.3 Installer tests

- [ ] Test argument validation.
- [ ] Test source-safe behavior.
- [ ] Test preset selection.
- [ ] Test option dependencies.
- [ ] Test option conflicts.
- [ ] Test module registration.
- [ ] Test missing module handling.
- [ ] Test module failure propagation.
- [ ] Test logging behavior.
- [ ] Test dry-run behavior.
- [ ] Test Fastfetch fallback behavior.

13.4 Dotfiles tests

- [ ] Test fresh initialization.
- [ ] Test existing valid source.
- [ ] Test incorrect Git origin.
- [ ] Test invalid source directory.
- [ ] Test missing dependencies.
- [ ] Test network failures.
- [ ] Test chezmoi diff failures.
- [ ] Test that automatic apply never occurs.
- [ ] Test that failed external deployment does not trigger fallback.
- [ ] Test that dry-run does not initialize or modify the source.

13.5 Uninstaller tests

- [ ] Test manifest validation.
- [ ] Test missing manifest.
- [ ] Test corrupted manifest.
- [ ] Test package allowlist enforcement.
- [ ] Test configuration ownership checks.
- [ ] Test external dotfiles protection.
- [ ] Test partial installation cleanup.

Test isolation requirements

- Tests must not modify the real host.
- Tests must not install packages.
- Tests must not modify the real home directory.
- Tests must not initialize real external repositories.
- External commands must be mocked where appropriate.
- Temporary directories must be isolated.
- Cleanup must run after success and failure.
- Tests must produce meaningful failure messages.

Acceptance criteria

- [ ] Critical installer paths have regression coverage.
- [ ] Tests run without root privileges unless explicitly required by a controlled integration environment.
- [ ] Tests do not modify the host system.
- [ ] CI executes the test suite.
- [ ] Test results are reproducible.

---

14. M10 — Documentation

Objective: Make repository documentation accurate, discoverable, and consistent with the implementation.

14.1 Documentation audit

- [ ] Review "README.md".
- [ ] Review installation instructions.
- [ ] Review preset documentation.
- [ ] Review architecture documentation.
- [ ] Review module documentation.
- [ ] Review hardware documentation.
- [ ] Review troubleshooting instructions.
- [ ] Review uninstallation documentation.
- [ ] Review contribution guidance.
- [ ] Review all internal documentation links.
- [ ] Remove claims that contradict current implementation.
- [ ] Remove references to unavailable features that now exist.
- [ ] Identify undocumented implementation behavior.

14.2 Architecture documentation

- [ ] Document installer entry points.
- [ ] Document module registration and execution.
- [ ] Document preset loading and validation.
- [ ] Document shared-library responsibilities.
- [ ] Document dry-run limitations.
- [ ] Document configuration ownership boundaries.
- [ ] Document optional dotfiles integration.
- [ ] Document chezmoi deployment behavior.
- [ ] Document Fastfetch fallback behavior.
- [ ] Document terminal direction.
- [ ] Document installation manifest design.
- [ ] Document uninstaller ownership rules.

14.3 Documentation quality

- [ ] Use consistent terminology.
- [ ] Use semantic Markdown headings.
- [ ] Keep code examples executable.
- [ ] Verify commands against the current implementation.
- [ ] Verify links.
- [ ] Avoid undocumented assumptions.
- [ ] Keep architecture decisions separate from implementation status.
- [ ] Ensure documentation does not claim unverified functionality.

Acceptance criteria

- [ ] Documentation reflects the current repository.
- [ ] Installation instructions are reproducible.
- [ ] Ownership boundaries are explicit.
- [ ] Known limitations are documented.
- [ ] Internal links are valid.
- [ ] Documentation checks pass.

---

15. M11 — Release readiness

Objective: Establish measurable criteria for production releases.

Tasks

- [ ] Define release versioning.
- [ ] Define release notes format.
- [ ] Define supported Arch Linux baseline.
- [ ] Define supported Bash version.
- [ ] Define supported hardware.
- [ ] Define supported installation paths.
- [ ] Define known limitations.
- [ ] Verify all presets.
- [ ] Verify all registered modules.
- [ ] Verify installer and uninstaller behavior.
- [ ] Verify CI.
- [ ] Verify regression tests.
- [ ] Verify documentation.
- [ ] Review security-sensitive operations.
- [ ] Review privilege escalation.
- [ ] Review user-data protection.
- [ ] Review recovery procedures.
- [ ] Perform a clean installation test.
- [ ] Perform an upgrade or repeat-installation test.
- [ ] Perform a controlled uninstallation test.
- [ ] Publish release notes.

Release acceptance criteria

A production release must satisfy all of the following:

- [ ] No unresolved critical or high-severity installer defects.
- [ ] No known destructive configuration overwrite behavior.
- [ ] All supported presets pass validation.
- [ ] All registered modules have verified execution behavior.
- [ ] Critical paths have automated regression coverage.
- [ ] CI passes.
- [ ] Documentation matches the implementation.
- [ ] Installation and recovery procedures are documented.
- [ ] Release limitations are disclosed.

---

16. Cross-cutting engineering requirements

These requirements apply to every milestone.

16.1 Security

- [ ] Validate external input.
- [ ] Avoid evaluating preset data as shell code.
- [ ] Validate package names before passing them to package managers.
- [ ] Quote variable expansions.
- [ ] Avoid unsafe temporary-file creation.
- [ ] Validate external repository origins.
- [ ] Avoid executing unverified downloaded content.
- [ ] Keep privilege escalation explicit.
- [ ] Avoid unnecessary root execution.
- [ ] Protect user-owned configuration.
- [ ] Avoid leaking secrets into logs.

16.2 Reliability

- [ ] Make installation operations idempotent where practical.
- [ ] Propagate critical failures.
- [ ] Use reliable cleanup handlers.
- [ ] Avoid partial configuration writes.
- [ ] Validate configuration before activation.
- [ ] Report incomplete installations accurately.
- [ ] Handle missing dependencies explicitly.
- [ ] Handle interrupted operations safely.

16.3 Maintainability

- [ ] Keep shared functionality in the canonical shared library.
- [ ] Avoid duplicate implementations.
- [ ] Keep modules focused on one responsibility.
- [ ] Use consistent naming.
- [ ] Document public functions.
- [ ] Keep option registration centralized.
- [ ] Keep presets declarative.
- [ ] Avoid unnecessary abstractions.
- [ ] Preserve backward compatibility where required.

16.4 Compatibility

- [ ] Verify Bash 4.4+ compatibility.
- [ ] Verify Arch Linux package availability.
- [ ] Verify systemd service behavior.
- [ ] Verify supported hardware paths.
- [ ] Verify non-interactive execution where intended.
- [ ] Verify behavior with missing optional dependencies.
- [ ] Verify behavior with existing user configuration.

16.5 User control

- [ ] Keep optional features disabled unless selected.
- [ ] Do not silently apply external dotfiles.
- [ ] Do not silently overwrite user configuration.
- [ ] Explain system-level changes.
- [ ] Provide meaningful failure messages.
- [ ] Make destructive operations explicit.
- [ ] Preserve external repository ownership.

---

17. Known risks and constraints

The following risks require continued attention.

Risk| Impact| Required response
Stale shared-library imports| Modules fail at runtime.| Standardize imports and test resolution.
Outdated regression tests| Valid installer behavior is rejected or regressions go undetected.| Align tests with current implementation.
Preset and registry drift| Unsupported or missing options cause installation failures.| Validate presets against the option registry.
Incomplete dry-run coverage| A dry-run may perform real changes.| Restrict execution to verified dry-run modules.
External dotfiles conflicts| Existing user configuration may be affected.| Validate sources and require explicit application.
Incorrect fallback behavior| Bundled configuration may compete with external ownership.| Enforce fallback ownership rules.
Unverified hardware paths| Drivers or services may fail on target systems.| Test supported hardware configurations.
Missing installation state| Uninstallation may remove resources incorrectly.| Define and validate the manifest.
Documentation drift| Users follow incorrect installation instructions.| Tie documentation updates to implementation changes.
Insufficient CI coverage| Regressions reach the primary branch.| Add automated validation and regression tests.

Explicit constraints

- Arch-Hyprland does not maintain user-level dotfiles.
- "archdotfiles" remains the canonical Arch dotfiles source.
- "shell-config" remains the canonical shell configuration source.
- "nvim-config" remains the canonical Neovim configuration source.
- "wezterm-config" remains the canonical WezTerm configuration source.
- Dotfiles deployment remains optional.
- Dotfiles application requires explicit user action.
- WezTerm is the active terminal direction.
- Legacy assets must be reviewed before removal.
- No production-readiness claim may be based on unexecuted tests.

---

18. Engineering workflow

Work must proceed in controlled, reviewable milestones.

Required workflow

1. Explore the current repository implementation.
2. Identify the exact file or component requiring attention.
3. Review dependencies and ownership boundaries.
4. Record the observed defects.
5. Define the intended behavior.
6. Implement one focused change.
7. Review the complete resulting file.
8. Run relevant syntax and static checks.
9. Run targeted regression tests.
10. Record actual results.
11. Update documentation when behavior or architecture changes.
12. Mark the task Verified only after acceptance criteria pass.
13. Proceed to the next milestone.

Change requirements

- Prefer complete, production-ready file replacements when modifying individual scripts.
- Preserve unrelated functionality.
- Do not remove existing assets without an explicit architectural reason.
- Avoid broad changes that combine unrelated milestones.
- Do not repeat tests unnecessarily when valid evidence already exists.
- Re-run affected tests after changing relevant behavior.
- Never claim a test passed unless it was executed successfully.
- Record blocked or deferred work with a reason.

Review summary

Each completed implementation milestone should report:

- Files changed.
- Problems corrected.
- Behavior preserved.
- Potential breaking changes.
- Tests executed.
- Actual test results.
- Remaining risks.
- Next recommended task.

---

19. Progress tracking

Maintain progress using the status definitions in Section 1.

A milestone is not complete simply because all its files have been reviewed.

Progress register

Milestone| Workstream| Status
M0| Repository baseline| Under review
M1| CI foundation| Not started
M2| Preset integrity| Under review
M3| Static shell audit| Under review
M4| Preset and module integrity| Under review
M5| Installer safety and reliability| Under review
M6| Dotfiles integration| Implemented; verification required
M7| Hardware and service reliability| Under review
M8| Installation manifest and uninstaller| Not started
M9| Automated testing| Under review
M10| Documentation| Under review
M11| Release readiness| Not started

«Status values are planning indicators, not test results. Update them only when evidence supports the change.»

Evidence register

For every Verified milestone, record:

- Commit SHA.
- Date verified.
- Commands executed.
- Test results.
- Relevant CI run.
- Remaining limitations.

---

20. Definition of Done

A task is complete only when:

- [ ] The implementation meets its stated responsibility.
- [ ] Repository ownership boundaries are respected.
- [ ] Existing supported behavior is preserved.
- [ ] Error handling is explicit.
- [ ] Security and user-data implications are reviewed.
- [ ] Syntax and static checks pass where applicable.
- [ ] Relevant regression tests pass.
- [ ] No unrelated behavior is unintentionally changed.
- [ ] Documentation is updated where required.
- [ ] Actual verification evidence is recorded.

A milestone is complete only when all required tasks and acceptance criteria are Verified.

A release is production-ready only when the release acceptance criteria in M11 are satisfied.

---

Engineering principle: Build deliberately. Preserve ownership. Validate every change. Protect the user's system. Never confuse implementation with verification.
