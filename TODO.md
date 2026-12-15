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

- [ ] Installer: base Arch → hardware detection → LUKS2 FDE → UFW default-on →
  SSH off; Btrfs `@`/`@home`/`@snapshots`; TPM 2.0/Secure Boot with passphrase
  fallback.
- [ ] Hyprland layer: core keybinds, tiling rules, monitor config, idle/lock,
  clipboard history, screenshot/record.
- [ ] Quickshell `shell.qml`: top bar, unified menu (`Super+Space`),
  notification center, network/Bluetooth overlays, `Super+Shift+Enter`
  terminal fallback.
- [ ] Theme engine v1: `colors.toml` schema, compiler, 3–4 curated themes.
- [ ] `ctxos update` snapshot→sync→migrate→verify state machine;
  `ctxos snapshot list/restore`; `ctxos-provision-user`.

### Phase 2 — Cross-device & modularity

- [ ] `ctxos-profile-core` slim base + `dev`/`ai`/`gaming` meta-packages.
- [ ] `ctxos power profile` (`auto`/`minimal`/`balanced`/`performance`), ZRAM
  default.
- [ ] Adaptive Quickshell/DPI handling; `local/monitors.conf` generation.
- [ ] `ctxos sync` (portable/ only), `ctxos-reinstall-configs`,
  `ctxos factory-reset`.
- [ ] Quickshell plugin manifest + `plugins.lock` pinning + Safe Mode.

### Phase 3 — AI agents & dev ecosystem

- [ ] `/usr/share/ctxos/agents/*.toml` adapter specs; `ctxos install ai cli`;
  `ctxos agent`.
- [ ] Shared `portable/AGENTS.md` projection; `ctxos-keyring` secret storage.
- [ ] AI Agents panel (`Super+Ctrl+X`) with status/quota and crash diagnostics.
- [ ] Local models (Ollama/llama.cpp) + remote offload over Tailscale/SSH.
- [ ] `ctxos-profile-dev` tooling; theme expansion (`ctxos theme create`).

### Phase 4 — Tier 2/3 hardware, gaming & release channels

- [ ] `hardware/nvidia` module; touch/controller presets.
- [ ] `ctxos-profile-gaming` (x86_64-gated) + streaming clients.
- [ ] Tier 3 ARM64 pipelines (Asahi, Snapdragon, NVIDIA ARM).
- [ ] 4-channel mirror (Dev→Edge→RC→Stable, ~1-month holdback) with CVE
  fast-track; compatibility matrix & docs portal.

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
