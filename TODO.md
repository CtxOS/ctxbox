# TODO

## Current status

Product direction changed: **ctxbox is now CtxOS**, an Arch Linux + Hyprland +
Quickshell desktop. The Ubuntu/GNOME workstation bootstrap (`install.sh`,
`install/`, `dotfiles/`, `dev/`) is retained as legacy tooling. `ARCH.md` is the
architecture contract; the phased roadmap below is the implementation plan.

Phase 0 (foundation) is mostly complete: the `bin/ctxos` router, the
`ctxos-core` Python engine (`hw probe`, `theme compile`, `migrate`,
`provision-user`), the portable/local/generated contract, all five PKGBUILDs,
first-login provisioning, and CI are implemented and tested. Remaining:
clean-chroot package builds and archiso automation.

## Priorities

### Immediate security

- [ ] **Blocked — Rotate the exposed credential.** Its hard-coded assignment was
  removed from `dotfiles/.bashrc`. Revoke/rotate it at the issuing service and
  use an approved secret manager for any continuing need. Do not copy the
  credential into this file or task notes.

### Phase 0 — Foundation & repo architecture

- [x] **Record the product-direction pivot** in `ARCH.md` and this file.
- [x] **Define the portable/local/generated configuration contract** in
  `docs/architecture-contracts.md`.
- [x] **`bin/ctxos` CLI router skeleton** — command discovery, `CTXOS-*` header
  metadata parsing, aliases, `--help` generation, global flags.
- [x] **`packages/ctxos-profile-core/PKGBUILD`** — minimal 4 GB-baseline
  dependency list (meta-package).
- [x] **CI pipeline (partial)** — `shellcheck`, `bash -n`, `bats` router tests,
  `ctxos-core` unittests, and legacy installer checks run on every commit.
  Still needed: clean-chroot `PKGBUILD` builds and archiso automation.
- [x] **`ctxos-core` scaffold** — `hw probe` (hardware.toml), `theme compile`
  (theme.json + hypr-colors.conf + shell-layout.json, atomic writes),
  `migrate` (numbered .sh migrations vs schema_version), `recompile`,
  `provision-user`. Includes a tomllib fallback parser for Python < 3.11.
- [x] **PKGBUILDs** — `ctxos`, `ctxos-settings`, `ctxos-keyring`,
  `ctxos-nvim`, `ctxos-profile-core` under `packaging/` and
  `packages/ctxos-profile-core/`.
- [x] **First-login provisioning** — `ctxos-provision-user` (binary +
  `ctxos-core provision-user`) seeds `portable/` from `defaults/`, probes
  hardware into `local/`, compiles `generated/`, runs migrations, and records
  `schema_version`; `ctxos-provision-user.service` runs it on first login.

### Phase 1 — Tier 1 core MVP (x86_64 daily driver)

- [x] **Installer scaffold** — `installer/bin/ctxos-install.sh` (GPT → LUKS2 →
  btrfs `@`/`@home`/`@snapshots`, pacstrap, fstab/crypttab, systemd-boot +
  kernel-install, mkinitcpio `encrypt`, UFW on, sshd off, zram, snapper,
  `--tpm`/`--secure-boot` flags, `--dry-run`) + archiso profile in
  `installer/archiso/ctxos/` + `installer/build-iso.sh`.
  **Needs real-ISO validation on Arch/VM before release.**
- [x] **Hyprland layer** — `hypr/hyprland.conf` + `00-env` (generated
  `hypr-env.conf` from hw probe), `10-core.conf`, `20-keybinds.conf`
  (Super+Space/Enter/1-9/K, Super+Shift+Enter terminal fallback,
  Super+Ctrl+X agents panel), `90-overrides.conf` precedence sourcing.
- [x] **Quickshell `shell.qml` skeleton** — ShellRoot + services
  (ThemeService FileView/JsonAdapter reactive reload, HardwareService,
  HyprService, AgentService, PluginHost w/ Safe Mode flag) + modules
  (Bar, Menu, AgentPanel, ControlCenter, LockScreen) + typed IPC
  (`menu`, `panel`, `session`, `theme`, `osd` targets) + `ctxos-shell.service`.
  Needs on-device QML validation.
- [x] **Theme engine v1** — `colors.toml` schema + compiler (theme.json,
  hypr-colors.conf, shell-layout.json, atomic writes), `ctxos theme
  list/set/current/create`, user themes in `portable/themes/`, and 4 curated
  themes (default, tokyo-night, catppuccin, gruvbox).
- [x] **Update & recovery** — `ctxos update` (preflight → pre-snapshot →
  pacman -Syu → migrate → recompile → boot verify → post-snapshot → reboot
  prompt), `ctxos snapshot list/create/restore/delete`, self-elevation,
  `ctxos-provision-user` (done in Phase 0).

### Phase 2 — Cross-device & modularity

- [x] **Profile meta-packages** — `ctxos-profile-dev`, `ctxos-profile-ai`,
  `ctxos-profile-gaming` PKGBUILDs under `packages/`; `ctxos install profile
  <name>` installs via pacman (gaming x86_64-gated).
