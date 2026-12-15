# Accepted Scope and Architecture Contracts

## Product boundary

The adopted direction is **CtxOS**: an Arch Linux-based desktop distribution
built around Hyprland, Quickshell, a `ctxos` CLI, and transactional Btrfs
snapshots. The detailed architecture below is the current design contract.

The earlier Ubuntu/GNOME workstation bootstrap (`install.sh`, `install/`,
`dotfiles/`, `dev/`) is retained in the repository as legacy tooling. It may
still be used to provision a workstation, but new OS-level features belong to
the CtxOS tree described below. Do not extend the legacy bootstrap with Arch
packaging, compositor, or recovery features — those belong in the CtxOS
packages.

## Current contracts

### Platform

- CtxOS targets Arch Linux on x86_64. Tier 2 hardware (NVIDIA, handhelds) and
  Tier 3 experimental ARM64 builds are planned per the roadmap.
- The legacy installer targets Ubuntu and Ubuntu-based systems with `apt` and
  `snap`, Linux x86_64 only. Other architectures and Ubuntu releases are not
  supported until the installers are adapted and tested for them.
- Do not add Arch packaging, boot configuration, kernel policy, or compositor
  configuration to the legacy installer. CtxOS owns those concerns in
  `packaging/`, `installer/`, and `hypr/`.

### Repository boundaries

```text
install.sh            Bash entrypoint for legacy system/app setup
docs/                 Architecture contracts and documentation
install/              Legacy focused installer scripts
dotfiles/             Shell and application configuration source files
dev/                  Explicitly started local Docker Compose services

bin/ctxos             POSIX/Bash CLI router (discovers commands at runtime)
bin/commands/         Atomic subcommand executables with CTXOS-* headers
core/                 ctxos-core structured engine (Python/Rust; planned)
shell/                Quickshell codebase (shell.qml, services, modules)
hypr/                 Modular Hyprland configs sourced in precedence order
themes/               Theme packs (colors.toml + assets + overrides)
agents/               Declarative AI agent manifests (*.toml)
hardware/             Tiered hardware quirks (x86, nvidia, arm64/*)
profiles/             Meta-package lists (core, dev, ai, gaming)
migrations/           Numbered upgrade scripts (0001_init.sh, ...)
packaging/            PKGBUILDs (ctxos, ctxos-settings, ctxos-keyring, ...)
tests/                shellcheck, bats, QML lint, VM smoke tests
ARCH.md               Accepted scope plus CtxOS architecture contract
TODO.md               Prioritized implementation plan
```

- Bash is the CLI orchestration language; `ctxos-core` (Python or Rust) owns
  structured state operations once implemented. There is no separate runtime
  core yet.
- `install.sh` may install packages, but must not authenticate user accounts or
  start development services implicitly. Such actions require explicit user
  invocation.
- The CtxOS portable/local/generated configuration contract is defined in
  `docs/architecture-contracts.md`; it applies to CtxOS user state, not to the
  legacy dotfiles tree.

### State, secrets, and services

- The CtxOS portable/local/generated configuration hierarchy is specified in
  `docs/architecture-contracts.md`. Until `ctxos-provision-user` exists, user
  state is not automatically seeded; add schema/migration machinery alongside
  the features that need it.
- Credentials must not be stored in tracked files. Docker development secrets
  are generated under ignored `dev/secrets/` files with restrictive host
  permissions and mounted into containers as files.
- MySQL and Redis development ports bind to loopback; their data lives in named
  Docker volumes. Removing containers preserves data; deleting volumes is an
  explicit destructive action.
- There is no plugin or third-party code loading system yet. The Quickshell
  plugin contract in section 8 is a design target; do not add a plugin loader
  without the isolation model, commit pinning, and Safe Mode described there.

### Validation and change policy

- Validate shell syntax with `bash -n`; run installer integration checks on a
  supported Ubuntu host before claiming the installer works end to end.
- Validate CtxOS shell scripts with `shellcheck` and `bash -n`; run `bats`
  unit tests for `bin/ctxos` router behavior in CI.
- Validate the development service contract with `python3 dev/test-compose.py`
  after generating local secrets. Do not start services as part of installation
  or routine tests unless specifically requested.
- Keep legacy workstation updates and rollback under the host's existing
  package and recovery tools. CtxOS promises transactional updates via Btrfs
  snapshots as specified below.
