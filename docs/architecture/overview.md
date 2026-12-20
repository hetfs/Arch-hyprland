HETFS Arch-Hyprland Architecture Overview

Property| Value
Project| HETFS Arch-Hyprland
Document| Architecture Overview
Version| 1.0
Status| Proposed
Repository| "hetfs/Arch-hyprland" (https://github.com/hetfs/Arch-hyprland)
Baseline revision| "e953c6c5a736727d876f2340e3bad1f1fcbbbcc1"
Last reviewed| 2026-12-20
Documentation specification| "docs/architecture/documents.md" (documents.md)
Audience| Contributors, maintainers, reviewers, and technical users

---

1. Purpose

This document describes the architecture of HETFS Arch-Hyprland.

It establishes a shared understanding of:

- The project's architectural boundaries.
- The responsibilities of its major components.
- The relationships between installer entry points, shared functions, installation modules, and external configuration repositories.
- The ownership of system resources and user-level configuration.
- The design principles governing installation and configuration operations.
- The distinction between implemented functionality and planned improvements.

This document provides an architectural overview. It does not replace detailed implementation specifications, installation instructions, module documentation, or operational procedures.

1.1 Project scope

HETFS Arch-Hyprland is a modular Bash-based installer for configuring an existing Arch Linux installation with the Hyprland desktop environment.

It provides:

- System package installation.
- Desktop environment provisioning.
- Hardware-aware installation options.
- Optional feature installation.
- Installation presets.
- Shared package-management functions.
- External configuration integration.
- Installation logging and status reporting.
- Selective uninstallation.

The project does not install Arch Linux itself.

1.2 Architectural objective

The architecture aims to make system provisioning predictable, modular, maintainable, and recoverable.

The implementation must:

1. Keep installation orchestration separate from feature implementation.
2. Maintain explicit ownership of managed resources.
3. Validate inputs and dependencies before performing operations.
4. Preserve existing user configuration.
5. Avoid unnecessary system modifications.
6. Report failures accurately.
7. Support automated validation and repeatable testing.
8. Integrate external configuration repositories without duplicating their responsibilities.

1.3 Governing principle

«Arch-Hyprland owns system provisioning and integration. External configuration repositories own their respective user-level configuration.»

This boundary applies to implementation, deployment, maintenance, and future architectural changes.

---

2. Architectural Model

HETFS Arch-Hyprland uses a modular installer architecture coordinated by a central Bash entry point.

The main installer controls execution, while specialized scripts implement individual installation responsibilities.

2.1 High-level architecture

                         HETFS Arch-Hyprland
                                  |
                  +---------------+---------------+
                  |               |               |
             Bootstrap       Main Installer    Uninstaller
             auto-install.sh    install.sh     uninstall.sh
                  |               |               |
                  |        +------+-------+       |
                  |        |              |       |
                  |    Preflight     Configuration |
                  |        |          and Selection|
                  |        |              |       |
                  |        +------+-------+       |
                  |               |               |
                  |        Feature Registry       |
                  |               |               |
                  |        +------+-------+       |
                  |        |              |       |
                  |    Core Modules   Optional Modules
                  |        |              |
                  |        +------+-------+
                  |               |
                  |       Global_functions.sh
                  |               |
                  |        System Packages
                  |        Services and Desktop
                  |        Integration Resources
                  |
                  +------> Repository Checkout

                         External Integration
                                  |
                           dotfiles-main.sh
                                  |
                               chezmoi
                                  |
                         hetfs/archdotfiles
                                  |
                         User Configuration

The diagram represents the major responsibilities and relationships. It does not represent every function call or installation dependency.

2.2 Architectural layers

Layer| Main component| Responsibility
Bootstrap| "auto-install.sh"| Prepare the repository and launch the installer
Orchestration| "install.sh"| Validate, configure, coordinate, and report installation
Shared services| "Global_functions.sh"| Provide reusable installation functions
Core provisioning| Core installation modules| Install the base desktop environment
Optional provisioning| Feature modules| Implement selected optional features
External integration| "dotfiles-main.sh"| Coordinate deployment from the approved external source
Removal| "uninstall.sh"| Remove explicitly selected allowlisted resources
Validation| GitHub Actions and tests| Check source integrity and regression behavior

Each layer must maintain its own responsibilities. Cross-layer operations should use explicit interfaces rather than duplicated implementations.

---

3. Repository Responsibilities

The repository follows a separation-of-responsibilities model.

3.1 Main installer

The main entry point is:

"install.sh"

It is responsible for:

- Bash version validation.
- Arch Linux environment validation.
- Privilege and prerequisite checks.
- Argument parsing.
- Runtime state initialization.
- Installation preset loading.
- Interactive and non-interactive selection.
- Hardware detection.
- Display-manager detection.
- Feature dependency validation.
- Installation ordering.
- Module execution.
- Logging and output capture.
- Dry-run coordination.
- System update policy.
- Final installation status.

The main installer maintains the feature registry and determines which modules are executed.

It should not become a collection of independent feature implementations.

3.2 Bootstrap

The optional bootstrap entry point is:

"auto-install.sh"

It prepares the installation repository and launches the main installer.

Its responsibilities include:

- Validating the bootstrap environment.
- Checking Git availability.
- Installing Git when necessary.
- Cloning the approved repository.
- Validating an existing checkout.
- Updating an existing clean checkout through the supported fast-forward workflow.
- Forwarding supported arguments to "install.sh".

The bootstrap must not take ownership of installation logic implemented by the main installer.

It must not silently discard local repository changes.

3.3 Shared installation library

The canonical shared library is:

"install-scripts/Global_functions.sh"

It provides reusable functionality for installation modules.

Its responsibilities include shared operations such as:

- Package installation.
- Package availability checks.
- Package verification.
- Privilege-aware operations.
- Common logging and output helpers.
- Reusable validation functions.

Installation modules must consume the canonical shared library rather than maintaining duplicate implementations.

A replacement shared library requires an explicit architectural decision and migration plan.

3.4 Core installation modules

Core modules implement the essential desktop installation.

The main installer defines the core execution sequence:

Order| Module| Responsibility
1| "00-base.sh"| Base installation preparation
2| "pacman.sh"| Package-manager configuration
3| "yay.sh" or "paru.sh"| AUR helper selection and installation
4| "01-hypr-pkgs.sh"| Hyprland desktop package installation
5| "pipewire.sh"| Audio subsystem installation
6| "fonts.sh"| Font installation
7| "hyprland.sh"| Hyprland installation and configuration

The selected AUR helper is resolved by the installer.

The sequence is controlled by "install.sh". Individual modules must not independently orchestrate the complete installation.

3.5 Optional feature modules

Optional features are registered in the main installer.

The current feature registry includes:

Feature key| Module| Responsibility
"nvidia"| "nvidia.sh"| NVIDIA driver configuration
"nouveau"| "nvidia_nouveau.sh"| Nouveau-related configuration
"input_group"| "InputGroup.sh"| Input-group membership
"sddm"| "sddm.sh"| Display-manager installation
"sddm_theme"| "sddm_theme.sh"| SDDM theme installation
"gtk_themes"| "gtk_themes.sh"| GTK theme installation
"bluetooth"| "bluetooth.sh"| Bluetooth integration
"thunar"| "thunar.sh", "thunar_default.sh"| File-manager installation and integration
"quickshell"| "quickshell.sh"| Quickshell installation
"xdph"| "xdph.sh"| XDG portal integration
"zsh"| "zsh.sh"| Zsh installation
"pokemon"| "zsh_pokemon.sh"| Optional terminal colorscripts
"rog"| "rog.sh"| ASUS ROG integration
"dots"| "dotfiles-main.sh"| External user-configuration integration

The registry in "install.sh" is the implementation source of truth for feature-to-module relationships.

The table describes the current registry. It does not establish that every feature has passed hardware, integration, or runtime verification.

3.6 Module execution contract

The parent installer invokes modules through Bash from the repository root.

The documented execution contract includes:

- Repository-root working directory.
- "umask" set to "022".
- Environment variables for AUR helper, logging directory, and non-interactive execution.
- Parent-owned output capture.
- No independent interactive dialogs or prompts in modules.
- Exit status "0" for success and non-zero for failure.
- Optional "--dry-run" argument where supported.

The parent installer remains responsible for interpreting module failures and reporting the overall installation result.

3.7 Fastfetch deployment

Fastfetch has a special fallback deployment path in the main installer.

When the external dotfiles option is not selected, the installer may deploy bundled Fastfetch defaults if:

- Fastfetch is installed.
- The bundled asset directory is available.
- The destination is valid.
- No existing Fastfetch configuration is detected.

The fallback copies missing assets without overwriting existing configuration.

This behavior is distinct from the external dotfiles integration.

The existence of bundled assets does not establish ownership of all user-level configuration.

---

4. Configuration and Feature Selection

The installer separates feature selection from feature implementation.

4.1 Feature registry

The main installer defines:

- Supported feature keys.
- Module mappings.
- User-facing feature labels.
- Execution ordering.
- Feature state.
- Selected module execution.

This provides one central location for coordinating optional installation features.

A future machine-readable feature specification may improve consistency between the installer, tests, and documentation. Until that implementation exists, the current registry remains authoritative.

4.2 Installation presets

Presets are data-only configuration files stored in:

"presets/"

The approved preset names are:

- "default.conf"
- "minimal.conf"
- "gaming.conf"

Presets provide initial selections for supported feature keys.

They are not shell scripts and must never be sourced or executed.

The installer validates preset contents before applying the selected state.

Preset validation must reject:

- Unsupported feature keys.
- Invalid values.
- Malformed assignments.
- Duplicate assignments.
- Unapproved preset paths.
- Invalid or unsafe preset files.

The installer also validates whether selected features have available implementation modules.

Preset files do not replace runtime dependency checks or hardware validation.

4.3 Default feature state

Optional features default to "OFF" unless explicitly enabled through a supported selection mechanism.

The user must retain control over optional installation decisions.

A feature must not be enabled merely because its module exists.

---

5. External Configuration Architecture

HETFS Arch-Hyprland integrates with independent HETFS configuration repositories.

These repositories remain the source of truth for their respective configuration domains.

5.1 Repository ownership

Repository| Responsibility
"hetfs/Arch-hyprland" (https://github.com/hetfs/Arch-hyprland)| System provisioning, package management, hardware integration, services, and deployment integration
"hetfs/archdotfiles" (https://github.com/hetfs/archdotfiles)| User-level dotfiles, configuration templates, and chezmoi source management
"hetfs/shell-config" (https://github.com/hetfs/shell-config)| Shell configuration and related tooling
"hetfs/nvim-config" (https://github.com/hetfs/nvim-config)| Neovim configuration
"hetfs/wezterm-config" (https://github.com/hetfs/wezterm-config)| WezTerm configuration

5.2 Ownership boundaries

Arch-Hyprland owns:

- Required system packages.
- System dependencies.
- Installation of supporting software.
- System-level integration.
- External configuration deployment orchestration.

External repositories own:

- Their configuration source files.
- Configuration templates.
- Repository-specific deployment rules.
- Configuration maintenance.
- Future configuration changes.

Arch-Hyprland must not independently maintain duplicate copies of externally owned configuration.

5.3 Dotfiles integration

The optional integration module is:

"install-scripts/dotfiles-main.sh"

Its external source is:

"hetfs/archdotfiles" (https://github.com/hetfs/archdotfiles)

The integration uses chezmoi.

Its responsibilities include:

1. Verify chezmoi availability.
2. Install chezmoi when required.
3. Initialize the approved source when no source exists.
4. Validate an existing source's repository origin.
5. Preserve existing chezmoi configuration.
6. Display proposed configuration changes.
7. Allow the user to review those changes.

The integration must not automatically apply configuration changes.

The expected user-controlled workflow is:

chezmoi status
chezmoi diff
chezmoi apply

Updating the external source should remain a separate operation:

chezmoi git -- pull
chezmoi diff

The user must review the resulting differences before applying configuration.

5.4 Terminal and development tooling

The terminal and development configuration ecosystem is maintained outside Arch-Hyprland.

The active terminal emulator is WezTerm.

Arch-Hyprland may install the required software and dependencies, but the corresponding user configuration remains owned by the external repositories.

The same ownership rule applies to shell and Neovim configuration.

---

6. System Resource Management

The installer interacts with several categories of system resources.

6.1 Resource categories

Resource| Primary responsibility
System packages| Arch-Hyprland installation modules
System services| Relevant feature modules
Hardware configuration| Relevant hardware-specific modules
Installation logs| Main installer
Installation lock| Main installer
User-level dotfiles| archdotfiles
Shell configuration| shell-config
Neovim configuration| nvim-config
WezTerm configuration| wezterm-config
Existing user configuration| User, unless explicitly delegated

The installer must distinguish resources it creates from resources it merely detects or consumes.

6.2 Existing configuration preservation

Existing user configuration must not be overwritten without an explicit ownership and replacement policy.

Where a module deploys a default configuration, it must:

- Validate the destination.
- Detect existing configuration.
- Preserve existing files.
- Avoid following unsafe symbolic links.
- Report skipped or unsuccessful deployment operations.
- Avoid claiming successful deployment when verification fails.

Uncertain ownership must be treated conservatively.

6.3 Logging and execution safety

The main installer owns installation logging and execution coordination.

Its logging implementation includes:

- A configurable logging directory.
- Directory ownership and permission checks.
- A private installer lock file.
- Concurrent execution protection.
- Session log creation.
- Timestamped output.
- Best-effort cleanup of old installer logs.

The installer uses a lock to prevent concurrent installer instances from executing against the same logging location.

Modules must use the parent-controlled output and logging workflow.

6.4 System update policy

The installer does not perform automatic full system upgrades.

It must not run:

pacman -Syu

It must not run standalone:

pacman -Sy

Users retain control over system-wide upgrades and package maintenance.

The installer may check for available updates when supported by the environment.

6.5 Dry-run behavior

The main installer provides a dry-run execution mode.

Its contract restricts filesystem changes to the logging infrastructure required for the run.

The installer skips system update checks during dry-run.

Only modules explicitly listed as supporting dry-run are executed with "--dry-run". Other modules are skipped and reported.

A module must be independently tested before it is considered safe for dry-run execution.

The presence of a "--dry-run" argument alone does not prove that a module is non-destructive.

---

7. Uninstallation Architecture

The selective uninstaller is:

"uninstall.sh"

It is a separate execution path from the main installer.

Its responsibilities include:

- Listing supported removal targets.
- Validating explicitly selected packages.
- Validating configuration-directory selections.
- Previewing operations.
- Removing selected installed packages.
- Backing up selected configuration directories by default.
- Permanently deleting selected configuration directories only when explicitly requested.

7.1 Removal boundaries

The uninstaller uses explicit allowlists for package and configuration-directory selection.

The presence of a package in an allowlist does not prove that Arch-Hyprland originally installed it.

The uninstaller must not assume ownership based solely on a package name.

7.2 Configuration backup policy

Selected configuration directories are backed up by default.

Permanent deletion requires the explicit purge option.

The current uninstaller does not provide complete rollback of system-wide configuration such as:

- NVIDIA configuration.
- Bootloader configuration.
- Display-manager configuration.
- Audio configuration.
- GTK themes.
- Icon and cursor configuration.

External Hyprland-Dots configuration is outside its removal scope.

The uninstaller must not claim to restore the complete system to its original state.

---

8. CI and Testing Architecture

Repository validation is implemented through GitHub Actions.

The current workflow is:

".github/workflows/ci.yml"

It contains two independent validation jobs.

8.1 Shell validation

The shell-validation job performs:

- Bash syntax validation of tracked shell scripts.
- ShellCheck analysis.
- Preset validation regression tests.
- Repository hygiene tests.

The tests must not execute a real system installation against the CI runner.

8.2 Documentation validation

The documentation-validation job performs:

- Markdown lint.
- EditorConfig validation.

These checks establish a consistent documentation and formatting baseline.

8.3 Testing boundaries

Automated tests should use controlled fixtures and isolated environments.

They must not:

- Install packages on the CI runner's host.
- Modify the runner's user configuration.
- Execute privileged system provisioning.
- Depend on unrelated optional packages.
- Treat an unexecuted test as verification evidence.

The current workflow provides a foundation for validation. It does not establish complete installer integration testing or production acceptance.

---

9. Architectural Design Principles

The following principles govern implementation and future development.

9.1 Separation of concerns

- Keep orchestration in "install.sh".
- Keep shared functionality in "Global_functions.sh".
- Keep feature implementation in dedicated modules.
- Keep external configuration in its owning repositories.
- Keep uninstallation separate from installation orchestration.

9.2 Explicit ownership

- Maintain clear resource ownership.
- Avoid duplicate configuration sources.
- Preserve existing user configuration.
- Do not delete resources with uncertain ownership.
- Require explicit approval for destructive operations.

9.3 Safe input handling

- Treat presets as data.
- Validate all accepted values.
- Reject unknown inputs.
- Validate filesystem paths.
- Reject unsafe symbolic-link targets.
- Avoid evaluating user-controlled configuration.

9.4 Predictable execution

- Use a defined installation order.
- Validate prerequisites before dependent operations.
- Avoid hidden package-manager upgrades.
- Report skipped operations.
- Propagate meaningful failure statuses.

9.5 Reusable implementation

- Use the canonical shared library.
- Avoid duplicated package-management logic.
- Keep feature modules focused.
- Maintain clear module interfaces.
- Avoid unnecessary architectural complexity.

9.6 Verifiable behavior

- Validate implementation with automated tests.
- Test failure paths.
- Distinguish static checks from runtime verification.
- Keep documentation synchronized with actual behavior.
- Record evidence against repository revisions.

---

10. Current Limitations and Architectural Gaps

The current architecture provides modular installation and explicit ownership boundaries, but several areas require further engineering work.

Area| Current state| Required direction
Feature registry| Defined in "install.sh"| Establish stronger automated consistency checks
Preset validation| Implemented in the main installer| Complete regression coverage and verify all approved presets
Module interfaces| Parent-controlled Bash execution| Formalize and validate module contracts
Dry-run support| Explicit module allowlist| Expand only after independent safety verification
Installation state| No complete installation manifest established| Design verifiable resource tracking
Uninstallation| Explicit allowlists| Improve resource ownership and removal traceability
Recovery| Limited automated rollback| Document and validate recovery procedures
External configuration| Optional chezmoi integration| Verify deployment behavior and ownership safeguards
Documentation| Architecture specification and roadmap exist| Complete the approved documentation structure
CI| Shell, regression, and documentation checks| Expand integration and failure-path coverage

These are engineering gaps, not claims that the corresponding capabilities are already implemented.

The engineering roadmap remains the authority for milestone ordering and implementation status.

---

11. Related Architecture Documents

The architecture overview provides the high-level design context for the following documents.

Document| Responsibility
"Documentation Architecture" (documents.md)| Documentation structure and writing standards
"Installer Flow" (installer-flow.md)| Detailed installer execution sequence
"Module Design" (module-design.md)| Module interfaces and implementation conventions
"Feature Module Map" (feature-module-map.md)| Feature-to-module relationships
"Engineering Roadmap" (roadmap.md)| Current engineering milestones and progress
"Engineering TODO" (TODO.md)| Actionable engineering backlog

The documents must remain complementary. Detailed execution behavior belongs in the installer-flow document, while module-specific implementation contracts belong in the module-design document.

---

12. Maintenance Requirements

This document must be reviewed when changes affect:

- Installer entry points.
- Core installation ordering.
- Feature registry structure.
- Shared-library responsibilities.
- Module execution contracts.
- Configuration ownership.
- External repository integration.
- Logging and resource management.
- Uninstallation boundaries.
- CI and testing architecture.

Every architectural change must be reflected in the documentation after the implementation has been reviewed and verified.

Do not update this document to describe planned behavior as implemented functionality.

The architecture overview should remain concise at the conceptual level while linking to authoritative implementation details.

---

13. Authoritative Repository References

The following repository files are implementation references for this document:

File| Architectural relevance
"install.sh"| Main orchestration, feature registry, execution policy
"auto-install.sh"| Bootstrap and repository preparation
"uninstall.sh"| Selective removal and resource boundaries
"install-scripts/Global_functions.sh"| Shared installation functionality
"install-scripts/"| Core and optional installation modules
"install-scripts/dotfiles-main.sh"| External configuration integration
"presets/"| Data-only installation selections
"tests/"| Regression and repository hygiene tests
".github/workflows/ci.yml"| Automated repository validation
"docs/architecture/documents.md"| Documentation architecture and standards
"docs/architecture/roadmap.md"| Current engineering roadmap

Architecture ownership statement

HETFS Arch-Hyprland provisions the system and coordinates deployment. External HETFS repositories maintain their own configuration. The installer must preserve this separation as the project evolves.
