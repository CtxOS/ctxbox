"""TOML loading: stdlib tomllib when available (Python 3.11+, Arch), with a
minimal fallback parser for the flat key/value + [section] files CtxOS uses.

The fallback intentionally supports only what CtxOS config files need:
sections, strings, integers, floats, booleans, and comments. It is not a
general TOML implementation — prefer tomllib/tomli on newer Pythons.
"""

from __future__ import annotations

import re
from pathlib import Path

try:
    import tomllib
except ModuleNotFoundError:  # Python < 3.11
    tomllib = None


def load(fileobj) -> dict:
    """Parse TOML from a binary file object (matches tomllib.load)."""
    if tomllib is not None:
        return tomllib.load(fileobj)
    return _mini_load(fileobj.read().decode("utf-8"))


def loads(text: str) -> dict:
    if tomllib is not None:
        return tomllib.loads(text)
    return _mini_load(text)


_VALUE_RE = re.compile(
    r'^\s*"((?:[^"\\]|\\.)*)"\s*$|'
    r"^\s*'([^']*)'\s*$|"
    r"^\s*(-?\d+)\s*$|"
    r"^\s*(-?\d+\.\d+)\s*$|"
    r"^\s*(true|false)\s*$|"
    r"^\s*\[(.*)\]\s*$"
)


def _unescape_basic(value: str) -> str:
    return (
        value.replace('\\"', '"')
        .replace("\\\\", "\\")
        .replace("\\n", "\n")
        .replace("\\t", "\t")
    )


def _parse_value(raw: str):
    match = _VALUE_RE.match(raw)
    if not match:
        raise ValueError(f"unsupported TOML value: {raw!r}")
    basic, literal, integer, floating, boolean, array = match.groups()
    if array is not None:
        items = []
        for item in array.split(","):
            item = item.strip()
            if not item:
                continue
            items.append(_parse_value(item))
        return items
    if basic is not None:
        return _unescape_basic(basic)
    if literal is not None:
        return literal
    if integer is not None:
        return int(integer)
    if floating is not None:
        return float(floating)
    return boolean == "true"


def _strip_comment(line: str) -> str:
    """Remove a trailing comment, respecting quoted strings (#rrggbb colors)."""
    in_basic = in_literal = False
    i = 0
    while i < len(line):
        char = line[i]
        if in_basic:
            if char == "\\":
                i += 1
            elif char == '"':
                in_basic = False
        elif in_literal:
            if char == "'":
                in_literal = False
        elif char == '"':
            in_basic = True
        elif char == "'":
            in_literal = True
        elif char == "#":
            return line[:i]
        i += 1
    return line


def _mini_load(text: str) -> dict:
    root: dict = {}
    current = root
    for lineno, raw_line in enumerate(text.splitlines(), 1):
        line = _strip_comment(raw_line).rstrip()
        if not line.strip():
            continue
        stripped = line.strip()
        if stripped.startswith("[") and stripped.endswith("]"):
            section = stripped[1:-1].strip().strip('"')
            node = root
            for part in section.split("."):
                node = node.setdefault(part, {})
            current = node
            continue
        if "=" not in stripped:
            raise ValueError(f"line {lineno}: expected key = value: {raw_line!r}")
        key, _, value = stripped.partition("=")
        current[key.strip().strip('"')] = _parse_value(value)
    return root
