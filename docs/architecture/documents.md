HETFS Arch-Hyprland Documentation Plan

Project: HETFS Arch-Hyprland
Document: Documentation Structure and Standards
Version: 1.0
Status: Proposed

1. Purpose

This document defines the proposed documentation architecture for HETFS Arch-Hyprland.

Its purpose is to establish a consistent documentation structure, assign clear responsibilities to individual documents, identify authoritative sources of information, and prevent duplicated or contradictory content.

The documentation must serve two audiences:

- Users: People installing, configuring, operating, and troubleshooting HETFS Arch-Hyprland.
- Contributors and maintainers: People developing, testing, maintaining, and releasing the project.

Documentation must reflect the actual implementation. Planned or incomplete functionality must not be presented as available.

2. Documentation architecture

The following structure is the proposed target for the repository's "docs/" directory.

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
    └── release-process.md

The structure separates user guidance, configuration, internal architecture, operational procedures, technical reference material, and contributor documentation.

It is a target structure, not a requirement to create every file immediately.

3. Document responsibilities

Each document must have a clearly defined purpose and scope.

3.1 Documentation entry point

File| Responsibility| Source of truth
"docs/README.md"| Documentation navigation and reading guide| Documentation structure
"docs/roadmap.md"| Project milestones, implementation status, and planned work| Approved project roadmap

Scope boundaries:

- "docs/README.md" serves as the documentation index. It must not duplicate the root "README.md".
- "docs/roadmap.md" describes planned and ongoing engineering work. It must distinguish proposed, in-progress, completed, and deferred items.

3.2 Getting started

File| Responsibility| Required content
"getting-started/installation.md"| Explain how to obtain and execute the installer| Repository cloning, source review, installation commands, and execution
"getting-started/requirements.md"| Define supported environments and prerequisites| Arch Linux, Bash, sudo, pacman, network access, and dependencies
"getting-started/first-run.md"| Explain the initial installation experience| Preflight checks, preset selection, prompts, execution stages, and verification

Scope boundaries:

Installation explains how to start the installer. Requirements define what must be available beforehand. First-run explains what users should expect during and after installation.

3.3 Configuration

File| Responsibility| Required content
"configuration/presets.md"| Explain preset configuration and selection| Available presets, feature keys, accepted values, and selection
"configuration/features.md"| Describe optional installer features| Feature descriptions, dependencies, behavior, and limitations
"configuration/customization.md"| Explain supported user customization| Configuration ownership, safe modifications, and persistence

Scope boundaries:

- Presets describe combinations of installer features.
- Features explain individual capabilities.
- Customization explains how users can adapt the resulting environment without compromising managed configuration.

3.4 Architecture

File| Responsibility| Required content
"architecture/overview.md"| Describe the overall project architecture| Components, responsibilities, relationships, and design principles
"architecture/installer-flow.md"| Explain installer execution order| Entry point, preflight, preset loading, module execution, and completion
"architecture/module-design.md"| Define module implementation conventions| Inputs, outputs, dependencies, error handling, and idempotency
"architecture/feature-module-map.md"| Map preset features to implementation modules| Feature keys, module paths, dependencies, and implementation status

Scope boundaries:

Architecture documentation explains how the project is designed and implemented. It must not replace user-facing installation or configuration instructions.

The feature-to-module map must reflect the actual installer implementation. It should eventually support automated validation rather than become an independently maintained list of potentially inconsistent information.

3.5 Operations

File| Responsibility| Required content
"operations/logging.md"| Explain installer logging| Log locations, permissions, rotation, and diagnostic information
"operations/troubleshooting.md"| Help diagnose common failures| Symptoms, possible causes, diagnostic commands, and solutions
"operations/recovery.md"| Explain how to restore system functionality after failed changes| Driver, initramfs, display-manager, and configuration recovery
"operations/uninstallation.md"| Explain how to remove installer-managed resources| Manifest, dry-run, ownership, removal, and restoration

Scope boundaries:

- Troubleshooting focuses on identifying and diagnosing problems.
- Recovery focuses on restoring system functionality.
- Uninstallation focuses on intentionally removing installer-managed resources.

Uninstallation instructions must reflect the actual ownership and recovery mechanisms implemented by the project.

3.6 Reference

File| Responsibility| Required content
"reference/cli.md"| Document the command-line interface| Options, arguments, examples, and exit codes
"reference/packages.md"| Document package installation behavior| Package groups, optional dependencies, and package provenance
"reference/services.md"| Document managed services| Service names, enablement behavior, and ownership
"reference/hardware-compatibility.md"| Document hardware support and limitations| NVIDIA, Nouveau, kernel requirements, and known compatibility constraints

Scope boundaries:

Reference documents provide precise technical information for users and maintainers. They should prioritize accuracy and lookup efficiency over lengthy tutorials.

3.7 Development

File| Responsibility| Required content
"development/testing.md"| Document automated and manual testing| Syntax checks, ShellCheck, fixtures, CI, and virtual-machine testing
"development/coding-standards.md"| Define contribution conventions| Bash style, naming, error handling, comments, and safety
"development/release-process.md"| Document the release workflow| Versioning, release checks, tagging, and release notes

Scope boundaries:

Development documentation is intended for contributors and maintainers. It must describe the project's actual development and release processes.

4. Documentation ownership and cross-linking

