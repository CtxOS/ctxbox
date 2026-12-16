# CtxOS Configuration Ownership Contract

This document is the normative contract for user-facing CtxOS configuration
state. It implements the 3-tier precedence model summarized in `ARCH.md`
section 3 and must be followed by `ctxos-provision-user`, `ctxos sync`,
`ctxos-reinstall-configs`, `ctxos-core`, Hyprland sourcing, and the Quickshell
services.

## Precedence model

```text
Precedence (Lowest ──────────────────────────────► Highest)
1. System Defaults      (/usr/share/ctxos/defaults/)     [Read-only, owned by pacman]
2. User Portable State  (~/.config/ctxos/portable/)      [Synced across user's devices]
3. Machine-Local State  (~/.config/ctxos/local/)         [Generated/pinned per device, NEVER synced]
```

Rules:

- Higher-precedence values always win. Consumers must merge in this order and
  never let a lower tier overwrite a higher one silently.
- `generated/` is not a precedence tier — it is a compiled artifact directory
  produced from tiers 1–3. Nothing may be hand-edited there, and nothing may
  read `generated/` as an input to another compile step.
- Secrets never live in any of these directories. Credentials go through
  `ctxos-keyring` / Secret Service (see `ARCH.md` section 8).

## Canonical directory layout

```text
~/.config/ctxos/
├── portable/                         # Synced via `ctxos sync` — user intent only
│   ├── theme.toml                    # Selected theme & user palette overrides
│   ├── keybinds.conf                 # Custom Hyprland keybindings
│   ├── agents.toml                   # Default coding agent, preferences
│   ├── AGENTS.md                     # Unified instructions projected to all AI tools
│   └── plugins.lock                  # Pinned Quickshell plugins (repo + git SHA)
├── local/                            # NEVER synced; may contain machine secrets-adjacent state
│   ├── hardware.toml                 # Detected GPU, RAM tier, battery, arch
│   ├── monitors.conf                 # Screen resolution, scale, refresh rate
│   ├── power.conf                    # minimal / balanced / performance overrides
│   ├── ai-remote.conf                # Remote inference endpoint (never synced)
│   └── device.toml                   # Hostname, TPM/SSH binding status
└── generated/                        # Ephemeral compiled artifacts (never edited)
    ├── theme.json                    # Read reactively by Quickshell FileView
    ├── hypr-colors.conf              # Sourced by Hyprland
    ├── shell-layout.json             # Compact vs full layout flags
    └── agents.json                   # Agent adapter status for the shell panel
```

### Ownership rules

| Directory | Written by | Synced? | Contents |
| :--- | :--- | :--- | :--- |
| `portable/` | User, `ctxos theme`, `ctxos agent`, `ctxos plugin` | Yes (Git/Syncthing) | Intent: themes, keybinds, agent prefs, plugin pins |
| `local/` | `ctxos-provision-user`, `ctxos-core hw probe`, user hardware tweaks | No | Facts: detected hardware, monitor geometry, power mode, device identity |
| `generated/` | `ctxos-core` compilers only | No | Rendered output consumed by Hyprland/Quickshell |

## Lifecycle contracts

### First login — `ctxos-provision-user`

Runs once per user (idempotent; safe to re-run). Responsibilities, in order:

1. Seed `portable/` from `/usr/share/ctxos/defaults/portable/` templates —
   copy only missing files; never overwrite existing user files.
2. Run hardware probe → write `local/hardware.toml`, `local/device.toml`,
   `local/monitors.conf`, `local/power.conf`.
3. Compile `generated/` (`theme.json`, `hypr-colors.conf`, `shell-layout.json`).
4. Record schema version at `~/.local/state/ctxos/schema_version`.

### Reinstall — `ctxos-reinstall-configs`

Resets tiers 1→3→`generated/` **without deleting `portable/` or `local/`**.
`--force` additionally regenerates `local/` hardware files from a fresh probe.
Existing `portable/` files are preserved; only `generated/` is rebuilt.

### Sync — `ctxos sync`

- Operates **only** on `~/.config/ctxos/portable/`. `local/` and `generated/`
  are excluded by construction (the sync target is the `portable/` subtree,
  not `~/.config/ctxos/`).
- After a pull, runs `ctxos-core recompile` then notifies the shell via
  `qs ipc call theme reload` (or equivalent) so `FileView` picks up changes.
- `plugins.lock` is synced like any other portable file; plugin *contents*
  are not — they are fetched and pinned per device.

### Updates — `ctxos update` / `ctxos migrate`

Numbered migrations in `/usr/share/ctxos/migrations/` may read and rewrite all
three tiers, but must:

- Be idempotent and tracked against `schema_version`.
- Never delete `local/` files; regenerate them via probe instead.
- Back up `portable/` before any structural change.

## Consumer requirements

- **Hyprland** sources `hypr/90-overrides.conf` last; it merges
  `/usr/share/ctxos/defaults/` → `portable/` → `local/` in that order.
- **Quickshell** reads only `generated/theme.json` and `generated/
  shell-layout.json` via `FileView` (`watchFiles: true`); it must not parse
  TOML directly.
- **`ctxos-core`** is the only writer of `generated/` and the only component
  allowed to read all three tiers for compilation.
- **Sync tools** must treat `local/` as if it contained secrets: it can hold
  hostnames, hardware fingerprints, and binding state that must not leak
  across devices.

## Prohibited patterns

- Do not place machine-specific values (monitor names, GPU quirks, hostnames)
  in `portable/` — they will break other devices.
- Do not place user preferences in `local/` — they will not sync and will be
  lost on `factory-reset`.
- Do not hand-edit or commit `generated/` output.
- Do not store API tokens, SSH keys, or passphrases anywhere under
  `~/.config/ctxos/`.

## Agent adapter contract

Declarative specs at `/usr/share/ctxos/agents/*.toml` (package `ctxos`):

- `[agent]` sections describe coding-agent CLIs: `id`, `cli`, `version_args`,
  `pkg`/`install_hint`, `env_key`, `instructions_target`, `launch_args`.
- `[provider]` sections describe non-CLI inference providers (e.g. Ollama)
  with service/endpoint/memory guidance.
- Adapters carry no secrets. Tokens are stored via Secret Service
  (`secret-tool`, attributes `service=ctxos agent <ENV_KEY>`) through
  `ctxos agent auth <id>` and injected as env vars only at launch.
- `portable/AGENTS.md` is the single source of truth for shared
  instructions; `ctxos agent sync-instructions` symlinks it to each
  adapter's `instructions_target`. Provisioning only links agents whose CLI
  is installed.
- `generated/agents.json` is the shell-facing status projection, rewritten
  by `ctxos-core agent refresh` / `recompile` / provisioning.