- Installer rerun-safety and downloaded-artifact verification remain open
  hardening work; strict error handling alone does not make child scripts
  idempotent.

---

# CtxOS Foundation Architecture

---

## 1. Architectural Principles & Dependency Rules

CtxOS follows a **4-Plane Layered Architecture**. The golden rule is **strict downward dependency**: lower planes never depend on higher planes, and UI code (`shell.qml`) never contains system/package mutation logic.

```text
┌────────────────────────────────────────────────────────────────────┐
│ Plane 3: Orchestration & Ecosystem                                 │
│  • bin/ctxos (CLI router)       • ctxos-core (TOML/state engine)   │
│  • Theme Compiler               • AI Agent Adapters & Keyring      │
└───────────────────────────────▲────────────────────────────────────┘
                                │ (qs ipc call / hyprctl / FileView JSON)
┌───────────────────────────────┴────────────────────────────────────┐
│ Plane 2: Interactive Shell (Quickshell)                            │
│  • shell.qml (ShellRoot)        • Services (Audio, Net, Hypr, AI)  │
│  • Bar / Menus / Panels         • Plugin Loader + Safe Mode        │
└───────────────────────────────▲────────────────────────────────────┘
                                │ (Wayland protocols / IPC socket)
┌───────────────────────────────┴────────────────────────────────────┐
│ Plane 1: Session & Compositor (Hyprland + XDG Portals)             │
│  • Window/Workspace Management  • Adaptive Monitor & Input Config  │
│  • Idle / Lock / Screencopy     • Hardware Rendering Tiers         │
└───────────────────────────────▲────────────────────────────────────┘
                                │ (Hardware & State Contract)
┌───────────────────────────────┴────────────────────────────────────┐
│ Plane 0: Arch + Btrfs + Security & Hardware Base                   │
│  • ctxos-settings               • LUKS2 / TPM / UFW / Secure Boot  │
│  • Btrfs Snapshots & Migrations • Hardware Probe (hardware.toml)   │
└────────────────────────────────────────────────────────────────────┘
```

---

## 2. Monorepo & Package Boundary Architecture

Keep one source repository with cleanly isolated package targets so `ctxos-settings` (root/boot/system files) and `ctxos` (desktop/CLI/shell) can be updated and audited independently.

```text
ctxos/
├── bin/
│   ├── ctxos                     # POSIX/Bash entrypoint & command router
│   └── commands/                 # Atomic subcommands (update, theme, agent, sync...)
├── core/                         # Structured engine (Python or Rust -> ctxos-core)
│   ├── cli_helper.py             # TOML/JSON parsing, schema validation
│   ├── theme_compiler.py         # colors.toml -> app templates + theme.json
│   ├── hw_probe.py               # Detects RAM/GPU/arch/TPM -> hardware.toml
│   ├── agent_manager.py          # Declarative AI agent adapter runner
│   └── migrator.py               # Idempotent numbered system/user migrations
├── shell/                        # Quickshell codebase (/usr/share/ctxos/shell)
│   ├── shell.qml                 # ShellRoot entrypoint
│   ├── config/                   # Generated/reactive JSON state readers
│   ├── services/                 # Singletons (Hypr, Theme, Power, Agents, Plugins)
│   ├── components/               # Reusable QML primitives
│   └── modules/                  # bar/, launcher/, ai_panel/, controlcenter/, lock/
├── hypr/                         # Modular Hyprland configs sourced in order
│   ├── 00-env.conf               # GPU/Wayland env vars (NVIDIA/AMD/Intel/ARM)
│   ├── 10-core.conf              # Default tiling, gestures, animations
│   ├── 20-keybinds.conf          # Canonical shortcuts
│   └── 90-overrides.conf         # Sources portable/ + local/ user configs
├── themes/                       # Theme packs (colors.toml + assets + overrides)
├── agents/                       # Declarative AI agent manifests (*.toml)
├── hardware/                     # Tiered hardware quirks (x86, nvidia, arm64/*)
├── profiles/                     # Meta-package lists (core, dev, ai, gaming)
├── migrations/                   # Numbered upgrade scripts (0001_init.sh, ...)
├── installer/                    # archiso profile + multi-stage provisioning
├── packaging/                    # PKGBUILDs (ctxos, ctxos-settings, ctxos-keyring...)
└── tests/                        # shellcheck, bats, QML lint, VM smoke tests
```

### Package Responsibility Matrix

