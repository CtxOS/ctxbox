"""Monitor detection: write local/monitors.conf for Hyprland monitor rules.

Sources, in priority order:
  1. `hyprctl monitors -j` when a Hyprland session is already running.
  2. /sys/class/drm/*/status + modes + EDID physical size (first-login
     provisioning happens before Hyprland starts, so this is the common path).

EDID bytes 21-22 (0x15-0x16) encode the display size in centimeters, which
is enough to compute DPI without edid-decode.
"""

from __future__ import annotations

import json
import math
import os
import re
import subprocess
from pathlib import Path

from . import paths

_MODE_RE = re.compile(r"(\d{3,5})x(\d{3,5})")
_HZ_RE = re.compile(r"(\d{2,3})(?:\.\d+)?Hz")


def _edid_size_cm(edid: bytes) -> tuple[int, int] | None:
    """Return (width_cm, height_cm) from an EDID blob, or None."""
    if len(edid) < 128 or edid[:8] != b"\x00\xff\xff\xff\xff\xff\xff\xff":
        return None
    w_cm, h_cm = edid[21], edid[22]
    if w_cm == 0 or h_cm == 0:
        return None
    return w_cm, h_cm


def _dpi(width_px: int, height_px: int, size_cm: tuple[int, int] | None) -> float:
    if not size_cm:
        return 0.0
    w_cm, h_cm = size_cm
    diag_px = math.hypot(width_px, height_px)
    diag_in = math.hypot(w_cm, h_cm) / 2.54
    return round(diag_px / diag_in, 1) if diag_in else 0.0


def _recommended_scale(dpi: float, width_px: int) -> float:
    """Scale hint for Hyprland's monitor scale factor."""
    if dpi >= 200:
        return 2.0
    if dpi >= 150:
        return 1.5
    if dpi >= 130:
        return 1.25
    if dpi >= 110 and width_px < 1920:
        return 1.25
    return 1.0


def _from_hyprctl() -> list[dict] | None:
    try:
        out = subprocess.run(
            ["hyprctl", "monitors", "-j"],
            capture_output=True, text=True, timeout=5, check=True,
        ).stdout
        monitors = json.loads(out)
    except (OSError, subprocess.SubprocessError, json.JSONDecodeError):
        return None
    result = []
    for m in monitors:
        scale = float(m.get("scale") or 1.0)
        result.append({
            "name": m.get("name", ""),
            "width": int(m.get("width", 0)),
            "height": int(m.get("height", 0)),
            "refresh_mhz": int(round(float(m.get("refreshRate", 60)) * 1000)),
            "x": int(m.get("x", 0)),
            "y": int(m.get("y", 0)),
            "scale": scale,
            "focused": bool(m.get("focused")),
        })
    return result or None


def _from_sysfs() -> list[dict]:
    """Enumerate connected DRM connectors with their preferred mode."""
    drm = Path("/sys/class/drm")
    if not drm.is_dir():
        return []
    result = []
    for conn in sorted(drm.iterdir()):
        name = conn.name
        if "card" in name or "-" not in name:
            continue
        try:
            if (conn / "status").read_text().strip() != "connected":
                continue
        except OSError:
            continue
        modes = conn / "modes"
        try:
            mode = modes.read_text().splitlines()[0]
        except (OSError, IndexError):
            continue
        match = _MODE_RE.search(mode)
        if not match:
            continue
        width, height = int(match.group(1)), int(match.group(2))

        size_cm = None
        try:
            size_cm = _edid_size_cm((conn / "edid").read_bytes())
        except OSError:
            pass
        dpi = _dpi(width, height, size_cm)

        # Prefer the highest listed refresh for the chosen mode when the
        # sysfs modes list exposes one (usually "WxH" only — fall back 60Hz).
        refresh_mhz = 60000
        for candidate in modes.read_text().splitlines():
            hz = _HZ_RE.search(candidate)
            if hz and candidate.startswith(f"{width}x{height}"):
                refresh_mhz = int(hz.group(1)) * 1000
                break

        result.append({
            "name": name,
            "width": width,
            "height": height,
            "refresh_mhz": refresh_mhz,
            "x": 0,
            "y": 0,
            "scale": _recommended_scale(dpi, width),
            "focused": False,
            "dpi": dpi,
        })
    return result


def detect_monitors() -> list[dict]:
    """Return detected monitors; empty list when nothing is found."""
    return _from_hyprctl() or _from_sysfs()


def _line_for(monitor: dict, primary: bool) -> str:
    name = monitor.get("name") or "unknown"
    width = monitor.get("width") or 1920
    height = monitor.get("height") or 1080
    refresh = monitor.get("refresh_mhz") or 60000
    x, y = monitor.get("x", 0), monitor.get("y", 0)
    scale = monitor.get("scale") or 1.0
    # Hyprland monitor rule: NAME,WIDTHxHEIGHT@HZ,POSxPOS,scale SCALE
    pos = "auto" if (x == 0 and y == 0 and not primary) else f"{x}x{y}"
    return (
        f"monitor={name},{width}x{height}@{refresh},{pos},"
        f"scale {scale}{',preferred,auto' if primary else ''}"
    )


def render_monitors_conf(monitors: list[dict]) -> str:
    if not monitors:
        return (
            "# No monitors detected — hw probe found no connected outputs.\n"
            "# Hyprland will use its default layout until this is regenerated.\n"
        )
    lines = [
        "# Generated by ctxos-core — do not edit.",
        "# Regenerate: ctxos reinstall-configs --force",
        "",
    ]
    primary = True
    for monitor in monitors:
        lines.append(_line_for(monitor, primary))
        primary = False
    lines.append("")
    return "\n".join(lines)


def write_monitors_file(force: bool = False) -> Path | None:
    """Write local/monitors.conf. Returns path, or None if skipped."""
    target = paths.local_dir() / "monitors.conf"
    if target.exists() and not force:
        return None
    paths.ensure_user_dirs()
    content = render_monitors_conf(detect_monitors())
    tmp = target.with_suffix(".tmp")
    tmp.write_text(content)
    os.replace(tmp, target)
    return target
