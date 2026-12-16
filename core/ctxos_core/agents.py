"""Declarative AI agent adapters.

Adapter specs live in <share>/agents/*.toml ([agent] section). CtxOS adds
no agent-specific code: install hints, env injection via Secret Service,
instructions projection, and launch all come from the manifest.

User preferences (default agent, per-agent enabled) live in
portable/agents.toml so they sync across devices.
"""

from __future__ import annotations

import json
import os
import shutil
import subprocess
from pathlib import Path

from . import paths
from .toml import load as toml_load

AGENTS_FILE = "agents.toml"
GENERATED_AGENTS_JSON = "agents.json"


def _agents_dir() -> Path:
    return paths.share_dir() / "agents"


def _prefs() -> dict:
    """portable/agents.toml — user intent, synced."""
    target = paths.portable_dir() / AGENTS_FILE
    try:
        with target.open("rb") as handle:
            return toml_load(handle)
    except (OSError, ValueError):
        return {}


def _write_prefs(prefs: dict) -> None:
    paths.ensure_user_dirs()
    target = paths.portable_dir() / AGENTS_FILE
    lines = [
        "# AI agent preferences — synced across devices via portable/.",
        "# Adapter specs live in /usr/share/ctxos/agents/*.toml (pkg: ctxos).",
        "",
        f'default_agent = "{prefs.get("default_agent", "")}"',
        "",
    ]
    agents_cfg = prefs.get("agents") or {}
    for agent_id, cfg in sorted(agents_cfg.items()):
        if isinstance(cfg, dict):
            lines.append(f"[agents.{agent_id}]")
            for key, value in cfg.items():
                if isinstance(value, bool):
                    lines.append(f"{key} = {'true' if value else 'false'}")
                else:
                    lines.append(f'{key} = "{value}"')
            lines.append("")
    tmp = target.with_suffix(".tmp")
    tmp.write_text("\n".join(lines))
    os.replace(tmp, target)


def list_adapters() -> list[dict]:
    """All agent adapters ([agent] sections) sorted by id."""
    root = _agents_dir()
    adapters = []
    if not root.is_dir():
        return adapters
    for spec in sorted(root.glob("*.toml")):
        try:
            with spec.open("rb") as handle:
                data = toml_load(handle)
        except (OSError, ValueError):
            continue
        agent = data.get("agent")
        if isinstance(agent, dict) and agent.get("id") and agent.get("cli"):
            agent = dict(agent)
            agent["_file"] = spec.name
            adapters.append(agent)
    return adapters


def list_providers() -> list[dict]:
    """Non-CLI providers ([provider] sections, e.g. local ollama)."""
    root = _agents_dir()
    providers = []
    if not root.is_dir():
        return providers
    for spec in sorted(root.glob("*.toml")):
        try:
            with spec.open("rb") as handle:
                data = toml_load(handle)
        except (OSError, ValueError):
            continue
        provider = data.get("provider")
        if isinstance(provider, dict) and provider.get("id"):
            provider = dict(provider)
            provider["_file"] = spec.name
            providers.append(provider)
    return providers


def get_adapter(agent_id: str) -> dict | None:
    for adapter in list_adapters():
        if adapter["id"] == agent_id:
            return adapter
    return None


def default_agent() -> str:
    return str(_prefs().get("default_agent") or "")


def set_default(agent_id: str) -> None:
    if get_adapter(agent_id) is None:
        raise KeyError(f"unknown agent adapter: {agent_id}")
    prefs = _prefs()
    prefs["default_agent"] = agent_id
    _write_prefs(prefs)


def _which(cli: str) -> str | None:
    return shutil.which(cli)


def agent_status(agent_id: str) -> dict:
    """Installed/version/keyring state for one adapter."""
    adapter = get_adapter(agent_id)
    if adapter is None:
        raise KeyError(f"unknown agent adapter: {agent_id}")
    cli = adapter["cli"]
    path = _which(cli)
    version = ""
    if path:
        try:
            out = subprocess.run(
                [cli, *adapter.get("version_args", ["--version"])],
                capture_output=True, text=True, timeout=10,
            )
            version = (out.stdout or out.stderr).strip().splitlines()[0] \
                if (out.stdout or out.stderr).strip() else ""
        except (OSError, subprocess.SubprocessError, IndexError):
            version = ""
    env_key = adapter.get("env_key") or ""
    key_set = bool(env_key) and _secret_lookup(env_key) is not None
    return {
        "id": agent_id,
        "display_name": adapter.get("display_name", agent_id),
        "cli": cli,
        "installed": path is not None,
        "cli_path": path or "",
        "version": version,
        "env_key": env_key,
        "key_set": key_set,
        "default": default_agent() == agent_id,
        "install_hint": adapter.get("install_hint", ""),
        "pkg": adapter.get("pkg", ""),
    }


def list_status() -> list[dict]:
    return [agent_status(a["id"]) for a in list_adapters()]


