# HETFS Arch-Hyprland — Engineering TODO

Repository: [hetfs/Arch-hyprland](https://github.com/hetfs/Arch-hyprland)
Document: `docs/architecture/TODO.md`
Status: Active engineering backlog
Version: 3.0
Last reviewed: 2026-12-20

---

## 1. Purpose

This document tracks the engineering work required to bring HETFS Arch-Hyprland to production stability.

It is the actionable implementation backlog for repository reliability, installer safety, supply-chain security, configuration ownership, hardware support, automated testing, documentation, and release readiness.

The TODO complements the engineering roadmap. It does not replace the repository's architecture documentation, implementation specifications, or release criteria.

### 1.1 Completion policy

A task must not be marked complete merely because:

- Its implementation has been started.
- A replacement script has been written.
- A file has been reviewed.
- A command has been suggested.
- A test has been authored but not executed.

Completion requires evidence appropriate to the task.

Use the following distinctions:

| Status | Meaning |
|---|---|
| Not started | No implementation or investigation has begun. |
| Under review | Existing implementation or design is being examined. |
| Implemented | Changes have been made but verification is incomplete. |
| Verified | Required checks have passed and evidence is available. |
| Blocked | Work cannot proceed because of an identified dependency. |
| Deferred | Work is intentionally postponed with a recorded reason. |

Only **Verified** tasks count as completed engineering work.

---

## 2. Architecture and ownership boundaries

The repository must maintain clear ownership boundaries between system installation and external configuration repositories.

### 2.1 Repository responsibilities

| Repository | Responsibility |
|---|---|
| `hetfs/Arch-hyprland` | Arch Linux installation, system packages, hardware integration, services, dependencies, installer orchestration, and deployment integration. |
| `hetfs/archdotfiles` | Arch-specific user dotfiles, configuration assets, templates, and chezmoi management. |
| `hetfs/shell-config` | Shell configuration for Bash, Zsh, Fish, and related shell tooling. |
| `hetfs/nvim-config` | Neovim configuration. |
| `hetfs/wezterm-config` | WezTerm configuration. |

### 2.2 Ownership requirements

- [x] Establish `archdotfiles` as the source of truth for user-level Arch dotfiles.
- [x] Establish Arch-Hyprland as the system installation and integration layer.
- [x] Establish `shell-config` as the owner of shell configuration.
- [x] Establish `nvim-config` as the owner of Neovim configuration.
- [x] Establish `wezterm-config` as the owner of WezTerm configuration.
- [ ] Audit every installer module for ownership violations.
- [ ] Identify duplicated configuration assets.
- [ ] Remove obsolete deployment paths only after confirming they are no longer required.
- [ ] Ensure installation modules do not overwrite externally managed user configuration.
- [ ] Document the ownership contract for future contributors.

### 2.3 Configuration ownership rules

- Arch-Hyprland must not become another source of truth for user dotfiles.
- External configuration repositories must be consumed through their documented deployment mechanisms.
- Installer modules may install required packages and dependencies.
- Installer modules must not silently replace user-owned configuration.
- Existing configuration assets must not be deleted merely because their ownership has changed.
- Legacy assets must be reviewed and assigned a documented disposition before removal.

---

## 3. Priority overview

The following priorities determine the recommended engineering order.

| Priority | Workstream | Objective |
|---|---|---|
| P0 | Supply-chain security | Eliminate `curl \| bash`, pin external inputs, verify releases. |
| P0 | Repository baseline | Establish a reliable, inspectable baseline. |
| P0 | AUR build safety | Gate AUR packages behind `namcap` and pre-build scanners. |
| P1 | Shared-library consistency | Eliminate stale imports and inconsistent helper usage. |
| P1 | Regression tests | Align tests with the current installer architecture. |
| P1 | Preset integrity | Verify all presets against the actual option registry. |
| P1 | Installer safety | Verify dry-run, failure handling, and user-data protection. |
| P1 | Dotfiles integration | Verify external configuration deployment and ownership boundaries. |
| P2 | CI foundation | Automate syntax, lint, and regression checks. |
| P2 | Hardware and service reliability | Verify hardware-specific installation paths. |
| P2 | Installation manifest | Design reliable installation-state tracking and removal. |
| P2 | Automated testing | Expand isolated tests for critical installer behavior. |
| P2 | Documentation | Align documentation with verified implementation. |
| P3 | Release readiness | Establish release gates and production acceptance criteria. |

---

## 4. M0 — Repository baseline

Objective: Establish the current repository state and identify implementation gaps before making further changes.

### Tasks

- [ ] Record the current `main` commit SHA.
- [ ] Record the baseline date.
- [ ] Review the complete repository tree.
- [ ] Inventory all installer entry points.
- [ ] Inventory all installation modules.
- [ ] Inventory all presets.
- [ ] Inventory configuration assets.
- [ ] Inventory tests and test fixtures.
- [ ] Inventory documentation.
- [ ] Inventory every external input the installer consumes (scripts, dotfiles repo, AUR package list) — see M0.5.
- [ ] Identify generated files accidentally tracked by Git.
- [ ] Identify obsolete scripts and duplicate implementations.
- [ ] Identify stale documentation references.
- [ ] Create an engineering findings register.

### Required findings

The findings register must include:

- File or component.
- Observed problem.
- Engineering impact.
- Recommended correction.
- Priority.
- Verification method.
- Current status.

### Acceptance criteria

- [ ] The baseline references an actual repository commit.
- [ ] Every installer module is accounted for.
- [ ] Every preset is accounted for.
- [ ] Every external input is inventoried (cross-references M0.5).
- [ ] Known architectural inconsistencies are documented.
- [ ] Existing functionality is distinguished from proposed functionality.

---

## 5. M0.5 — Supply-chain security baseline (P0)

Objective: Move trust from runtime to build/review time. The installer must never depend on the assumption that "nothing was poisoned at the moment of execution." These items are prerequisites for M1, M5, and M6.

### 5.1 Bootstrap verification

- [ ] Replace the `bash <(curl -fsSL ...)` bootstrap with download-then-verify.
- [ ] Download the script to a temp file with `curl -fsSL --proto '=https' --tlsv1.2`.
- [ ] Verify against a SHA256 pinned in the repository or release notes.
- [ ] Support GPG verification when upstream signs releases (preferred over hashes).
- [ ] Execute only after verification passes.
- [ ] Update the README quick-start to use the verified bootstrap.
- [ ] Remove the `curl | bash` one-liner from all docs entirely.
- [ ] Ensure the bootstrap fails closed when the hash mismatches.

Reference implementation:

    EXPECTED_SHA256="<hash from an independent channel>"
    curl -fsSL --proto '=https' --tlsv1.2 -o "$TMP/auto-install.sh" "$SCRIPT_URL"
    echo "${EXPECTED_SHA256}  ${TMP}/auto-install.sh" | sha256sum -c -
    bash "$TMP/auto-install.sh" "$@"

### 5.2 External input pinning

- [ ] Pin the `auto-install.sh` URL to a reviewed commit hash (not `main`).
- [ ] Every `git clone` in the installer uses `--branch <TAG>` or clones then immediately `checkout <COMMIT>`.
- [ ] Pin the `archdotfiles` source to `<PINNED_DOTFILES_COMMIT>`.
- [ ] Add a `--ref <commit>` flag (default = last known-safe commit) to the installer.
- [ ] Print every external input (script commit, dotfiles commit, AUR package list) in `--dry-run` output so users can see exactly what they are trusting.
- [ ] Ensure no script contains `raw.githubusercontent.com/.../main/`.
- [ ] Ensure no `git clone` lacks `--branch` or a follow-up `checkout <hash>`.

### 5.3 Trust model documentation

- [ ] Add `SECURITY.md` documenting the trust model (what the installer trusts and why).
- [ ] Document how to verify releases (hash / GPG).
- [ ] Document how to fork and pin to a self-reviewed commit.
- [ ] State the known limits of the uninstaller (partial, non-transactional).

### Acceptance criteria

- [ ] `grep -rn 'curl.*|\s*bash' .` returns no hits in any installer or doc.
- [ ] The documented bootstrap fails closed on hash mismatch.
- [ ] A fresh `--dry-run` prints a complete, auditable list of external inputs.
- [ ] `SECURITY.md` exists and covers the trust model, verification, and pinning guidance.

---

## 6. M1 — CI foundation

Objective: Establish automated repository validation, including regression prevention for the M0.5 security controls.

### Tasks

- [ ] Create a GitHub Actions workflow.
- [ ] Run Bash syntax checks on tracked shell scripts.
- [ ] Integrate ShellCheck (`--severity=warning` on all `*.sh`).
- [ ] Run preset validation tests.
- [ ] Run installer regression tests.
- [ ] Validate executable permissions where required.
- [ ] Check for stale shared-library references.
- [ ] Check for references to removed or renamed scripts.
- [ ] Validate workflow behavior on pull requests.
- [ ] Validate workflow behavior on pushes to the primary branch.

### CI security regression gates (from M0.5)

- [ ] Ban `curl | bash` patterns in CI: `grep` installer scripts for `curl.*\|\s*(bash|sh)` and `bash\s*<\s*\(\s*curl`, fail on match.
- [ ] Ban bare `main` references in CI: fail on `raw.githubusercontent.com/.../main/`, and on `git clone` without `--branch` or `checkout <hash>`.
- [ ] `namcap` gate on the declared AUR package list: fail on any `E:`-level output.
- [ ] Ensure CI fails if `SECURITY.md` or its key sections are removed.

### CI requirements

- CI must not execute the installer against the runner's host system.
- Tests must use isolated fixtures or controlled mocks.
- Tests must not install system packages.
- Tests must not modify the runner's user configuration.
- CI failures must identify the affected file or test.
- Optional dependencies must not cause unrelated tests to fail.

### Acceptance criteria

- [ ] Workflow executes successfully on GitHub Actions.
- [ ] Syntax errors fail CI.
- [ ] ShellCheck errors fail CI according to the agreed policy.
- [ ] Regression failures fail CI.
- [ ] `curl | bash`, bare `main`, and `namcap E:` findings fail CI.
- [ ] CI does not perform real system installation.
- [ ] CI results are available on pull requests.

---

## 7. M2 — Preset integrity

Objective: Ensure preset files accurately represent supported installer options.

### Tasks

- [ ] Audit `default.conf`.
- [ ] Audit `minimal.conf`.
- [ ] Audit `gaming.conf`.
- [ ] Compare preset keys against `OPTION_KEYS`.
- [ ] Verify every preset assignment uses an approved option.
- [ ] Verify Boolean values are valid.
- [ ] Reject duplicate keys.
- [ ] Reject malformed assignments.
- [ ] Reject unsupported keys.
- [ ] Verify preset loading is atomic.
- [ ] Verify invalid presets do not partially modify installer state.
- [ ] Verify preset path validation prevents traversal.
- [ ] Verify only approved preset files can be loaded.
- [ ] Verify all presets work with the current option registry.

### Dotfiles preset requirements

The optional `dots` feature is registered in the installer.

- [ ] Verify `dots` is accepted by preset validation.
- [ ] Verify `dots` is available through the option registry.
- [ ] Verify presets explicitly select the intended dotfiles behavior.
- [ ] Verify the default preset does not enable dotfiles unexpectedly.
- [ ] Verify the minimal preset does not enable dotfiles unless intentionally specified.
- [ ] Verify the gaming preset reflects its documented behavior.
- [ ] Ensure documentation describes the actual preset values.

### Acceptance criteria

- [ ] All approved presets load successfully.
- [ ] Invalid presets are rejected.
- [ ] Unknown options are rejected.
- [ ] Duplicate assignments are rejected.
- [ ] Invalid input does not partially update installer state.
- [ ] Preset tests agree with the current option registry.

---

## 8. M3 — Static shell audit

Objective: Standardize shell scripts and eliminate implementation inconsistencies.

### 8.1 Shared-library consistency

The canonical shared library is `install-scripts/Global_functions.sh`.

- [ ] Audit every script that imports shared functions.
- [ ] Replace stale references to nonexistent `00-functions.sh`.
- [ ] Verify `yay.sh` imports the canonical shared library.
- [ ] Verify `zsh.sh` imports the canonical shared library.
- [ ] Verify `zsh_pokemon.sh` imports the canonical shared library.
- [ ] Search the entire repository for stale library references.
- [ ] Standardize import-path resolution.
- [ ] Ensure modules resolve shared files relative to their own location.
- [ ] Preserve the existing public helper API.
- [ ] Remove duplicate helper implementations where appropriate.
- [ ] Standardize error handling and return codes.
- [ ] Review ShellCheck suppressions and directives.

### 8.2 Installer entry points

Review:

- [ ] `install.sh`
- [ ] `auto-install.sh`
- [ ] `uninstall.sh`
- [ ] `install-scripts/Global_functions.sh`

Verify:

- [ ] Bash version requirements are documented and enforced.
- [ ] Shell options are intentional.
- [ ] Global variables have clear ownership.
- [ ] Functions return meaningful status codes.
- [ ] Errors are actionable.
- [ ] Cleanup handlers are reliable.
- [ ] Temporary files are removed safely.
- [ ] Paths are quoted correctly.
- [ ] Privileged operations are explicit.
- [ ] Scripts do not assume an interactive shell unless required.
- [ ] Source-safe behavior is preserved where intended.

### 8.3 Installation modules

- [ ] Audit all scripts in `install-scripts/`.
- [ ] Verify module imports.
- [ ] Verify package names.
- [ ] Verify package-manager usage.
- [ ] Verify AUR helper usage.
- [ ] Verify dependencies.
- [ ] Verify idempotency.
- [ ] Verify failure propagation.
- [ ] Verify user configuration ownership.
- [ ] Verify logging consistency.
- [ ] Verify no module silently ignores critical failures.

### Acceptance criteria

- [ ] No stale shared-library references remain.
- [ ] All imports resolve correctly.
- [ ] Shell scripts pass syntax validation.
- [ ] ShellCheck findings are resolved or explicitly justified.
- [ ] Shared helper behavior remains compatible with existing callers.
- [ ] Module failures are reported accurately.

---

## 9. M4 — Preset and module integrity

Objective: Ensure the installer registry, preset definitions, and module implementations remain consistent.

### Tasks

- [ ] Audit `OPTION_KEYS`.
- [ ] Audit `OPTION_SCRIPTS`.
- [ ] Audit `OPTION_LABEL`.
- [ ] Verify every registered module exists.
- [ ] Verify every module has a documented responsibility.
- [ ] Verify every module's dependencies are declared or validated.
- [ ] Verify module execution order.
- [ ] Verify option conflicts.
- [ ] Verify optional module behavior.
- [ ] Verify unavailable modules are handled explicitly.
- [ ] Verify no unregistered module can be executed through preset input.
- [ ] Verify preset values map to registered options.
- [ ] Verify module selection cannot bypass validation.

### Dotfiles integration

- [ ] Verify `dots` maps to `dotfiles-main.sh`.
- [ ] Verify the module is optional.
- [ ] Verify it is disabled by default.
- [ ] Verify it is excluded from unsupported dry-run execution.
- [ ] Verify its label accurately describes the deployment behavior.
- [ ] Verify module failures propagate to the installer result.
- [ ] Verify Fastfetch fallback behavior respects dotfiles ownership.

### Acceptance criteria

- [ ] Registry and module files are consistent.
- [ ] All presets use supported options.
- [ ] Dependencies and conflicts are enforced.
- [ ] Optional modules cannot bypass validation.
- [ ] Dotfiles behavior is consistent with the documented architecture.

---

## 10. M5 — Installer safety and reliability

Objective: Prevent unintended system changes, protect existing user configuration, and gate AUR builds behind explicit verification.

### 10.1 Dry-run safety

- [ ] Audit the current dry-run implementation.
- [ ] Verify which modules genuinely support dry-run.
- [ ] Verify the dry-run allowlist contains only modules with implemented dry-run behavior.
- [ ] Verify unsupported modules are not executed in dry-run mode.
- [ ] Verify dry-run does not install packages.
- [ ] Verify dry-run does not modify system configuration.
- [ ] Verify dry-run does not modify user configuration.
- [ ] Verify dry-run does not initialize external repositories.
- [ ] Verify dry-run output identifies planned operations.
- [ ] Verify dry-run exit codes are meaningful.

Dry-run must not be treated as a generic wrapper around real installation commands. Each supported module must explicitly implement and validate its dry-run behavior.

### 10.2 Installation reliability

- [ ] Review package installation error handling.
- [ ] Review AUR helper availability checks.
- [ ] Review network failure handling.
- [ ] Review interrupted installation behavior.
- [ ] Review temporary-file cleanup.
- [ ] Review privilege escalation.
- [ ] Review command availability checks.
- [ ] Review retry behavior where appropriate.
- [ ] Review idempotency.
- [ ] Verify installation logs contain useful failure context.
- [ ] Verify critical failures are not reported as successful installations.

### 10.3 User configuration protection

- [ ] Identify every module that writes to `$HOME`.
- [ ] Identify every module that writes to `/etc`.
- [ ] Identify every module that changes shell configuration.
- [ ] Identify every module that changes default applications.
- [ ] Identify every module that changes the default shell.
- [ ] Verify existing files are not silently overwritten.
- [ ] Verify symlinks are handled safely.
- [ ] Verify ownership and permissions are preserved where required.
- [ ] Verify destructive operations require explicit intent.
- [ ] Verify configuration removal has an appropriate recovery strategy.

### 10.4 AUR build safety (cross-references M0.5)

- [ ] For each declared AUR package, download the PKGBUILD only (`yay -G` / `paru -G`).
- [ ] Run `namcap` on the PKGBUILD before any build.
- [ ] Abort the install on any `E:`-level finding.
- [ ] Save the `namcap` report to the run log for later inspection.
- [ ] At startup, detect whether a `PreBuildCommand` (paru) / `AURPreInstall` (yay) scanner hook is configured.
- [ ] If missing, refuse to continue and print the exact setup command (e.g. `trustsight hook paru`). Do **not** auto-write the user's config.
- [ ] Document the hook's coverage boundary: `makepkg` still runs `source=` downloads, VCS checkouts, and `pkgver()` after the scan.
- [ ] Recommend a scanner in the README (e.g. `aur-scanner`, `trustsight-gate`).

Reference implementation:

    namcap "$TMP_AUR/$pkg/PKGBUILD" | tee "$TMP_AUR/$pkg.namcap"
    namcap "$TMP_AUR/$pkg/PKGBUILD" | grep -q '^E:' && { echo "Aborting: $pkg" >&2; exit 1; }

### Acceptance criteria

- [ ] Dry-run behavior is explicit and verified per module.
- [ ] Unsupported modules cannot execute during dry-run.
- [ ] Critical failures propagate.
- [ ] Existing user configuration is protected.
- [ ] Installation behavior is repeatable.
- [ ] Cleanup is reliable after success and failure.
- [ ] A known-bad PKGBUILD (missing checksum) halts the install with a clear error.
- [ ] A clean package proceeds.
- [ ] Installer on a fresh system exits with a clear, copy-pasteable remediation command when the scanner hook is missing.

---

## 11. M6 — Dotfiles integration

Objective: Make Arch-Hyprland a safe integration layer for the canonical external dotfiles repository.

### 11.1 Ownership and deployment

- [x] Establish `hetfs/archdotfiles` as the canonical Arch dotfiles repository.
- [x] Register the optional `dots` installer feature.
- [x] Implement the dotfiles integration module.
- [x] Use chezmoi as the deployment mechanism.
- [x] Verify the expected Git origin.
- [x] Display proposed changes with `chezmoi diff`.
- [x] Avoid automatic `chezmoi apply`.

### 11.2 Remaining verification

- [ ] Verify fresh chezmoi initialization.
- [ ] Verify reuse of an existing valid source repository.
- [ ] Verify rejection of an unexpected Git origin.
- [ ] Verify rejection of an invalid source directory.
- [ ] Verify symlink and path handling.
- [ ] Verify behavior when Git is unavailable.
- [ ] Verify behavior when chezmoi is unavailable.
- [ ] Verify package installation failure handling.
- [ ] Verify network failure handling.
- [ ] Verify interrupted initialization behavior.
- [ ] Verify diff failures propagate.
- [ ] Verify the module never runs `chezmoi apply` automatically.
- [ ] Verify the module never replaces an existing conflicting source.
- [ ] Verify dry-run does not initialize or modify the source repository.
- [ ] Verify failure does not trigger bundled configuration fallback.

### 11.3 Security controls (cross-references M0.5)

- [ ] Every automated `chezmoi diff` call passes `--exclude encrypted` so encrypted targets are never printed in plaintext to terminals or logs.
- [ ] Confirm `chezmoi status` still reports drift on encrypted files (visibility must not be lost).
- [ ] Document why encrypted targets are excluded from diffs.
- [ ] Write the diff to a temp file, print it, and require `yes` before applying.
- [ ] Abort cleanly if the user does not confirm.
- [ ] Keep `--force` on `apply` only to avoid divergence blocking automation; confirmation remains mandatory.
- [ ] If the dotfiles repo publishes checksums or signed tags, verify before `chezmoi init`.
- [ ] Keep verification code **outside** the dotfiles repo.
- [ ] Pin to `<PINNED_DOTFILES_COMMIT>` (see M0.5 §5.2).

### 11.4 Deployment workflow documentation

Document the intended user-controlled workflow:

1. Enable the optional `dots` feature.
2. Allow the installer to verify required dependencies.
3. Initialize or reuse the approved `archdotfiles` source.
4. Verify the source repository and origin.
5. Inspect proposed changes with `chezmoi diff`.
6. Review the changes.
7. Apply configuration explicitly using chezmoi.
8. Verify the deployed configuration.
9. Update the source through the documented Git workflow.

The installer must not silently apply changes.

For updates, document the controlled sequence:

    chezmoi doctor
    chezmoi source-path
    chezmoi git -- pull
    chezmoi diff
    chezmoi apply

Users must review the proposed changes before applying them.

### 11.5 Configuration fallback

- [x] Establish the ownership rule for Fastfetch fallback configuration.
- [ ] Verify fallback deployment when `dots` is disabled.
- [ ] Verify fallback does not overwrite existing Fastfetch configuration.
- [ ] Verify external deployment owns Fastfetch when `dots` is enabled.
- [ ] Verify external deployment failure does not trigger fallback deployment.
- [ ] Verify unrelated bundled assets are not treated as external dotfiles.

### Acceptance criteria

- [ ] Dotfiles deployment remains optional.
- [ ] `archdotfiles` remains the sole source of truth for its configuration.
- [ ] Existing user configuration is not silently overwritten.
- [ ] External source validation is reliable.
- [ ] No automatic apply occurs.
- [ ] Deployment failures are reported accurately.
- [ ] Fallback behavior respects ownership boundaries.
- [ ] Encrypted targets never appear in plaintext in diff output.
- [ ] A repo containing an `encrypted_*` file produces no plaintext secret in the diff output.
- [ ] Non-interactive run without confirmation aborts with a non-zero exit code and applies nothing.
- [ ] Tampered dotfiles are rejected before any `chezmoi` action runs.

---

## 12. M7 — Hardware and service reliability

Objective: Verify hardware-specific installation and system service configuration.

### 12.1 NVIDIA and Nouveau

- [ ] Review NVIDIA hardware detection.
- [ ] Review NVIDIA package selection.
- [ ] Review kernel and driver compatibility.
- [ ] Review NVIDIA and Nouveau conflict handling.
- [ ] Verify Nouveau disablement behavior.
- [ ] Verify NVIDIA installation failure handling.
- [ ] Verify supported hardware combinations.
- [ ] Document recovery procedures.
- [ ] Test on supported NVIDIA hardware.

### 12.2 SDDM

- [ ] Review SDDM installation.
- [ ] Review SDDM service activation.
- [ ] Review display-manager conflict handling.
- [ ] Review Catppuccin SDDM theme installation.
- [ ] Verify theme asset ownership.
- [ ] Verify theme configuration paths.
- [ ] Verify missing asset handling.
- [ ] Verify rollback or recovery guidance.
- [ ] Test graphical login on a supported system.

### 12.3 ASUS ROG

- [ ] Review ASUS hardware detection.
- [ ] Review `asusctl` installation.
- [ ] Review ROG Control Center installation.
- [ ] Review required services.
- [ ] Review package availability.
- [ ] Verify unsupported hardware is handled safely.
- [ ] Verify optional installation failures are reported.
- [ ] Test on supported ASUS ROG hardware.

### 12.4 System services

- [ ] Audit every service enabled by installer modules.
- [ ] Verify service package dependencies.
- [ ] Verify service availability before activation.
- [ ] Verify service enablement and startup behavior.
- [ ] Avoid enabling services that are not required.
- [ ] Document why each service is enabled.
- [ ] Verify failure handling.
- [ ] Verify service state after installation.

### 12.5 Terminal and desktop integration

The active terminal direction is WezTerm.

- [ ] Audit terminal references across installer scripts.
- [ ] Remove unintended Kitty assumptions from active configuration.
- [ ] Review XFCE terminal helper configuration.
- [ ] Verify WezTerm integration is consistent with the external configuration architecture.
- [ ] Verify no duplicate WezTerm configuration is maintained in Arch-Hyprland.
- [ ] Review desktop application defaults.
- [ ] Review file-manager defaults.
- [ ] Review application associations.
- [ ] Document expected default applications.

### Acceptance criteria

- [ ] Hardware-specific paths are tested on supported hardware.
- [ ] Service activation is intentional and documented.
- [ ] No unintended terminal assumptions remain.
- [ ] Desktop defaults match the documented architecture.

---

## 13. Suggested execution order

1. **M0.5** (Supply-chain security baseline) — lowest effort, eliminates the highest-severity exposure, and unblocks all other controls.
2. **M0** (Repository baseline) — inventory what exists before modifying it.
3. **M1** (CI foundation) — lock the M0.5 gains in with regression gates.
4. **M3** (Static shell audit) — prerequisite for reliable M4 and M5 work.
5. **M2 / M4** (Preset and module integrity) — verify the registry and preset contract.
6. **M5** (Installer safety) — dry-run, reliability, AUR build safety.
7. **M6** (Dotfiles integration) — ownership, security controls, deployment workflow.
8. **M7** (Hardware and service reliability) — requires hardware access and longer test cycles.
9. **P2/P3 items** — release readiness once the above are Verified.

---

## Out of scope (explicitly not planned)

- A full transactional rollback / undo for the installer.
- A complete uninstaller that reverses bootloader and initramfs changes.
- Auditing or vouching for the contents of the external `archdotfiles` repo.
- Running the installer as root.