- [x] **Power profiles** — `ctxos power [auto|minimal|balanced|performance]`
  writes `local/power.conf`, maps to power-profiles-daemon, recompiles
  generated/ layout; `minimal` disables animations/video wallpaper via
  theme compile. ZRAM default via `zram-generator.conf` (Phase 1).
- [x] **Monitor/DPI detection** — `ctxos_core.monitors` detects displays via
  `hyprctl -j` or `/sys/class/drm` + EDID physical size, recommends scale,
  writes `local/monitors.conf` during provisioning and via
  `ctxos-core hw monitors`; `ctxos reinstall-configs --force` regenerates.
  Responsive bar breakpoints consume `shell-layout.json` compact/animations.
- [x] **Sync & reset** — `ctxos sync` (git backend scoped to `portable/`
  only: status/init/pull/push/clone, rebase-then-pull, recompile+notify),
  `ctxos reinstall-configs [--force]` (preserves portable/+local/ unless
  --force re-probes), `ctxos factory-reset` (wipes config/state/plugins,
  clears TPM2 LUKS slot + machine-id + SSH host keys with root).
- [x] **Plugin hardening** — `ctxos plugin list/install/remove`: clones at
  pinned commit SHA, requires `plugin.toml` manifest, prints declared
  capabilities, confirms before pinning into `portable/plugins.lock`.
  Safe Mode: `bin/ctxos-shell` crash-counting launcher sets
  `CTXOS_SAFE_MODE=1` after 3 rapid crashes; PluginHost honors it.

### Phase 3 — AI agents & dev ecosystem

- [x] **Agent adapter layer** — 9 specs in `agents/*.toml` (claude-code,
  codex, opencode, copilot, gemini, cursor, hermes, pi + ollama provider);
  `ctxos_core.agents` interprets them; `ctxos agent list/use/run/launch/
  doctor/auth/sync-instructions/diagnose/refresh`; `ctxos install ai cli`.
- [x] **Shared instructions & keyring** — `portable/AGENTS.md` projected via
  symlinks to each adapter's `instructions_target` (installed agents only at
  provision); tokens in Secret Service via `secret-tool`, injected as env at
  launch — never plaintext.
- [x] **AI Agents panel** — AgentService reads `generated/agents.json`,
  AgentPanel shows install/version/keyring status + default marker; click
  launches via `ctxos agent launch`; `ctxos agent diagnose` collects a
  journal bundle.
- [x] **Local AI & remote offload** — `[provider]` adapters + `ctxos ai
  local` (service status, RAM/quant sizing check); `ctxos ai remote
  set/show/clear` → `local/ai-remote.conf` (never synced).
- [x] **Dev profile** — `ctxos-profile-dev`/`ai`/`gaming` PKGBUILDs (Phase 2).
  Theme expansion (`ctxos theme create`) done in Phase 1.

### Phase 4 — Tier 2/3 hardware, gaming & release channels

- [x] **Tier 2 NVIDIA & handhelds** — `hardware/nvidia/env.conf` module
  extras (PRIME offload, Vulkan layer) merged into `generated/hypr-env.conf`;
  `device_class` detection (handheld/laptop/desktop via DMI+battery) drives
  `hardware/handheld|laptop/` env + Hyprland input fragments compiled into
  `generated/hypr-input.conf`.
- [x] **Gaming profile** — `ctxos-profile-gaming` PKGBUILD (Phase 2) +
  `ctxos install profile gaming` x86_64 gate; handheld env presets for
  Steam Input/SDL.
- [x] **Tier 3 ARM64 scaffold** — `hardware/arm64/{asahi,snapdragon,
  nvidia-arm}/` platform notes; `ctxos-install.sh --arm64` opt-in gate;
  `installer/archiso/ctxos-aarch64/` profile + `build-iso.sh --arch`.
  Core+Dev profile defaults enforced by profile design (no gaming pkg).
- [x] **Release pipeline scaffold** — `release/channels.conf`
  (dev→edge→rc→stable, 30-day stable holdback), `cve-fasttrack.list`,
  `release/promote.sh` (holdback validation, CVE bypass, repo-add),
  `release/repo/pacman.conf.ctxos` client template. Mirror hosting itself
  is infrastructure — not yet deployed. Compatibility matrix & docs
  portal remain open.

### Legacy workstation bootstrap (maintenance only)

- [x] **Choose platform direction** — superseded by the CtxOS pivot; the
  Ubuntu/GNOME bootstrap is now legacy tooling.
- [x] **Define architecture contracts** — `ARCH.md` updated for CtxOS.
- [x] **Harden the bootstrap installer** — `install.sh` strict error handling,
  preflight, checksum-verified downloads, rerun-safe snaps, EXIT trap;
  `install/common.sh` shared helpers; `install/test-install.py` static checks.
- [x] **Add a Docker development environment** — `dev/compose.yaml` MySQL +
  Redis, loopback ports, generated ignored secrets, health checks;
  `dev/test-compose.py` validation.
- [ ] **Establish the dotfiles deployment contract** — backup, rerun, and
  local-override behavior before any automated dotfile installation. The CtxOS
  portable/local contract in `docs/architecture-contracts.md` is the model to
  follow.