def _secret_lookup(env_key: str) -> str | None:
    """Look up a token in Secret Service via secret-tool(1)."""
    if not env_key or shutil.which("secret-tool") is None:
        return None
    try:
        out = subprocess.run(
            ["secret-tool", "lookup", "service", "ctxos", "agent", env_key],
            capture_output=True, text=True, timeout=5,
        )
    except (OSError, subprocess.SubprocessError):
        return None
    value = out.stdout.strip()
    return value or None


def secret_store(env_key: str, value: str) -> bool:
    """Store a token in Secret Service. Returns False when unavailable."""
    if shutil.which("secret-tool") is None:
        return False
    try:
        proc = subprocess.run(
            ["secret-tool", "store", "--label", f"ctxos agent {env_key}",
             "service", "ctxos", "agent", env_key],
            input=value + "\n", capture_output=True, text=True, timeout=10,
        )
        return proc.returncode == 0
    except (OSError, subprocess.SubprocessError):
        return False


def secret_delete(env_key: str) -> bool:
    if shutil.which("secret-tool") is None:
        return False
    try:
        proc = subprocess.run(
            ["secret-tool", "clear", "service", "ctxos", "agent", env_key],
            capture_output=True, timeout=5,
        )
        return proc.returncode == 0
    except (OSError, subprocess.SubprocessError):
        return False


def _expand(path_str: str) -> Path:
    return Path(os.path.expanduser(path_str))


def instructions_source() -> Path:
    return paths.portable_dir() / "AGENTS.md"


def sync_instructions(agent_id: str | None = None) -> list[Path]:
    """Project portable/AGENTS.md to each adapter's instructions_target.

    Creates parent dirs and symlinks (replacing stale links/files only when
    they are symlinks or identical copies). Never follows a symlink target
    outside the user's home — targets are adapter-declared ~ paths.
    """
    source = instructions_source()
    if not source.is_file():
        raise FileNotFoundError(f"missing {source}")
    adapters = ([get_adapter(agent_id)] if agent_id else list_adapters())
    written = []
    for adapter in adapters:
        if not adapter:
            continue
        target_str = adapter.get("instructions_target")
        if not target_str:
            continue
        target = _expand(str(target_str))
        target.parent.mkdir(parents=True, exist_ok=True)
        if target.is_symlink() or not target.exists():
            if target.is_symlink() or target.is_file():
                target.unlink()
            target.symlink_to(source)
        elif target.is_file():
            # Existing real file: leave it, report instead of clobbering.
            continue
        written.append(target)
    return written


def launch_command(agent_id: str | None = None) -> tuple[list[str], dict]:
    """(argv, env) to launch an agent CLI with secrets injected via env."""
    agent_id = agent_id or default_agent()
    if not agent_id:
        raise KeyError("no default agent — run `ctxos agent use <id>`")
    adapter = get_adapter(agent_id)
    if adapter is None:
        raise KeyError(f"unknown agent adapter: {agent_id}")
    if _which(adapter["cli"]) is None:
        raise FileNotFoundError(
            f"{adapter['cli']} not installed — {adapter.get('install_hint', '')}"
        )
    env = os.environ.copy()
    env_key = adapter.get("env_key") or ""
    if env_key:
        token = _secret_lookup(env_key)
        if token:
            env[env_key] = token
    argv = [adapter["cli"], *adapter.get("launch_args", [])]
    return argv, env


def refresh_generated() -> Path:
    """Write generated/agents.json for the Quickshell AgentService."""
    payload = {
        "default_agent": default_agent(),
        "agents": list_status(),
    }
    paths.ensure_user_dirs()
    target = paths.generated_dir() / GENERATED_AGENTS_JSON
    tmp = target.with_suffix(".tmp")
    tmp.write_text(json.dumps(payload, indent=2) + "\n")
    os.replace(tmp, target)
    return target


def diagnose(agent_id: str) -> Path:
    """Collect a crash-diagnosis bundle for an agent session."""
    status = agent_status(agent_id)
    stamp = subprocess.run(
        ["date", "+%Y%m%d-%H%M%S"], capture_output=True, text=True,
    ).stdout.strip() or "unknown"
    out_dir = paths.state_dir() / "diagnostics"
    out_dir.mkdir(parents=True, exist_ok=True)
    bundle = out_dir / f"{agent_id}-{stamp}.txt"
    lines = [
        f"ctxos agent diagnose: {agent_id}",
        f"generated: {stamp}",
        "",
        "== adapter status ==",
        json.dumps(status, indent=2),
        "",
        "== recent journal (ctxos-shell / agent units, last 200 lines) ==",
    ]
    try:
        journal = subprocess.run(
            ["journalctl", "--user", "-n", "200", "--no-pager",
             "-u", "ctxos-shell.service"],
            capture_output=True, text=True, timeout=15,
        )
        lines.append(journal.stdout or journal.stderr or "(no journal)")
    except (OSError, subprocess.SubprocessError) as exc:
        lines.append(f"(journalctl unavailable: {exc})")
    bundle.write_text("\n".join(lines) + "\n")
    return bundle
