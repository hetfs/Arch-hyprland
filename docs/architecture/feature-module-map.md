HETFS Arch-Hyprland Feature and Module Map

Property| Value
Project| HETFS Arch-Hyprland
Document| Feature and Module Map
Version| 1.0
Status| Proposed
Repository| "hetfs/Arch-hyprland" (https://github.com/hetfs/Arch-hyprland)
Baseline revision| "4c6c7bc27d882cbeb31534c801f26a77d54d20b8"
Last reviewed| 2026-12-20
Authoritative implementation| "install.sh" and "install-scripts/"
Related specification| "docs/architecture/documents.md"

---

1. Purpose

This document maps the installation features exposed by HETFS Arch-Hyprland to their implementation modules.

It describes:

- Core installation modules.
- Optional feature identifiers and their associated scripts.
- Feature dependencies and execution constraints.
- Hardware and system applicability checks.
- Module availability validation.
- Feature execution order.
- Preset integration.
- External configuration ownership.
- Current implementation limitations.

The map documents the current installer registry and execution behavior. It does not establish new features or imply that every optional feature is suitable for every system.

2. Feature Architecture

The installer separates required system provisioning from optional feature installation.

install.sh
|
+-- Core installation
|   |
|   +-- 00-base.sh
|   +-- pacman.sh
|   +-- yay.sh or paru.sh
|   +-- 01-hypr-pkgs.sh
|   +-- pipewire.sh
|   +-- fonts.sh
|   +-- hyprland.sh
|
+-- Optional features
|   |
|   +-- Hardware and device configuration
|   +-- Display manager
|   +-- Desktop applications and integration
|   +-- Developer environment
|   +-- External configuration deployment
|
+-- Fastfetch fallback configuration
|
+-- 02-Final-Check.sh

The main installer owns feature registration, selection, dependency validation, execution order, and failure reporting.

Individual modules own their bounded installation or configuration responsibilities.

3. Core Installation Modules

Core modules run for every installation that reaches the installation phase. They are not optional checklist entries.

Execution order| Module| Responsibility
1| "00-base.sh"| Prepare the base installation environment.
2| "pacman.sh"| Configure Pacman and its required system-level settings.
3| "yay.sh" or "paru.sh"| Install or resolve the selected AUR helper.
4| "01-hypr-pkgs.sh"| Install the core Hyprland package set.
5| "pipewire.sh"| Install and configure PipeWire audio components.
6| "fonts.sh"| Install the project's system font dependencies.
7| "hyprland.sh"| Install and configure the Hyprland environment.
8| "02-Final-Check.sh"| Verify the resulting installation.

The AUR helper is resolved by the parent installer. An existing "paru" installation takes precedence over "yay". If neither is installed, the user must select one interactively or provide "--aur-helper" in non-interactive mode.

The installer does not perform a full system upgrade as part of this sequence.

4. Optional Feature Registry

The authoritative registry is defined by "OPTION_KEYS", "OPTION_SCRIPTS", and "OPTION_LABEL" in "install.sh".

The following table reflects the current implementation.

4.1 Hardware and device configuration

Feature key| Module| Responsibility| Applicability
"nvidia"| "nvidia.sh"| Configure the supported NVIDIA open-driver installation.| NVIDIA GPU detection is required.
"nouveau"| "nvidia_nouveau.sh"| Configure the Nouveau blacklist for an NVIDIA driver installation.| Requires a compatible NVIDIA driver installation.
"input_group"| "InputGroup.sh"| Add the invoking user to the "input" group.| Offered when the user is not already a member.
"rog"| "rog.sh"| Install ASUS ROG-specific packages and configuration.| Optional hardware-specific feature; no separate ROG detection gate is currently enforced by the parent registry.

NVIDIA support is limited by the implementation's supported hardware policy. The NVIDIA module must perform its own compatibility validation.

The Nouveau feature is not an independent driver installation. It depends on an NVIDIA driver being selected or already installed.

4.2 Display manager

Feature key| Module| Responsibility| Applicability
"sddm"| "sddm.sh"| Install and configure SDDM and its required greeter runtime.| Offered when the parent considers SDDM available.
"sddm_theme"| "sddm_theme.sh"| Install and configure the selected SDDM theme.| Requires SDDM to be selected or already installed.

The parent installer checks for conflicting display managers.

If another display manager is active or enabled, SDDM installation is skipped. Its theme is also skipped when SDDM was skipped or its installation failed.

The SDDM module does not own the parent installer's display-manager conflict resolution.

4.3 Desktop and user experience

Feature key| Module| Responsibility
"gtk_themes"| "gtk_themes.sh"| Install the selected GTK theme resources.
"bluetooth"| "bluetooth.sh"| Install and configure Bluetooth support.
"thunar"| "thunar.sh", "thunar_default.sh"| Install Thunar and its supporting integration, then configure default file-manager associations.
"quickshell"| "quickshell.sh"| Install Quickshell.
"xdph"| "xdph.sh"| Install the Hyprland and GTK XDG desktop portal backends and supporting packages.

The "thunar" feature consists of two sequential modules:

1. "thunar.sh" installs the file manager and supporting components.
2. "thunar_default.sh" configures the current user's default file-manager associations.

If the first module fails, the second is not executed.

The "xdph" feature provides the portal packages required for Hyprland desktop integration. It does not independently guarantee that every portal-dependent application or desktop workflow is configured correctly.

4.4 Developer environment

Feature key| Module| Responsibility
"zsh"| "zsh.sh"| Install Zsh, Oh My Zsh, and the selected framework plugin sources.
"pokemon"| "zsh_pokemon.sh"| Install Pokemon color scripts and report the optional shell integration command.

The Zsh module provisions the runtime and framework dependencies. It does not own the user's canonical shell configuration.

Configuration ownership remains with "hetfs/shell-config" and, where applicable, "hetfs/archdotfiles".

The Pokemon color-scripts module does not modify ".zshrc" or ".zprofile".

4.5 External configuration integration

Feature key| Module| Responsibility
"dots"| "dotfiles-main.sh"| Integrate the external "hetfs/archdotfiles" repository through chezmoi.

The "dots" feature is an integration point, not a second dotfiles implementation.

Ownership boundaries:

Repository| Responsibility
"hetfs/Arch-hyprland"| System provisioning, dependencies, and deployment integration.
"hetfs/archdotfiles"| User-level dotfiles, configuration templates, and chezmoi source management.
"hetfs/shell-config"| Canonical shell configuration.
Dedicated configuration repositories| Their respective application configurations.

Arch-Hyprland must not copy, independently maintain, or overwrite configurations owned by these repositories.

When "dots" is selected, the parent installer skips its bundled Fastfetch fallback configuration. This prevents competing configuration deployment.

5. Feature Dependency Map

The parent installer validates three explicit selection dependencies before executing optional features.

Feature| Dependency| Validation behavior
"sddm_theme"| "sddm" selected or SDDM already installed.| Rejects the selection when neither condition is satisfied.
"nouveau"| "nvidia" selected or a supported NVIDIA driver package already installed.| Rejects the selection when no NVIDIA driver is available.
"pokemon"| "zsh" selected or the "zsh" executable already available.| Rejects the selection when neither condition is satisfied.

5.1 Dependency relationships

NVIDIA configuration
    |
    +-- nouveau blacklist
        Requires an NVIDIA driver to be selected or installed.

SDDM installation
    |
    +-- SDDM theme
        Requires SDDM to be selected or installed.

Zsh installation
    |
    +-- Pokemon color scripts
        Requires Zsh to be selected or already available.

Thunar installation
    |
    +-- Thunar default associations
        Executed after successful Thunar installation.

These relationships describe the current parent-level validation and module sequence.

The installer does not automatically enable prerequisite features. A user must select the required feature or have its prerequisite already installed.

6. Hardware and System Applicability

Some features are conditionally offered by the parent installer.

Feature| Detection or condition| Current behavior
"nvidia"| NVIDIA display device detected through "lspci".| Feature is offered when detection succeeds.
"nouveau"| NVIDIA display device detected through "lspci".| Feature is offered when detection succeeds; driver dependency is validated separately.
"input_group"| Current user is not a member of the "input" group.| Feature is offered when group membership is missing.
"sddm"| No conflicting display manager detected during the applicability check.| Feature is offered when the parent marks SDDM available.
"sddm_theme"| Same parent-level SDDM availability check.| Feature is offered when SDDM is available and the module exists.

The "rog" feature does not currently have an equivalent parent-level hardware detection condition in "option_offered()".

A feature being offered does not guarantee that its module will succeed. Module-level validation remains responsible for checking its own prerequisites.

7. Feature Registration and Availability

7.1 Registry ownership

The parent installer maintains three related registry definitions:

- "OPTION_KEYS": approved optional feature identifiers.
- "OPTION_SCRIPTS": one or more scripts associated with each feature.
- "OPTION_LABEL": the user-facing checklist description.

These definitions must remain consistent.

Every feature key must have:

1. A unique identifier.
2. A corresponding script mapping.
3. A user-facing label.
4. A documented responsibility.
5. Explicit dependency and applicability rules where required.

7.2 Module availability validation

Before installation begins, "validate_script_files()" validates the scripts required by the selected installation.

For each selected optional feature, the parent installer checks that every mapped script:

- Exists in the installation scripts directory.
- Is a regular file.
- Is not a symbolic link.
- Is readable.

A feature whose mapped scripts are unavailable is disabled during applicability processing.

A selected feature whose script becomes unavailable before execution causes validation to fail before the core installation begins.

The parent installer must not silently substitute a different module.

7.3 Feature execution

The parent installer executes selected features in the order defined by "OPTION_KEYS".

For each selected feature:

1. Check feature-specific execution constraints.
2. Resolve its registered module list.
3. Execute the modules sequentially.
4. Record the first module failure.
5. Stop executing the remaining modules belonging to that feature.
6. Continue with other eligible optional features.

A failed optional feature does not automatically terminate the entire optional-feature loop.

The parent records failures and reports them through the final installer status.

8. Runtime Constraints and Skip Behavior

The following runtime conditions affect optional feature execution.

Condition| Affected feature| Behavior
Conflicting display manager detected| "sddm"| SDDM is skipped.
SDDM skipped or installation failed| "sddm_theme"| Theme installation is skipped.
NVIDIA configuration failed| "nouveau"| Nouveau blacklist configuration is skipped.
Zsh installation failed| "pokemon"| Pokemon integration is skipped.
Optional module fails| Current feature| Remaining modules in that feature are not executed.
Optional module fails| Other features| Eligible features continue to execute.

A skipped feature is not equivalent to a successfully installed feature. The installation log is the authoritative record of the execution outcome.

9. Dry-Run Support

The parent installer maintains an explicit allowlist of modules verified to support "--dry-run".

Current allowlist:

- "nvidia.sh"
- "nvidia_nouveau.sh"

Other modules are not executed during dry-run mode. The parent reports that they would have been executed but skips their actual invocation.

This behavior must not be interpreted as proof that every module supports dry-run.

A module may be added to the allowlist only after its dry-run behavior has been tested to confirm that it does not modify the system or user configuration.

The parent installer remains responsible for enforcing the allowlist.

10. Preset Integration

Presets configure the initial state of optional features. They do not define a separate execution system.

The approved preset identifiers are:

- "default.conf"
- "minimal.conf"
- "gaming.conf"

The installer initializes all registered optional features to "OFF", then applies the assignments loaded from the selected preset.

Interactive installation allows the user to review and change the resulting selections.

Non-interactive installation uses the preset state directly and validates feature dependencies before proceeding.

10.1 Current preset intent

Preset| Intended configuration
"default.conf"| Conservative configuration with optional features disabled.
"minimal.conf"| Minimal Hyprland environment with XDG Desktop Portal support enabled.
"gaming.conf"| Gaming-oriented desktop configuration with selected desktop and developer features enabled.

10.2 Current preset validation issue

The current tracked preset files contain explanatory text that is not consistently prefixed with comment markers.

The parser in "install.sh" accepts blank lines, comment lines, and valid "KEY=ON" or "KEY=OFF" assignments. Other content is rejected.

Consequently, the current preset files must be corrected before they can be treated as valid operational presets.

Required remediation:

1. Preserve the explanatory content.
2. Convert descriptive lines into comments.
3. Preserve the intended feature assignments.
4. Keep the parser strict.
5. Run the preset regression tests against all approved presets.

Do not weaken the parser to accept arbitrary text or executable shell content.

11. Fastfetch Fallback Behavior

Fastfetch fallback deployment is a parent-installer responsibility rather than an optional feature registered in "OPTION_KEYS".

The installer may deploy bundled Fastfetch assets when:

- Fastfetch is installed.
- The "dots" feature is not selected.
- No existing supported Fastfetch configuration is detected.
- The destination paths pass validation.

Existing user configuration is preserved.

When "dots" is selected, the fallback is skipped because external configuration deployment has been selected.

This behavior must remain separate from the optional feature registry unless a future engineering decision explicitly changes the architecture.

12. Adding or Changing a Feature

A new optional feature must be introduced through a controlled registry and module change.

Required steps:

1. Define the feature's system-level responsibility.
2. Identify the correct ownership boundary.
3. Implement the module or module sequence.
4. Add the feature key to "OPTION_KEYS".
5. Add its module mapping to "OPTION_SCRIPTS".
6. Add its user-facing label to "OPTION_LABEL".
7. Implement prerequisite validation where required.
8. Implement hardware or system applicability checks where required.
9. Define failure and skip behavior.
10. Add or update preset assignments.
11. Add regression tests.
12. Update this document.
13. Run the full CI validation workflow.

A feature must not be registered before its implementation and required tests are available.

Do not add user-level configuration deployment to Arch-Hyprland when that responsibility belongs to an external configuration repository.

13. Testing Requirements

The feature registry and execution logic should be covered by automated tests.

At minimum, tests should verify:

- Every registered feature has a valid script mapping.
- Every registered feature has a user-facing label.
- Every mapped module exists and is readable.
- Multi-module features execute in the declared order.
- Missing modules disable or reject features as designed.
- SDDM theme dependency validation works.
- Nouveau dependency validation works.
- Pokemon and Zsh dependency validation works.
- Hardware applicability checks work.
- SDDM conflict handling skips the correct features.
- Failed prerequisite modules prevent dependent modules from running.
- Optional feature failures do not prevent unrelated features from running.
- Dry-run execution respects the verified module allowlist.
- All approved presets pass strict parser validation.

Tests must not require a real system installation to verify registry behavior and dependency decisions.

14. Known Limitations

The current implementation has several limitations that contributors must consider:

- Preset files require syntax remediation before strict parser validation succeeds.
- Only NVIDIA modules are currently registered as dry-run capable.
- ROG feature applicability is not independently gated by parent-level hardware detection.
- Optional feature failures are recorded, but the installer continues with other eligible features.
- The feature registry and this document require coordinated updates whenever feature identifiers or module mappings change.

These are implementation observations, not permission to bypass existing validation.

15. Related Documentation

- "Architecture Overview" (overview.md)
- "Installer Execution Flow" (installer-flow.md)
- "Module Design" (module-design.md)
- "Documentation Specification" (documents.md)
- "Engineering Roadmap" (roadmap.md)
- "Engineering TODO" (TODO.md)

16. Maintenance

This document must be reviewed whenever:

- A feature is added or removed.
- A feature key changes.
- A module mapping changes.
- A dependency is introduced or removed.
- Hardware applicability logic changes.
- Feature execution order changes.
- Dry-run support changes.
- Preset behavior changes.
- Configuration ownership changes.

The implementation in "install.sh" is authoritative for feature registration and parent-level orchestration.

The implementation in each module is authoritative for that module's detailed behavior.

Documentation must describe verified behavior and must not silently convert proposed architecture into implemented functionality.
