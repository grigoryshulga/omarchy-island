#!/usr/bin/env python3
"""Check the system overlay with simulated capabilities and action execution."""
from qml_result import assert_qml_pass
from session import ensure
ensure()
import os
from pathlib import Path
import subprocess
import tempfile

project = Path(__file__).resolve().parents[1]
with tempfile.TemporaryDirectory(prefix='island-system-actions-') as temporary:
    root = Path(temporary)
    for name in ['Commons', 'Ui']:
        (root / name).symlink_to(Path('/usr/share/omarchy/shell') / name)
    (root / 'Island').symlink_to(project / 'plugin')
    (root / 'shell.qml').write_text((project / 'tests/SystemActions.qml').read_text())
    for name, status in {
        'omarchy-sleep-disabled': 1,
        'omarchy-toggle-enabled': 0,
        'omarchy-hibernation-available': 0,
    }.items():
        executable = root / name
        executable.write_text(f'#!/bin/sh\nexit {status}\n')
        executable.chmod(0o755)

    result = subprocess.run(
        ['qs', '-p', str(root), '--no-color'],
        env=dict(os.environ, PATH=str(root) + ':' + os.environ['PATH']),
        capture_output=True, text=True, timeout=10,
    )
    print(result.stdout, result.stderr)
    assert_qml_pass(result, 'SYSTEM_ACTIONS_PASS')
