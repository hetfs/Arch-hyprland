<p align="center">
  <img src="assets/Arch-banner.png" alt="Arch - Hyprland Install Script Banner" width="800" />
</p>

<h1 align="center">🛠️ Arch - Hyprland Install Script</h1>

<p align="center">
  <a href="https://archlinux.org/">
    <img src="https://img.shields.io/badge/Arch%20Linux-1793D1?style=for-the-badge&logo=arch-linux&logoColor=white" alt="Arch Linux Badge" />
  </a>
  <a href="https://github.com/hyprwm/Hyprland">
    <img src="https://img.shields.io/badge/Hyprland-00AEEF?style=for-the-badge&logo=wayland&logoColor=white" alt="Hyprland Badge" />
  </a>
  <a href="https://github.com/hetfs/Arch-hyprland/stargazers">
    <img src="https://img.shields.io/github/stars/hetfs/Arch-hyprland?style=for-the-badge&logo=github" alt="GitHub Stars Badge" />
  </a>
  <a href="https://github.com/hetfs/Arch-hyprland/blob/main/LICENSE">
    <img src="https://img.shields.io/github/license/hetfs/Arch-hyprland?style=for-the-badge" alt="License Badge" />
  </a>
</p>

A modular installer for configuring an existing Arch Linux installation with the Hyprland desktop environment.

HETFS Arch-Hyprland automates desktop provisioning through an interactive installer, modular Bash scripts, shared package-management functions, and configurable installation presets. It provides a curated desktop environment while allowing users to select additional components, configure hardware-specific options, and manage installation choices.

> **Important:** This project configures an existing Arch Linux installation. It does **not** install Arch Linux itself.

---

## Table of Contents

