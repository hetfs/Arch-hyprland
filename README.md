<p align="center">
  <img src="assets/Arch-banner.png" alt="HETFS Arch-Hyprland banner" width="800" />
</p>

<h1 align="center">HETFS Arch-Hyprland</h1>

<p align="center">
  <a href="https://archlinux.org/">
    <img src="https://img.shields.io/badge/Arch%20Linux-1793D1?style=for-the-badge&logo=arch-linux&logoColor=white" alt="Arch Linux" />
  </a>
  <a href="https://github.com/hyprwm/Hyprland">
    <img src="https://img.shields.io/badge/Hyprland-00AEEF?style=for-the-badge&logo=wayland&logoColor=white" alt="Hyprland" />
  </a>
  <a href="https://github.com/hetfs/Arch-hyprland/stargazers">
    <img src="https://img.shields.io/github/stars/hetfs/Arch-hyprland?style=for-the-badge&logo=github" alt="GitHub stars" />
  </a>
  <a href="https://github.com/hetfs/Arch-hyprland/blob/main/LICENSE">
    <img src="https://img.shields.io/github/license/hetfs/Arch-hyprland?style=for-the-badge" alt="License" />
  </a>
</p>

<p align="center">
  <strong>A modular Arch Linux installer for a curated Hyprland desktop environment.</strong>
</p>

<p align="center">
  <em>Predictable installation. Explicit ownership. Verified changes.</em>
</p>

---

