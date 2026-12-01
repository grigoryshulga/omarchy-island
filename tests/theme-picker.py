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
for theme in "$HOME"/.config/omarchy/themes/*; do
    [ ! -d "$theme" ] || basename "$theme"
done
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

    fake_git = root / "git"
    fake_git.write_text("""#!/usr/bin/env python3
import os
from pathlib import Path
import sys
import time

args = sys.argv[1:]
assert os.environ['GIT_TERMINAL_PROMPT'] == '0'
assert os.environ['GIT_CONFIG_GLOBAL'] == '/dev/null'
assert 'protocol.https.allow=always' in args and 'protocol.allow=never' in args
assert 'core.hooksPath=/dev/null' in args and 'http.followRedirects=false' in args
assert args[-3] == '--'
url, target = args[-2], Path(args[-1])
assert target.name == 'checkout' and target.parent.name.startswith('.island-install-')
marker = Path(os.environ['TMPDIR']) / 'tried-download'
if url.endswith('/try-again') and not marker.exists():
    marker.touch()
    sys.exit(1)
time.sleep(0.85)
(target / '.git').mkdir(parents=True)
if url.endswith('/not-a-theme'):
    sys.exit(0)
(target / 'colors.toml').write_text('background = "#141519"\\n')
if url.endswith('/external-link'):
    (target / 'preview.png').symlink_to('/dev/zero')
""")
    fake_git.chmod(0o755)
    user_themes = Path.home() / ".config/omarchy/themes"
    remove = root / "omarchy-theme-remove"
    remove.write_text("""#!/usr/bin/env python3
from pathlib import Path
import shutil
import sys
assert sys.argv[1:] == ["new-wave"]
shutil.rmtree(Path.home() / ".config/omarchy/themes/new-wave")
""")
    remove.chmod(0o755)

    backgrounds = staged.parent
    current_wallpaper = backgrounds / "Aurora Sky.png"
    current_wallpaper.write_bytes(wallpaper.read_bytes())
    (state / "current/background").symlink_to(current_wallpaper)
    video = backgrounds / "City Loop.mp4"
    video.touch()
    thumbnail = root / "video-preview.png"
    thumbnail.write_bytes(wallpaper.read_bytes())
    user_backgrounds = Path.home() / ".config/omarchy/backgrounds/nord"
    user_backgrounds.mkdir(parents=True)
    user_wallpaper = user_backgrounds / "Dunes.png"
    user_wallpaper.write_bytes(wallpaper.read_bytes())
    (user_backgrounds / "duplicate.png").symlink_to(current_wallpaper)
    media = root / "omarchy-menu-images"
    media.write_text(f"""#!/usr/bin/env python3
import sys
assert sys.argv[1:] == {["--lazy-thumbnails", "--print-rows", str(backgrounds), str(user_backgrounds)]!r}
for source, thumbnail in {[(str(video), str(thumbnail)), (str(current_wallpaper), str(current_wallpaper)), (str(user_wallpaper), str(user_wallpaper)), (str(user_backgrounds / "duplicate.png"), str(current_wallpaper))]!r}:
    print(source + '\\t' + thumbnail)
""")
    media.chmod(0o755)

    result = subprocess.run(["qs", "-p", str(root), "--no-color"], env=env,
                            capture_output=True, text=True, timeout=20)
    print(result.stdout, result.stderr)
    assert_qml_pass(result, "THEME_PICKER_PASS")
    assert sorted(path.name for path in user_themes.iterdir()) == ["try-again"]
    assert (user_themes / "try-again/.git").is_dir()
    assert (user_themes / "try-again/colors.toml").read_text() == 'background = "#141519"\n'
    assert active.read_text() == "nord\n"
    assert (state / "current/background").resolve() == current_wallpaper
    manage = ["python3", str(project / "plugin/bin/theme-manage"), "remove"]
    linked = user_themes / "linked"
    linked.symlink_to(target, target_is_directory=True)
    worktree = user_themes / "worktree"
    worktree.mkdir()
    (worktree / ".git").write_text("gitdir: /tmp/fake\n")
    for blocked in ("nord", "linked", "worktree", ".."):
        result = subprocess.run([*manage, blocked], env=env, check=False)
        assert result.returncode == 6, blocked