- [Features](#features)
- [Desktop Environment](#desktop-environment)
- [Requirements](#requirements)
  - [Supported Environment](#supported-environment)
  - [Required Utilities](#required-utilities)
  - [Before Installation](#before-installation)
- [Installation](#installation)
  - [Automatic Installation](#automatic-installation)
  - [Manual Installation](#manual-installation)
- [Installation Presets](#installation-presets)
- [Optional Components](#optional-components)
- [Implementation Details](#implementation-details)
  - [Installer Architecture](#installer-architecture)
  - [Repository Structure](#repository-structure)
  - [Installation Workflow](#installation-workflow)
  - [Package Management](#package-management)
  - [System Update Policy](#system-update-policy)
  - [Configuration Handling](#configuration-handling)
- [Hardware and Compatibility](#hardware-and-compatibility)
  - [NVIDIA](#nvidia)
  - [Nouveau](#nouveau)
  - [Audio](#audio)
  - [SDDM](#sddm)
  - [GTK Themes](#gtk-themes)
  - [Zsh](#zsh)
  - [ASUS ROG](#asus-rog)
  - [Input Group](#input-group)
- [Uninstallation](#uninstallation)
- [Logs and Troubleshooting](#logs-and-troubleshooting)
- [Development](#development)
- [References](#references)
- [License](#license)

---

## Features

- 🖥️ Interactive installation powered by **Whiptail**
- 🧩 Modular installation scripts with shared functions
- 📦 Official repository and AUR package management
- 🔍 Automatic hardware and display-manager detection
- ⚙️ Configurable installation presets
- 🎨 Optional desktop components and themes
- ✅ Package installation and verification
- 📝 Centralized installation logging
- 🧹 Selective package and configuration removal
- 🛡️ Protection against unintended system upgrades

---

## Desktop Environment

The core installation provisions a curated Hyprland desktop environment.

| Component | Purpose |
|---|---|
| **Hyprland** | Wayland compositor |
| **Waybar** | Status bar |
| **WezTerm** | Terminal emulator |
| **Neovim** | Text editor |
| **bottom** | System resource monitor |
| **Rofi (Wayland)** | Application launcher |
| **SwayNotificationCenter** | Notification management |
| **cliphist** | Clipboard history |
| **grim, slurp, swappy** | Screenshot utilities |
| **swww** | Wallpaper management |
| **Wallust** | Dynamic color generation |
| **Kvantum** | Qt theme management |
| **Fastfetch** | System information |
| **PipeWire, WirePlumber** | Audio management |
| **Hypridle, Hyprlock** | Idle and screen-lock management |
| **wl-clipboard** | Wayland clipboard utilities |

> The actual package definitions are maintained in the installation scripts.

---

## Requirements

### Supported Environment

| Requirement | Details |
|---|---|
| **Operating system** | Arch Linux |
| **Bash** | 4.4 or newer |
| **User account** | Regular non-root account |
| **Privileges** | Working `sudo` access |
| **Network** | Internet connection |
| **Package manager** | `pacman` |
| **Interface** | Interactive terminal and Whiptail |
| **AUR helper** | Yay or Paru |

### Required Utilities

The installer validates its required system commands before proceeding.

Additional utilities are installed or checked during preflight:

- `libnewt` and `whiptail` for interactive dialogs
- `pciutils` and `lspci` for hardware detection
- `git` and `makepkg` for AUR helper installation and package builds

The automatic bootstrap also requires `curl`.

### Before Installation

- Update your Arch Linux system.
- Resolve existing `pacman` database or package-manager issues.
- Back up important personal files and configurations.
- Ensure your internet connection is working.
- Verify that your user has `sudo` privileges.
- Review hardware-specific requirements before selecting optional components.
- ⚠️ **Do not run the installer or bootstrap as root.**

---

## Installation

Choose either automatic or manual installation.

### Automatic Installation

Run:

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/hetfs/Arch-hyprland/main/auto-install.sh)
```

The bootstrap script:

1. Validates the Arch Linux environment.
2. Checks for Git and installs it if necessary.
3. Clones the repository when no checkout exists.
4. Fast-forwards an existing clean checkout.
5. Refuses to modify a checkout containing local changes.
6. Launches `install.sh`.

> The bootstrap does **not** stash, reset, rebase, or discard local repository changes.

You can also forward installer arguments:

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/hetfs/Arch-hyprland/main/auto-install.sh) --preset presets/default.conf
```

> 💡 Review [`auto-install.sh`](https://github.com/hetfs/Arch-hyprland/blob/main/auto-install.sh) before executing it.

### Manual Installation

1. **Clone the repository:**

   ```bash
   git clone --depth=1 https://github.com/hetfs/Arch-hyprland.git ~/Arch-Hyprland
   ```

2. **Enter the project directory:**

   ```bash
   cd ~/Arch-Hyprland
   ```

3. **Start the installer:**

   ```bash
   bash ./install.sh
   ```

4. **Follow the interactive prompts.**

The installer checks the environment, evaluates available system updates, resolves an AUR helper, detects relevant hardware, and presents the component selection interface.

---

## Installation Presets

Presets provide initial selections for the interactive installer.

They are plain configuration files containing `ON` and `OFF` values. They are parsed and validated by the installer and are **never executed or sourced as shell scripts**.

| Preset | Description | Status |
|---|---|---|
| [`default.conf`](presets/default.conf) | Conservative installation with optional components disabled | ✅ Available |
| [`minimal.conf`](presets/minimal.conf) | Minimal desktop selection with XDG portal and HETFS dotfiles enabled | ❌ Unavailable |
| [`gaming.conf`](presets/gaming.conf) | Gaming-oriented selection with hardware and desktop options enabled | ❌ Unavailable |

**Using a preset:**

```bash
bash ./install.sh --preset presets/default.conf
```

### Current Preset Limitation

> ⚠️ `minimal.conf` and `gaming.conf` are currently **unusable**.

Both presets enable:

```text
dots=ON
```

However, the installer requires:

```text
install-scripts/dotfiles-main.sh
```

This file is **missing** from the current repository. Consequently, script validation fails before the installation modules execute.

The affected presets should **not** be used until the missing module is implemented.

The currently usable preset is:

```bash
bash ./install.sh --preset presets/default.conf
```

The default preset keeps the dotfiles option disabled.

For the separate HETFS desktop configuration, see [HETFS Hyprland-Dots](https://github.com/hetfs/Hyprland-Dots).

---

## Optional Components

The installer provides additional components through selectable installation modules.

| Component | Description |
|---|---|
| **Bluetooth** | BlueZ installation and Bluetooth service configuration |
| **Thunar** | File manager, archive integration, and default file-manager configuration |
| **SDDM** | Display manager installation and service configuration |
| **Catppuccin SDDM** | Mocha Mauve login theme |
| **GTK themes** | Catppuccin themes and additional icon collections |
| **NVIDIA** | NVIDIA graphics driver and Wayland configuration |
| **Nouveau** | Nouveau driver blacklisting |
| **XDG portals** | Hyprland and GTK portal backends |
| **Quickshell** | Desktop shell framework |
| **Zsh** | Zsh and Oh My Zsh configuration |
| **Pokémon color scripts** | Terminal customization |
| **ASUS ROG tools** | ASUS laptop management utilities |
| **Input group** | Optional input-device permissions |
| **HETFS dotfiles** | Preconfigured desktop configuration; **currently unavailable** because its installation module is missing |

> Some options have dependencies or hardware requirements. The installer validates selected components before executing their modules.

---

## Implementation Details

### Installer Architecture

The project separates installation orchestration, shared package operations, and individual component configuration.

The main entry point is `install.sh`.

It owns:

- Environment validation
- User interaction and installation selections
- Preset parsing and validation
- Hardware and display-manager detection
- Installation ordering
- Logging and output capture
- Module execution
- System update policy

`Global_functions.sh` provides shared functionality for:

- Package-name validation
- Package and package-group verification
- Pacman installation
- AUR package installation
- AUR helper resolution
- Package removal

Individual modules implement their respective installation and configuration responsibilities.

### Repository Structure

```text
Arch-hyprland/
├── assets/
│   └── fastfetch/
├── docs/
├── install-scripts/
│   ├── 00-base.sh
│   ├── 01-hypr-pkgs.sh
│   ├── 02-Final-Check.sh
│   ├── Global_functions.sh
│   ├── InputGroup.sh
│   ├── bluetooth.sh
│   ├── fonts.sh
│   ├── gtk_themes.sh
│   ├── hyprland.sh
│   ├── nvidia.sh
│   ├── nvidia_nouveau.sh
│   ├── pacman.sh
│   ├── paru.sh
│   ├── pipewire.sh
│   ├── quickshell.sh
│   ├── rog.sh
│   ├── sddm.sh
│   ├── sddm_theme.sh
│   ├── thunar.sh
│   ├── thunar_default.sh
│   ├── yay.sh
│   ├── xdph.sh
│   ├── zsh.sh
│   └── zsh_pokemon.sh
├── presets/
│   ├── default.conf
│   ├── gaming.conf
│   └── minimal.conf
├── src/
├── static/
├── Install-Logs/
├── auto-install.sh
├── install.sh
├── uninstall.sh
├── LICENSE
└── README.md
```

> The directory listing above describes the principal installation modules. It does **not** imply that every module can be executed independently.

### Installation Workflow

The main installer performs the following operations:

1. Validate Bash, Arch Linux, required commands, and user privileges.
2. Initialize logging and acquire the installer lock.
3. Check for conflicting PulseAudio packages.
4. Install or verify Whiptail and hardware-detection utilities.
5. Check available system updates when `checkupdates` is available.
6. Load and validate the selected preset.
7. Resolve the AUR helper.
8. Detect active display managers and relevant hardware.
9. Present and validate installation selections.
10. Verify that every required installation script exists.
11. Install foundational packages.
12. Configure `pacman` and the selected AUR helper.
13. Install Hyprland packages, audio support, fonts, and the compositor.
14. Execute selected optional modules.
15. Install missing Fastfetch assets without overwriting existing files.
16. Perform final package verification.

### Package Management

The installer uses two package-management paths.

**Official Arch Linux repositories**

Packages are installed through:

```bash
sudo pacman -S --needed --noconfirm package
```

The shared package functions validate package names, check installation state, and verify installation results.

**Arch User Repository (AUR)**

The installer supports:

- **Yay**
- **Paru**

If neither helper is available, the installer presents an interactive selection.

The corresponding helper module builds and installs the selected AUR helper using `makepkg` as the regular user.

AUR packages are installed through the selected helper:

```bash
yay -S --needed --noconfirm package
```

Or:

```bash
paru -S --needed --noconfirm package
```

> ⚠️ AUR build scripts execute code on your system. Review AUR package definitions before building or installing them.

### System Update Policy

The installer does **not** automatically perform:

```bash
sudo pacman -Syu
```

It also avoids standalone package database synchronization through:

```bash
sudo pacman -Sy
```

When `checkupdates` is available, the installer checks whether updates are pending and asks whether to continue.

If update status cannot be verified, the installer informs the user and requests confirmation before continuing.

**The user remains responsible for maintaining the Arch Linux system.**

### Configuration Handling

Configuration handling is implemented by individual modules rather than a single global backup mechanism.

Examples include:

- Fastfetch assets are copied **without overwriting** existing files.
- Thunar configuration **preserves** existing user configuration.
- GTK theme installation **preserves** existing theme directories.
- Zsh-related modifications have module-specific configuration handling.
- NVIDIA configuration uses dedicated configuration files and backups for affected bootloader files.

> These protections are module-specific. They do **not** constitute a complete installation backup or transactional rollback system.

---

## Hardware and Compatibility

### NVIDIA

The NVIDIA module:

- Detects NVIDIA hardware
- Checks GPU compatibility with the open kernel-module driver
- Uses `nvidia-open-dkms`
- Installs headers for detected installed kernels
- Configures DRM modesetting
- Handles initramfs regeneration when required
- Configures supported active bootloaders, including GRUB and systemd-boot
- Creates backups of affected bootloader files before modifying them

> Legacy NVIDIA driver installation is **not** provided by this module.

Verify your GPU generation, installed kernels, kernel headers, and bootloader configuration before enabling NVIDIA support.

### Nouveau

The Nouveau blacklist option depends on successful NVIDIA driver configuration.

The module verifies NVIDIA kernel-module availability before blacklisting Nouveau to avoid leaving the system without a usable graphics driver.

### Audio

The core installation uses PipeWire and WirePlumber.

The installer checks for an installed `pulseaudio` package and **stops** when it detects this conflict.

It does **not** automatically remove PulseAudio.

> Resolve the conflict before proceeding.

### SDDM

The SDDM module installs the display manager and enables its system service.

The parent installer checks for active display managers before presenting the SDDM option.

If another display manager is active, SDDM installation is skipped.

The SDDM module does **not**:

- Stop or disable another display manager
- Start SDDM during installation
- Install the Catppuccin theme
- Modify existing SDDM configuration

The theme is managed separately through `sddm_theme.sh`.

### GTK Themes

Catppuccin Mocha Mauve is the default theme flavor.

The GTK theme module preserves existing theme directories. **Installing themes does not automatically change the active GTK theme.**

### Zsh

**Installing Zsh does not automatically change the user's login shell.**

Existing shell configuration is handled by the relevant module.

### ASUS ROG

The ROG module requires the supported OGC `pacman` repository to be configured and synchronized.

It installs ASUS hardware-management utilities and checks for potential power-profile service conflicts.

> Enable this option **only** on supported ASUS ROG hardware.

### Input Group

The input-group option adds the current user to the `input` group when necessary.

> Membership can grant access to input devices. Enable it **only** when you understand and accept the associated permissions.

---

## Uninstallation

Run the uninstaller from the repository root:

```bash
bash ./uninstall.sh
```

The uninstaller provides an interactive workflow for selecting packages and configuration directories.

### Package Removal

The uninstaller maintains an explicit package allowlist.

Supported package selections include:

- **Core desktop:** `hyprland`, `hypridle`, `hyprlock`
- **Terminal and editor:** `wezterm`, `neovim`, `bottom`
- **Desktop utilities:** `waybar`, `rofi-wayland`, `swaync`, `swww`, `cliphist`, `grim`, `slurp`, `swappy`, `wl-clipboard`
- **Themes and appearance:** `kvantum`, `qt5ct`, `qt6ct`, `wallust`, `nwg-look`
- **Media and system utilities:** `cava`, `fastfetch`, `brightnessctl`, `imagemagick`, `mpv`, `playerctl`, `pavucontrol`, `pamixer`, `nvtop`, `yt-dlp`
- **Additional applications and supporting packages:** `thunar`, `thunar-archive-plugin`, `thunar-volman`, `tumbler`, `xarchiver`, `ffmpegthumbnailer`, `network-manager-applet`, `nwg-displays`, `mousepad`, `mpv-mpris`, `pokemon-colorscripts-git`, `pyprland`, `qalculate-gtk`, `yad`, `wlogout`, `hyprpolkitagent`, `xdg-desktop-portal-hyprland`

Only explicitly selected packages are processed.

Package removal uses:

```bash
sudo pacman -Rns --noconfirm package
```

> ⚠️ Review the `pacman` transaction and its dependency-removal list before proceeding.

### Configuration Directory Removal

The uninstaller supports selective removal of the following directories under `~/.config`:

```text
hypr/   waybar/   wezterm/   nvim/   rofi/   swaync/   thunar/   fastfetch/   swww/   kitty/
```

Only directories selected by the user are targeted.

The uninstaller refuses symbolic-link configuration targets and does **not** remove the entire `~/.config` directory.

### Removal Workflow

1. Confirm that you want to start the uninstaller.
2. Select packages using the Whiptail checklist.
3. Select configuration directories.
4. Review the complete selection summary.
5. Confirm the removal operation.
6. Authenticate with `sudo` when package removal is selected.
7. Review the final operation summary and log.

> Cancellation before final confirmation does **not** perform removal operations.

### Uninstallation Limitations

Uninstallation is **selective**, not a complete system rollback.

The uninstaller:

- Does **not** automatically remove orphaned packages
- Does **not** restore previous system configurations
- Does **not** reverse every service or hardware configuration change
- Does **not** restore bootloader or initramfs state
- Does **not** remove unselected packages or configuration directories

> The package allowlist is not an exact record of every package installed by the installer. Review the selections carefully before confirming removal.

---

## Logs and Troubleshooting

### Installation Logs

Installation logs are stored in:

```text
Install-Logs/
```

The installer creates timestamped session logs and protects its log files with restricted permissions.

It also uses a lock file to prevent multiple installer instances from running simultaneously.

Old installation logs are subject to best-effort rotation after **30 days**.

### Uninstallation Logs

Uninstallation logs are stored in:

```text
~/.hyprland-uninstall-logs/
```

Each uninstallation creates a timestamped log recording selected operations, skipped items, failures, and the final summary.

### Troubleshooting Checklist

When installation fails, check:

- Your Arch Linux installation and Bash version
- Your `sudo` permissions
- Network connectivity and configured repositories
- The availability of the selected AUR helper
- Installed kernel headers and hardware compatibility
- Existing PulseAudio packages
- Active display-manager services
- The selected preset and its component dependencies
- The latest installation log

When reporting an issue, include:

- The command used to launch the installer
- The selected preset and optional components
- The relevant error output
- The corresponding installation log

> ⚠️ Remove usernames, personal paths, tokens, and other sensitive information before sharing logs publicly.

---

## Development

Contributions are welcome.

### Validate Shell Syntax

Run the syntax checks from the repository root:

```bash
bash -n install.sh
bash -n uninstall.sh
bash -n auto-install.sh
bash -n install-scripts/*.sh
```

### Run ShellCheck

Install ShellCheck if necessary, then run:

```bash
shellcheck install.sh uninstall.sh auto-install.sh install-scripts/*.sh
```

### Testing Recommendations

Test changes in an Arch Linux **virtual machine** before applying them to a production installation.

Use a VM snapshot to make it easier to restore the test environment after installation experiments.

For meaningful testing:

- Test preset parsing and invalid configuration handling
- Verify missing-module detection
- Check official repository and AUR package handling
- Verify package installation results
- Test hardware-dependent modules on supported hardware
- Verify service activation and configuration changes
- Exercise uninstaller selection and cancellation paths
- Check that existing user configuration is preserved where the module promises preservation

> Individual installation scripts should **not** automatically be treated as standalone commands. The main installer supplies execution order, shared package functions, and the selected AUR helper.
>
> Review each module's usage instructions and requirements before testing it independently.
>
> Syntax validation and ShellCheck do **not** replace functional installation testing.

---

## References

| Reference | Purpose |
|---|---|
| [HETFS Arch-Hyprland](https://github.com/hetfs/Arch-hyprland) | Main installer repository |
| [HETFS Hyprland-Dots](https://github.com/hetfs/Hyprland-Dots) | Separate HETFS desktop configuration project |
| [Hyprland](https://hyprland.org/) | Upstream Wayland compositor |
| [Hyprland Wiki](https://wiki.hyprland.org/) | Configuration, installation, and troubleshooting documentation |
| [Arch Linux](https://archlinux.org/) | Official distribution and package repositories |
| [Arch Wiki](https://wiki.archlinux.org/) | System administration and package-management documentation |
| [Catppuccin GTK](https://github.com/catppuccin/gtk) | GTK theme source |
| [Catppuccin SDDM](https://github.com/catppuccin/sddm) | SDDM login theme source |
| [JaKooLit GTK Themes and Icons](https://github.com/JaKooLit) | Additional GTK themes and icon resources |

> **HETFS Hyprland-Dots** is a separate configuration project, not a currently functioning dependency of the installer. Its installation integration remains unavailable until `dotfiles-main.sh` is implemented.

---

## License

This project is distributed under the **GNU General Public License v3.0 (GPL-3.0)**.

See the [LICENSE](LICENSE) file for the complete license terms.

---

**HETFS LTD.** — *Code for a Brighter Future.*
