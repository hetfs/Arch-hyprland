HETFS Arch-Hyprland Documentation Plan

Project: HETFS Arch-Hyprland
Document: Documentation Structure and Standards
Version: 1.2
Status: Proposed
Repository: "hetfs/Arch-hyprland" (https://github.com/hetfs/Arch-hyprland)
Implementation roadmap: "roadmap.md" (roadmap.md)

---

1. Purpose

This document defines the documentation architecture for HETFS Arch-Hyprland. It establishes a consistent structure, assigns clear responsibilities to individual documents, identifies authoritative sources of information, and prevents duplicated or contradictory content.

The documentation serves two audiences:

- Users: People installing, configuring, operating, and troubleshooting HETFS Arch-Hyprland.
- Contributors and maintainers: People developing, testing, maintaining, and releasing the project.

Documentation must reflect the actual implementation. Planned or incomplete functionality must not be presented as available.

The current repository demonstrates why this requirement matters. The "minimal.conf" and "gaming.conf" presets enable "dots=ON", but "install-scripts/dotfiles-main.sh" is missing. The root README identifies these presets as unavailable.

This is an implementation defect that documentation must report accurately until the underlying feature is implemented or the affected presets are corrected.

The governing requirement is:

«Documentation must describe verified repository behavior, not intended behavior.»

---

2. Documentation architecture

The following structure is the target architecture for the repository's "docs/" directory.

docs/
├── README.md
├── roadmap.md
│
├── getting-started/
│   ├── installation.md
│   ├── requirements.md
│   └── first-run.md
│
├── configuration/
│   ├── presets.md
│   ├── features.md
│   └── customization.md
│
├── architecture/
│   ├── documents.md
│   ├── overview.md
│   ├── installer-flow.md
│   ├── module-design.md
│   └── feature-module-map.md
│
├── operations/
│   ├── logging.md
│   ├── troubleshooting.md
│   ├── recovery.md
│   └── uninstallation.md
│
├── reference/
│   ├── cli.md
│   ├── packages.md
│   ├── services.md
│   └── hardware-compatibility.md
│
└── development/
    ├── testing.md
    ├── coding-standards.md
    ├── contributing.md
    └── release-process.md

2.1 Current documentation layout

The current repository contains:

docs/
└── architecture/
    ├── documents.md
    └── roadmap.md

The existing documentation plan is located at "docs/architecture/documents.md", and the current roadmap is located at "docs/architecture/roadmap.md".

The target structure establishes "docs/roadmap.md" as the canonical roadmap location.

Moving the existing roadmap must be handled as a deliberate documentation migration. The project must not maintain two independent roadmap copies.

The existing "documents.md" remains the documentation architecture and standards specification.

2.2 Structure policy

The proposed structure separates:

- User installation and onboarding.
- Configuration and preset management.
- Internal architecture and implementation.
- Operational procedures and recovery.
- Technical reference material.
- Development, testing, and contribution guidance.

This is a target structure, not an instruction to create every file immediately.

Section 6 defines the implementation phases.

---

3. Document responsibilities

Each document must have a clearly defined purpose, scope, and authoritative source.

3.1 Documentation entry point

File| Responsibility| Source of truth
"docs/README.md"| Documentation navigation and reading guide| Documentation structure
"docs/roadmap.md"| Engineering milestones, implementation status, and planned work| Approved project roadmap
"docs/architecture/documents.md"| Documentation architecture, ownership, and standards| Approved documentation plan

Scope boundaries:

- "docs/README.md" serves as the documentation index. It must not duplicate the root README.
- "docs/roadmap.md" describes planned and ongoing engineering work.
- "documents.md" defines documentation governance. It must not become a second project roadmap.
- The roadmap must distinguish proposed, in-progress, completed, and deferred work.
- The roadmap must follow the currently approved milestone structure, M0 through M7, unless a later approved revision changes it.

3.2 Getting started

File| Responsibility| Required content
"getting-started/installation.md"| Explain how to obtain and execute the installer| Repository cloning, source review, installation methods, and execution
"getting-started/requirements.md"| Define supported environments and prerequisites| Arch Linux, Bash 4.4+, sudo, pacman, network access, and required utilities
"getting-started/first-run.md"| Explain the initial installation experience| Preflight checks, preset selection, prompts, execution stages, and verification

Scope boundaries:

- Installation explains how to obtain and start the installer.
- Requirements define what must be available beforehand.
- First-run explains what users should expect during and after installation.

Installation policy

The manual clone-and-review workflow must be the recommended installation method.

The automatic bootstrap must be documented separately and must explain that users execute remote code obtained through the repository's distribution channel.

The current bootstrap:

- Validates the Arch Linux environment.
- Installs Git when it is missing.
- Clones the repository when no checkout exists.
- Fast-forwards an existing clean checkout.
- Refuses to update a checkout containing local modifications or untracked files.
- Launches "install.sh".

Do not describe the bootstrap as a read-only operation. It can install Git and update an existing repository checkout.

3.3 Configuration

File| Responsibility| Required content
"configuration/presets.md"| Explain preset configuration and selection| Available presets, feature keys, accepted values, selection rules, and availability
"configuration/features.md"| Describe optional installer features| Feature descriptions, dependencies, behavior, limitations, and implementation status
"configuration/customization.md"| Explain supported user customization| Configuration ownership, safe modifications, and persistence

Scope boundaries:

- Presets describe combinations of installer features.
- Features explain individual capabilities.
- Customization explains how users can adapt the resulting environment without compromising managed configuration.

Preset availability

Preset availability must match the actual repository.

Current preset status:

Preset| Status| Reason
"default.conf"| Available| Keeps optional features, including "dots", disabled
"minimal.conf"| Unavailable| Enables "dots=ON", but its implementation module is missing
"gaming.conf"| Unavailable| Enables "dots=ON", but its implementation module is missing

The documentation must not imply that a preset is usable merely because its configuration file exists.

The project must resolve the missing "dots" implementation before marking the affected presets available.

Feature documentation must link to "architecture/feature-module-map.md". Feature status must be verified against the installer and module implementation.

3.4 Architecture

File| Responsibility| Required content
"architecture/overview.md"| Describe the overall project architecture| Components, responsibilities, relationships, and design principles
"architecture/installer-flow.md"| Explain installer execution order| Entry point, preflight, preset loading, selection, module execution, and completion
"architecture/module-design.md"| Define module implementation conventions| Inputs, outputs, dependencies, error handling, and idempotency
"architecture/feature-module-map.md"| Map preset features to implementation modules| Feature keys, module paths, dependencies, preconditions, and implementation status

Scope boundaries:

Architecture documentation explains how the project is designed and implemented. It must not replace user-facing installation or configuration instructions.

Feature-to-module mapping

The feature-to-module map must represent the actual installer implementation.

It must distinguish:

- Implemented features.
- Missing or unavailable features.
- Features with unmet dependencies.
- Hardware-dependent features.
- Features requiring external repository configuration.
- Planned features that have no implementation yet.

Examples include:

- NVIDIA driver installation and GPU compatibility.
- Nouveau blacklisting and its dependency on NVIDIA driver availability.
- ASUS ROG utilities and their OGC repository requirement.
- SDDM theme installation and its dependency on SDDM.
- Dotfiles installation and the currently missing module.

Machine-readable feature mapping

The feature map must eventually be validated automatically.

A Markdown table alone must not be treated as the authoritative machine-readable configuration.

The implementation roadmap must establish one canonical feature-to-module data source or a shared resolver that can be consumed by both the installer and CI validator.

The Markdown feature map should either be generated from that source or checked against it.

CI must eventually verify that every enabled preset feature resolves to an existing implementation module.

Until that validator exists, this remains a planned requirement, not an implemented guarantee.

3.5 Operations

File| Responsibility| Required content
"operations/logging.md"| Explain installer logging| Log locations, permissions, rotation, and diagnostic information
"operations/troubleshooting.md"| Help diagnose common failures| Symptoms, possible causes, diagnostic commands, and solutions
"operations/recovery.md"| Explain how to restore system functionality| Driver, initramfs, bootloader, display-manager, shell, and configuration recovery
"operations/uninstallation.md"| Explain how to remove installer-managed resources| Current removal behavior, ownership limitations, dry-run, backup, and restoration

Scope boundaries:

- Troubleshooting focuses on identifying and diagnosing problems.
- Recovery focuses on restoring system functionality.
- Uninstallation focuses on intentionally removing selected resources.

Logging

The logging guide must describe actual implementation behavior.

Current installer behavior includes:

- Logs under "Install-Logs/".
- Session log files created with mode "0600".
- A lock file used to prevent concurrent installer instances.
- Best-effort removal of log files older than 30 days.

The current rotation mechanism is not deterministic. It uses "find" with "-mtime +30" and suppresses errors.

Future documentation must be updated when deterministic rotation and explicit rotation reporting are implemented.

Do not claim that the log directory is explicitly created with mode "0700" unless the implementation verifies that behavior.

Recovery

Recovery documentation must cover relevant failure conditions before destructive or system-level features are considered complete.

Required coverage includes:

1. NVIDIA driver failure and TTY recovery.
2. Nouveau blacklist restoration and initramfs regeneration.
3. Bootloader configuration restoration using verified backups.
4. Display-manager conflicts and recovery of the previous login manager.
5. Zsh login-shell restoration.
6. Package database and package-manager failures.
7. Interrupted installation and partially completed configuration changes.

Recovery instructions must be derived from the actual implementation.

Do not prescribe a package removal command, bootloader restoration procedure, or configuration rollback that has not been verified for the affected system.

A generic NVIDIA package removal command is not a universal recovery procedure.

Uninstallation

The current uninstaller is allowlist-based. It is not manifest-backed.

Its implemented behavior includes:

- Explicit package and configuration-directory allowlists.
- Interactive and command-line selection.
- "--list" to display selectable resources.
- "--dry-run" to preview operations.
- "--packages" and "--directories" for explicit selections.
- "--purge" for permanent configuration-directory deletion.
- "--yes" for skipping confirmation when explicit selections are provided.
- Package removal through one "pacman -Rns" transaction.
- Configuration-directory backup by default.
- Backup storage under "~/.config-backups/".
- Symbolic-link checks for configuration roots and selected targets.
- Exit codes for success, operational failure, and usage errors.

The uninstaller does not currently provide:

- Installation manifest-based ownership.
- Complete package attribution.
- Orphan package cleanup.
- Automatic restoration of system-wide driver configuration.
- Display-manager rollback.
- Bootloader restoration.
- Full system rollback.

The documentation must describe this current behavior until the manifest and ownership milestones are implemented and tested.

3.6 Reference

File| Responsibility| Required content
"reference/cli.md"| Document command-line interfaces| Options, arguments, examples, exit codes, and supported dry-run behavior
"reference/packages.md"| Document package installation behavior| Package groups, optional dependencies, package provenance, and removal behavior
"reference/services.md"| Document managed services| Service names, enablement behavior, and ownership
"reference/hardware-compatibility.md"| Document hardware support and limitations| NVIDIA, Nouveau, kernel requirements, and known compatibility constraints

Scope boundaries:

Reference documents provide precise technical information for users and maintainers. They should prioritize accuracy and lookup efficiency over lengthy tutorials.

CLI reference

Document each script's actual options independently.

The main installer and uninstaller must not be described as having identical interfaces.

The current uninstaller supports:

- "--help"
- "--list"
- "--packages"
- "--directories"
- "--dry-run"
- "--purge"
- "--yes"

The main installer supports preset selection and help. Its current source must be checked before documenting any additional options.

Do not document "install.sh --dry-run" as available until it is implemented and tested.

Package reference

Document:

- Official Arch repository package installation.
- AUR package installation through Yay or Paru.
- Package and group verification.
- Package removal behavior.
- Dependencies and package provenance.

AUR packages execute build scripts. Users must understand that using an AUR helper does not establish that a PKGBUILD is safe.

The documentation must not claim that the project independently verifies AUR PKGBUILDs unless such verification is implemented.

3.7 Development

File| Responsibility| Required content
"development/testing.md"| Document automated and manual testing| Syntax checks, ShellCheck, fixtures, CI, and virtual-machine testing
"development/coding-standards.md"| Define code conventions| Bash style, naming, error handling, comments, and safety
"development/contributing.md"| Guide new contributors| Repository workflow, preset changes, module development, and local validation
"development/release-process.md"| Document the release workflow| Versioning, release checks, tagging, and release notes

Scope boundaries:

Development documentation is intended for contributors and maintainers. It must describe the actual development and release processes.

The contribution guide must explain:

- How to inspect the repository.
- How to add or modify a preset feature key.
- How to implement a corresponding module.
- How to update the feature-to-module mapping.
- How to validate presets locally.
- How to run shell syntax checks.
- How to run ShellCheck when configured.
- How to test changes in a disposable environment.
- How documentation changes accompany implementation changes.

Do not document CI merge requirements or required status checks until the repository has an actual CI workflow and those requirements are configured.

---

4. Documentation ownership and cross-linking

Each technical subject must have one canonical document. Other documents link to that source instead of duplicating its content.

Subject| Canonical document| Cross-linking guidance
Installation commands| "getting-started/installation.md"| Link to the installation guide
System requirements| "getting-started/requirements.md"| Link to prerequisites
Preset definitions| "configuration/presets.md"| Reference preset documentation
Feature descriptions| "configuration/features.md"| Link to the implementation map
Feature implementation| "architecture/feature-module-map.md"| Reference module documentation
Installer execution| "architecture/installer-flow.md"| Link to module design
CLI arguments| "reference/cli.md"| Link to the CLI reference
Logging| "operations/logging.md"| Link to diagnostic guidance
Recovery procedures| "operations/recovery.md"| Link to recovery instructions
Package provenance| "reference/packages.md"| Link to uninstallation policy
Uninstallation behavior| "operations/uninstallation.md"| Link to package ownership
Contribution workflow| "development/contributing.md"| Link to coding standards
Coding conventions| "development/coding-standards.md"| Link to contributor guidance
Testing procedures| "development/testing.md"| Link to contributor validation

4.1 Source-of-truth policy

The following rules apply:

1. Each subject has one authoritative documentation location.
2. Related documents link to the authoritative source.
3. Implementation details must be verified against the corresponding source files.
4. Configuration examples must match the actual configuration files.
5. Documentation changes must accompany relevant implementation changes.
6. Conflicting documentation must be corrected rather than maintained in parallel.
7. Feature availability must be derived from verified implementation, not merely from the presence of a preset key.
8. A feature must not be described as available when its required module is missing.
9. Machine-checked feature validation is a planned enforcement mechanism until the CI validator is implemented.
10. Documentation must distinguish current behavior from approved future requirements.

---

5. Documentation standards

All Markdown documentation must follow consistent formatting, linking, and content standards.

Standard| Requirement
Format| Markdown
Headings| One H1 heading per document
Heading hierarchy| H1 → H2 → H3
Links| Relative links for repository documentation
Code examples| Fenced code blocks with language identifiers
Commands| Verified against the documented implementation
Tables| Used for structured information and comparisons
Images| Stored under the repository's "assets/" directory
File names| Lowercase kebab-case, except established files such as "README.md"
Line endings| LF
Encoding| UTF-8
Whitespace| Consistent Markdown spacing

5.1 Writing conventions

- Use concise, descriptive headings.
- Prefer direct and unambiguous instructions.
- Use consistent terminology across documents.
- Explain technical terms when they are first introduced.
- Avoid repeating information available in another document.
- Distinguish implemented functionality from planned functionality.
- Include prerequisites before procedures that depend on them.
- Provide verification steps for instructions that change system state.
- Use warnings for operations that can affect boot, login, drivers, or user data.
- State implementation limitations explicitly.
- Avoid presenting best-effort behavior as guaranteed behavior.
- Identify commands that require elevated privileges.
- Explain whether an operation is reversible.

Where the installer does not perform an operation, say so when relevant.

Examples:

- It does not automatically run "pacman -Syu".
- It does not perform standalone "pacman -Sy".
- The current uninstaller does not perform orphan cleanup.
- The current uninstaller does not provide manifest-backed removal.
- The project does not claim complete system rollback.
- The project does not independently verify AUR PKGBUILDs.

5.2 Recommended document template

# Document title

Briefly explain the document's purpose and scope.

## Overview

Introduce the subject and its role in the project.

## Prerequisites

List required dependencies, permissions, or conditions.

## Procedure

Provide verified instructions or implementation details.

## Verification

Explain how to confirm the expected result.

## Troubleshooting

Document relevant failure conditions and diagnostic steps.

## Related documentation

- [Related document](../path/to/document.md)

Not every document requires every section. The structure should support the subject rather than introduce unnecessary sections.

---

6. Documentation implementation phases

Documentation must be introduced incrementally alongside verified implementation.

Phases are ordered by dependency and should not create empty or speculative documents.

Phase 1 — Documentation foundation

Establish the documentation entry point and core architecture references.

Create:

- "docs/README.md"
- "docs/architecture/overview.md"
- "docs/architecture/installer-flow.md"
- "docs/architecture/feature-module-map.md"

Also:

- Decide and execute the migration of "docs/architecture/roadmap.md" to "docs/roadmap.md".
- Preserve "docs/architecture/documents.md" as the documentation plan.

Completion criteria:

- Documentation navigation is established.
- The roadmap has one canonical location.
- Project architecture is accurately described.
- Installer execution order is verified.
- Feature-to-module relationships reflect the actual repository.
- Missing modules and unavailable features are identified.
- The feature map is designed so it can later be checked against the shared feature resolver.

The phase must not claim that CI consumes the feature map until the validator exists.

Phase 2 — User documentation

Provide the information required to install and configure the project.

Create:

- "docs/getting-started/installation.md"
- "docs/getting-started/requirements.md"
- "docs/configuration/presets.md"
- "docs/configuration/features.md"

Completion criteria:

- Installation instructions are verified.
- Manual installation is the recommended documented method.
- Requirements match the supported environment.
- Preset descriptions match the actual preset files.
- Preset availability is stated accurately.
- Feature descriptions match implemented functionality.
- Dependencies and hardware preconditions are documented.

Phase 3 — Operational documentation

Document system operations, diagnostics, and recovery.

Create:

- "docs/operations/logging.md"
- "docs/operations/troubleshooting.md"
- "docs/operations/recovery.md"
- "docs/operations/uninstallation.md"

Completion criteria:

- Logging behavior is verified.
- Permissions and rotation behavior are stated accurately.
- Troubleshooting instructions are reproducible.
- Recovery procedures are reviewed and tested where feasible.
- Uninstallation documentation reflects current ownership and restoration behavior.
- The current allowlist-based uninstaller is documented honestly.
- Manifest-backed behavior is documented only after implementation and testing.

Phase 4 — Maintainer documentation

Complete contributor and technical reference material.

Create:

- "docs/architecture/module-design.md"
- "docs/development/testing.md"
- "docs/development/coding-standards.md"
- "docs/development/contributing.md"
- "docs/development/release-process.md"
- Remaining reference documents.

Completion criteria:

- Module conventions are documented.
- Validation and testing procedures are reproducible.
- Contribution instructions match the actual repository.
- Release instructions match the actual release workflow.
- Technical references are verified.
- Local validation commands agree with CI once CI is implemented.

---

7. Implementation and maintenance rules

The following rules govern documentation creation and maintenance.

1. Document implemented functionality only. Planned features must be identified as proposed or in progress.
2. Verify before publishing. Commands, configuration examples, and procedures must be checked against the current implementation.
3. Respect feature availability. Do not describe missing or incomplete modules as available.
4. Respect uninstaller maturity. Do not document manifest-backed removal until the manifest and uninstaller have been implemented and tested.
5. Verify hardware claims. NVIDIA and Nouveau compatibility statements must be supported by authoritative upstream documentation.
6. Avoid duplicated configuration data. Preset values should be derived from actual preset files wherever practical.
7. Keep the root README focused. The root README remains the primary project overview and user entry point.
8. Preserve existing project assets. Retain the existing "assets/Arch-banner.png" referenced by the root README.
9. Keep the roadmap authoritative. Maintain project planning and milestone status in the canonical "docs/roadmap.md".
10. Validate documentation automatically. Add internal-link checks and relevant Markdown validation to CI when the CI workflow is introduced.
11. Review documentation with implementation changes. A code change that affects documented behavior must trigger a corresponding documentation review.
12. Do not create empty or speculative documents. A document is created when its subject can be described accurately and maintained reliably.
13. Do not ship undocumented destructive operations. Every operation that can affect boot, login, drivers, or user data must have corresponding warnings and recovery guidance before release.
14. Do not claim automated enforcement before it exists. Planned CI checks, shared validators, and manifest functionality must remain clearly labeled as planned.
15. Preserve existing user state. Documentation must explain when operations overwrite, remove, back up, or preserve existing resources.
16. Keep commands reproducible. Commands must be tested in the supported environment or clearly labeled as illustrative.
17. Keep documentation links valid. Internal links must be checked whenever files are moved or renamed.

---

8. Initial documentation deliverables

The first documentation release should establish these four files:

File| Purpose| Priority
"docs/README.md"| Documentation navigation| High
"docs/architecture/overview.md"| Project architecture| High
"docs/architecture/installer-flow.md"| Installer execution flow| High
"docs/architecture/feature-module-map.md"| Feature-to-module mapping| High

The roadmap migration is also required to establish the agreed documentation layout.

Together, these deliverables establish the documentation foundation before detailed installation, configuration, and recovery guides are introduced.

8.1 Initial acceptance criteria

- The documentation directory follows the approved structure.
- Existing documentation is preserved or deliberately migrated.
- Each initial document has a distinct responsibility.
- Architecture descriptions match current source code.
- The installer flow reflects the actual execution sequence.
- Feature mappings reference existing implementation modules.
- Missing and unavailable features are identified.
- Internal links resolve correctly.
- No unfinished functionality is presented as available.
- The roadmap has one canonical location.
- The feature map is structured for future automated validation without falsely claiming that CI already enforces it.

---

9. Final policy

The proposed documentation structure is the target architecture for HETFS Arch-Hyprland. It does not authorize creating empty, speculative, or inaccurate documents.

Documentation must grow alongside implementation. Each file should be introduced when its subject can be described accurately and maintained reliably.

The governing principle is:

«One subject, one authoritative document, verified content, and clear links between related information.»

Feature availability must be established by verified implementation. Automated enforcement is the intended long-term control, but documentation must never claim that enforcement exists before it is implemented.

---

10. Summary of changes from version 1.1

Change| Reason
Updated roadmap reference to version 1.2| The repository contains a proposed v1.2 roadmap with milestones M0–M7.
Corrected current documentation layout| The existing roadmap and documentation plan are under "docs/architecture/".
Added a deliberate roadmap migration| The target location is "docs/roadmap.md"; duplicate roadmap copies must not be maintained.
Added "development/contributing.md"| Contributors need a dedicated guide for modules, presets, and local validation.
Corrected CI status| No ".github/workflows/" directory currently exists. Automated enforcement remains planned.
Clarified feature-map authority| Markdown must not be treated as a machine-readable contract without an established shared data source or resolver.
Updated preset availability| "default.conf" is usable; "minimal.conf" and "gaming.conf" remain unavailable because the dotfiles module is missing.
Added current Quickshell and AGS implementation context| The repository contains "quickshell.sh" and "ags.sh"; their responsibilities must not be confused.
Corrected logging requirements| Current log files use mode "0600"; rotation remains best-effort.
Expanded uninstaller behavior| Documented existing dry-run, allowlists, configuration backups, and purge functionality.
Corrected CLI requirements| Main-installer options must be documented separately from uninstaller options.
Clarified manifest status| The current uninstaller is not manifest-backed.
Updated implementation phases| Acceptance criteria distinguish existing behavior from future CI and manifest capabilities.
Strengthened source-of-truth rules| Documentation claims must be traceable to verified source files and actual runtime behavior.
