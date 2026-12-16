"""First-login provisioning: ctxos-provision-user.

Implements the lifecycle contract in docs/architecture-contracts.md:
seed portable/ templates, probe hardware into local/, compile generated/,
and record the schema version. Idempotent; never overwrites user files
unless force=True is requested for local/ hardware files.
"""

from __future__ import annotations

import shutil
import socket
from pathlib import Path

from . import agents, hw_probe, migrate, monitors, paths, theme

SCHEMA_VERSION = 1


def _seed_portable() -> list[Path]:
    """Copy missing portable templates. Never overwrites existing files."""
    source_root = paths.defaults_dir() / "portable"
    created = []
    if not source_root.is_dir():
        return created
    for source in sorted(source_root.rglob("*")):
        if not source.is_file():
            continue
        relative = source.relative_to(source_root)
        target = paths.portable_dir() / relative
        if target.exists():
            continue
        target.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(source, target)
        created.append(target)
    return created


def _write_local_defaults(force: bool = False) -> list[Path]:
    written = []
    candidates = {
        "device.toml": (
            '# Generated device identity — do not sync.\n'
            f'hostname = "{socket.gethostname()}"\n'
        ),
        "power.conf": (
            "# Power profile overrides: auto | minimal | balanced | performance\n"
            "# mode = \"auto\"\n"
        ),
    }
    for name, content in candidates.items():
        target = paths.local_dir() / name
        if target.exists() and not force:
            continue
        target.write_text(content)
        written.append(target)
    return written


def provision_user(force: bool = False) -> dict:
    paths.ensure_user_dirs()
    seeded = _seed_portable()
    # Detect displays first so hw_probe's screen_class sees real geometry.
    monitors.write_monitors_file(force=force)
    hw_probe.write_hardware_file()
    local_files = _write_local_defaults(force=force)
    try:
        theme.compile_theme()
    except (FileNotFoundError, ValueError):
        theme.compile_theme("default")
    migrate.run_migrations()
    try:
        agents.refresh_generated()
        # Project AGENTS.md only into agents whose CLI is actually installed —
        # don't create ~/.claude etc. on machines that never use them.
        for adapter in agents.list_adapters():
            if shutil.which(adapter["cli"]):
                agents.sync_instructions(adapter["id"])
    except (OSError, ValueError, FileNotFoundError):
        pass  # agent adapters are optional; provisioning must not fail on them
    try:
        migrated = int(paths.schema_version_file().read_text().strip())
    except (OSError, ValueError):
        migrated = 0
    version = max(SCHEMA_VERSION, migrated)
    version_file = paths.schema_version_file()
    version_file.parent.mkdir(parents=True, exist_ok=True)
    version_file.write_text(f"{version}\n")
    return {
        "seeded": [str(p) for p in seeded],
        "local": [str(p) for p in local_files],
        "generated": str(paths.generated_dir()),
        "schema_version": version,
    }
