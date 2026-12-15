"""Numbered migration runner.

Migrations live in <share>/migrations/ as NN_name.sh scripts. The applied
version is tracked at ~/.local/state/ctxos/schema_version. Each migration
runs at most once, in order, and must be idempotent (ARCH.md section 7).
"""

from __future__ import annotations

import os
import re
import subprocess
from pathlib import Path

from . import paths

MIGRATION_RE = re.compile(r"^(\d+)_.*\.sh$")


def _schema_version() -> int:
    try:
        return int(paths.schema_version_file().read_text().strip())
    except (OSError, ValueError):
        return 0


def _set_schema_version(version: int) -> None:
    path = paths.schema_version_file()
    path.parent.mkdir(parents=True, exist_ok=True)
    tmp = path.with_suffix(".tmp")
    tmp.write_text(f"{version}\n")
    os.replace(tmp, path)


def pending_migrations() -> list[tuple[int, Path]]:
    root = paths.migrations_dir()
    if not root.is_dir():
        return []
    current = _schema_version()
    found = []
    for entry in root.iterdir():
        match = MIGRATION_RE.match(entry.name)
        if match and entry.is_file():
            number = int(match.group(1))
            if number > current:
                found.append((number, entry))
    return sorted(found)


def run_migrations(dry_run: bool = False) -> list[int]:
    """Run pending migrations. Returns the list of applied migration numbers."""
    applied = []
    for number, script in pending_migrations():
        if dry_run:
            applied.append(number)
            continue
        env = dict(os.environ)
        env["CTXOS_MIGRATING"] = "1"
        result = subprocess.run(
            ["bash", str(script)], env=env, check=False,
        )
        if result.returncode != 0:
            raise RuntimeError(
                f"migration {script.name} failed with exit {result.returncode}"
            )
        _set_schema_version(number)
        applied.append(number)
    return applied
