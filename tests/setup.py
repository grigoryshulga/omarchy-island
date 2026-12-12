#!/usr/bin/env python3
"""Verify reversible bin/setup actions in an isolated temporary HOME directory."""
from __future__ import annotations

import json
import os
from pathlib import Path
import stat
import subprocess
import tempfile
import unittest

PROJECT = Path(__file__).resolve().parents[1]
SETUP = PROJECT / "bin/setup"


class SetupTest(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory(prefix="island-setup-")
        self.addCleanup(self.tmp.cleanup)
        self.home = Path(self.tmp.name)
        self.fake_bin = self.home / "bin"
        self.fake_bin.mkdir()
        self.env = {
            "HOME": str(self.home),
            "PATH": f"{self.fake_bin}:{os.environ.get('PATH', '/usr/bin:/bin')}",
        }

        # Existing user Hyprland config.
        hypr = self.home / ".config/hypr"
        hypr.mkdir(parents=True)
        self.hyprland_lua = hypr / "hyprland.lua"
        self.hyprland_lua.write_text("-- User config\nrequire(\"hypr.monitors\")\n", encoding="utf-8")

        # Existing JSONC menu config with comments, trailing commas, missing comma, unrelated key, and existing theme override.
        ext = self.home / ".config/omarchy/extensions"
        ext.mkdir(parents=True)
        self.menu_file = ext / "omarchy-menu.jsonc"
        self.menu_file.write_text(
            """{
  // Existing user override
  "custom.entry": {"icon": "★", "label": "Custom", "action": "echo custom"}
  // Missing comma above (real-world extension splice)
  "appearance.theme": {"icon": "x", "label": "Old Theme", "action": "old-theme-cmd"},
}
""",
            encoding="utf-8",
        )

        # Fake hex binary recording state transitions.
        self.hex_state = self.home / "hex_indicator_pos"
        self.hex_state.write_text("top\n", encoding="utf-8")
        hex_bin = self.fake_bin / "hex"
        hex_bin.write_text(
            f"""#!/usr/bin/env python3
import sys
from pathlib import Path
state = Path({str(self.hex_state)!r})
if sys.argv[1:3] == ["settings", "get"] and sys.argv[3] == "indicator_position":
    print(state.read_text().strip())
elif sys.argv[1:3] == ["settings", "set"] and sys.argv[3] == "indicator_position":
    state.write_text(sys.argv[4] + "\\n")
else:
    raise SystemExit(2)
""",
            encoding="utf-8",
        )
        hex_bin.chmod(0o755)

    def run_setup(self, *args: str) -> subprocess.CompletedProcess[str]:
        return subprocess.run(
            ["python3", str(SETUP), *args],
            env=self.env,
            capture_output=True,
            text=True,
            check=True,
            timeout=10,
        )

    def test_dry_run_and_apply_status_restore(self):
        # 1. Dry-run makes zero mutations.
        dry = self.run_setup("--hyprland", "--themes-binds", "--menu", "--dictation-osd", "--dry-run")
        self.assertIn("[dry-run]", dry.stdout)
        state_file = self.home / ".local/state/omarchy/island/setup-install.json"
        self.assertFalse(state_file.exists())
        self.assertFalse((self.home / ".config/hypr/omarchy-island.lua").exists())
        self.assertEqual(self.hex_state.read_text().strip(), "top")

        # 2. Apply integrations.
        self.run_setup("--hyprland", "--themes-binds", "--menu", "--dictation-osd")
        # Idempotent second apply preserves original backup/originals.
        self.run_setup("--hyprland", "--themes-binds", "--menu", "--dictation-osd")

        # Check permissions on state dir and state file.
        self.assertEqual(stat.S_IMODE(state_file.parent.stat().st_mode), 0o700)
        self.assertEqual(stat.S_IMODE(state_file.stat().st_mode), 0o600)

        # Check Hyprland files.
        island_lua = self.home / ".config/hypr/omarchy-island.lua"
        self.assertTrue(island_lua.is_file())
        island_text = island_lua.read_text(encoding="utf-8")
        self.assertIn("omarchy-island-popup", island_text)
        self.assertIn("omarchy-island-settings", island_text)
        self.assertIn("omarchy-shell island themes", island_text)
        self.assertIn("omarchy-shell island wallpapers", island_text)
        hypr_text = self.hyprland_lua.read_text(encoding="utf-8")
        self.assertIn('require("hypr.monitors")', hypr_text)
        self.assertEqual(hypr_text.count("-- >>> omarchy-island managed block >>>"), 1)

        # Check menu merge.
        menu_data = json.loads(self.menu_file.read_text(encoding="utf-8"))
        self.assertEqual(menu_data["custom.entry"]["action"], "echo custom")
        self.assertEqual(menu_data["appearance.theme"]["action"], "omarchy-shell island themes")
        self.assertEqual(menu_data["appearance.background"]["action"], "omarchy-shell island wallpapers")

        # Check dictation OSD disabled.
        self.assertEqual(self.hex_state.read_text().strip(), "hidden")

        # Check --status.
        shell_json = self.home / ".config/omarchy/shell.json"
        shell_json.write_text(json.dumps({"version": 1, "bar": {"id": "gshulga.island-bar"}}), encoding="utf-8")
        status = json.loads(self.run_setup("--status").stdout)
        self.assertTrue(status["hyprland"])
        self.assertTrue(status["themes_binds"])
        self.assertTrue(status["menu"])
        self.assertTrue(status["panel"])
        self.assertTrue(status["dictation_osd"]["hex"]["disabled_by_setup"])

        # 3. Restore cleanly.
        self.run_setup("--restore")
        self.assertFalse(island_lua.exists())
        restored_hypr = self.hyprland_lua.read_text(encoding="utf-8")
        self.assertIn('require("hypr.monitors")', restored_hypr)
        self.assertNotIn("omarchy-island managed block", restored_hypr)

        restored_menu = json.loads(self.menu_file.read_text(encoding="utf-8"))
        self.assertEqual(restored_menu["custom.entry"]["action"], "echo custom")
        self.assertEqual(restored_menu["appearance.theme"]["action"], "old-theme-cmd")
        self.assertNotIn("appearance.background", restored_menu)

        self.assertEqual(self.hex_state.read_text().strip(), "top")

        status_after = json.loads(self.run_setup("--status").stdout)
        self.assertFalse(status_after["hyprland"])
        self.assertFalse(status_after["themes_binds"])
        self.assertFalse(status_after["menu"])
        self.assertFalse(status_after["dictation_osd"]["hex"]["disabled_by_setup"])


if __name__ == "__main__":
    unittest.main()