| Package | Install Scope | Responsibility |
| :--- | :--- | :--- |
| **`ctxos-settings`** | `/etc`, `/boot`, `/usr/lib/systemd/system` | Sysctl, UFW defaults, Btrfs/Snapper config, boot/plymouth, fonts, `/etc/skel/`, hardware udev rules |
| **`ctxos`** | `/usr/bin`, `/usr/share/ctxos` | `bin/ctxos` CLI, `ctxos-core`, Quickshell codebase, Hyprland base configs, themes, agent adapters, migrations |
| **`ctxos-keyring`** | `/usr/share/pacman/keyrings` | Repository signing keys & trust database |
| **`ctxos-nvim`** | `/usr/share/ctxos/nvim` | Curated Neovim distro integrated with `colors.toml` |
| **`ctxos-profile-*`** | Meta-packages (no files) | Dependency bundles: `core` (4 GB baseline), `dev`, `ai`, `gaming` (arch-gated) |

---

## 3. Configuration Ownership & Cross-Device State Contract

To support multiple devices cleanly without user edits clobbering hardware settings—or OS updates wiping user tweaks—enforce a **3-Tier Precedence Model**:

```text
Precedence (Lowest ──────────────────────────────► Highest)
1. System Defaults      (/usr/share/ctxos/defaults/)     [Read-only, owned by pacman]
2. User Portable State  (~/.config/ctxos/portable/)      [Synced across user's devices]
3. Machine-Local State  (~/.config/ctxos/local/)         [Generated/pinned per device, NEVER synced]
```

### Canonical User Directory Layout (`~/.config/ctxos/`)

```text
~/.config/ctxos/
├── portable/                         # Git / Syncthing synced via `ctxos sync`
│   ├── theme.toml                    # Selected theme & user palette overrides
│   ├── keybinds.conf                 # Custom Hyprland keybindings
│   ├── agents.toml                   # Default coding agent, preferences
│   ├── AGENTS.md                     # Unified instructions projected to all AI tools
│   └── plugins.lock                  # Pinned Quickshell plugins (repo + git SHA)
├── local/                            # Strictly per-machine (.gitignore'd)
│   ├── hardware.toml                 # Detected GPU, RAM tier, battery, arch
│   ├── monitors.conf                 # Screen resolution, scale, refresh rate
│   ├── power.conf                    # minimal / balanced / performance overrides
│   └── device.toml                   # Hostname, TPM/SSH binding status
└── generated/                        # Ephemeral compiled artifacts (never edited)
    ├── theme.json                    # Read reactively by Quickshell FileView
    ├── hypr-colors.conf              # Sourced by Hyprland
    └── shell-layout.json             # Compact vs full layout flags
```

### Lifecycle Scripts Contract
1. **`ctxos-provision-user`**: Runs once on first login. Copies skeleton templates into `portable/`, runs hardware probe to populate `local/`, compiles `generated/`, and records `~/.local/state/ctxos/schema_version`.
2. **`ctxos-reinstall-configs`**: Resets `defaults` and regenerates `generated/`, **never deleting `local/monitors.conf` or `portable/` unless `--force` is passed**.
3. **`ctxos sync`**: Commits/pushes or pulls **only `portable/`**, then triggers `ctxos-core recompile` + IPC reload.

---

## 4. Hybrid CLI & Core Engine Architecture

Pure Bash scales poorly for TOML parsing, lockfiles, and API queries, while pure compiled binaries slow down quick Arch scripting. Use a **Router + Engine Split**:

### A. Command Router (`bin/ctxos`)
- Discovers executables in `/usr/lib/ctxos/cmd/` (and user plugins in `~/.local/share/ctxos/cmd/`).
- Reads a standardized header block from every command:
  ```bash
  # CTXOS-CMD: theme
  # CTXOS-DESC: Manage unified desktop themes
  # CTXOS-ALIASES: t
  ```
- Supports uniform global flags across all subcommands: `--json`, `--quiet`, `--dry-run`, `--verbose`.

### B. Structured Core Engine (`ctxos-core`)
- Handles all non-trivial data operations:
  - `ctxos-core theme compile <name>` → reads `colors.toml`, validates hex codes, renders templates atomically (`.tmp` → `mv`) into `generated/`.
  - `ctxos-core hw probe` → outputs normalized JSON/TOML of machine capabilities.
  - `ctxos-core agent <action>` → resolves TOML adapters, reads secrets from `secret-tool` / `ctxos-keyring`.
  - `ctxos-core migrate` → executes pending migrations idempotently against current state version.

