#!/usr/bin/env python3
"""Exercise the theme catalogue and gallery without changing the desktop theme."""
from qml_result import assert_qml_pass
from session import ensure
ensure()
import base64
import json
import os
from pathlib import Path
import subprocess
import tempfile

project = Path(__file__).resolve().parents[1]
with tempfile.TemporaryDirectory(prefix="island-themes-") as temporary:
    root = Path(temporary)
    for name in ("Commons", "Ui"):
        (root / name).symlink_to(Path("/usr/share/omarchy/shell") / name)
    (root / "Island").symlink_to(project / "plugin")
    (root / "shell.qml").write_text((project / "tests/ThemePicker.qml").read_text())
    env = dict(os.environ, PATH=str(root) + ":" + os.environ["PATH"], OMARCHY_PATH=str(root))
    cli = root / "omarchy-theme-list"
    cli.write_text("""#!/bin/sh
[ "$1" = "--folders" ] || exit 2
printf '%s\n' 'catppuccin' 'gruvbox-sample' 'nord' 'Tokyo Night' '../bad'
""")
    cli.chmod(0o755)
    for slug in ("catppuccin", "gruvbox-sample", "nord", "tokyo-night"):
        (root / "themes" / slug).mkdir(parents=True)
    state = Path.home() / ".local/state/omarchy"
    (state / "current").mkdir(parents=True)
    (state / "theme-backgrounds").mkdir()
    active = state / "current/theme.name"
    active.write_text("nord\n")
    (state / "theme-backgrounds/gruvbox-sample").write_text("/gone.png\n")
    target = root / "themes/tokyo-night"
    (target / "colors.toml").write_text('background = "#1a1b26"\nforeground = "#c0caf5"\naccent = "#7aa2f7"\n')
    (target / "backgrounds").mkdir()
    wallpaper = target / "backgrounds/wallpaper.png"
    wallpaper.write_bytes(base64.b64decode(
        "iVBORw0KGgoAAAANSUhEUgAAAAoAAAAFCAIAAADzBuo/AAAAFUlEQVQI12OsWvSdATdgYsALaCoNAECPAh14ARWEAAAAAElFTkSuQmCC"
    ))

    def catalog():
        output = subprocess.check_output(["python3", str(project / "plugin/bin/theme-catalog")], env=env)
        return json.loads(output)

    first = catalog()
    assert [row["id"] for row in first] == ["nord", "gruvbox-sample", "catppuccin", "tokyo-night"]
    assert first[-1]["wallpaper"] == str(wallpaper)
    assert first[-1]["palette"] == ["#1a1b26", "#c0caf5", "#7aa2f7"]
    assert first[1]["wallpaper"] == ""
    staged = state / "current/theme/backgrounds/wallpaper.png"
    staged.parent.mkdir(parents=True)
    staged.write_bytes(wallpaper.read_bytes())
    remembered = state / "theme-backgrounds/tokyo-night"
    remembered.write_text(str(staged))
    os.utime(remembered, ns=(1, 1))
    assert next(row for row in catalog() if row["id"] == "tokyo-night")["wallpaper"] == str(wallpaper)
    active.write_text("catppuccin\n")
    os.utime(state / "theme-backgrounds/gruvbox-sample", ns=(1, 1))
    assert [row["id"] for row in catalog()] == ["catppuccin", "nord", "gruvbox-sample", "tokyo-night"]
    active.write_text("nord\n")
    # Keep Gruvbox the second item for the keyboard and swipe scenario.
    stamp = active.stat().st_mtime_ns + 1_000_000_000
    os.utime(state / "theme-backgrounds/gruvbox-sample", ns=(stamp, stamp))

    result = subprocess.run(["qs", "-p", str(root), "--no-color"], env=env,
                            capture_output=True, text=True, timeout=12)
    print(result.stdout, result.stderr)
    assert_qml_pass(result, "THEME_PICKER_PASS")
