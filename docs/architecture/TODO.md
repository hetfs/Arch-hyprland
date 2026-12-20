HETFS Arch-Hyprland — Engineering TODO

Project: HETFS Arch-Hyprland
Repository: "hetfs/Arch-hyprland" (https://github.com/hetfs/Arch-hyprland)
Branch: "main"
Status: In Progress
Roadmap: "docs/architecture/roadmap.md" (docs/architecture/roadmap.md)
Documentation standards: "docs/architecture/documents.md" (docs/architecture/documents.md)

---

1. Purpose

This document tracks outstanding engineering work required to make HETFS Arch-Hyprland stable, maintainable, secure, and production-ready.

It provides an actionable implementation checklist aligned with the project's engineering roadmap.

The roadmap defines engineering objectives and milestones. This document tracks the individual tasks required to achieve them.

Completion policy

A task may be marked complete only when:

- Its implementation is committed.
- Relevant tests pass.
- Failure behavior has been reviewed.
- Security and configuration ownership implications have been considered.
- Documentation reflects verified behavior.
- Remaining limitations are recorded.

A merged pull request alone does not establish task completion.

---

2. Immediate Priorities

These tasks address the highest-priority findings from the initial engineering review.

P1 — Release-blocking issues

- [ ] Preset integrity
  
  - [ ] Disable unavailable "dots" functionality in "presets/minimal.conf".
  - [ ] Disable unavailable "dots" functionality in "presets/gaming.conf".
  - [ ] Reject enabled features whose implementation modules do not exist.
  - [ ] Verify that every advertised preset is executable.
  - [ ] Add regression tests for unavailable features.

- [ ] Shared-library consistency
  
  - [ ] Establish "install-scripts/Global_functions.sh" as the canonical shared library.
  - [ ] Audit all module imports.
  - [ ] Replace references to nonexistent "00-functions.sh".
  - [ ] Standardize module-relative library resolution.
  - [ ] Verify missing-library error handling.
  - [ ] Remove duplicated shared package-management functions.

- [ ] Dry-run safety
  
  - [ ] Establish one normative dry-run contract.
  - [ ] Audit every installation module for side effects.
  - [ ] Identify modules without dry-run support.
  - [ ] Prevent unsupported modules from executing during dry-run.
  - [ ] Verify that dry-run does not modify system configuration.
  - [ ] Verify that dry-run does not install or remove packages.
  - [ ] Test filesystem, service, account, and bootloader operations.

- [ ] Installation reliability
  
  - [ ] Verify module execution ordering.
  - [ ] Verify dependency validation before execution.
  - [ ] Review failure propagation.
  - [ ] Ensure failed operations produce accurate exit statuses.
  - [ ] Verify cleanup behavior after interrupted operations.

---

3. M0 — Repository Baseline

Objective: Establish an accurate and revision-pinned understanding of the repository.

- [ ] Record the current "main" revision.
- [ ] Inventory all tracked files.
- [ ] Inventory all shell scripts.
- [ ] Inventory all installation modules.
- [ ] Inventory all presets.
- [ ] Inventory configuration templates and assets.
- [ ] Identify unused and obsolete files.
- [ ] Identify duplicate implementations.
- [ ] Identify tracked runtime artifacts and logs.
- [ ] Audit external downloads and execution sources.
- [ ] Document existing installer and uninstaller behavior.
- [ ] Establish a findings register.
- [ ] Assign severity and remediation milestones to findings.
- [ ] Record decisions concerning legacy installation workflows.

Acceptance criteria

- [ ] Repository inventory is complete.
- [ ] Findings reference actual files and implementation evidence.
- [ ] Historical and current findings are distinguished.
- [ ] No undocumented critical repository issue remains.

---

4. M1 — CI Foundation

Objective: Establish automated validation before expanding implementation.

- [ ] Create GitHub Actions CI workflow.
- [ ] Define supported Bash version requirements.
- [ ] Add Bash syntax validation.
- [ ] Integrate ShellCheck.
- [ ] Establish ShellCheck configuration.
- [ ] Add Git whitespace validation.
- [ ] Add Markdown linting.
- [ ] Add documentation link validation.
- [ ] Introduce automated test execution.
- [ ] Configure pull-request validation.
- [ ] Establish required status checks.
- [ ] Configure main-branch protection where repository permissions allow.
- [ ] Verify CI failure reporting.

Acceptance criteria

- [ ] CI runs on pull requests.
- [ ] Syntax errors fail CI.
- [ ] ShellCheck findings are actionable.
- [ ] Test failures prevent successful validation.
- [ ] CI behavior is documented.

---

5. M2 — Preset Remediation

Objective: Ensure presets describe only supported installer functionality.

- [ ] Audit "presets/default.conf".
- [ ] Audit "presets/minimal.conf".
- [ ] Audit "presets/gaming.conf".
- [ ] Remove unavailable feature selections.
- [ ] Validate feature identifiers.
- [ ] Validate accepted configuration values.
- [ ] Reject duplicate or conflicting configuration entries.
- [ ] Reject unknown configuration keys.
- [ ] Reject unavailable implementation modules.
- [ ] Verify preset loading behavior.
- [ ] Add preset regression tests.

Acceptance criteria

- [ ] Every supported preset passes validation.
- [ ] No preset enables a missing module.
- [ ] Invalid configuration fails before system modification.
- [ ] Preset behavior is deterministic.

---

6. M3 — Static Shell Audit

Objective: Review every tracked shell script for correctness, safety, and maintainability.

- [ ] Audit the main installer.
- [ ] Audit the automatic bootstrap.
- [ ] Audit the uninstaller.
- [ ] Audit every installation module.
- [ ] Audit shared functions.
- [ ] Audit shell options and trap handling.
- [ ] Review command substitution.
- [ ] Review variable quoting.
- [ ] Review temporary-file handling.
- [ ] Review privileged command execution.
- [ ] Review external command dependencies.
- [ ] Review downloaded resources.
- [ ] Review path handling.
- [ ] Review exit statuses.
- [ ] Review error propagation.
- [ ] Review cleanup operations.
- [ ] Review idempotency.
- [ ] Review module source paths.
- [ ] Review package installation and removal logic.
- [ ] Identify obsolete scripts.
- [ ] Decide the disposition of legacy assets.
- [ ] Resolve actionable ShellCheck findings.

Acceptance criteria

- [ ] Every tracked shell script has an audit result.
- [ ] Critical and high-severity findings are resolved or formally dispositioned.
- [ ] Shared-library imports are consistent.
- [ ] Retained legacy components have documented responsibilities.

---

7. M4 — Preset Integrity

Objective: Establish a predictable configuration contract.

- [ ] Define the preset schema.
- [ ] Implement deterministic preset loading.
- [ ] Validate configuration keys.
- [ ] Validate configuration values.
- [ ] Validate feature availability.
- [ ] Validate feature dependencies.
- [ ] Detect incompatible feature combinations.
- [ ] Define default values.
- [ ] Define configuration precedence.
- [ ] Improve validation error messages.
- [ ] Add malformed-preset fixtures.
- [ ] Add valid-preset fixtures.
- [ ] Test all supported presets.

Acceptance criteria

- [ ] Configuration validation occurs before installation.
- [ ] Invalid presets fail safely.
- [ ] Missing dependencies are reported explicitly.
- [ ] Equivalent configuration inputs produce predictable results.

---

8. M5 — Installer Safety

Objective: Make installation operations predictable, observable, and recoverable.

Preflight

- [ ] Validate the operating system.
- [ ] Validate the supported Arch Linux environment.
- [ ] Validate required commands.
- [ ] Validate privileges.
- [ ] Validate network requirements where applicable.
- [ ] Validate available storage where necessary.
- [ ] Validate selected features and dependencies.
- [ ] Detect unsupported configurations before execution.

Logging

- [ ] Standardize logging levels.
- [ ] Preserve meaningful command exit statuses.
- [ ] Prevent sensitive information from entering logs.
- [ ] Improve failure diagnostics.
- [ ] Record installation outcomes.
- [ ] Ensure log failures do not conceal installation failures.

Configuration and backups

- [ ] Define configuration ownership.
- [ ] Preserve unrelated user configuration.
- [ ] Validate backup destinations.
- [ ] Validate backup contents.
- [ ] Make backup operations safe to repeat.
- [ ] Define restoration behavior.
- [ ] Test backup failures.

Execution safety

- [ ] Standardize privileged operations.
- [ ] Review package-manager invocation.
- [ ] Avoid partial system upgrades.
- [ ] Validate external downloads.
- [ ] Review temporary-file security.
- [ ] Define cleanup behavior.
- [ ] Define interrupted-installation behavior.

Dry-run

- [ ] Implement the normative dry-run contract.
- [ ] Ensure modules declare their dry-run capabilities.
- [ ] Prevent unsupported modules from executing.
- [ ] Verify all declared dry-run operations.
- [ ] Test that dry-run produces no unauthorized changes.

Acceptance criteria

- [ ] Preflight completes before system modification.
- [ ] Failures are reported accurately.
- [ ] Existing configuration is preserved according to policy.
- [ ] Dry-run behavior is verified.
- [ ] Installation safety guarantees have test evidence.

---

9. M6 — Hardware and Service Reliability

Objective: Improve compatibility and prevent conflicts with existing system configuration.

Graphics and drivers

- [ ] Review NVIDIA hardware detection.
- [ ] Verify NVIDIA driver selection.
- [ ] Verify kernel-header requirements.
- [ ] Review Nouveau configuration.
- [ ] Verify driver conflicts.
- [ ] Verify initramfs regeneration.
- [ ] Document driver recovery procedures.

Display manager

- [ ] Detect existing display managers.
- [ ] Detect active display-manager services.
- [ ] Detect enabled services.
- [ ] Prevent conflicting display-manager configuration.
- [ ] Verify SDDM installation.
- [ ] Verify SDDM theme deployment.
- [ ] Verify service activation behavior.
- [ ] Document display-manager recovery.

Hardware-specific support

- [ ] Review ASUS ROG hardware detection.
- [ ] Validate ASUS utilities and dependencies.
- [ ] Verify supported hardware requirements.
- [ ] Review optional hardware integrations.
- [ ] Document unsupported hardware conditions.

Services

- [ ] Review service installation and activation.
- [ ] Avoid enabling services unnecessarily.
- [ ] Verify existing service states.
- [ ] Verify service failure handling.
- [ ] Test service configuration on disposable systems.

Acceptance criteria

- [ ] Existing system services are detected.
- [ ] Conflicting configurations are handled safely.
- [ ] Hardware requirements are documented.
- [ ] Recovery procedures are verified or explicitly marked unverified.

---

10. M7 — Installation Manifest and Uninstaller

Objective: Establish reliable resource ownership and conservative removal.

Manifest

- [ ] Define the manifest schema.
- [ ] Define installation transaction states.
- [ ] Track installer-owned packages.
- [ ] Track installer-managed configuration files.
- [ ] Track created directories.
- [ ] Track service changes.
- [ ] Record backup locations.
- [ ] Record the source revision.
- [ ] Validate manifest integrity.
- [ ] Handle incomplete transactions.

Uninstaller

- [ ] Audit existing uninstaller behavior.
- [ ] Define migration requirements.
- [ ] Implement manifest validation.
- [ ] Identify installer-owned resources.
- [ ] Preserve unrelated user resources.
- [ ] Prevent removal of unverified packages.
- [ ] Validate backup restoration.
- [ ] Handle missing or corrupted manifests.
- [ ] Support conservative removal.
- [ ] Report resources that cannot be safely removed.
- [ ] Test repeated uninstallation.
- [ ] Test interrupted uninstallation.

Acceptance criteria

- [ ] Every managed resource has identifiable ownership.
- [ ] Uninstallation removes only verified resources.
- [ ] Unrelated system configuration is preserved.
- [ ] Recovery and restoration behavior is tested.

---

11. M8 — Automated Testing

Objective: Establish reliable evidence for installer behavior.

Unit tests

- [ ] Test shared functions.
- [ ] Test package validation.
- [ ] Test package-state detection.
- [ ] Test preset parsing.
- [ ] Test feature validation.
- [ ] Test dependency resolution.
- [ ] Test logging behavior.
- [ ] Test error handling.

Integration tests

- [ ] Test installer initialization.
- [ ] Test preset loading.
- [ ] Test feature selection.
- [ ] Test module execution ordering.
- [ ] Test shared-library integration.
- [ ] Test package operation wrappers.
- [ ] Test dry-run execution.
- [ ] Test failure propagation.
- [ ] Test cleanup operations.

Safety tests

- [ ] Test missing dependencies.
- [ ] Test invalid configuration.
- [ ] Test unavailable modules.
- [ ] Test interrupted installation.
- [ ] Test backup failures.
- [ ] Test corrupted manifests.
- [ ] Test uninstaller ownership checks.
- [ ] Test repeated execution.
- [ ] Test repeated removal.

System verification

- [ ] Test default installation in a disposable Arch Linux environment.
- [ ] Test every supported preset.
- [ ] Test optional feature combinations.
- [ ] Test installation failure recovery.
- [ ] Test uninstallation.
- [ ] Test configuration restoration.
- [ ] Verify no unintended system modifications.

Acceptance criteria

- [ ] Automated tests execute in CI.
- [ ] Critical failure paths are covered.
- [ ] Idempotency is verified.
- [ ] Supported presets pass integration tests.
- [ ] System-level claims have reproducible evidence.

---

12. M9 — Documentation

Objective: Deliver accurate and maintainable project documentation.

Documentation structure

- [ ] Create "docs/README.md".
- [ ] Create "docs/roadmap.md".
- [ ] Migrate the existing roadmap.
- [ ] Update internal documentation links.
- [ ] Remove the old roadmap after migration verification.
- [ ] Create getting-started documentation.
- [ ] Create configuration documentation.
- [ ] Create architecture documentation.
- [ ] Create operations documentation.
- [ ] Create reference documentation.
- [ ] Create development documentation.

User documentation

- [ ] Document system requirements.
- [ ] Document manual installation.
- [ ] Document optional bootstrap installation.
- [ ] Document supported presets.
- [ ] Document feature selection.
- [ ] Document hardware compatibility.
- [ ] Document display-manager configuration.
- [ ] Document troubleshooting.
- [ ] Document recovery.
- [ ] Document uninstallation.

Engineering documentation

- [ ] Document installer architecture.
- [ ] Document module responsibilities.
- [ ] Document shared-library interfaces.
- [ ] Document feature dependencies.
- [ ] Document logging behavior.
- [ ] Document configuration ownership.
- [ ] Document manifest behavior.
- [ ] Document testing procedures.
- [ ] Document CI requirements.
- [ ] Document contribution standards.
- [ ] Document release procedures.

Documentation quality

- [ ] Verify implementation claims.
- [ ] Verify internal links.
- [ ] Verify external references.
- [ ] Run Markdown linting.
- [ ] Run Vale.
- [ ] Validate code examples.
- [ ] Review documentation for duplication.
- [ ] Ensure proposed functionality is distinguished from implemented functionality.

Acceptance criteria

- [ ] Documentation reflects verified implementation.
- [ ] No contradictory installation instructions remain.
- [ ] Recovery instructions are tested or marked unverified.
- [ ] Documentation quality checks pass.

---

13. M10 — Release Readiness

Objective: Establish a stable, reproducible, and supportable release.

Final engineering verification

- [ ] Review all milestone completion evidence.
- [ ] Resolve critical defects.
- [ ] Resolve high-severity defects or approve documented exceptions.
- [ ] Verify all supported presets.
- [ ] Run the complete automated test suite.
- [ ] Verify installation in disposable environments.
- [ ] Verify uninstallation.
- [ ] Verify recovery procedures.
- [ ] Review hardware compatibility.
- [ ] Review security boundaries.
- [ ] Review third-party dependencies.
- [ ] Review licensing and attribution.

Release preparation

- [ ] Update version metadata.
- [ ] Update release notes.
- [ ] Verify repository documentation.
- [ ] Verify CI status.
- [ ] Verify release artifacts.
- [ ] Record the source revision.
- [ ] Document known limitations.
- [ ] Perform final release review.

Acceptance criteria

- [ ] No unresolved critical findings.
- [ ] High-severity exceptions have explicit approval.
- [ ] All supported presets pass.
- [ ] Installation and uninstallation are verified.
- [ ] CI passes.
- [ ] Documentation is current.
- [ ] Release artifacts are traceable to their source revision.

---

14. Cross-Cutting Engineering Requirements

These requirements apply to every milestone.

Security

- [ ] Validate external input.
- [ ] Avoid unsafe command construction.
- [ ] Validate downloaded resources.
- [ ] Minimize privileged operations.
- [ ] Protect sensitive logs and configuration.
- [ ] Avoid executing untrusted content without an explicit trust model.

Reliability

- [ ] Validate prerequisites.
- [ ] Keep operations idempotent where possible.
- [ ] Preserve diagnostic information.
- [ ] Handle errors without concealing failures.
- [ ] Report partial completion accurately.
- [ ] Handle cleanup failures without hiding original errors.

Maintainability

- [ ] Keep modules focused.
- [ ] Avoid duplicated functionality.
- [ ] Use consistent naming conventions.
- [ ] Define clear function interfaces.
- [ ] Document non-obvious behavior.
- [ ] Keep implementation and documentation synchronized.

Compatibility

- [ ] Support only declared environments.
- [ ] Detect unsupported conditions.
- [ ] Avoid assumptions about kernels and bootloaders.
- [ ] Account for different initramfs tooling.
- [ ] Account for existing display managers.
- [ ] Document hardware limitations.

User control

- [ ] Do not silently change the login shell.
- [ ] Do not enable unselected features.
- [ ] Do not overwrite unrelated configuration.
- [ ] Do not remove resources with uncertain ownership.
- [ ] Make destructive operations explicit.

---

15. Known Risks

Risk| Priority| Mitigation
Missing dotfiles implementation| P1| Disable unavailable preset options
Shared-library inconsistencies| P1| Standardize module imports
Incomplete dry-run coverage| P1| Establish and test a common contract
Unsafe system modifications| P1| Static audit and integration testing
Missing automated validation| P1| Establish CI
Incorrect package ownership| P1| Implement resource manifest
Driver incompatibility| P1| Hardware verification and recovery
Display-manager conflicts| P2| Existing service detection
Interrupted installation| P1| Transaction lifecycle and recovery
Documentation drift| P2| Revision-pinned evidence and documentation gates
Legacy installer ambiguity| P2| Explicit disposition decisions
Inaccurate commit history| P2| Consistent commit conventions

---

16. Engineering Workflow

All implementation work should follow this sequence:

1. Inspect the existing implementation.
2. Identify the relevant milestone and requirements.
3. Record defects and their severity.
4. Agree on the intended correction.
5. Implement the smallest complete change.
6. Run relevant tests.
7. Review failure paths and side effects.
8. Update documentation.
9. Commit with a descriptive message.
10. Update this checklist based on verified results.

Pull-request requirements

Every pull request should include:

- Problem statement.
- Scope of changes.
- Affected files.
- Engineering rationale.
- Tests performed.
- Known limitations.
- Documentation changes.
- Relevant roadmap milestone.

Do not combine unrelated changes merely to reduce the number of pull requests.

---

17. Progress Tracking

Milestone| Status| Completion evidence
M0 — Repository baseline| In progress| Inventory and findings register
M1 — CI foundation| Pending verification| Passing CI workflow
M2 — Preset remediation| Pending verification| Validated presets
M3 — Static shell audit| In progress| Complete audit register
M4 — Preset integrity| Pending| Schema and regression tests
M5 — Installer safety| Pending| Verified safety and dry-run tests
M6 — Hardware and services| Pending| Integration and recovery tests
M7 — Manifest and uninstaller| Pending| Ownership and removal tests
M8 — Automated testing| Pending| Passing automated test suite
M9 — Documentation| In progress| Verified documentation
M10 — Release readiness| Pending| Approved release evidence

Status definitions

- "Pending": Work has not started.
- "In progress": Implementation or investigation is underway.
- "Blocked": Work depends on an unresolved issue.
- "Complete": Acceptance criteria have been verified.
- "Deferred": Work has been explicitly postponed with justification.

---

18. Definition of Done

HETFS Arch-Hyprland is ready for a production-stable release only when:

1. Every advertised feature has a verified implementation.
2. Every supported preset passes validation.
3. Every retained installation module has been audited.
4. Installer safety guarantees have supporting tests.
5. Dry-run behavior is verified.
6. Configuration ownership is explicit.
7. Installation and uninstallation are tested.
8. Recovery procedures are documented and verified.
9. CI passes all required checks.
10. Documentation accurately reflects the implementation.
11. Critical findings are resolved.
12. Release artifacts are traceable to their source revision.

Engineering principle:

«Build deliberately. Validate continuously. Preserve user control. Release only what has been verified.»

---

Maintained by: HETFS LTD.
Project: HETFS Arch-Hyprland
Motto: Code for a Brighter Future.