---

## 5. Quickshell & Hyprland Reactive Desktop Architecture

### A. Idiomatic QML Module Graph
Follow clean QML structural rules (avoid deprecated `import "root:/..."` paths, which break QML LSP and singletons):

```text
shell/
├── shell.qml                   # ShellRoot { ... }
├── services/                   # QtObject singletons
│   ├── ThemeService.qml        # Watches generated/theme.json via FileView + JsonAdapter
│   ├── HardwareService.qml     # Watches local/hardware.toml & power profile flags
│   ├── HyprService.qml         # Hyprland socket2 event stream + hyprctl wrapper
│   ├── AgentService.qml        # Spawns/monitors AI agent CLI status via Process
│   └── PluginHost.qml          # Dynamically loads verified plugins from plugins.lock
├── modules/
│   ├── Bar.qml                 # PanelWindow (anchors: top/left/right)
│   ├── Launcher.qml            # App + command search
│   ├── AgentPanel.qml          # Super + Ctrl + X AI panel
│   ├── ControlCenter.qml       # Network, Pipewire, UPower/PowerProfiles
│   └── LockScreen.qml          # WlSessionLock surface
└── ipc/
    └── ShellIpc.qml            # Exposes typed IpcHandler targets
```

### B. Typed IPC & Hot Reload Loop
- **CLI → Shell:** Commands use Quickshell's native `IpcHandler` (`qs ipc call <target> <method> [args]`) for instant UI actions (e.g., `qs ipc call panel toggleAi`, `qs ipc call osd showVolume 65`).
- **Config/Theme → Shell:** `ctxos-core` writes `generated/theme.json` atomically; Quickshell's `FileView` + `JsonAdapter` detects the file change (`watchFiles: true`) and updates every color, font, and layout breakpoint in-memory without restarting `shell.qml`.

### C. Shell Resilience & Safe-Mode Supervisor
Because third-party plugins share the `shell.qml` process:
- Run Quickshell under a `systemd --user` service (`ctxos-shell.service`).
- A lightweight wrapper tracks crash timestamps:
  - **1 crash:** Automatic restart (`Restart=on-failure`).
  - **≥ 2 crashes within 15 seconds:** Wrapper automatically restarts Quickshell with `-- --safe-mode` (sets env `CTXOS_SAFE_MODE=1`, bypassing `PluginHost.qml` third-party plugins) and sends a critical desktop notification (`notify-send`).
- Hyprland always keeps `Super + Shift + Enter` bound directly to the terminal so the user is never locked out of a shell.

---

## 6. Hardware Abstraction & Minimum Cross-Device Engine

At install and boot (`ctxos-hw-probe.service`), `ctxos-core hw probe` evaluates capabilities rather than hardcoding laptop models:

```toml
# /run/ctxos/hardware.toml (re-evaluated on boot)
arch = "x86_64"              # x86_64 | aarch64
ram_mb = 4096
ram_tier = "minimum"         # minimum (<=6GB) | standard (8-15GB) | high (16GB+)
gpu_vendor = "intel"         # intel | amd | nvidia | apple | freedreno | llvmpipe
gpu_accel = "vulkan"         # vulkan | gles | software
screen_class = "compact"     # compact (<1400px) | standard | ultrawide
has_battery = true
has_tpm2 = true
```

### Deterministic Cross-Device Adaptation Matrix

| Detected Signal | Automatic OS / Desktop Adaptation |
| :--- | :--- |
| **`ram_tier == "minimum"`** | Enables `zram-generator` (50% RAM, `zstd`); sets `power_mode = "minimal"` |
| **`power_mode == "minimal"`** or **`gpu_accel == "software"`** | Disables Hyprland blur, shadows, and animations; disables video wallpapers; reduces Quickshell sys-monitor polling to 5s |
| **`screen_class == "compact"`** | Sets `shell-layout.json` to compact bar mode (hides text labels, collapses tray, adjusts panel widths) |
| **`gpu_vendor == "nvidia"`** | Sources `hardware/nvidia/hypr-env.conf` (`GBM_BACKEND`, `LIBVA_DRIVER_NAME`) + `nvidia-open` module check |
| **`arch == "aarch64"`** | Masks `ctxos-profile-gaming` (x86 Steam/Proton), loads platform kernel/audio quirks (`hardware/arm64/<soc>/`), skips x86 TPM assumptions if unavailable |

