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

from ctxos_core import agents, hw_probe, migrate, monitors, paths, provision, theme


class CtxOSCoreTest(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.root = Path(self.tmp.name)
        # Private share dir so tests never write into the repo's themes/.
        self.share = self.root / "share"
        shutil.copytree(REPO_ROOT / "themes", self.share / "themes")
        shutil.copytree(REPO_ROOT / "agents", self.share / "agents")
        (self.share / "migrations").mkdir()
        self._env = {}
        for key, value in {
            "CTXOS_CONFIG_DIR": self.root / "config",
            "CTXOS_STATE_DIR": self.root / "state",
            "CTXOS_SHARE_DIR": self.share,
            "CTXOS_DEFAULTS_DIR": REPO_ROOT / "defaults",
            "HOME": self.root / "home",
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

    def test_edid_size_cm_parses_display_dimensions(self):
        edid = bytearray(128)
        edid[:8] = b"\x00\xff\xff\xff\xff\xff\xff\xff"
        edid[21], edid[22] = 34, 19  # ~34x19 cm laptop panel
        self.assertEqual(monitors._edid_size_cm(bytes(edid)), (34, 19))
        self.assertIsNone(monitors._edid_size_cm(b"too short"))
        edid[21] = edid[22] = 0
        self.assertIsNone(monitors._edid_size_cm(bytes(edid)))

    def test_render_monitors_conf_emits_hyprland_rules(self):
        found = [{
            "name": "eDP-1", "width": 1920, "height": 1080,
            "refresh_mhz": 60000, "x": 0, "y": 0,
            "scale": 1.25, "focused": True,
        }]
        conf = monitors.render_monitors_conf(found)
        self.assertIn("monitor=eDP-1,1920x1080@60000,0x0,scale 1.25", conf)
        self.assertIn("preferred,auto", conf)
        empty = monitors.render_monitors_conf([])
        self.assertIn("No monitors detected", empty)

    def test_write_monitors_file_respects_existing(self):
        paths.ensure_user_dirs()
        target = paths.local_dir() / "monitors.conf"
        target.write_text("# user-edited\n")
        self.assertIsNone(monitors.write_monitors_file())
        written = monitors.write_monitors_file(force=True)
        self.assertEqual(written, target)
        self.assertNotEqual(target.read_text(), "# user-edited\n")

    def test_agent_adapters_load(self):
        adapters = agents.list_adapters()
        self.assertGreaterEqual(len(adapters), 8)
        ids = {a["id"] for a in adapters}
        self.assertIn("claude-code", ids)
        self.assertIn("codex", ids)
        self.assertIn("opencode", ids)

    def test_agent_default_roundtrip(self):
        paths.ensure_user_dirs()
        (paths.portable_dir() / "AGENTS.md").write_text("# shared\n")
        agents.set_default("codex")
        self.assertEqual(agents.default_agent(), "codex")
        prefs = (paths.portable_dir() / "agents.toml").read_text()
        self.assertIn('default_agent = "codex"', prefs)
        with self.assertRaises(KeyError):
            agents.set_default("no-such-agent")

    def test_agent_sync_instructions_symlinks(self):
        paths.ensure_user_dirs()
        source = paths.portable_dir() / "AGENTS.md"
        source.write_text("# shared instructions\n")
        written = agents.sync_instructions("codex")
        self.assertEqual(len(written), 1)
        target = written[0]
        self.assertTrue(target.is_symlink())
        self.assertEqual(target.resolve(), source.resolve())

    def test_agent_refresh_writes_generated_json(self):
        target = agents.refresh_generated()
        data = json.loads(target.read_text())
        self.assertIn("agents", data)
        self.assertIn("default_agent", data)

    def test_ai_remote_conf_roundtrip(self):
        paths.ensure_user_dirs()
        conf = paths.local_dir() / "ai-remote.conf"
        conf.write_text('endpoint = "http://gpu-box:11434"\n')
        self.assertIn("gpu-box", conf.read_text())
        conf.unlink()
        self.assertFalse(conf.exists())


if __name__ == "__main__":
    unittest.main()
