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

HETFS Arch-Hyprland is a modular Bash installer that provisions the [Hyprland](https://github.com/hyprwm/Hyprland) desktop on an **existing** Arch Linux installation. It offers an interactive workflow, shared package-management functions, configurable presets, hardware-aware options, and optional integrations.

It keeps system provisioning separate from user-level configuration and integrates with external HETFS repositories rather than duplicating their assets.

> [!IMPORTANT]
> This installer configures an existing Arch Linux installation. It does **not** install Arch Linux itself.

> [!CAUTION]
> This project does **not** distribute a `curl | bash` bootstrap. Every entry point requires source obtained through a verifiable channel. See [Installation](#installation).

---

## Table of Contents

- [Features](#features)
- [Architecture and Ownership](#architecture-and-ownership)
- [Desktop Environment](#desktop-environment)
- [Requirements](#requirements)
- [Installation](#installation)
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
- [Security](#security)
- [Development and Testing](#development-and-testing)
- [Documentation](#documentation)
- [References](#references)
- [License](#license)

---

## Features

- **Interactive:** Whiptail-driven installer.
- **Modular:** independent installation modules.
- **Presets:** `default`, `minimal`, and `gaming` for reproducible feature selections.
- **Hardware-aware:** detects NVIDIA, Nouveau, and existing display managers.
- **External configuration:** integrates [archdotfiles](https://github.com/hetfs/archdotfiles) through chezmoi.
- **Non-destructive:** existing user files are never silently overwritten.
- **Selective uninstallation:** driven by explicit allowlists.
- **Conservative updates:** no automatic full system upgrade.
- **Verified inputs:** external references are pinned to reviewed commits.
- **AUR build gating:** `namcap` static analysis plus a required pre-build scanner hook.

---

## Architecture and Ownership

HETFS Arch-Hyprland keeps clear ownership boundaries between system provisioning and user-level configuration.

| Project | Responsibility |
| --- | --- |
| [Arch-Hyprland](https://github.com/hetfs/Arch-hyprland) | System provisioning, packages, hardware, services, desktop |
| [archdotfiles](https://github.com/hetfs/archdotfiles) | User-level dotfiles and chezmoi source |
| [shell-config](https://github.com/hetfs/shell-config) | Shell configuration |
| [nvim-config](https://github.com/hetfs/nvim-config) | Neovim configuration |
| [wezterm-config](https://github.com/hetfs/wezterm-config) | WezTerm configuration |

Each repository owns its own configuration. Arch-Hyprland integrates them but does not duplicate their files.

### Ownership Principles

1. System packages belong to the provisioning workflow.
2. Feature-specific system configuration belongs to its installation module.
3. User-level dotfiles belong to `archdotfiles`.
4. Shell, Neovim, and WezTerm configuration belong to their respective repositories.
5. Existing user configuration is preserved unless explicitly authorized.
6. Resources with uncertain ownership are preserved.

---

## Desktop Environment

The core installation provisions a curated Hyprland desktop.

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
| [grim](https://sr.ht/~emersion/grim/), [slurp](https://github.com/emersion/slurp), [swappy](https://github.com/jtheoof/swappy) | Screenshots |
| [swww](https://github.com/LGFae/swww) | Wallpapers |
| [Wallust](https://codeberg.org/explosion-mental/wallust) | Dynamic colors |
| [Kvantum](https://github.com/tsujan/Kvantum) | Qt themes |
| [Fastfetch](https://github.com/fastfetch-cli/fastfetch) | System information |
| [PipeWire](https://pipewire.org/) + [WirePlumber](https://pipewire.pages.freedesktop.org/wireplumber/) | Audio |
| [Hypridle](https://github.com/hyprwm/hypridle) + [Hyprlock](https://github.com/hyprwm/hyprlock) | Idle and lock management |
| [wl-clipboard](https://github.com/bugaevc/wl-clipboard) | Wayland clipboard utilities |

> [!NOTE]
> The installation scripts are the source of truth for package definitions. This table describes intended components and does not guarantee that every optional package is installed.

---

## Requirements

| Requirement | Details |
| --- | --- |
| OS | Arch Linux |
| Shell | Bash 4.4+ |
| Account | Regular non-root user with working `sudo` |
| Network | Internet access |
| Package manager | `pacman` |
| Interface | Interactive terminal with Whiptail |
| AUR helper | [Yay](https://github.com/Jguer/yay) or [Paru](https://github.com/Morganamilo/paru) |

### Required Utilities

| Utility | Purpose |
| --- | --- |
| `bash` | Installer execution |
| `sudo` | Privileged operations |
| `pacman` | Official package management |
| `git` | Repository operations |
| `makepkg` | AUR package builds |
| `namcap` | AUR PKGBUILD static analysis |
| `whiptail` | Interactive selection interface |
| `lspci` | Hardware detection |
| `curl` | Verified bootstrap download |
| `checkupdates` | Optional update checks |

> [!WARNING]
> Do **not** run the installer as root. Run it from your regular user account.

---

## Installation

### Manual Installation (recommended)

**1. Clone and pin to a reviewed commit**

```bash
git clone https://github.com/hetfs/Arch-hyprland.git ~/Arch-Hyprland
cd ~/Arch-Hyprland
git log --oneline -20
git checkout <reviewed-commit>
```

Pinning protects against upstream drift between review and execution. Never install from an unreviewed `main`.

**2. Review the source**

```bash
less install.sh
less uninstall.sh
less install-scripts/Global_functions.sh
```

**3. Run the installer**

```bash
bash ./install.sh
```

The installer validates the environment, resolves package management, detects hardware, and presents options. Review your selections before confirming.

### Verified Bootstrap

The optional bootstrap must **never** be run via `curl | bash`. Download it to a file, verify it against a hash obtained from an independent channel, review it, then execute it:

```bash
EXPECTED_SHA256="<hash from release notes or signed tag>"
PINNED_COMMIT="<reviewed-commit>"
URL="https://raw.githubusercontent.com/hetfs/Arch-hyprland/${PINNED_COMMIT}/auto-install.sh"

TMP="$(mktemp -d)"
curl -fsSL --proto '=https' --tlsv1.2 -o "$TMP/auto-install.sh" "$URL"
echo "${EXPECTED_SHA256}  ${TMP}/auto-install.sh" | sha256sum -c -

less "$TMP/auto-install.sh"
bash "$TMP/auto-install.sh"
```

The bootstrap:

1. Validates the environment.
2. Installs Git when required.
3. Clones the repository at the pinned commit when no checkout exists.
4. Updates an existing clean checkout only to the pinned commit.
5. Launches the main installer.

Behavior guarantees:

- Existing checkouts with local changes are not modified.
- The bootstrap never stashes, resets, rebases, or discards local changes.
- It refuses to continue on a hash mismatch or when it cannot pin to a commit.
- Reviewing the bootstrap source remains the user's responsibility.

> [!TIP]
> If no release checksum is available for a commit, skip the bootstrap and clone manually.

### Installer CLI

| Option | Purpose |
| --- | --- |
| `--preset PATH` | Load an installation preset |
| `--aur-helper NAME` | Select Yay or Paru |
| `--ref COMMIT` | Pin external inputs to a commit |
| `--dry-run` | Preview planned operations |
| `--yes` / `--non-interactive` | Non-interactive confirmation |
| `--ignore-updates` | Skip the update availability check |
| `--help` | Display usage information |

```bash
bash ./install.sh --help
bash ./install.sh --preset presets/default.conf --ref <reviewed-commit>
```

---

## Installation Presets

Presets are data-only configuration files containing supported keys and values. The installer parses and validates them; it never sources or executes them as shell scripts.

| Preset | Purpose |
| --- | --- |
| `default.conf` | Conservative installation defaults |
| `minimal.conf` | Minimal desktop configuration |
| `gaming.conf` | Gaming-oriented configuration |

```bash
cat presets/default.conf
bash ./install.sh --preset presets/default.conf
```

A preset does not guarantee that every selected feature works on every machine. Hardware compatibility, dependencies, and module availability are still validated.

### Preset Rules

- Only supported feature keys are accepted.
- Values must follow the defined schema.
- Unknown keys, invalid values, and duplicates are rejected.
- Unavailable modules are never silently enabled.
- Explicit user selections are respected.
- The default installation remains conservative.

---

## Optional Components

Optional modules extend the core desktop.

| Component | Description |
| --- | --- |
| Bluetooth | BlueZ installation and service configuration |
| Thunar | File manager and supporting integrations |
| SDDM | Display-manager installation and configuration |
| Catppuccin SDDM | SDDM login theme |
| GTK themes | Catppuccin themes and icon collections |
| NVIDIA | NVIDIA graphics driver configuration |
| Nouveau | Nouveau blacklisting, once replacement-driver prerequisites are met |
| XDG portals | Hyprland and GTK portal integration |
| Quickshell | Desktop shell framework |
| Zsh | Zsh and Oh My Zsh installation |
| Pokémon colorscripts | Optional terminal customization |
| ASUS ROG | ASUS hardware-management utilities |
| Input group | Optional input-device permissions |
| HETFS dotfiles | External `archdotfiles` integration |

Modules validate hardware, package, service, and configuration dependencies before executing. Enabling an option does not guarantee hardware compatibility or successful runtime operation.

---

## Dotfiles Integration

User-level configuration lives in [hetfs/archdotfiles](https://github.com/hetfs/archdotfiles). Arch-Hyprland integrates it through chezmoi but does not duplicate it.

### Deployment Workflow

1. Verify chezmoi availability.
2. Initialize the approved source at a pinned commit.
3. Verify the source origin.
4. Inspect proposed changes: `chezmoi diff --exclude encrypted`.
5. Explicitly approve the configuration.
6. Apply with `chezmoi apply`.

The integration preserves existing chezmoi sources and user configuration. It never replaces an existing source or applies configuration silently.

### Encrypted Files

By default, `chezmoi diff` prints encrypted targets in plaintext, which can leak secrets into terminals, logs, or issue reports. Always exclude them:

```bash
chezmoi diff --exclude encrypted
```

`chezmoi status` still reports drift on encrypted files without exposing secrets.

### Confirmation Before Apply

The installer never runs `chezmoi apply` automatically. It writes the diff to a temporary file, displays it, and requires explicit confirmation (`yes`) before applying. Without confirmation, it aborts without applying.

### After Installation

```bash
chezmoi status
chezmoi diff --exclude encrypted
chezmoi apply
```

To update the source:

```bash
chezmoi doctor
chezmoi source-path
chezmoi git -- pull
chezmoi diff --exclude encrypted
```

> [!IMPORTANT]
> External dotfiles deployment is separate from system package installation. Selecting the dotfiles integration does not automatically apply every configuration file.

---

## Terminal and Configuration Ecosystem

WezTerm is the active terminal emulator. Configuration responsibilities are maintained separately.

| Component | Configuration owner |
| --- | --- |
| WezTerm | `wezterm-config` |
| Shell | `shell-config` |
| Neovim | `nvim-config` |
| User dotfiles | `archdotfiles` |
| System packages | `Arch-Hyprland` |

The installer may install software these components require, but it does not duplicate their configuration.

### Fastfetch

Fastfetch is part of the desktop's system-information tooling. Its deployment respects existing user configuration, supported terminal rendering protocols, image availability, configuration compatibility, and optional colorscript dependencies.

### Zsh

Zsh is optional. Changing the default login shell is an explicit opt-in (`SET_DEFAULT_SHELL=false` by default). External shell configuration remains the responsibility of `shell-config`.

---

## Installation Architecture

The main entry point is `install.sh`. It owns environment validation, user interaction, preset loading, feature selection, hardware and display-manager detection, installation ordering, logging, optional module orchestration, update policy, and final status reporting.

### Shared Functions

The canonical shared library is `install-scripts/Global_functions.sh`. It provides package validation, installation, verification, and package-management helpers. Modules must use this path rather than maintain duplicate implementations.

### Installation Modules

The `install-scripts/` directory contains the modular implementation.

| Category | Responsibilities |
| --- | --- |
| Core | Base packages and Hyprland dependencies |
| Package management | pacman configuration and AUR helpers |
| Audio | PipeWire and WirePlumber |
| Hardware | NVIDIA and Nouveau |
| Display manager | SDDM and its theme |
| Desktop | Hyprland, themes, portals, and utilities |
| File management | Thunar and integrations |
| Shell | Zsh and optional colorscripts |
| Additional hardware | ASUS ROG and input permissions |
| Verification | Final installation checks |

Modules are orchestrated by the parent installer and should not be assumed to run independently.

### Installation Workflow

1. Validate the environment.
2. Initialize logging and coordination.
3. Check required utilities and prerequisites.
4. Load and validate the selected preset.
5. Resolve package-management requirements.
6. Verify external inputs against pinned commits.
7. Detect hardware and existing services.
8. Present installation selections.
9. Validate feature availability.
10. Install foundational packages.
11. Configure package-management components.
12. Install Hyprland and supporting packages.
13. Install audio and font components.
14. Execute selected optional modules.
15. Deploy applicable Fastfetch assets.
16. Perform final verification.
17. Report the installation outcome.

The exact execution order is defined by `install.sh`.

---

## Hardware and System Integration

### NVIDIA

Before selecting NVIDIA integration, review: GPU generation, driver compatibility, installed kernels, matching kernel headers, kernel-module build requirements, initramfs tooling, bootloader configuration, and existing driver configuration. Installing the package does not prove that the driver will load or that a graphical session will start.

### Nouveau

Nouveau blacklisting is optional and does not proceed unless the replacement NVIDIA driver is available for the applicable kernels. It accounts for existing blacklist configuration, NVIDIA module availability, kernel coverage, initramfs configuration, backup and restoration, and recovery after failed changes.

### Audio

The core desktop uses PipeWire and WirePlumber. The installer identifies conflicting audio packages and avoids silently removing existing configurations. Resolve detected conflicts before continuing.

### SDDM

SDDM is optional. The installer accounts for existing display-manager services and avoids silently replacing an active configuration. SDDM installation and the Catppuccin theme are separate responsibilities. Service state is verified, not inferred from package installation.

### GTK Themes

The theme integration provides Catppuccin-based appearance options. Installing themes does not necessarily change the active GTK theme. Existing theme directories and user preferences are preserved per module ownership policy.

### ASUS ROG

The ASUS ROG module has repository and hardware prerequisites. Enable it only on compatible ASUS hardware, after reviewing its dependencies.

### Input Group

The input-group option changes user group membership and can grant access to input devices, which has security implications.

> [!CAUTION]
> Enable this option only when the additional permissions are required and understood.

---

## Package Management and Update Policy

### Official Arch Repositories

Official packages are installed through pacman:

```bash
sudo pacman -S --needed package
```

Shared functions handle package-name validation, availability checks, installed-package detection, installation, and result verification.

### AUR Build Safety

AUR packages are unvetted by Arch maintainers. A PKGBUILD and its install scripts can execute arbitrary code with your user privileges during `makepkg`. The installer applies three gates.

**1. Static PKGBUILD inspection with `namcap`**

Before any AUR build, the installer downloads the PKGBUILD and runs `namcap` on it. Any `E:`-level finding aborts the install.

```bash
namcap "$TMP_AUR/$pkg/PKGBUILD" | tee "$TMP_AUR/$pkg.namcap"
if grep -q '^E:' "$TMP_AUR/$pkg.namcap"; then
  echo "Aborting: $pkg" >&2
  exit 1
fi
```

**2. Pre-build scanner hook (required)**

Your AUR helper must have a pre-build scanner hook, which fires after the PKGBUILD is checked out but before `makepkg` runs.

- **Paru:** `PreBuildCommand` in `~/.config/paru/paru.conf`
- **Yay:** `AURPreInstall` in `~/.config/yay/init.lua`

If no scanner hook is configured, the installer refuses to continue and prints the exact setup command. It never writes configuration on your behalf.

Recommended scanners:

- [aur-scanner](https://github.com/) (`aur-scan check <package>`)
- trustsight-gate (interactive per-package approval)

Example setup (Paru):

```bash
trustsight hook paru
```

**3. Coverage boundary**

Even with a scanner hook, `makepkg` still performs `source=` downloads, VCS checkouts (git, hg, svn), and `pkgver()` execution after the scan. Pinned checksums protect downloads but do not cover every execution path. Treat the scanner hook as one layer of defense.

> [!CAUTION]
> If you are unwilling to configure a pre-build scanner hook, do not enable AUR-heavy options.

### System Update Policy

The installer never performs a full system upgrade automatically. It does not use a standalone `sudo pacman -Sy` and does not silently run `sudo pacman -Syu`. When updates are available, it notifies you and asks for a decision. Keeping the Arch Linux installation up to date remains your responsibility.

---

## Configuration and Resource Ownership

Preserving existing configuration is a core project requirement.

| Resource | Policy |
| --- | --- |
| Installer-owned system packages | Managed by installation modules |
| Installer-created system configuration | Managed per module policy |
| Existing system configuration | Preserve unless explicitly authorized |
| User dotfiles | Owned by `archdotfiles` |
| Shell configuration | Owned by `shell-config` |
| Neovim configuration | Owned by `nvim-config` |
| WezTerm configuration | Owned by `wezterm-config` |
| Unknown resources | Preserve |

### Configuration Safety Requirements

The installer must:

- Validate destination paths.
- Check symbolic links before modifying files.
- Preserve existing user configuration.
- Avoid overwriting unrelated files.
- Use backups where required.
- Report skipped operations.
- Distinguish successful changes from failed operations.

Preservation is module-specific. The project does not claim that every operation is transactional or automatically reversible.

---

## Uninstallation

```bash
bash ./uninstall.sh
bash ./uninstall.sh --help
```

The uninstaller is selective, not a full system rollback. It uses explicit allowlists rather than a complete installation manifest.

| Option | Purpose |
| --- | --- |
| `--list` | List supported removal targets |
| `--dry-run` | Preview removal |
| `--packages` | Select package removal |
| `--directories` | Select configuration removal |
| `--purge` | Enable permanent deletion |
| `--yes` | Confirm non-interactive operations |

### Package Removal

Packages come from an explicit allowlist and are removed with pacman's dependency resolution:

```bash
sudo pacman -Rns package
```

Review the proposed package transaction before confirming. The uninstaller does not run a separate global orphan removal.

### Configuration Removal

- Removal uses backups by default.
- Permanent deletion requires `--purge`.
- Symbolic-link targets are rejected by safety checks.

### Limitations

Uninstallation is not a complete system rollback. The current implementation does not guarantee:

- attribution of every installed package;
- restoration of every modified system configuration;
- restoration of bootloader or initramfs state;
- reversal of every service operation;
- removal of all resources created during installation.

Resources with uncertain ownership are never removed automatically.

---

## Dry-Run and Safety

The main installer provides `--dry-run`. Dry-run behavior is evaluated per module; a module is not assumed safe merely because it accepts the argument.

**The contract:** dry-run previews planned operations without making persistent changes. It must not silently:

- install or remove packages;
- modify system or user configuration;
- enable or disable services;
- rebuild the initramfs;
- modify bootloader configuration;
- update installation records;
- perform destructive operations.

The parent installer's logging infrastructure is a documented exception. Dry-run output distinguishes planned operations from completed ones.

> [!NOTE]
> Dry-run coverage is module-specific and verified through automated testing. A skipped module is not a successful dry-run.

---

## Logs and Troubleshooting

### Installation Logs

The parent installer records installation operations, captures relevant output, reports module failures, provides diagnostic information, protects log files, and handles cleanup. Check the current implementation for the actual log location and retention behavior.

### Troubleshooting Checklist

1. The error message and failing module.
2. Bash and Arch Linux compatibility.
3. `sudo` privileges.
4. Network connectivity.
5. Configured pacman repositories.
6. AUR helper availability.
7. Pre-build scanner hook configuration (see [AUR Build Safety](#aur-build-safety)).
8. Bootstrap hash match, if the verified bootstrap was used.
9. Kernel headers and hardware compatibility.
10. Existing display-manager services.
11. Audio package conflicts.
12. Preset validity and feature dependencies.
13. Relevant installation logs.

### Reporting an Issue

Include:

- the repository revision (the pinned commit, not `main`);
- the installation command;
- the selected preset and optional features;
- relevant error output and log excerpts.

> [!CAUTION]
> Remove usernames, personal paths, tokens, and other sensitive information before sharing logs publicly. Never paste `chezmoi diff` output that includes decrypted content; always use `--exclude encrypted` first.

---

## Security

### Trust Model

The installer trusts only:

- content pinned to a reviewed commit;
- checksums or signatures from an independent channel;
- AUR packages that pass `namcap` and a configured pre-build scanner hook;
- external `archdotfiles` at its declared origin and pinned commit;
- existing user configuration, preserved unless explicitly authorized.

The installer does **not** trust:

- upstream `main` branches;
- checksums fetched from the same URL as the script;
- unscanned AUR PKGBUILDs;
- encrypted chezmoi targets, which are excluded from diffs and never printed in plaintext.

### Where the Details Live

- Bootstrap verification: [Verified Bootstrap](#verified-bootstrap)
- AUR build gating: [AUR Build Safety](#aur-build-safety)
- Encrypted dotfiles and confirmation: [Dotfiles Integration](#dotfiles-integration)

### Verifying a Release

Verify the release against the checksum or signature published in the release notes or a signed tag. When a signature is available, prefer it over a hash: a hash proves integrity, a signature proves origin.

### Reporting Security Issues

Do not open a public issue for security findings. Use GitHub's private vulnerability reporting on this repository and include a reproduction, the affected commit, and an impact assessment.

---

## Development and Testing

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

find install-scripts -type f -name '*.sh' -print0 |
  while IFS= read -r -d '' file; do
    bash -n "$file" || exit 1
  done
```

### ShellCheck

```bash
shellcheck install.sh uninstall.sh auto-install.sh

find install-scripts -type f -name '*.sh' -print0 |
  xargs -0 shellcheck
```

### Testing Requirements

| Change | Required validation |
| --- | --- |
| Preset changes | Schema and feature-availability validation |
| Shared functions | Unit and integration tests |
| Installation modules | Syntax, ShellCheck, controlled execution tests |
| Package operations | Command-wrapper and package-state tests |
| Service operations | Isolated service-state tests |
| Configuration changes | Ownership, preservation, restoration tests |
| Hardware modules | Hardware compatibility and recovery tests |
| Uninstaller | Removal previews, backup, restoration tests |
| Dry-run behavior | Filesystem and command-side-effect verification |
| Bootstrap changes | Hash verification and download-then-verify behavior |
| AUR gating changes | `namcap` gate and scanner-hook enforcement tests |
| Chezmoi integration changes | `--exclude encrypted` and confirmation-required tests |
| Documentation | Vale and Markdown linting |

### Integration Testing Scenarios

- Valid and invalid presets.
- Missing optional modules.
- Shared-library loading.
- Package-manager and AUR-helper failures.
- Scanner hook missing: installer refuses to proceed.
- Bootstrap hash mismatch: bootstrap fails closed.
- `chezmoi diff` with encrypted targets: no plaintext secrets in output.
- `chezmoi apply` without confirmation: aborts.
- Existing user configuration preserved.
- Dotfiles source initialization and diff review.
- Cancellation, confirmation, and interrupted-operation paths.
- Uninstaller previews and cleanup failures.

### System Testing

Use disposable Arch Linux virtual machines for operations affecting system packages, services, kernel modules, initramfs, display managers, and system-wide configuration.

> [!WARNING]
> Do not use a production system as the primary environment for destructive integration tests.

### Contribution Principles

- Preserve the established architecture.
- Keep module responsibilities focused.
- Reuse shared functions.
- Respect external configuration ownership.
- Never introduce `curl | bash` patterns.
- Always pin external inputs to commits.
- Gate AUR builds behind `namcap` and scanner hooks.
- Exclude encrypted targets from automated `chezmoi diff` calls.
- Add tests for new behavior.
- Update documentation when implementation changes.
- Report unverified behavior honestly.

---

## Documentation

Project documentation lives under `docs/`.

| Document | Purpose |
| --- | --- |
| `docs/architecture/TODO.md` | Engineering backlog and security status |
| `docs/architecture/documents.md` | Documentation structure and authoring requirements |
| `docs/architecture/roadmap.md` | Engineering roadmap |
| `docs/architecture/overview.md` | System architecture |
| `docs/architecture/installer-flow.md` | Installation execution flow |
| `docs/architecture/feature-module-map.md` | Feature-to-module mapping |
| `docs/development/engineering-findings.md` | Verified engineering findings |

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

### Upstream

| Project | Description |
| --- | --- |
| [Arch Linux](https://archlinux.org/) | Linux distribution |
| [Arch Wiki](https://wiki.archlinux.org/) | System administration documentation |
| [Hyprland](https://github.com/hyprwm/Hyprland) | Wayland compositor |
| [WezTerm](https://wezfurlong.org/wezterm/) | Terminal emulator |
| [chezmoi](https://www.chezmoi.io/) | Dotfiles management |
| [Yay](https://github.com/Jguer/yay) | AUR helper |
| [Paru](https://github.com/Morganamilo/paru) | AUR helper |
| [Catppuccin](https://github.com/catppuccin/catppuccin) | Color scheme and themes |
| [namcap](https://wiki.archlinux.org/title/Namcap) | PKGBUILD static analysis |
| aur-scanner | AUR PKGBUILD scanner |

---

## License

GNU General Public License v3.0. See [LICENSE](LICENSE).

---

<p align="center">
  <strong>HETFS LTD.</strong>
  <br />
  <em>Code for a Brighter Future.</em>
</p>