---

## 7. Transactional Update, Migration & Recovery Architecture

`ctxos update` is implemented as an **idempotent state machine** wrapped in Btrfs snapshots:

```text
[1. Pre-flight] ─► Verify disk space (>5 GB free), network, keyring freshness
       │
       ▼
[2. Pre-Snapshot] ─► btrfs subvolume snapshot (or snapper) tagged `ctxos-pre-<ts>`
       │
       ▼
[3. Package Sync] ─► pacman -Syu (from active channel mirror) + AUR helper update
       │
       ▼
[4. Migrations] ─► Run pending scripts in /usr/share/ctxos/migrations/ (tracking state ID)
       │
       ▼
[5. Recompile] ─► Re-run `ctxos-core theme compile` & `hw probe` against new defaults
       │
       ▼
[6. Boot Verify] ─► Check initramfs, UKI/systemd-boot/grub entries, LUKS crypttab integrity
       │
       ▼
[7. Post-Snapshot] ─► Tag `ctxos-post-<ts>`; prompt reboot if kernel/Hyprland/NVIDIA updated
```

- **Rollback:** If step 3–6 fails, or the user boots into a broken state, `ctxos snapshot restore <id>` (or selecting the Btrfs snapshot in the boot menu) restores `@` atomically without touching `@home` data unless explicitly requested.
- **Factory Reset (`ctxos factory-reset`):** Verifies LUKS passphrase → securely wipes user keys & home subvolume → clears TPM2 PCR bindings (`systemd-cryptenroll --wipe-slot=tpm2`) → regenerates SSH host keys & machine-id → re-provisions fresh `/etc/skel/` state.

---

## 8. Extensibility Contracts (Themes, AI Agents, Plugins)

By keeping these three extensions purely **declarative**, you can add or update dozens of tools without touching core CtxOS code:

### A. Theme Contract (`themes/<name>/colors.toml`)
```toml
[meta]
name = "Tokyo Night"
variant = "dark"            # dark | light
supports_video = true

[palette]
bg = "#1a1b26"
surface = "#24283b"
fg = "#c0caf5"
accent = "#7aa2f7"
urgent = "#f7768e"
border_active = "#7aa2f7"
border_inactive = "#414868"

[wallpaper]
static = "wallpapers/tokyo.png"
video = "wallpapers/tokyo.mp4"   # Ignored automatically in minimal mode
```

### B. AI Agent Adapter Contract (`/usr/share/ctxos/agents/<id>.toml`)
```toml
[agent]
id = "claude-code"
display_name = "Claude Code"
category = "coding-cli"

[install]
method = "npm"                   # pacman | aur | npm | pipx | binary
package = "@anthropic-ai/claude-code"
binary = "claude"

[integration]
instructions_target = "~/.claude/CLAUDE.md"   # Symlinked from portable/AGENTS.md
secret_key = "ctxos.ai.anthropic_api_key"     # Read from Secret Service / keyring
launch_cmd = "claude"
supports_local_endpoint = false
```

### C. Quickshell Plugin Contract (`plugin.toml` + `plugins.lock`)
```toml
# plugin.toml (inside plugin repo)
[plugin]
id = "ctxos-gpu-monitor"
type = "bar-widget"              # bar-widget | bar | panel | overlay | menu | service
entry = "Main.qml"
min_ctxos_version = "0.2.0"

[capabilities]
# Shown to user with explicit warning before install
read_files = ["/sys/class/drm"]
exec_commands = ["nvidia-smi"]
network = false
```
`ctxos plugin install <url>` resolves the exact commit SHA, displays `[capabilities]` for user confirmation, records the SHA in `portable/plugins.lock`, and never auto-pulls unpinned `HEAD` during system updates.

---

### Build Order (Phase 0 entry point)
1. **Scaffold `core/` (`ctxos-core`)** with `hw probe`, `theme compile`, and `migrate` stubs.
2. **Create `bin/ctxos`** router + `shellcheck` / `bats` test harness.
3. **Lock down `portable/` vs `local/`** symlink/sourcing logic in `hypr/90-overrides.conf` and `shell/services/`.
4. **Build `ctxos-shell.service`** with `FileView` theme reloading and the 2-crash Safe-Mode guard.