HETFS Arch-Hyprland is a modular Bash-based installer that configures an existing Arch Linux installation with the [Hyprland](https://github.com/hyprwm/Hyprland) desktop environment.

It provides an interactive installation workflow, reusable package-management functions, configurable presets, hardware-aware installation options, and optional desktop integrations.

The project separates system provisioning from user-level configuration management. It integrates with external HETFS repositories rather than duplicating their configuration assets.

> [!IMPORTANT]
> HETFS Arch-Hyprland configures an **existing** Arch Linux installation. It does **not** install Arch Linux itself.

---

## Table of Contents

- [Features](#features)
- [Architecture and Ownership](#architecture-and-ownership)
- [Desktop Environment](#desktop-environment)
- [Requirements](#requirements)
- [Installation](#installation)
  - [Recommended: Manual Installation](#recommended-manual-installation)
  - [Optional: Automatic Bootstrap](#optional-automatic-bootstrap)
  - [Installer CLI](#installer-cli)
- [Installation Presets](#installation-presets)
- [Optional Components](#optional-components)
- [Dotfiles Integration](#dotfiles-integration)
- [Terminal and Configuration Ecosystem](#terminal-and-configuration-ecosystem)
- [Installation Architecture](#installation-architecture)
- [Hardware and System Integration](#hardware-and-system-integration)
- [Package Management and Update Policy](#package-management-and-update-policy)
- [Configuration and Resource Ownership](#configuration-and-resource-ownership)
- [Uninstallation](#uninstallation)
- [Dry-Run and Safety](#dry-run-and-safety)
- [Logs and Troubleshooting](#logs-and-troubleshooting)
- [Development and Testing](#development-and-testing)
- [Documentation](#documentation)
- [References](#references)
- [License](#license)

---

## Features

- **Interactive installation:** User-guided component selection through Whiptail.
- **Modular architecture:** Independent installation modules with defined responsibilities.
- **Package management:** Shared operations for official Arch repositories and AUR helpers.
- **Hardware detection:** Detection and handling of relevant graphics hardware.
- **Display-manager awareness:** Detection of existing display-manager services.
- **Installation presets:** Reusable configuration files for initial feature selections.
- **Optional components:** Bluetooth, SDDM, themes, Zsh, Quickshell, and other integrations.
- **Desktop provisioning:** Installation of Hyprland and supporting desktop utilities.
- **External configuration integration:** Optional integration with HETFS [archdotfiles](https://github.com/hetfs/archdotfiles).
- **Configuration preservation:** Module-specific safeguards for existing configuration.
- **Installation logging:** Timestamped logs for installation diagnostics.
- **Selective uninstallation:** Explicit package and configuration-directory selection.
- **Conservative system updates:** No automatic full system upgrade.

---

## Architecture and Ownership

HETFS Arch-Hyprland follows a modular architecture with explicit ownership boundaries.

The installer manages system-level provisioning and integrates external configuration repositories without maintaining duplicate copies of their contents.

### Project Responsibilities

| Project | Responsibility |
| --- | --- |
| [Arch-Hyprland](https://github.com/hetfs/Arch-hyprland) | Arch Linux provisioning, package management, hardware configuration, services, and desktop installation |
| [archdotfiles](https://github.com/hetfs/archdotfiles) | User-level dotfiles, configuration templates, chezmoi source management, and deployment |
| [shell-config](https://github.com/hetfs/shell-config) | Shell configuration and related tooling |
| [nvim-config](https://github.com/hetfs/nvim-config) | Neovim configuration |
| [wezterm-config](https://github.com/hetfs/wezterm-config) | WezTerm configuration |

Each repository remains responsible for maintaining its own configuration. Arch-Hyprland integrates these components where necessary but does not independently maintain their configuration files.

### Ownership Principles

1. System packages belong to the system provisioning workflow.
2. Feature-specific system configuration belongs to the relevant installation module.
3. User-level dotfiles belong to archdotfiles.
4. Shell configuration belongs to shell-config.
5. Neovim configuration belongs to nvim-config.
6. WezTerm configuration belongs to wezterm-config.
7. Existing user configuration must be preserved unless the user explicitly approves a change.
8. Resources with uncertain ownership must be preserved.

---

## Desktop Environment

The core installation provisions a curated Hyprland desktop environment.

| Component | Purpose |
| --- | --- |
| [Hyprland](https://github.com/hyprwm/Hyprland) | Wayland compositor |
| [Waybar](https://github.com/Alexays/Waybar) | Status bar |
| [WezTerm](https://wezfurlong.org/wezterm/) | Terminal emulator |
| [Neovim](https://neovim.io/) | Text editor |
| [bottom](https://github.com/ClementTsang/bottom) | System resource monitor |
| [Rofi](https://github.com/davatorium/rofi) | Application launcher |
| [SwayNotificationCenter](https://github.com/ErikReider/SwayNotificationCenter) | Notification management |
| [cliphist](https://github.com/sentriz/cliphist) | Clipboard history |
| [grim](https://sr.ht/~emersion/grim/), [slurp](https://github.com/emersion/slurp), [swappy](https://github.com/jtheoof/swappy) | Screenshot utilities |
| [swww](https://github.com/LGFae/swww) | Wallpaper management |
| [Wallust](https://codeberg.org/explosion-mental/wallust) | Dynamic color generation |
| [Kvantum](https://github.com/tsujan/Kvantum) | Qt theme management |
| [Fastfetch](https://github.com/fastfetch-cli/fastfetch) | System information |
| [PipeWire](https://pipewire.org/) and [WirePlumber](https://pipewire.pages.freedesktop.org/wireplumber/) | Audio management |
| [Hypridle](https://github.com/hyprwm/hypridle) and [Hyprlock](https://github.com/hyprwm/hyprlock) | Idle and screen-lock management |
| [wl-clipboard](https://github.com/bugaevc/wl-clipboard) | Wayland clipboard utilities |

> [!NOTE]
> The installation scripts are the source of truth for package definitions. This table describes the intended desktop components and does not guarantee that every optional package is installed in every configuration.

---

## Requirements

### Supported Environment

| Requirement | Details |
| --- | --- |
| Operating system | Arch Linux |
| Shell | Bash 4.4 or newer |
| User account | Regular non-root account |
| Privileges | Working `sudo` access |
| Network | Internet connection |
| Package manager | `pacman` |
| Installation interface | Interactive terminal and Whiptail |
| AUR helper | [Yay](https://github.com/Jguer/yay) or [Paru](https://github.com/Morganamilo/paru), or an available installation path |

The installer is designed for Arch Linux. Other distributions and unverified environments are outside its supported scope.

### Required Utilities

The installation workflow uses system utilities and may install or validate additional dependencies during preflight. The exact requirements depend on the selected installation modules.

| Utility | Purpose |
| --- | --- |
| `bash` | Installer execution |
| `sudo` | Privileged operations |
| `pacman` | Official package management |
| `git` | Repository operations |
| `makepkg` | AUR package builds |
| `whiptail` | Interactive selection interface |
| `lspci` | Hardware detection |
| `curl` | Optional bootstrap and downloads |
| `checkupdates` | Optional update availability checks |

### Before Installation

- Review your existing Arch Linux installation.
- Resolve outstanding package-manager issues.
- Back up important files and configurations.
- Verify internet connectivity.
- Confirm that your account has working `sudo` privileges.
- Check installed kernels and corresponding headers.
- Review graphics hardware requirements.
- Review existing display-manager and audio-service configurations.
- Inspect the repository revision you intend to install.

> [!WARNING]
> Do **not** run the installer as root. Run it using your regular user account. Individual operations request elevated privileges when necessary.

---

## Installation

There are two supported entry points. The recommended method is to clone, inspect, and execute the installer manually. The optional bootstrap automates repository preparation.

### Recommended: Manual Installation

**1. Clone the repository**

```bash
git clone https://github.com/hetfs/Arch-hyprland.git ~/Arch-Hyprland
```

**2. Enter the repository**

```bash
cd ~/Arch-Hyprland
```

**3. Review the source**

Inspect the installer and relevant modules before execution:

```bash
less install.sh
less uninstall.sh
less install-scripts/Global_functions.sh
```

Review the [repository](https://github.com/hetfs/Arch-hyprland) and select the intended revision. For reproducible installations, check out a specific reviewed commit:

```bash
git checkout <reviewed-commit>
```

**4. Run the installer**

```bash
bash ./install.sh
```

**5. Follow the interactive prompts**

The installer performs environment checks, resolves package-management requirements, detects relevant hardware, and presents the available installation options. Review your selections before confirming installation.

### Optional: Automatic Bootstrap

The bootstrap script is an optional convenience entry point:

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/hetfs/Arch-hyprland/main/auto-install.sh)
```

The bootstrap can:

1. Validate the environment.
2. Install Git when required.
3. Clone the repository when no checkout exists.
4. Update an existing clean checkout.
5. Launch the main installer.

It can modify the system when Git installation is necessary and can update existing repository files.

**Important bootstrap behavior:**

- Existing checkouts with local changes are not automatically modified.
- The bootstrap does not stash, reset, rebase, or discard local changes.
- A clean checkout may be updated before the installer starts.
- Reviewing the bootstrap source remains the user's responsibility.

You can pass installer arguments through the bootstrap:

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/hetfs/Arch-hyprland/main/auto-install.sh) \
  --preset presets/default.conf
```

> [!TIP]
> Review [`auto-install.sh`](https://github.com/hetfs/Arch-hyprland/blob/main/auto-install.sh) before execution.

### Installer CLI

The main installer supports the following documented options:

| Option | Purpose |
| --- | --- |
| `--preset PATH` | Load an installation preset |
| `--aur-helper NAME` | Select the AUR helper |
| `--dry-run` | Request a dry-run installation |
| `--yes` | Enable the corresponding non-interactive confirmation behavior |
| `--non-interactive` | Request non-interactive execution |
| `--ignore-updates` | Skip the update availability check |
| `--help` | Display usage information |

Consult the current help output for exact argument requirements and compatibility:

```bash
bash ./install.sh --help
```

Example:

```bash
bash ./install.sh --preset presets/default.conf
```

---

## Installation Presets

Presets provide initial feature selections for the installer. They are data-only configuration files containing supported keys and values. The installer must parse and validate them rather than sourcing or executing them as shell scripts.

### Available Presets

| Preset | Purpose |
| --- | --- |
| [`default.conf`](presets/default.conf) | Conservative installation defaults |
| [`minimal.conf`](presets/minimal.conf) | Minimal desktop configuration |
| [`gaming.conf`](presets/gaming.conf) | Gaming-oriented configuration |

The actual selections are defined by the preset files in the repository. A preset does not guarantee that every selected feature is supported on every machine; hardware compatibility, dependencies, and module availability must still be validated.

### Using a Preset

```bash
bash ./install.sh --preset presets/default.conf
```

Inspect a preset before using it:

```bash
cat presets/default.conf
```

### Preset Rules

- Only supported feature keys are accepted.
- Values must follow the defined configuration schema.
- Unknown keys and invalid values must be rejected.
- Duplicate keys must not silently override previous values.
- Unavailable modules must not be silently enabled.
- Explicit user selections must be respected.
- The default installation must remain conservative.

---

## Optional Components

Optional modules extend the core desktop installation.

| Component | Description |
| --- | --- |
| Bluetooth | BlueZ installation and service configuration |
| Thunar | File manager and supporting integrations |
| SDDM | Display-manager installation and configuration |
| Catppuccin SDDM | SDDM login theme |
| GTK themes | [Catppuccin](https://github.com/catppuccin) themes and icon collections |
| NVIDIA | NVIDIA graphics driver configuration |
| Nouveau | Nouveau blacklisting when replacement-driver prerequisites are satisfied |
| XDG portals | Hyprland and GTK portal integration |
| Quickshell | Desktop shell framework |
| Zsh | Zsh and Oh My Zsh installation |
| Pokémon colorscripts | Optional terminal customization |
| ASUS ROG | ASUS hardware-management utilities |
| Input group | Optional input-device permissions |
| HETFS dotfiles | External [archdotfiles](https://github.com/hetfs/archdotfiles) integration |

Some features have hardware, package, service, or configuration dependencies. The installer must validate selected modules before executing them. Enabling an option does not establish hardware compatibility or guarantee successful runtime operation.

---

## Dotfiles Integration

HETFS Arch-Hyprland integrates with the external configuration repository [hetfs/archdotfiles](https://github.com/hetfs/archdotfiles), which is the source of truth for user-level configuration. Arch-Hyprland does not maintain duplicate copies of those files.

### Integration Responsibilities

| Operation | Responsibility |
| --- | --- |
| Install or verify chezmoi | Arch-Hyprland integration |
| Initialize the approved source | Arch-Hyprland integration |
| Verify repository identity | Arch-Hyprland integration |
| Review pending changes | User, through chezmoi |
| Maintain configuration templates | archdotfiles |
| Apply configuration | Explicit user action |
| Maintain future dotfiles changes | archdotfiles |

### Deployment Workflow

1. Verify [chezmoi](https://www.chezmoi.io/) availability.
2. Initialize the approved external source when appropriate.
3. Verify the source repository and origin.
4. Inspect the proposed configuration changes.
5. Review the output of `chezmoi diff`.
6. Explicitly approve configuration application.

The integration must preserve existing chezmoi sources and user configuration. It must not automatically replace an existing source or silently apply all external configuration.

### Managing Dotfiles After Installation

The following commands illustrate the intended user-controlled workflow.

Inspect the current configuration state:

```bash
chezmoi status
```

Review proposed changes:

```bash
chezmoi diff
```

After reviewing the changes, apply the configuration:

```bash
chezmoi apply
```

To update the external source, pull and then inspect the differences again:

```bash
chezmoi git -- pull
chezmoi diff
```

Apply only after reviewing the proposed changes.

> [!IMPORTANT]
> External dotfiles deployment is separate from system package installation. Do not assume that selecting the dotfiles integration automatically applies every configuration file.

---

## Terminal and Configuration Ecosystem

HETFS Arch-Hyprland uses a modular configuration ecosystem. [WezTerm](https://wezfurlong.org/wezterm/) is the active terminal emulator, and configuration responsibilities are maintained separately.

| Component | Configuration owner |
| --- | --- |
| WezTerm | [wezterm-config](https://github.com/hetfs/wezterm-config) |
| Shell | [shell-config](https://github.com/hetfs/shell-config) |
| Neovim | [nvim-config](https://github.com/hetfs/nvim-config) |
| User dotfiles | [archdotfiles](https://github.com/hetfs/archdotfiles) |
| System packages | [Arch-Hyprland](https://github.com/hetfs/Arch-hyprland) |

The installer may install software required by these components, but it must not duplicate their configuration.

### Fastfetch

[Fastfetch](https://github.com/fastfetch-cli/fastfetch) is part of the desktop environment's system-information tooling. Its deployment must respect:

- Existing user configuration.
- Supported terminal rendering protocols.
- Image availability.
- Configuration compatibility.
- Optional colorscript dependencies.

The installer must not assume that a configuration asset has been deployed successfully when its installation operation failed or was skipped.

### Zsh

Zsh is an optional shell installation. The installer may install Zsh and supporting components, but changing the user's default login shell remains an explicit opt-in operation. The external shell configuration remains the responsibility of the relevant configuration repositories.

---

## Installation Architecture

### Main Installer

The main entry point is `install.sh`. It owns:

- Environment validation.
- User interaction.
- Preset loading.
- Feature selection.
- Hardware detection.
- Display-manager detection.
- Installation ordering.
- Logging and output capture.
- Optional module orchestration.
- System update policy.
- Final status reporting.

### Shared Functions

The shared library is `install-scripts/Global_functions.sh`. It provides reusable installation functionality, including package validation, installation, verification, and package-management helpers.

Modules must use the canonical shared-library path rather than maintaining duplicate implementations.

### Installation Modules

The `install-scripts/` directory contains the modular installation implementation.

| Category | Responsibilities |
| --- | --- |
| Core | Base packages and Hyprland dependencies |
| Package management | pacman configuration and AUR helpers |
| Audio | PipeWire and WirePlumber |
| Hardware | NVIDIA and Nouveau |
| Display manager | SDDM and its theme |
| Desktop | Hyprland, themes, portals, and desktop utilities |
| File management | Thunar and integrations |
| Shell | Zsh and optional colorscripts |
| Additional hardware | ASUS ROG and input permissions |
| Verification | Final installation checks |

Individual modules are orchestrated by the parent installer. They should not be assumed to be independently executable.

### Installation Workflow

1. Validate the environment.
2. Initialize logging and installation coordination.
3. Check required utilities and prerequisites.
4. Load and validate the selected preset.
5. Resolve package-management requirements.
6. Detect relevant hardware and existing services.
7. Present installation selections.
8. Validate selected feature availability.
9. Install foundational packages.
10. Configure package-management components.
11. Install Hyprland and its supporting packages.
12. Install audio and font components.
13. Execute selected optional modules.
14. Deploy applicable Fastfetch assets.
15. Perform final verification.
16. Report the installation outcome.

The exact execution order is defined by `install.sh`.

---

## Hardware and System Integration

### NVIDIA

The NVIDIA integration handles supported NVIDIA configurations. Review the following before selecting it:

- GPU generation.
- Driver compatibility.
- Installed kernels.
- Matching kernel headers.
- Kernel-module build requirements.
- Initramfs tooling.
- Bootloader configuration.
- Existing driver configuration.

Package installation does not prove that the driver will load successfully or that a graphical session will start. Driver installation, module build, module loading, and graphical session verification are separate stages.

### Nouveau

Nouveau blacklisting is an optional hardware configuration operation. It must not proceed unless the replacement NVIDIA driver is available for the applicable kernels.

The operation must account for:

- Existing blacklist configuration.
- NVIDIA module availability.
- Kernel coverage.
- Initramfs configuration.
- Backup and restoration.
- Recovery after failed changes.

### Audio

The core desktop uses PipeWire and WirePlumber. The installer must identify conflicting audio packages and avoid silently removing existing audio configurations. Resolve any detected package conflicts before continuing.

### SDDM

SDDM is an optional display manager. The installer must account for existing display-manager services and avoid silently replacing an active display-manager configuration.

The SDDM installation and Catppuccin theme are separate responsibilities. Service state must be verified rather than inferred from package installation.

### GTK Themes

The theme integration provides Catppuccin-based desktop appearance options. Installing themes does not necessarily change the active GTK theme. Existing theme directories and user preferences must be preserved according to the module's ownership policy.

### Zsh Default Shell

Installing Zsh does not automatically change the default login shell. The default policy remains:

```bash
SET_DEFAULT_SHELL=false
```

Changing the login shell requires explicit user authorization.

### ASUS ROG

The ASUS ROG module provides optional hardware-management integration. It has repository and hardware prerequisites. Enable it only on compatible ASUS hardware after reviewing its dependencies.

### Input Group

The input-group option changes user membership in the `input` group. This can grant access to input devices and has security implications.

> [!CAUTION]
> Enable this option only when the additional permissions are required and understood.

---

## Package Management and Update Policy

The installer uses two package-management paths.

### Official Arch Repositories

Official packages are installed through `pacman`. The shared package functions are responsible for common operations such as:

- Package-name validation.
- Package availability checks.
- Installed-package detection.
- Installation.
- Result verification.

Example:

```bash
sudo pacman -S --needed package
```

### Arch User Repository

The installer supports [Yay](https://github.com/Jguer/yay) and [Paru](https://github.com/Morganamilo/paru). The selected helper handles AUR package installation.

```bash
yay -S --needed package
# or
paru -S --needed package
```

> [!WARNING]
> AUR packages can execute build scripts on your system. Review their build definitions and dependencies before installation.

### System Update Policy

The installer does **not** automatically perform a full system upgrade. It avoids using standalone `sudo pacman -Sy`, and it does not silently perform `sudo pacman -Syu`.

When update information is available, the installer can notify the user and request a decision. The user remains responsible for maintaining the Arch Linux installation.

---

## Configuration and Resource Ownership

Preserving existing configuration is a core project requirement. Different modules may use different configuration strategies depending on resource ownership.

### Ownership Categories

| Resource | Policy |
| --- | --- |
| Installer-owned system packages | Managed by installation modules |
| Installer-created system configuration | Managed according to documented module policy |
| Existing system configuration | Preserve unless explicitly authorized |
| User dotfiles | Owned by archdotfiles |
| Shell configuration | Owned by shell-config |
| Neovim configuration | Owned by nvim-config |
| WezTerm configuration | Owned by wezterm-config |
| Unknown resources | Preserve |

### Configuration Safety

The installer must:

- Validate destination paths.
- Check symbolic links before modifying files.
- Preserve existing user configuration.
- Avoid overwriting unrelated files.
- Use backups where required.
- Report skipped operations.
- Distinguish successful changes from failed operations.

Configuration preservation is module-specific. The project does not claim that every installation operation is transactional or automatically reversible.

---

## Uninstallation

The project provides a selective uninstaller:

```bash
bash ./uninstall.sh
```

It allows users to select supported packages and configuration directories for removal. The current uninstaller uses explicit allowlists rather than a complete installation manifest.

### Available Operations

| Option | Purpose |
| --- | --- |
| `--list` | List supported removal targets |
| `--dry-run` | Preview removal operations |
| `--packages` | Select package removal |
| `--directories` | Select configuration-directory removal |
| `--purge` | Enable permanent configuration deletion |
| `--yes` | Confirm supported non-interactive operations |

Check the current help output for exact usage:

```bash
bash ./uninstall.sh --help
```

### Package Removal

The uninstaller uses an explicit package allowlist and pacman's dependency-resolution behavior:

```bash
sudo pacman -Rns package
```

Review the proposed package transaction before confirming it. The uninstaller does not perform a separate global orphan-removal operation.

### Configuration Removal

The uninstaller supports selected configuration directories under `~/.config/`.

- Configuration removal uses backups by default.
- Permanent deletion requires the explicit `--purge` option.
- Symbolic-link targets are rejected by the current safety checks.

### Uninstallation Limitations

Uninstallation is selective. It is **not** a complete system rollback. The current implementation does not guarantee:

- Complete attribution of every installed package.
- Restoration of every modified system configuration.
- Restoration of bootloader state.
- Restoration of all initramfs changes.
- Reversal of every service operation.
- Removal of all resources created during installation.

Resources with uncertain ownership must not be removed automatically.

---

## Dry-Run and Safety

The main installer provides a `--dry-run` option. Dry-run behavior must be evaluated according to the actual capabilities of each module, and a dry-run must not be assumed safe merely because a module accepts the argument.

The intended contract is that dry-run previews planned operations without performing persistent installation changes. It must not silently:

- Install or remove packages.
- Modify system configuration.
- Modify user configuration.
- Enable or disable services.
- Rebuild initramfs.
- Modify bootloader configuration.
- Update installation records.
- Perform destructive operations.

The parent installer's logging infrastructure is a documented exception. Dry-run output must clearly distinguish planned operations from completed operations.

> [!NOTE]
> Dry-run coverage is module-specific and must be verified through automated testing. Do not interpret a skipped module as a successful dry-run.

---

## Logs and Troubleshooting

### Installation Logs

Installation logs are managed by the parent installer. The logging implementation is responsible for:

- Recording installation operations.
- Capturing relevant output.
- Reporting module failures.
- Providing diagnostic information.
- Protecting log files.
- Handling cleanup.

Check the current installer implementation for the actual log location and retention behavior.

### Troubleshooting Checklist

If installation fails, review:

1. The error message and failing module.
2. Bash and Arch Linux compatibility.
3. `sudo` privileges.
4. Network connectivity.
5. Configured pacman repositories.
6. AUR helper availability.
7. Kernel headers and hardware compatibility.
8. Existing display-manager services.
9. Audio package conflicts.
10. Preset validity and feature dependencies.
11. Relevant installation logs.

When reporting an issue, include:

- Repository revision.
- Installation command.
- Selected preset.
- Selected optional features.
- Relevant error output.
- Relevant log excerpts.

> [!CAUTION]
> Remove usernames, personal paths, tokens, and other sensitive information before sharing logs publicly.

---

## Development and Testing

Contributions are welcome. The project follows a milestone-based engineering process. Changes should be focused, reviewable, and supported by appropriate validation.

### Repository Setup

```bash
git clone https://github.com/hetfs/Arch-hyprland.git
cd Arch-hyprland
```

### Bash Syntax Validation

```bash
bash -n install.sh
bash -n uninstall.sh
bash -n auto-install.sh
```

Validate installation modules:

```bash
find install-scripts -type f -name '*.sh' -print0 |
  while IFS= read -r -d '' file; do
    bash -n "$file" || exit 1
  done
```

### ShellCheck

Install [ShellCheck](https://www.shellcheck.net/) using your preferred package-management method, then run:

```bash
shellcheck install.sh uninstall.sh auto-install.sh
```

For installation modules:

```bash
find install-scripts -type f -name '*.sh' -print0 |
  xargs -0 shellcheck
```

### Testing Requirements

Changes should be validated according to their impact.

| Change | Required validation |
| --- | --- |
| Preset changes | Schema and feature-availability validation |
| Shared functions | Unit and integration tests |
| Installation modules | Syntax, ShellCheck, and controlled execution tests |
| Package operations | Command-wrapper and package-state tests |
| Service operations | Isolated service-state tests |
| Configuration changes | Ownership, preservation, and restoration tests |
| Hardware modules | Hardware compatibility and recovery tests |
| Uninstaller | Removal previews, backup, and restoration tests |
| Dry-run behavior | Filesystem and command-side-effect verification |
| Documentation | Vale and Markdown linting |

### Integration Testing

Test the parent installer and its modules together. Important scenarios include:

- Valid and invalid presets.
- Missing optional modules.
- Shared-library loading.
- Package-manager failures.
- AUR helper failures.
- Existing user configuration.
- Dotfiles source initialization.
- `chezmoi diff` review.
- Cancellation and confirmation paths.
- Interrupted operations.
- Uninstaller previews.
- Cleanup failures.

### System Testing

Use disposable Arch Linux virtual machines for operations that affect:

- System packages.
- Services.
- Kernel modules.
- Initramfs.
- Display managers.
- System-wide configuration.

> [!WARNING]
> Do not use a production system as the primary environment for destructive integration tests.

### Contribution Principles

- Preserve established architecture.
- Keep module responsibilities focused.
- Reuse shared functions.
- Respect external configuration ownership.
- Avoid unrelated file modifications.
- Preserve existing user state.
- Add tests for new behavior.
- Update documentation when implementation changes.
- Report unverified behavior honestly.

---

## Documentation

Project documentation is maintained under [`docs/`](docs/). The architecture documentation specification defines the expected documentation structure and responsibilities.

| Document | Purpose |
| --- | --- |
| [`docs/architecture/documents.md`](docs/architecture/documents.md) | Documentation structure and authoring requirements |
| [`docs/architecture/roadmap.md`](docs/architecture/roadmap.md) | Engineering roadmap |
| [`docs/architecture/overview.md`](docs/architecture/overview.md) | System architecture |
| [`docs/architecture/installer-flow.md`](docs/architecture/installer-flow.md) | Installation execution flow |
| [`docs/architecture/feature-module-map.md`](docs/architecture/feature-module-map.md) | Feature-to-module mapping |
| [`docs/development/engineering-findings.md`](docs/development/engineering-findings.md) | Verified engineering findings |

The canonical roadmap is intended to move to `docs/roadmap.md`. Until that migration is completed, use the existing roadmap location.

Documentation must describe verified implementation behavior. Planned functionality and known limitations must remain clearly identified.

---

## References

### HETFS Projects

| Project | Description |
| --- | --- |
| [HETFS Arch-Hyprland](https://github.com/hetfs/Arch-hyprland) | Main Arch Linux installer |
| [HETFS archdotfiles](https://github.com/hetfs/archdotfiles) | User-level dotfiles and chezmoi management |
| [HETFS shell-config](https://github.com/hetfs/shell-config) | Shell configuration |
| [HETFS nvim-config](https://github.com/hetfs/nvim-config) | Neovim configuration |
| [HETFS wezterm-config](https://github.com/hetfs/wezterm-config) | WezTerm configuration |

### Upstream Projects

| Project | Description |
| --- | --- |
| [Arch Linux](https://archlinux.org/) | Linux distribution |
| [Arch Wiki](https://wiki.archlinux.org/) | System administration documentation |
| [Hyprland](https://github.com/hyprwm/Hyprland) | Wayland compositor |
| [WezTerm](https://wezfurlong.org/wezterm/) | Terminal emulator |
| [chezmoi](https://www.chezmoi.io/) | Dotfiles management |
| [Yay](https://github.com/Jguer/yay) | AUR helper |
| [Paru](https://github.com/Morganamilo/paru) | AUR helper |
| [Catppuccin](https://github.com/catppuccin) | Color scheme and themes |

---

## License

HETFS Arch-Hyprland is distributed under the GNU General Public License v3.0 (GPL-3.0). See [LICENSE](LICENSE) for the complete license terms.

---

<p align="center">
  <strong>HETFS LTD.</strong>
  <br />
  <em>Code for a Brighter Future.</em>
</p>
