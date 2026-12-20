HETFS Arch-Hyprland Documentation Architecture

Property| Value
Project| HETFS Arch-Hyprland
Document| Documentation Architecture and Standards
Version| 2.0
Status| Proposed
Repository| [hetfs/Arch-hyprland](https://github.com/hetfs/Arch-hyprland)
Canonical engineering roadmap| ""docs/roadmap.md"" (../roadmap.md)
Baseline revision| "aab637cb8a3647626062c16daf4b6f2babdb591e"
Last reviewed| 2026-12-20
Audience| Users, contributors, maintainers, and reviewers

---

1. Purpose

This document defines the documentation architecture, organization, ownership, writing standards, and maintenance requirements for HETFS Arch-Hyprland.

It establishes a consistent documentation system that:

- Helps users install, configure, operate, and troubleshoot the project.
- Explains the architecture and responsibilities of installer components.
- Guides contributors through implementation, testing, and maintenance.
- Establishes authoritative locations for technical information.
- Prevents duplicated, inconsistent, or contradictory documentation.
- Ensures documentation reflects verified implementation behavior.
- Supports incremental documentation development alongside engineering milestones.

The specification applies to all Markdown documentation maintained within the repository.

1.1 Intended audiences

Documentation serves two primary audiences.

Users

People who want to:

- Understand project capabilities and limitations.
- Verify system requirements.
- Install the Arch-Hyprland environment.
- Configure installation presets and optional components.
- Troubleshoot installation problems.
- Recover from unsuccessful system modifications.
- Remove selected installer-managed resources.

Contributors and maintainers

People responsible for:

- Understanding the installer architecture.
- Developing and maintaining installation modules.
- Maintaining presets and feature definitions.
- Reviewing code and documentation changes.
- Running automated and manual tests.
- Managing releases and project maintenance.

1.2 Governing principle

«Documentation describes verified repository behavior, not assumed, intended, or planned behavior.»

Every technical statement must be supported by the current implementation, an authoritative upstream reference, or an explicitly identified engineering decision.

A proposed feature must never be presented as an available feature.

A configuration file's existence does not establish that its functionality is implemented.

1.3 Documentation baseline

The initial documentation specification is based on the repository baseline identified in the document metadata.

The baseline audit identified several issues requiring explicit documentation and engineering attention:

- The "minimal.conf" and "gaming.conf" presets enable "dots=ON", but the referenced "install-scripts/dotfiles-main.sh" module is missing.
- "Global_functions.sh" exists as the tracked shared library, while some installation modules reference "00-functions.sh".
- Automated CI and repository-wide automated testing are not yet established.
- The documentation structure is incomplete.
- The legacy "assets/hyprland-install/scripts/" workflow requires an explicit support decision.

These observations are baseline findings, not permanent architectural requirements. They must be updated when implementation changes are verified.

---

2. Documentation Architecture

The documentation system uses a hierarchical structure organized around user workflows, implementation architecture, system operations, and project maintenance.

2.1 Canonical directory structure

The following structure defines the approved target for "docs/".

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

This structure is the approved target, not a requirement to create every document immediately.

Documents must be introduced when their subjects have sufficient implementation evidence and can be maintained accurately.

2.2 Documentation directory responsibilities

Directory| Responsibility
Root "docs/"| Documentation navigation and engineering planning
"getting-started/"| Installation, prerequisites, and onboarding
"configuration/"| Presets, optional features, and customization
"architecture/"| Internal design, execution flow, and module relationships
"operations/"| Logging, troubleshooting, recovery, and removal
"reference/"| Command-line interfaces, packages, services, and hardware
"development/"| Testing, coding standards, contribution, and releases

2.3 Existing documentation layout

The initial repository layout contains:

docs/
└── architecture/
    ├── documents.md
    └── roadmap.md

The existing documents have the following responsibilities:

File| Responsibility
"docs/architecture/documents.md"| Documentation architecture and standards
"docs/architecture/roadmap.md"| Existing engineering roadmap

The target architecture establishes two canonical documents:

- "docs/architecture/documents.md" remains the documentation specification.
- "docs/roadmap.md" becomes the canonical engineering roadmap.

2.4 Roadmap migration policy

The roadmap migration must preserve engineering decisions, milestone history, and approved project direction.

Required migration procedure:

1. Review the existing roadmap.
2. Reconcile its contents with the approved roadmap revision.
3. Create "docs/roadmap.md" as the canonical location.
4. Update repository links and references.
5. Verify all internal documentation links.
6. Remove the previous roadmap only after successful migration.

Do not maintain two independently edited roadmaps.

The canonical engineering roadmap must preserve the approved milestone structure, M0 through M10, unless a later approved revision explicitly changes it.

2.5 Root README relationship

The root "README.md" remains the primary project entry point.

Its responsibilities include:

- Project introduction.
- Main features and capabilities.
- Installation overview.
- Important compatibility information.
- Essential limitations.
- Links to detailed documentation.

"docs/README.md" serves as the documentation navigation page.

It must not duplicate the root README or become a second project overview.

---

3. Document Responsibilities

Every document must have a distinct purpose, defined scope, and authoritative information source.

3.1 Documentation entry points

Document| Responsibility| Authoritative source
"README.md"| Main project introduction and user entry point| Verified project capabilities
"docs/README.md"| Documentation navigation and reading guide| Documentation structure
"docs/roadmap.md"| Engineering milestones and implementation progress| Approved engineering roadmap
"docs/architecture/documents.md"| Documentation architecture and standards| Approved documentation specification

Scope boundaries:

- The root README introduces the project.
- The documentation index helps readers locate information.
- The roadmap records engineering direction and progress.
- This specification governs documentation maintenance.

3.2 Getting started

Document| Responsibility| Required content
"getting-started/installation.md"| Explain how to obtain and execute the installer| Repository cloning, source review, bootstrap, and installation
"getting-started/requirements.md"| Define supported environments and prerequisites| Arch Linux, Bash, privileges, utilities, and dependencies
"getting-started/first-run.md"| Explain the initial installation experience| Preflight checks, presets, selections, execution, and verification

Installation policy

Manual clone-and-review is the recommended installation method.

The installation guide must explain:

1. Clone the repository.
2. Inspect the repository and installation scripts.
3. Check out the intended revision.
4. Review the relevant prerequisites.
5. Execute "install.sh" explicitly.

The automatic bootstrap must be documented separately as an optional convenience.

Its documented behavior must reflect the actual implementation. The current baseline includes:

- Arch Linux environment validation.
- Git availability checks and installation when missing.
- Repository cloning when no checkout exists.
- Updating an existing clean checkout.
- Refusing to update a checkout containing local modifications or untracked files.
- Launching "install.sh".
- Forwarding supported installer arguments.

The bootstrap must not be described as read-only. It can install Git and modify an existing repository checkout.

3.3 Configuration

Document| Responsibility| Required content
"configuration/presets.md"| Explain preset configuration and selection| Preset files, feature keys, accepted values, validation, and availability
"configuration/features.md"| Describe optional installer features| Functionality, dependencies, limitations, and implementation status
"configuration/customization.md"| Explain supported user customization| Configuration ownership, safe modifications, and persistence

Scope boundaries:

- Presets describe supported combinations of installer features.
- Features explain individual installer capabilities.
- Customization explains supported user modifications.

Preset availability

Preset documentation must reflect the actual implementation.

The baseline availability is:

Preset| Status| Explanation
"default.conf"| Available| Optional dotfiles functionality is disabled
"minimal.conf"| Unavailable| Enables "dots=ON", but its implementation module is missing
"gaming.conf"| Unavailable| Enables "dots=ON", but its implementation module is missing

A preset must not be considered available simply because its configuration file exists.

Availability requires:

1. Valid configuration syntax.
2. Supported feature keys.
3. Valid accepted values.
4. Existing implementation modules for enabled features.
5. Satisfied feature dependencies.
6. Successful validation through the installer.

Preset availability must be updated only after the affected functionality has been implemented and verified.

Feature documentation must link to "architecture/feature-module-map.md".

3.4 Architecture

Document| Responsibility| Required content
"architecture/overview.md"| Explain the overall architecture| Components, ownership, relationships, and design principles
"architecture/installer-flow.md"| Explain installer execution| Entry point, preflight, presets, selection, execution, and completion
"architecture/module-design.md"| Define module implementation conventions| Interfaces, dependencies, shared functions, errors, and idempotency
"architecture/feature-module-map.md"| Map features to implementation modules| Feature keys, module paths, dependencies, and availability

Architecture documentation explains internal design and implementation.

It must not replace user-facing installation or configuration instructions.

Feature-to-module mapping

The feature map must reflect actual implementation relationships.

It must distinguish:

- Implemented features.
- Missing or unavailable features.
- Features with unmet dependencies.
- Hardware-dependent features.
- Features requiring external repository configuration.
- Planned features without an implementation.
- Features requiring additional verification.

Relevant examples include:

Feature| Required architectural information
NVIDIA| Hardware detection, driver selection, kernel headers, and configuration
Nouveau| NVIDIA dependency and blacklist behavior
ASUS ROG| Supported hardware and OGC repository requirement
SDDM theme| SDDM dependency and theme installation
Dotfiles| Required implementation module and configuration ownership

Machine-readable feature mapping

The long-term architecture must support automated feature validation.

A Markdown table alone is not an authoritative machine-readable configuration.

The implementation must establish one canonical feature-to-module data source or shared resolver that can be consumed by the installer and CI.

The Markdown feature map must either:

- Be generated from the canonical source; or
- Be validated against the canonical source.

The eventual validation system must verify that:

1. Every preset feature key is recognized.
2. Every accepted feature value is valid.
3. Every enabled feature resolves to an implementation.
4. Required modules exist.
5. Declared dependencies are satisfied.
6. Missing implementations cause validation failure.

Until this mechanism is implemented and tested, automated feature validation remains a planned capability.

3.5 Operations

Document| Responsibility| Required content
"operations/logging.md"| Explain installer logging| Log locations, permissions, cleanup, and diagnostics
"operations/troubleshooting.md"| Diagnose common failures| Symptoms, causes, diagnostic commands, and solutions
"operations/recovery.md"| Explain system recovery| Drivers, initramfs, bootloader, display manager, and configuration
"operations/uninstallation.md"| Explain removal behavior| Allowlists, selection, backups, limitations, and restoration

Scope boundaries:

- Logging explains recorded installation activity.
- Troubleshooting identifies and diagnoses problems.
- Recovery explains how to restore system functionality.
- Uninstallation explains the removal of selected resources.

Logging

The logging guide must describe verified implementation behavior.

The baseline installer:

- Stores logs under "Install-Logs/".
- Creates session log files with mode "0600".
- Uses a lock file to prevent concurrent installer instances.
- Performs best-effort removal of log files older than 30 days.

The existing cleanup mechanism uses "find" with "-mtime +30" and suppresses errors.

It does not establish deterministic log rotation or explicit rotation reporting.

Do not claim that the log directory is explicitly created with mode "0700" unless the implementation verifies that behavior.

Recovery

Recovery documentation must cover system-level failure conditions relevant to supported installer features.

Required coverage includes:

1. NVIDIA driver failure and TTY recovery.
2. Nouveau blacklist restoration and initramfs regeneration.
3. Bootloader configuration restoration using verified backups.
4. Display-manager conflicts and restoration of the previous login manager.
5. Zsh login-shell restoration.
6. Package database and package-manager failures.
7. Interrupted installation and partially completed configuration changes.

Recovery procedures must:

- Identify prerequisites.
- Explain the failure condition.
- Provide verified diagnostic commands.
- Distinguish user configuration from system configuration.
- Explain the expected recovery result.
- Identify operations requiring elevated privileges.
- Account for differences in hardware and boot configuration.

Do not prescribe unverified package-removal commands, bootloader restoration procedures, or configuration rollback operations.

A generic NVIDIA package-removal command is not a universal recovery procedure.

Uninstallation

The baseline uninstaller uses explicit allowlists. It is not manifest-backed.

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

The baseline implementation does not provide:

- Installation manifest-based ownership verification.
- Complete package attribution.
- Automatic orphan package cleanup.
- Automatic restoration of system-wide driver configuration.
- Display-manager rollback.
- Bootloader restoration.
- Full system rollback.

The uninstaller documentation must distinguish the current allowlist implementation from any future manifest-backed architecture.

3.6 Reference

Document| Responsibility| Required content
"reference/cli.md"| Document command-line interfaces| Options, arguments, examples, and exit codes
"reference/packages.md"| Document package management| Package groups, dependencies, provenance, and removal
"reference/services.md"| Document managed services| Service names, enablement, and ownership
"reference/hardware-compatibility.md"| Document hardware support| GPU support, kernels, drivers, and compatibility limitations

Reference documents provide precise technical information for users and maintainers.

They should prioritize accuracy, consistency, and lookup efficiency.

CLI reference

Document each script's actual command-line interface independently.

The main installer, bootstrap, and uninstaller must not be presented as having identical options.

The baseline uninstaller supports:

- "--help"
- "--list"
- "--packages"
- "--directories"
- "--dry-run"
- "--purge"
- "--yes"

The main installer currently supports help and preset selection. Its source must be checked before documenting additional options.

Do not document "install.sh --dry-run" as available until the functionality is implemented and tested.

Every documented option must include:

- Exact option name.
- Purpose.
- Accepted arguments.
- Default behavior.
- Validation behavior.
- Exit behavior where relevant.
- A verified usage example.

Package reference

Document:

- Official Arch Linux repository installation.
- AUR installation through Yay or Paru.
- Package and package-group verification.
- Dependencies and optional packages.
- Package provenance.
- Installation and removal behavior.

AUR packages execute build scripts. Users must understand that using an AUR helper does not establish that a PKGBUILD is safe.

Do not claim that HETFS independently verifies AUR PKGBUILDs unless such verification is implemented.

3.7 Development

Document| Responsibility| Required content
"development/testing.md"| Explain automated and manual testing| Syntax checks, ShellCheck, fixtures, CI, and VM testing
"development/coding-standards.md"| Define implementation conventions| Bash style, naming, error handling, and safety
"development/contributing.md"| Guide contributors| Repository workflow, module development, and validation
"development/release-process.md"| Document releases| Versioning, release checks, tagging, and release notes

Development documentation must describe actual project development and release practices.

The contribution guide must explain:

1. Repository inspection.
2. Understanding existing module responsibilities.
3. Adding or modifying preset feature keys.
4. Implementing corresponding feature modules.
5. Updating feature-to-module relationships.
6. Validating preset configuration.
7. Running Bash syntax checks.
8. Running ShellCheck when configured.
9. Testing changes in disposable environments.
10. Updating documentation alongside implementation changes.

Do not document CI merge requirements or mandatory status checks until the relevant workflows and repository protections have been configured.

---

4. Documentation Ownership and Cross-Linking

Every technical subject must have one canonical documentation location.

Other documents should link to that source instead of maintaining duplicate explanations.

4.1 Canonical documentation ownership

Subject| Canonical document
Project introduction| "README.md"
Documentation navigation| "docs/README.md"
Engineering milestones| "docs/roadmap.md"
Documentation standards| "docs/architecture/documents.md"
Installation instructions| "docs/getting-started/installation.md"
System requirements| "docs/getting-started/requirements.md"
First-run experience| "docs/getting-started/first-run.md"
Preset definitions| "docs/configuration/presets.md"
Feature descriptions| "docs/configuration/features.md"
User customization| "docs/configuration/customization.md"
Project architecture| "docs/architecture/overview.md"
Installer execution| "docs/architecture/installer-flow.md"
Module conventions| "docs/architecture/module-design.md"
Feature implementation mapping| "docs/architecture/feature-module-map.md"
Logging| "docs/operations/logging.md"
Troubleshooting| "docs/operations/troubleshooting.md"
Recovery procedures| "docs/operations/recovery.md"
Uninstallation behavior| "docs/operations/uninstallation.md"
CLI arguments| "docs/reference/cli.md"
Package provenance| "docs/reference/packages.md"
Service management| "docs/reference/services.md"
Hardware compatibility| "docs/reference/hardware-compatibility.md"
Testing procedures| "docs/development/testing.md"
Coding conventions| "docs/development/coding-standards.md"
Contribution workflow| "docs/development/contributing.md"
Release process| "docs/development/release-process.md"

4.2 Source-of-truth policy

The following rules govern documentation ownership:

1. Every subject has one authoritative documentation location.
2. Related documents link to the authoritative source.
3. Implementation details are verified against their corresponding source files.
4. Configuration examples match the actual configuration files.
5. Documentation changes accompany relevant implementation changes.
6. Conflicting documentation is corrected rather than maintained in parallel.
7. Feature availability is determined by verified implementation.
8. Features with missing required modules must not be described as available.
9. Automated validation remains a planned enforcement mechanism until implemented and tested.
10. Current behavior and approved future requirements must remain clearly distinguishable.
11. Upstream dependencies must be referenced through authoritative project documentation.
12. Historical implementation details must be identified as historical when they no longer apply.

4.3 Cross-linking requirements

Internal documentation links must:

- Use relative paths.
- Point to canonical documents.
- Use descriptive link text.
- Avoid links to temporary or untracked files.
- Be verified whenever files are moved or renamed.

External links should point to authoritative upstream sources whenever practical.

Examples include official Arch Linux documentation, upstream project documentation, and official repository releases.

---

5. Documentation Standards

All Markdown documentation must follow consistent formatting, writing, linking, and content standards.

5.1 Markdown formatting

Standard| Requirement
Format| Markdown
Encoding| UTF-8
Line endings| LF
Headings| One H1 heading per document
Heading hierarchy| H1 → H2 → H3 without skipped levels
Links| Relative paths for repository documentation
Code examples| Fenced code blocks with language identifiers
Commands| Verified against current implementation
Tables| Used for structured information and comparisons
Images| Stored under the repository's appropriate asset directory
File names| Lowercase kebab-case, except established names such as "README.md"
Spacing| Consistent Markdown spacing
Lists| Consistent ordered and unordered list formatting

5.2 Writing conventions

Documentation must:

- Use concise, descriptive headings.
- Prefer direct and unambiguous instructions.
- Maintain consistent technical terminology.
- Explain unfamiliar technical terms when first introduced.
- Avoid duplicating information available elsewhere.
- Distinguish implemented functionality from planned functionality.
- State prerequisites before dependent procedures.
- Include verification steps for operations that change system state.
- Use warnings for operations affecting boot, login, drivers, or user data.
- State implementation limitations explicitly.
- Avoid presenting best-effort behavior as guaranteed behavior.
- Identify commands requiring elevated privileges.
- Explain whether an operation is reversible.
- Use consistent file paths, command names, and configuration identifiers.

Where the installer does not perform an operation, explicitly state that limitation when relevant.

Examples:

- The installer does not automatically run "pacman -Syu".
- The installer does not perform standalone "pacman -Sy".
- The current uninstaller does not perform orphan package cleanup.
- The current uninstaller does not provide manifest-backed removal.
- The project does not guarantee complete system rollback.

5.3 Technical accuracy

Every technical claim must be traceable to an appropriate source.

Preferred evidence sources:

1. Current repository implementation.
2. Current repository configuration and preset files.
3. Automated test results.
4. Verified runtime behavior.
5. Official upstream documentation.
6. Approved architectural decisions.

Do not use an outdated README, old issue comment, or previous implementation as proof of current behavior without verification.

When evidence is incomplete, identify the limitation instead of making assumptions.

5.4 Implementation status terminology

Use the following status terminology consistently.

Status| Meaning
Proposed| Approved for consideration or planned design, but not implemented
In progress| Implementation has started but is incomplete
Implemented| Required code or configuration exists
Verified| Implementation has passed its applicable verification requirements
Unavailable| Functionality cannot currently be used as intended
Blocked| Progress depends on an unresolved issue or prerequisite
Deferred| Intentionally postponed
Deprecated| Supported previously but scheduled for removal
Removed| No longer part of the supported implementation

Implemented does not automatically mean verified.

A feature must not be described as production-ready merely because its source file exists.

5.5 Warnings and safety notices

Use consistent warning levels.

Level| Purpose
Note| Additional context or important clarification
Tip| Optional guidance that improves usability
Warning| Operation that may cause configuration or system disruption
Danger| Destructive or potentially unrecoverable operation

Warnings must identify the affected resource and explain the relevant consequence.

Do not use warning blocks for ordinary information.

5.6 Command examples

Commands must be tested or otherwise verified against the documented implementation.

Every command example must identify:

- The execution context.
- Whether elevated privileges are required.
- Required arguments.
- Expected behavior.
- Important side effects.

Use language-specific fenced code blocks.

For example:

bash ./install.sh --help

Do not imply that a command is supported merely because it is syntactically valid.

5.7 Images and assets

Documentation images must:

- Be stored in an appropriate repository asset directory.
- Use descriptive file names.
- Have meaningful alternative text.
- Be relevant to the accompanying explanation.
- Avoid unnecessary duplication.
- Be updated when the documented interface changes.

Preserve existing project assets unless a deliberate migration is approved.

The existing "assets/Arch-banner.png" must remain available during documentation restructuring.

5.8 Recommended document template

The following template provides a common starting point.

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

Not every document requires every section.

Use only the sections relevant to its purpose.

---

6. Documentation Quality Gates

Documentation must satisfy defined quality requirements before it is considered complete.

6.1 Required validation

Every documentation contribution must undergo the applicable checks.

Validation| Requirement
Markdown syntax| Valid Markdown structure
Heading hierarchy| Correct heading levels
Internal links| All repository links resolve
Code examples| Commands and examples match the implementation
Technical accuracy| Claims are supported by evidence
Terminology| Consistent project terminology
Formatting| Consistent spacing, tables, and code blocks
Safety| Destructive procedures include appropriate warnings
Scope| No duplicated authoritative explanations
Status| Planned and implemented functionality are clearly distinguished

6.2 Automated documentation validation

The project should progressively introduce automated documentation checks.

Planned checks include:

1. Markdown linting.
2. Internal-link validation.
3. Broken reference detection.
4. Code-fence validation.
5. Heading hierarchy validation.
6. Documentation formatting checks.
7. Preset and feature documentation consistency.
8. Documentation coverage for implemented features.

The eventual CI workflow should execute the configured checks automatically.

Until the relevant CI workflows exist and have been tested, these requirements must not be presented as existing automated guarantees.

6.3 Documentation acceptance criteria

A document is complete when:

- Its purpose and scope are clear.
- Its content has an authoritative source.
- Its technical claims have been verified.
- Its examples reflect current implementation.
- Its links resolve correctly.
- Its terminology follows project conventions.
- Its limitations are explicit.
- Its Markdown structure passes applicable checks.
- It does not duplicate another document's authoritative content.

6.4 Documentation review

Documentation changes should be reviewed alongside the associated implementation changes.

Reviewers should verify:

- Technical correctness.
- Completeness.
- Safety implications.
- Compatibility claims.
- Command behavior.
- Internal references.
- Consistency with the engineering roadmap.

A documentation change must not silently introduce a new implementation requirement or change an approved architectural decision.

---

7. Documentation Implementation Phases

Documentation must evolve incrementally alongside verified implementation.

The phases establish delivery order and completion criteria.

They do not require every document to exist before implementation work begins.

Phase 1 — Documentation Foundation

Establish navigation and core architecture references.

Documents

- "docs/README.md"
- "docs/architecture/overview.md"
- "docs/architecture/installer-flow.md"
- "docs/architecture/feature-module-map.md"

Completion criteria

- Documentation navigation is established.
- Project architecture reflects actual implementation.
- Installer execution order is verified.
- Feature-to-module relationships match the repository.
- Feature availability is verified against existing modules.
- Known architectural inconsistencies are documented.
- Internal documentation links resolve correctly.

Phase 2 — User Documentation

Provide the information required to install and configure the project.

Documents

- "docs/getting-started/installation.md"
- "docs/getting-started/requirements.md"
- "docs/getting-started/first-run.md"
- "docs/configuration/presets.md"
- "docs/configuration/features.md"

Completion criteria

- Installation instructions are tested.
- Manual clone-and-review is the recommended method.
- Bootstrap behavior is accurately documented.
- System requirements match the supported environment.
- Preset descriptions match actual configuration files.
- Feature descriptions match implemented functionality.
- Unavailable presets are clearly identified.

Phase 3 — Operational Documentation

Document installation logging, diagnostics, recovery, and uninstallation.

Documents

- "docs/operations/logging.md"
- "docs/operations/troubleshooting.md"
- "docs/operations/recovery.md"
- "docs/operations/uninstallation.md"

Completion criteria

- Logging behavior, permissions, and cleanup limitations are verified.
- Troubleshooting instructions are reproducible.
- Recovery procedures are validated against relevant failure scenarios.
- Uninstallation documentation reflects the current implementation.
- Backup and restoration guarantees are accurately stated.
- Current and future uninstaller capabilities are clearly distinguished.

Phase 4 — Maintainer Documentation

Complete contributor guidance, technical references, and development standards.

Documents

- "docs/architecture/module-design.md"
- "docs/development/testing.md"
- "docs/development/coding-standards.md"
- "docs/development/contributing.md"
- "docs/development/release-process.md"
- Remaining reference documents.
- "docs/configuration/customization.md"

Completion criteria

- Module conventions are documented.
- Testing and validation procedures are reproducible.
- Contribution standards are established.
- Release instructions match the actual release workflow.
- Technical references are verified.
- Customization guidance follows configuration ownership policies.

7.1 Phase completion policy

A phase is not complete simply because its documents exist.

Each document must satisfy its acceptance criteria.

Incomplete documents must remain explicitly identified as incomplete rather than being treated as finished deliverables.

---

8. Implementation and Maintenance Policy

The following requirements govern documentation throughout the project lifecycle.

8.1 Accuracy and verification

1. Document implemented functionality only as implemented.
2. Identify proposed, incomplete, unavailable, and deferred features explicitly.
3. Verify commands and configuration examples against current source files.
4. Verify hardware compatibility claims against authoritative upstream documentation.
5. Distinguish source-level inspection from successful runtime testing.
6. Do not describe a feature as verified without applicable evidence.
7. Update baseline findings when implementation changes.

8.2 Architecture and ownership

8. Maintain one authoritative document for each technical subject.
9. Use cross-links rather than duplicating detailed explanations.
10. Preserve the separation between installer orchestration and installation modules.
11. Document configuration ownership and modification boundaries.
12. Do not imply that independent modules are standalone executables unless verified.
13. Preserve the distinction between project-managed configuration and separate desktop configuration repositories.

8.3 Safety and operations

14. Document destructive operations and their consequences.
15. Provide recovery guidance for operations affecting boot, login, drivers, or user data.
16. Distinguish backups from complete rollback mechanisms.
17. Describe best-effort cleanup accurately.
18. Document package provenance and AUR security considerations.
19. Do not claim that the uninstaller removes every resource created by the installer.
20. Do not document manifest-backed removal until its implementation and migration have been verified.

8.4 Documentation maintenance

21. Keep the root README focused on the project overview.
22. Maintain one canonical engineering roadmap.
23. Preserve existing project assets during documentation restructuring.
24. Validate internal links after moving or renaming documents.
25. Update documentation alongside relevant implementation changes.
26. Avoid speculative documents that cannot yet be maintained accurately.
27. Introduce automated documentation checks as part of the engineering roadmap.
28. Keep current behavior separate from approved future requirements.
29. Review documentation when upstream dependencies change.
30. Remove obsolete instructions when their associated functionality is removed.

---

9. Initial Documentation Deliverables

The first documentation release must establish the core navigation and architecture references.

File| Purpose| Priority
"docs/README.md"| Documentation navigation| High
"docs/architecture/overview.md"| Project architecture| High
"docs/architecture/installer-flow.md"| Installer execution flow| High
"docs/architecture/feature-module-map.md"| Feature-to-module mapping| High

This specification and the canonical engineering roadmap govern the creation and maintenance of these deliverables.

9.1 Initial acceptance criteria

The initial documentation release must satisfy the following requirements:

- The documentation directory follows the approved structure.
- Every initial document has a distinct responsibility.
- Architecture descriptions match current source code.
- Installer execution flow reflects the actual execution sequence.
- Feature mappings reference verified implementation modules.
- Feature availability is accurate.
- Internal documentation links resolve correctly.
- Unimplemented functionality is not presented as available.
- Unverified CLI options are not documented.
- The root README and documentation index have distinct responsibilities.
- The canonical roadmap location is established.
- Documentation follows the approved Markdown standards.

---

10. Governance and Change Management

The documentation specification is a maintained project standard.

Changes to its structure or policies must be deliberate and reviewable.

10.1 Changes requiring specification updates

Update this document when:

- The documentation directory structure changes.
- A new documentation category is introduced.
- Canonical document ownership changes.
- The roadmap location changes.
- Documentation validation requirements change.
- New writing or formatting standards are adopted.
- Documentation governance or maintenance responsibilities change.

Ordinary content corrections do not require a specification version increment.

10.2 Versioning policy

Use semantic document versioning.

Change| Version increment
Major structural or governance changes| Major
New documentation categories or significant requirements| Minor
Clarifications, corrections, and editorial improvements| Patch

The version in the document metadata must reflect the approved specification revision.

10.3 Change approval

Proposed changes must be reviewed for:

- Architectural consistency.
- Compatibility with the existing repository.
- Documentation ownership conflicts.
- Maintenance impact.
- Implementation feasibility.
- Consistency with the engineering roadmap.

Changes must not silently redefine project architecture or override approved engineering decisions.

---

11. Final Policy

This specification defines the target documentation architecture for HETFS Arch-Hyprland.

It establishes how project documentation is organized, maintained, verified, and expanded.

The specification does not authorize:

- Creating empty or speculative documentation.
- Presenting planned features as implemented.
- Publishing unverified installation or recovery instructions.
- Duplicating authoritative technical information.
- Claiming automated checks that do not exist.
- Treating partial configuration backups as complete system rollback.
- Treating source-file existence as proof of working functionality.

Documentation must evolve alongside the implementation.

Every document must have a clear purpose, an authoritative source, verifiable content, and a defined maintenance responsibility.

One subject. One authoritative document. Verified implementation. Consistent documentation.

Feature availability must always derive from actual implementation and applicable verification, not merely from the presence of a preset key or installation script.
