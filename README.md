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

HETFS Arch-Hyprland provides an interactive installation workflow with modular scripts, shared functions, and selectable presets. It installs a curated desktop environment while giving users control over optional components.

---

## Table of Contents

- [Features](#features)
- [Desktop Environment](#desktop-environment)
- [Requirements](#requirements)
- [Installation](#installation)
  - [Automatic Installation](#automatic-installation)
  - [Manual Installation](#manual-installation)
- [Installation Presets](#installation-presets)
- [Optional Components](#optional-components)
- [Important Notes](#important-notes)
- [Uninstallation](#uninstallation)
- [Logs and Troubleshooting](#logs-and-troubleshooting)
- [Development](#development)
- [References](#references)
- [License](#license)

---

## Features

- 🖥️ Interactive installation powered by **Whiptail**
- 🧩 Modular installation scripts
- 📦 Shared package-management functions
- 🔍 Hardware and display-manager detection
- ⚙️ Configurable installation presets
- 🎨 Optional desktop components and themes
- 📝 Installation logging and package verification
- 🧹 Selective uninstallation

---

## Desktop Environment

The default desktop configuration includes:

| Component | Purpose |
|---|---|
| **Hyprland** | Wayland compositor |
| **WezTerm** | Terminal emulator |
| **Neovim** | Text editor |
| **bottom** | System monitor |
| **Waybar** | Status bar |
| **Rofi** | Application launcher |
| **SwayNotificationCenter** | Notification management |
| **cliphist** | Clipboard history |
| **grim, slurp, swappy** | Screenshot tools |
| **swww** | Wallpaper management |
| **Kvantum, Wallust** | Theme customization |
| **Fastfetch** | System information |
| **PipeWire, WirePlumber** | Audio management |

> The repository's package definitions determine the actual installation defaults.

---

## Requirements

| Requirement | Details |
|---|---|
| **Operating system** | Arch Linux |
| **Bash** | 4.4 or newer |
| **User** | Regular user account |
| **Privileges** | Working `sudo` access |
| **Network** | Internet connection |
| **Automatic installation** | `curl` |
| **Manual installation** | `git` |
| **Interface** | Whiptail |

**Before installation:**

- Update your Arch Linux system.
- Resolve existing package-manager issues.
- Back up important files and configurations.
- Check hardware compatibility before selecting hardware-specific components.
- ⚠️ **Do not run the installer as root.**

---

## Installation

Choose either automatic or manual installation.

### Automatic Installation

Run:

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/hetfs/Arch-hyprland/main/auto-install.sh)
```

The bootstrap script checks the environment, installs Git if needed, obtains the repository, and launches the installer.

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

3. **Run the installer:**

   ```bash
   bash ./install.sh
   ```

---

## Installation Presets

Presets provide initial selections for the interactive installer.

| Preset | Description |
|---|---|
| [`default.conf`](presets/default.conf) | General installation with optional features disabled |
| [`minimal.conf`](presets/minimal.conf) | Minimal selection profile |
| [`gaming.conf`](presets/gaming.conf) | Broad selection of optional components |

**Run a preset:**

```bash
bash ./install.sh --preset presets/default.conf
```

Replace `default.conf` with `minimal.conf` or `gaming.conf` as needed.

> ⚠️ **Current limitation:** The installer references `install-scripts/dotfiles-main.sh`, which is missing from the current repository. The `minimal.conf` and `gaming.conf` presets enable the affected component and currently fail selection validation.
>
> Use `default.conf` and keep the dotfiles option disabled until this issue is resolved.
>
> For a separate dotfiles installation, see [HETFS Hyprland-Dots](https://github.com/hetfs/Hyprland-Dots).

---

## Optional Components

The installer provides additional modules for:

| Component | Description |
|---|---|
| **Bluetooth** | BlueZ and Blueman |
| **Thunar** | File manager and supporting utilities |
| **SDDM** | Display manager |
| **Catppuccin SDDM** | Mocha Mauve login theme |
| **GTK themes** | Catppuccin themes and icon collections |
| **NVIDIA** | NVIDIA graphics configuration |
| **XDG portals** | Hyprland and GTK portal backends |
| **Quickshell** | Desktop shell framework |
| **Zsh** | Shell and plugins |
| **Pokémon color scripts** | Terminal customization |
| **ASUS ROG tools** | ASUS hardware-management utilities |
| **Input group** | Optional input-device permissions |

---

## Important Notes

- **NVIDIA:** Check GPU and kernel compatibility before installation. The module uses the open NVIDIA kernel-module package and does not provide a legacy driver installation path.
- **Audio:** PipeWire and WirePlumber are included. The installer stops when it detects a conflicting PulseAudio package; it does not remove it automatically.
- **SDDM:** The module enables the service but does not start it during installation. It also checks for an active conflicting display manager.
- **GTK themes:** Catppuccin Mocha Mauve is the default. Existing theme directories are preserved. Installing themes does not automatically change your active GTK theme.
- **Zsh:** Existing shell configuration is preserved by default. Installing Zsh does not automatically change your login shell.
- **Input group:** Adds the user to the `input` group, which can grant access to input devices. Enable it only if you accept the associated permissions.

---

## Uninstallation

Run the uninstaller from the repository root:

```bash
bash ./uninstall.sh
```

The uninstaller provides interactive selections for supported packages and configuration directories.

It uses `pacman -Rns` for selected package removal and records its activity in:

```text
~/.hyprland-uninstall-logs/
```

> ⚠️ **Important:** Uninstallation is selective, not a complete system rollback. It does not guarantee restoration of every configuration, service, graphics, or bootloader change. Review the package-manager transaction before confirming removal.

---

## Logs and Troubleshooting

**Installation logs:**

```text
Install-Logs/
```

**Uninstallation logs:**

```text
~/.hyprland-uninstall-logs/
```

For installation problems, check the latest log and verify:

- Your Arch Linux and Bash versions
- Your `sudo` access
- Network and repository connectivity
- AUR helper availability
- Hardware compatibility
- The selected installation preset and components

When reporting an issue, include the relevant log output and package-manager errors. **Remove personal information before sharing logs publicly.**

---

## Development

Contributions are welcome.

**Validate shell syntax:**

```bash
bash -n install.sh
bash -n uninstall.sh
bash -n install-scripts/*.sh
```

**Run ShellCheck when available:**

```bash
shellcheck install.sh uninstall.sh install-scripts/*.sh
```

> Test installation modules on an appropriate Arch Linux environment before submitting changes. Syntax checks alone do not verify package installation, service behavior, or hardware compatibility.

---

## References

- [HETFS Arch-Hyprland](https://github.com/hetfs/Arch-hyprland)
- [HETFS Hyprland-Dots](https://github.com/hetfs/Hyprland-Dots)
- [Hyprland](https://hyprland.org/)
- [Hyprland Wiki](https://wiki.hyprland.org/)
- [Arch Linux](https://archlinux.org/)
- [Arch Wiki](https://wiki.archlinux.org/)
- [Catppuccin GTK](https://github.com/catppuccin/gtk)
- [Catppuccin SDDM](https://github.com/catppuccin/sddm)
- [GTK Themes and Icons](https://www.gnome-look.org/)

---

## License

This project is distributed under the **MIT License**. See the [LICENSE](LICENSE) file for details.

---

**HETFS LTD.** — *Code for a Brighter Future.*
