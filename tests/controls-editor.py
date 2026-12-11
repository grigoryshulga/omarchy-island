#!/usr/bin/env python3
"""Verify free-grid controls editing, non-overlapping rename popover, and hover interactivity."""
from qml_result import assert_qml_pass
from session import ensure
ensure()
import json, os, stat, subprocess, tempfile
from pathlib import Path

project = Path(__file__).resolve().parents[1]
with tempfile.TemporaryDirectory(prefix='island-controls-editor-') as temporary:
    root = Path(temporary)
    for name in ['Commons', 'Ui']:
        (root / name).symlink_to(Path('/usr/share/omarchy/shell') / name)
    (root / 'Island').symlink_to(project / 'plugin')
    (root / 'shell.qml').write_text((project / 'tests/ControlsEditor.qml').read_text())
    home = root / 'home'
    (home / '.config/omarchy').mkdir(parents=True)
    (home / '.config/omarchy/language').write_text('en')
    env = dict(
        os.environ,
        HOME=str(home),
        QT_QPA_PLATFORM='offscreen',
        QT_QUICK_BACKEND='software',
        XDG_CACHE_HOME=str(root / 'cache'),
    )
    env.setdefault('XDG_RUNTIME_DIR', f'/run/user/{os.getuid()}')
    result = subprocess.run(['qs', '-p', str(root), '--no-color'], env=env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, timeout=20)
    print(result.stdout)
    assert_qml_pass(result, 'CONTROLS_EDITOR_PASS')
    state = home / '.local/state/omarchy/island/controls.json'
    data = json.loads(state.read_text())
    assert data['layout']['positions']['audio'] == {'column': 2, 'row': 5}
    assert stat.S_IMODE(state.stat().st_mode) == 0o600
    assert stat.S_IMODE(state.parent.stat().st_mode) == 0o700
    restored = subprocess.run(['qs', '-p', str(root), '--no-color'], env=dict(env, ISLAND_TEST_RESTORE='1'), stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, timeout=15)
    print(restored.stdout)
    assert_qml_pass(restored, 'CONTROLS_EDITOR_PASS')
