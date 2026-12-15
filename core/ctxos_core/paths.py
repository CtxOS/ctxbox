"""Canonical filesystem locations for CtxOS state.

Implements docs/architecture-contracts.md:

    portable/    synced user intent      (~/.config/ctxos/portable/)
    local/       per-machine facts       (~/.config/ctxos/local/)
    generated/   compiled artifacts      (~/.config/ctxos/generated/)

All locations are overridable via environment variables so tests and
 development checkouts never touch real user state:

    CTXOS_CONFIG_DIR   replaces ~/.config/ctxos
    CTXOS_STATE_DIR    replaces ~/.local/state/ctxos
    CTXOS_SHARE_DIR    replaces /usr/share/ctxos
    CTXOS_DEFAULTS_DIR replaces <share>/defaults
"""

from __future__ import annotations

import os
from pathlib import Path


def _env_path(name: str, default: Path) -> Path:
    value = os.environ.get(name)
    return Path(value) if value else default


def repo_root() -> Path:
    """Repository root when running from a checkout; /usr when installed."""
    return Path(__file__).resolve().parents[2]


def config_root() -> Path:
    return _env_path("CTXOS_CONFIG_DIR", Path.home() / ".config" / "ctxos")


def portable_dir() -> Path:
    return config_root() / "portable"


def local_dir() -> Path:
    return config_root() / "local"


def generated_dir() -> Path:
    return config_root() / "generated"


def state_dir() -> Path:
    return _env_path("CTXOS_STATE_DIR", Path.home() / ".local" / "state" / "ctxos")


def share_dir() -> Path:
    """Read-only system data: themes, agents, migrations, shell, hypr."""
    share = _env_path("CTXOS_SHARE_DIR", Path("/usr/share/ctxos"))
    if share.is_dir():
        return share
    # Development fallback: repo 'share' content lives at the repo root.
    dev_share = repo_root()
    return dev_share if (dev_share / "themes").is_dir() else share


def defaults_dir() -> Path:
    """Skeleton templates seeded into portable/ on first login."""
    return _env_path(
        "CTXOS_DEFAULTS_DIR", share_dir() / "defaults"
    )


def themes_dir() -> Path:
    return share_dir() / "themes"


def migrations_dir() -> Path:
    return share_dir() / "migrations"


def schema_version_file() -> Path:
    return state_dir() / "schema_version"


def ensure_user_dirs() -> None:
    for directory in (portable_dir(), local_dir(), generated_dir(), state_dir()):
        directory.mkdir(parents=True, exist_ok=True)
