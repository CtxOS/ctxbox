#!/usr/bin/env python3
"""Unit tests for ctxos_core. Run: PYTHONPATH=core python3 -m unittest"""

import json
import os
import shutil
import sys
import tempfile
import unittest
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(REPO_ROOT / "core"))

from ctxos_core import hw_probe, migrate, paths, provision, theme


class CtxOSCoreTest(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.root = Path(self.tmp.name)
        # Private share dir so tests never write into the repo's themes/.
        self.share = self.root / "share"
        shutil.copytree(REPO_ROOT / "themes", self.share / "themes")
        (self.share / "migrations").mkdir()
        self._env = {}
        for key, value in {
            "CTXOS_CONFIG_DIR": self.root / "config",
            "CTXOS_STATE_DIR": self.root / "state",
            "CTXOS_SHARE_DIR": self.share,
            "CTXOS_DEFAULTS_DIR": REPO_ROOT / "defaults",
        }.items():
            self._env[key] = os.environ.get(key)
            os.environ[key] = str(value)

    def tearDown(self):
        for key, value in self._env.items():
            if value is None:
                os.environ.pop(key, None)
            else:
                os.environ[key] = value
        self.tmp.cleanup()

    def test_hw_probe_renders_toml(self):
        info = hw_probe.probe()
        self.assertIn("arch", info)
        self.assertIn("ram_tier", info)
        toml_text = hw_probe.render_toml(info)
        self.assertIn(f'arch = "{info["arch"]}"', toml_text)
        self.assertIn("ram_mb =", toml_text)

    def test_hw_probe_write_is_atomic(self):
        target = hw_probe.write_hardware_file()
        self.assertTrue(target.is_file())
        self.assertIn("power_mode", target.read_text())

    def test_theme_compile_produces_artifacts(self):
        theme.compile_theme("default")
        generated = paths.generated_dir()
        theme_json = json.loads((generated / "theme.json").read_text())
        self.assertEqual(theme_json["name"], "CtxOS Default")
        self.assertIn("bg", theme_json["palette"])
        hypr = (generated / "hypr-colors.conf").read_text()
        self.assertIn("col.window = rgba(", hypr)
        layout = json.loads((generated / "shell-layout.json").read_text())
        self.assertEqual(layout["theme"], "default")

    def test_theme_compile_rejects_missing(self):
        with self.assertRaises(FileNotFoundError):
            theme.compile_theme("does-not-exist")

    def test_theme_compile_rejects_bad_palette(self):
        bad = paths.themes_dir() / "bad" / "colors.toml"
        bad.parent.mkdir(parents=True)
        bad.write_text('[palette]\nbg = "red"\n')
        with self.assertRaises(ValueError):
            theme.compile_theme("bad")

    def test_provision_user_seeds_and_compiles(self):
        result = provision.provision_user()
        self.assertTrue((paths.portable_dir() / "theme.toml").is_file())
        self.assertTrue((paths.portable_dir() / "AGENTS.md").is_file())
        self.assertTrue((paths.local_dir() / "hardware.toml").is_file())
        self.assertTrue((paths.generated_dir() / "theme.json").is_file())
        self.assertGreaterEqual(result["schema_version"], 1)

    def test_provision_user_preserves_existing_files(self):
        paths.ensure_user_dirs()
        theme_toml = paths.portable_dir() / "theme.toml"
        theme_toml.write_text('theme = "custom"\n')
        provision.provision_user()
        self.assertEqual(theme_toml.read_text(), 'theme = "custom"\n')

    def test_migrate_dry_run_and_version(self):
        applied = migrate.run_migrations(dry_run=True)
        self.assertIsInstance(applied, list)
        self.assertFalse(paths.schema_version_file().exists())


if __name__ == "__main__":
    unittest.main()