Each technical subject must have one canonical document.

Other documents should link to the canonical source instead of duplicating its content.

Subject| Canonical document| Cross-linking guidance
Installation commands| "getting-started/installation.md"| Link to the installation guide
System requirements| "getting-started/requirements.md"| Link to prerequisites
Preset definitions| "configuration/presets.md"| Reference preset documentation
Feature descriptions| "configuration/features.md"| Link to the implementation map
Feature implementation| "architecture/feature-module-map.md"| Reference module documentation
Installer execution| "architecture/installer-flow.md"| Link to module design
CLI arguments| "reference/cli.md"| Link to the CLI reference
Recovery procedures| "operations/recovery.md"| Link to recovery instructions
Package ownership| "reference/packages.md"| Reference uninstallation policy
Contribution standards| "development/coding-standards.md"| Link to contributor conventions

4.1 Source-of-truth policy

The following rules apply:

1. Each subject has one authoritative documentation location.
2. Related documents link to the authoritative source.
3. Implementation details must be verified against the corresponding source files.
4. Configuration examples must match the actual configuration files.
5. Documentation changes must accompany relevant implementation changes.
6. Conflicting documentation must be corrected rather than maintained in parallel.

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
File names| Lowercase kebab-case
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

5.2 Recommended document template

Use the following template when appropriate:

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

6. Documentation implementation phases

Documentation should be introduced incrementally alongside verified implementation.

Phase 1 — Documentation foundation

Establish the documentation entry point and core architecture references.

Create:

- "docs/README.md"
- "docs/architecture/overview.md"
- "docs/architecture/installer-flow.md"
- "docs/architecture/feature-module-map.md"

Completion criteria:

- Documentation navigation is established.
- Project architecture is accurately described.
- Installer execution order is verified.
- Feature-to-module relationships reflect the actual repository.

Phase 2 — User documentation

Provide the information required to install and configure the project.

Create:

- "docs/getting-started/installation.md"
- "docs/getting-started/requirements.md"
- "docs/configuration/presets.md"
- "docs/configuration/features.md"

Completion criteria:

- Installation instructions are tested.
- Requirements match the supported environment.
- Preset descriptions match the actual preset files.
- Feature descriptions match implemented functionality.

Phase 3 — Operational documentation

Document system operations, diagnostics, and recovery.

Create:

- "docs/operations/logging.md"
- "docs/operations/troubleshooting.md"
- "docs/operations/recovery.md"
- "docs/operations/uninstallation.md"

Completion criteria:

- Logging behavior is verified.
- Troubleshooting instructions are reproducible.
- Recovery procedures are tested.
- Uninstallation documentation reflects implemented ownership and restoration behavior.

Phase 4 — Maintainer documentation

Complete contributor and technical reference material.

Create:

- "docs/architecture/module-design.md"
- "docs/development/testing.md"
- "docs/development/coding-standards.md"
- "docs/development/release-process.md"
- Remaining reference documents.

Completion criteria:

- Module conventions are documented.
- Validation and testing procedures are reproducible.
- Contribution standards are established.
- Release instructions match the actual release workflow.
- Technical references are verified.

7. Implementation and maintenance rules

The following rules govern documentation creation and maintenance.

1. Document implemented functionality only. Planned features must be identified as proposed or in progress.
2. Verify before publishing. Commands, configuration examples, and procedures must be checked against the current implementation.
3. Respect feature availability. Do not describe missing or incomplete modules as available.
4. Respect uninstaller maturity. Do not document manifest-backed removal until the manifest and uninstaller have been implemented and tested.
5. Verify hardware claims. NVIDIA and Nouveau compatibility statements must be supported by authoritative upstream documentation.
6. Avoid duplicated configuration data. Preset values should be derived from the actual preset files wherever practical.
7. Keep the root README focused. The root "README.md" remains the primary project overview and user entry point.
8. Preserve existing project assets. Retain the existing banner at "assets/Arch-banner.png".
9. Keep the roadmap authoritative. Maintain project planning and milestone status in "docs/roadmap.md".
10. Validate documentation automatically. Add internal-link checks and relevant Markdown validation to CI.
11. Review documentation with implementation changes. A code change that affects documented behavior must trigger a corresponding documentation review.

8. Initial documentation deliverables

The first documentation release should establish the following four files:

File| Purpose| Priority
"docs/README.md"| Documentation navigation| High
"docs/architecture/overview.md"| Project architecture| High
"docs/architecture/installer-flow.md"| Installer execution flow| High
"docs/architecture/feature-module-map.md"| Feature-to-module mapping| High

Together, these documents establish the project's documentation foundation before detailed installation, configuration, and recovery guides are introduced.

Initial acceptance criteria

- The documentation directory follows the approved structure.
- Each initial document has a distinct responsibility.
- Architecture descriptions match the current source code.
- The installer flow reflects the actual execution sequence.
- Feature mappings reference existing implementation modules.
- Internal links resolve correctly.
- No unfinished functionality is presented as available.

9. Final policy

The proposed documentation structure is the target architecture for HETFS Arch-Hyprland. It does not authorize creating empty, speculative, or inaccurate documents.

Documentation must grow alongside the implementation. Each file should be introduced when its subject can be described accurately and maintained reliably.

The governing principle is simple: one subject, one authoritative document, verified content, and clear links between related information.
