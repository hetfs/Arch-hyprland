HETFS Arch-Hyprland Documentation Plan

Project: HETFS Arch-Hyprland
Document: Documentation Structure and Standards
Version: 1.3
Status: Proposed
Repository: [*hetfs/Arch-hyprland*](https://github.com/hetfs/Arch-hyprland)
Implementation roadmap: "docs/roadmap.md"

---

1. Purpose

This document defines the documentation architecture and standards for HETFS Arch-Hyprland. It establishes a consistent documentation structure, assigns responsibilities to individual documents, identifies authoritative information sources, and prevents duplicated or contradictory content.

The documentation serves two audiences:

- Users: People installing, configuring, operating, and troubleshooting HETFS Arch-Hyprland.
- Contributors and maintainers: People developing, testing, maintaining, and releasing the project.

Documentation must reflect verified implementation behavior. Planned, incomplete, or unavailable functionality must never be presented as implemented.

The current repository provides an example of this requirement: "minimal.conf" and "gaming.conf" enable "dots=ON", but the referenced "install-scripts/dotfiles-main.sh" module is missing. Consequently, the affected presets cannot be considered fully functional.

This limitation must remain accurately documented until the implementation is corrected and verified.

«Governing principle: Documentation describes verified repository behavior, not intended behavior.»

---

2. Documentation Architecture

The following directory structure defines the target architecture for the repository's "docs/" directory.

2.1 Target directory structure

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

2.2 Current repository layout

The existing documentation structure is:

docs/
└── architecture/
    ├── documents.md
    └── roadmap.md

The existing files have the following responsibilities:

- "docs/architecture/documents.md" defines documentation architecture and standards.
- "docs/architecture/roadmap.md" contains the current engineering roadmap.

The target architecture establishes two canonical locations:

- "docs/architecture/documents.md" remains the documentation specification.
- "docs/roadmap.md" becomes the canonical engineering roadmap.

The roadmap migration must be deliberate. Update all references before removing the old file. Do not maintain two independent roadmap copies.

2.3 Structure policy

The documentation structure separates six areas:

1. Documentation navigation and engineering planning.
2. Installation and onboarding.
3. Configuration and feature management.
4. Architecture and implementation design.
5. Operations, troubleshooting, and recovery.
6. Technical reference and development guidance.

This structure is the approved target, not an instruction to create every document immediately. Document creation follows the implementation phases defined in Section 6.

---

3. Document Responsibilities

Every document must have a distinct purpose, defined scope, and authoritative information source.

3.1 Documentation entry point

File| Responsibility| Source of truth
"docs/README.md"| Documentation navigation and reading guide| Documentation structure
"docs/roadmap.md"| Engineering milestones, implementation status, and planned work| Approved project roadmap
"docs/architecture/documents.md"| Documentation architecture, ownership, and standards| Approved documentation specification

Scope boundaries:

- "docs/README.md" provides navigation without duplicating the root README.
- "docs/roadmap.md" tracks engineering work and milestone progress.
- "documents.md" governs documentation structure and maintenance.
- The roadmap must distinguish proposed, in-progress, completed, and deferred work.

The roadmap must retain the approved milestone structure, M0 through M10, unless a subsequent revision explicitly changes it.

3.2 Getting started

File| Responsibility| Required content
"getting-started/installation.md"| Explain how to obtain and execute the installer| Repository cloning, source review, installation methods, and execution
"getting-started/requirements.md"| Define supported environments and prerequisites| Arch Linux, Bash 4.4+, sudo, pacman, network access, and required utilities
"getting-started/first-run.md"| Explain the initial installation experience| Preflight checks, preset selection, prompts, execution stages, and verification

Scope boundaries:

- Installation explains how to obtain and execute the project.
- Requirements identify dependencies and supported environments.
- First-run explains the installation experience and expected results.

Installation policy

Manual clone-and-review must be the recommended installation method.

The installation guide must explain the following workflow:

1. Clone the repository.
2. Review the repository and installation scripts.
3. Check out the intended revision.
4. Execute "install.sh" explicitly.

The automatic bootstrap must be documented separately as an optional convenience method.

Its current implementation:

- Validates the Arch Linux environment.
- Installs Git when missing.
- Clones the repository when no checkout exists.
- Updates an existing clean checkout.
- Refuses to update a checkout containing local modifications or untracked files.
- Launches "install.sh".

Bootstrap must not be described as read-only. It can install Git and modify an existing repository checkout.

3.3 Configuration

File| Responsibility| Required content
"configuration/presets.md"| Explain preset configuration and selection| Available presets, feature keys, accepted values, selection rules, and availability
"configuration/features.md"| Describe optional installer features| Feature descriptions, dependencies, behavior, limitations, and implementation status
"configuration/customization.md"| Explain supported user customization| Configuration ownership, safe modifications, and persistence

Scope boundaries:

- Presets describe supported combinations of installer features.
- Features explain individual installer capabilities.
- Customization explains supported modifications without compromising project-managed configuration.

Preset availability

Preset documentation must reflect the actual implementation.

The current baseline is:

Preset| Current status| Reason
"default.conf"| Available| Optional features, including dotfiles, are disabled
"minimal.conf"| Unavailable| Enables "dots=ON", but its implementation module is missing
"gaming.conf"| Unavailable| Enables "dots=ON", but its implementation module is missing

A configuration file's existence does not establish that its preset is functional.

The affected presets must not be presented as available until their enabled features have corresponding implementations.

Feature descriptions must reference "architecture/feature-module-map.md", which records implementation status and module relationships.

3.4 Architecture

File| Responsibility| Required content
"architecture/overview.md"| Describe the overall project architecture| Components, responsibilities, relationships, and design principles
"architecture/installer-flow.md"| Explain installer execution order| Entry point, preflight, preset loading, selection, module execution, and completion
"architecture/module-design.md"| Define module implementation conventions| Inputs, outputs, dependencies, error handling, and idempotency
"architecture/feature-module-map.md"| Map preset features to implementation modules| Feature keys, module paths, dependencies, preconditions, and implementation status

Architecture documentation explains internal design and implementation. It must not replace user-facing installation or configuration instructions.

Feature-to-module mapping

The feature map must represent the actual installer implementation and distinguish:

- Implemented features.
- Missing or unavailable features.
- Features with unmet dependencies.
- Hardware-dependent features.
- Features requiring external repository configuration.
- Planned features without an implementation.

Relevant examples include:

- NVIDIA driver installation and GPU compatibility.
- Nouveau blacklisting and its dependency on NVIDIA driver availability.
- ASUS ROG utilities and their OGC repository requirement.
- SDDM theme installation and its dependency on SDDM.
- Dotfiles installation and its missing implementation module.

Machine-readable feature mapping

The feature map must eventually support automated validation.

A Markdown table alone is not an authoritative machine-readable configuration.

The implementation must establish one canonical feature-to-module data source or shared resolver that can be consumed by both the installer and CI.

The Markdown feature map should be generated from that source or validated against it.

CI must eventually verify that every enabled preset feature resolves to an existing implementation module.

Until this mechanism is implemented and tested, it remains a planned requirement rather than an existing guarantee.

3.5 Operations

File| Responsibility| Required content
"operations/logging.md"| Explain installer logging| Log locations, permissions, rotation, and diagnostic information
"operations/troubleshooting.md"| Help diagnose common failures| Symptoms, possible causes, diagnostic commands, and solutions
"operations/recovery.md"| Explain how to restore system functionality| Driver, initramfs, bootloader, display-manager, shell, and configuration recovery
"operations/uninstallation.md"| Explain removal of installer-managed resources| Current removal behavior, ownership limitations, dry-run, backup, and restoration

Scope boundaries:

- Logging explains how installation activity is recorded.
- Troubleshooting focuses on identifying and diagnosing problems.
- Recovery explains how to restore system functionality.
- Uninstallation explains how to remove selected resources.

Logging

The logging guide must describe verified implementation behavior.

The current installer:

- Stores logs under "Install-Logs/".
- Creates session log files with mode "0600".
- Uses a lock file to prevent concurrent installer instances.
- Performs best-effort removal of log files older than 30 days.

The existing cleanup mechanism uses "find" with "-mtime +30" and suppresses errors. It does not establish deterministic rotation or explicit rotation reporting.

Do not claim that the log directory is explicitly created with mode "0700" unless the implementation verifies that behavior.

Update the documentation when logging and rotation guarantees change.

Recovery

Recovery documentation must cover system-level failure conditions relevant to supported features.

Required coverage includes:

1. NVIDIA driver failure and TTY recovery.
2. Nouveau blacklist restoration and initramfs regeneration.
3. Bootloader configuration restoration using verified backups.
4. Display-manager conflicts and restoration of the previous login manager.
5. Zsh login-shell restoration.
6. Package database and package-manager failures.
7. Interrupted installation and partially completed configuration changes.

Recovery instructions must be based on verified implementation behavior and account for differences in system configuration.

Do not prescribe unverified package-removal commands, bootloader restoration procedures, or configuration rollback operations.

A generic NVIDIA package-removal command is not a universal recovery procedure.

Uninstallation

The current uninstaller uses explicit allowlists. It is not manifest-backed.

Its identified capabilities include:

- Explicit package and configuration-directory allowlists.
- Interactive and command-line selection.
- "--list" for displaying selectable resources.
- "--dry-run" for previewing operations.
- "--packages" and "--directories" for explicit selections.
- "--purge" for permanent configuration-directory deletion.
- "--yes" for skipping confirmation when explicit selections are provided.
- Package removal through one "pacman -Rns" transaction.
- Configuration-directory backup by default.
- Backup storage under "~/.config-backups/".
- Symbolic-link checks for configuration roots and selected targets.
- Exit codes for success, operational failure, and usage errors.

The current implementation does not provide:

- Installation manifest-based ownership verification.
- Complete package attribution.
- Automatic orphan package cleanup.
- Automatic restoration of system-wide driver configuration.
- Display-manager rollback.
- Bootloader restoration.
- Full system rollback.

Documentation must describe this implementation until the manifest and uninstaller migration have been completed and tested.

3.6 Reference

File| Responsibility| Required content
"reference/cli.md"| Document command-line interfaces| Options, arguments, examples, exit codes, and supported dry-run behavior
"reference/packages.md"| Document package installation behavior| Package groups, optional dependencies, package provenance, and removal behavior
"reference/services.md"| Document managed services| Service names, enablement behavior, and ownership
"reference/hardware-compatibility.md"| Document hardware support and limitations| NVIDIA, Nouveau, kernel requirements, and known compatibility constraints

Reference documents provide precise technical information for users and maintainers. They should prioritize accuracy and lookup efficiency.

CLI reference

Document each script's actual command-line interface independently.

The main installer and uninstaller must not be presented as having identical options.

The current uninstaller supports:

- "--help"
- "--list"
- "--packages"
- "--directories"
- "--dry-run"
- "--purge"
- "--yes"

The main installer currently supports help and preset selection. Its source must be checked before documenting additional options.

Do not document "install.sh --dry-run" as available until the functionality is implemented and tested.

Package reference

Document:

- Official Arch Linux repository package installation.
- AUR package installation through Yay or Paru.
- Package and group verification.
- Package removal behavior.
- Dependencies and package provenance.

AUR packages execute build scripts. Users must understand that using an AUR helper does not establish that a PKGBUILD is safe.

Do not claim that HETFS independently verifies AUR PKGBUILDs unless such verification is implemented.

3.7 Development

File| Responsibility| Required content
"development/testing.md"| Document automated and manual testing| Syntax checks, ShellCheck, fixtures, CI, and virtual-machine testing
"development/coding-standards.md"| Define code conventions| Bash style, naming, error handling, comments, and safety
"development/contributing.md"| Guide new contributors| Repository workflow, preset changes, module development, and local validation
"development/release-process.md"| Document the release workflow| Versioning, release checks, tagging, and release notes

Development documentation describes the actual development and release processes.

The contribution guide must explain:

- Repository inspection.
- Adding or modifying preset feature keys.
- Implementing corresponding feature modules.
- Updating the feature-to-module mapping.
- Validating presets locally.
- Running shell syntax checks.
- Running ShellCheck when configured.
- Testing changes in disposable environments.
- Updating documentation alongside implementation changes.

Do not document CI merge requirements or mandatory status checks until the relevant workflows and repository protections have been configured.

---

4. Documentation Ownership and Cross-Linking

Every technical subject must have one canonical document. Other documents should reference that source instead of maintaining duplicate explanations.

4.1 Canonical documentation ownership

Subject| Canonical document
Documentation navigation| "docs/README.md"
Engineering milestones| "docs/roadmap.md"
Documentation standards| "docs/architecture/documents.md"
Installation instructions| "getting-started/installation.md"
System requirements| "getting-started/requirements.md"
First-run experience| "getting-started/first-run.md"
Preset definitions| "configuration/presets.md"
Feature descriptions| "configuration/features.md"
User customization| "configuration/customization.md"
Project architecture| "architecture/overview.md"
Installer execution| "architecture/installer-flow.md"
Module conventions| "architecture/module-design.md"
Feature implementation mapping| "architecture/feature-module-map.md"
Logging| "operations/logging.md"
Troubleshooting| "operations/troubleshooting.md"
Recovery procedures| "operations/recovery.md"
Uninstallation behavior| "operations/uninstallation.md"
CLI arguments| "reference/cli.md"
Package provenance| "reference/packages.md"
Service management| "reference/services.md"
Hardware compatibility| "reference/hardware-compatibility.md"
Testing procedures| "development/testing.md"
Coding conventions| "development/coding-standards.md"
Contribution workflow| "development/contributing.md"
Release process| "development/release-process.md"

4.2 Source-of-truth policy

The following rules govern documentation ownership:

1. Every subject has one authoritative documentation location.
2. Related documents link to the authoritative source.
3. Implementation details are verified against their corresponding source files.
4. Configuration examples match the actual configuration files.
5. Documentation changes accompany relevant implementation changes.
6. Conflicting documentation is corrected rather than maintained in parallel.
7. Feature availability is determined by verified implementation, not merely by the presence of a preset key.
8. Features with missing required modules must not be described as available.
9. Automated feature validation remains a planned enforcement mechanism until implemented.
10. Current behavior and approved future requirements must remain clearly distinguishable.

---

5. Documentation Standards

All Markdown documentation must follow consistent formatting, linking, and content standards.

5.1 Formatting standards

Standard| Requirement
Format| Markdown
Headings| One H1 heading per document
Heading hierarchy| H1 → H2 → H3, without skipping levels
Links| Relative links for repository documentation
Code examples| Fenced code blocks with language identifiers
Commands| Verified against the documented implementation
Tables| Used for structured information and comparisons
Images| Stored under the repository's "assets/" directory
File names| Lowercase kebab-case, except established names such as "README.md"
Line endings| LF
Encoding| UTF-8
Whitespace| Consistent Markdown spacing

5.2 Writing conventions

- Use concise, descriptive headings.
- Prefer direct and unambiguous instructions.
- Maintain consistent terminology.
- Explain technical terms when first introduced.
- Avoid repeating information available in another document.
- Distinguish implemented functionality from planned functionality.
- State prerequisites before procedures that depend on them.
- Include verification steps for operations that change system state.
- Use warnings for operations affecting boot, login, drivers, or user data.
- State implementation limitations explicitly.
- Avoid presenting best-effort behavior as guaranteed behavior.
- Identify commands requiring elevated privileges.
- Explain whether an operation is reversible.

Where the installer does not perform an operation, explicitly state that limitation when relevant.

Examples:

- The installer does not automatically run "pacman -Syu".
- The installer does not perform standalone "pacman -Sy".
- The current uninstaller does not perform orphan package cleanup.
- The current uninstaller does not provide manifest-backed removal.
- The project does not guarantee complete system rollback.

5.3 Recommended document template

The following template provides a common starting point:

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

Not every document requires every section. Use only the sections relevant to its purpose.

---

6. Documentation Implementation Phases

Documentation must be introduced incrementally alongside verified implementation.

The phases establish delivery order and completion criteria. They do not require every document to be created before implementation work begins.

Phase 1 — Documentation Foundation

Establish documentation navigation and core architecture references.

Create:

- "docs/README.md"
- "docs/architecture/overview.md"
- "docs/architecture/installer-flow.md"
- "docs/architecture/feature-module-map.md"

Completion criteria:

- Documentation navigation is established.
- Project architecture reflects the actual implementation.
- Installer execution order is verified.
- Feature-to-module relationships match the repository.
- Feature availability is verified against existing modules.

Phase 2 — User Documentation

Provide the information required to install and configure the project.

Create:

- "docs/getting-started/installation.md"
- "docs/getting-started/requirements.md"
- "docs/getting-started/first-run.md"
- "docs/configuration/presets.md"
- "docs/configuration/features.md"

Completion criteria:

- Installation instructions are tested, with manual clone-and-review as the recommended method.
- Requirements match the supported environment.
- Preset descriptions match the actual configuration files.
- Feature descriptions match implemented functionality.
- Preset availability is accurately stated.

Phase 3 — Operational Documentation

Document installation logging, diagnostics, uninstallation, and recovery.

Create:

- "docs/operations/logging.md"
- "docs/operations/troubleshooting.md"
- "docs/operations/recovery.md"
- "docs/operations/uninstallation.md"

Completion criteria:

- Logging behavior, permissions, and rotation limitations are verified.
- Troubleshooting instructions are reproducible.
- Recovery procedures are tested against relevant failure scenarios.
- Uninstallation documentation reflects the current allowlist-based implementation.
- Existing and future uninstaller capabilities are clearly distinguished.

Phase 4 — Maintainer Documentation

Complete contributor guidance and technical references.

Create:

- "docs/architecture/module-design.md"
- "docs/development/testing.md"
- "docs/development/coding-standards.md"
- "docs/development/contributing.md"
- "docs/development/release-process.md"
- Remaining reference documents.
- "docs/configuration/customization.md"

Completion criteria:

- Module conventions are documented.
- Testing and validation procedures are reproducible.
- Contribution standards are established.
- Release instructions match the actual release workflow.
- Technical references are verified.
- Customization guidance follows the project's ownership policy.

---

7. Implementation and Maintenance Policy

The following requirements govern documentation throughout the project lifecycle.

1. Document implemented functionality: Planned features must be identified as proposed, in progress, or unavailable.
2. Verify before publishing: Commands, configuration examples, and procedures must be checked against the current implementation.
3. Respect feature availability: Missing or incomplete modules must not be presented as available.
4. Respect uninstaller maturity: Manifest-backed removal must not be documented as implemented until the manifest and migration have been tested.
5. Verify hardware claims: NVIDIA and Nouveau compatibility statements must be supported by authoritative upstream documentation.
6. Avoid duplicated configuration data: Preset values should be derived from actual configuration files wherever practical.
7. Keep the root README focused: "README.md" remains the primary project overview and user entry point.
8. Preserve existing project assets: Retain the existing banner at "assets/Arch-banner.png".
9. Maintain one canonical roadmap: Engineering planning and milestone status belong in "docs/roadmap.md".
10. Validate documentation automatically: Introduce internal-link checks and relevant Markdown validation into CI.
11. Review documentation with implementation changes: Changes affecting documented behavior require a corresponding documentation review.
12. Avoid speculative documents: Create documents only when their subjects can be described accurately and maintained reliably.
13. Document destructive operations: Operations affecting boot, login, drivers, or user data require corresponding recovery documentation before release.
14. Represent limitations honestly: Rotation, cleanup, backup, and recovery guarantees must match verified implementation behavior.
15. Separate current and planned behavior: Documentation describes current implementation until approved roadmap requirements are delivered.
16. Verify CLI options: Document an option only after confirming its implementation and behavior in the current source.

---

8. Initial Documentation Deliverables

The first documentation release must establish the core navigation and architecture references.

File| Purpose| Priority
"docs/README.md"| Documentation navigation| High
"docs/architecture/overview.md"| Project architecture| High
"docs/architecture/installer-flow.md"| Installer execution flow| High
"docs/architecture/feature-module-map.md"| Feature-to-module mapping| High

These documents establish the foundation for subsequent installation, configuration, operational, and development guides.

8.1 Initial acceptance criteria

- The documentation directory follows the approved structure.
- Each initial document has a distinct responsibility.
- Architecture descriptions match the current source code.
- Installer execution flow reflects the actual execution sequence.
- Feature mappings reference verified implementation modules.
- Feature availability is accurate.
- Internal documentation links resolve correctly.
- Unimplemented functionality is not presented as available.
- Unverified CLI options are not documented.
- The documentation follows the approved formatting standards.

---

9. Final Policy

The documentation architecture defined in this specification is the target structure for HETFS Arch-Hyprland. It does not authorize creating empty, speculative, or inaccurate documents.

Documentation must evolve alongside implementation. Each document should be introduced when its subject can be described accurately, verified against the repository, and maintained reliably.

All contributors and maintainers must follow the ownership, cross-linking, verification, and maintenance requirements established in this specification.

One subject. One authoritative document. Verified content. Clear relationships.

Feature availability must always derive from actual module implementation, not merely from the presence of a preset key.
