#!/usr/bin/env python3
"""Exercise battery UI and native command protocol without changing system power."""
from qml_result import assert_qml_pass
from session import ensure
ensure()
import os,subprocess,tempfile,json
from pathlib import Path
project=Path(__file__).resolve().parents[1]
with tempfile.TemporaryDirectory(prefix='island-battery-') as temporary:
    root=Path(temporary)
    for name in ['Commons','Ui']:(root/name).symlink_to(Path('/usr/share/omarchy/shell')/name)
    (root/'Island').symlink_to(project/'plugin')
    (root/'shell.qml').write_text((project/'tests/Battery.qml').read_text())
    helper=root/'power.py'
    helper.write_text('''import sys,json
from pathlib import Path
state=Path(__file__).with_suffix('.json');log=Path(__file__).with_suffix('.log')
if sys.argv[1]=='list':
 active=state.read_text() if state.exists() else 'balanced'
 for name in ['performance','balanced','power-saver']:print(name+'\\t'+str(int(name==active)))
else:
 with log.open('a') as out:out.write(json.dumps(sys.argv[2:])+'\\n')
 if sys.argv[3]=='power-saver':raise SystemExit(1)
 state.write_text(sys.argv[3])
''')
    env=dict(os.environ,QT_QPA_PLATFORM='offscreen',QT_QUICK_BACKEND='software',ISLAND_POWER_HELPER=str(helper))
    env.setdefault('XDG_RUNTIME_DIR',f'/run/user/{os.getuid()}')
    try:r=subprocess.run(['qs','-p',str(root),'--no-color'],env=env,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,text=True,timeout=12)
    except subprocess.TimeoutExpired as error:
        print((error.stdout or b'').decode());raise
    print(r.stdout)
    assert_qml_pass(r, 'BATTERY_PASS')
    assert [json.loads(line) for line in helper.with_suffix('.log').read_text().splitlines()]==[['battery','performance'],['ac','power-saver']]

    limit_qml = root / 'charge_limit.qml'
    limit_qml.write_text('''import QtQuick
import QtTest
import Quickshell
import Quickshell.Services.UPower
import qs.Commons as Commons
import "Island" as Island

ShellRoot {
  id: scene
  property var calls: []
  QtObject {
    id: limitPower
    property bool present: true
    property real fraction: 0.72
    property string icon: "󰂀"
    property bool onBattery: false
    property var device: ({isPresent: true, percentage: 0.72, state: UPowerDeviceState.PendingCharge})
    property var states: ({Charging: UPowerDeviceState.Charging, Discharging: UPowerDeviceState.Discharging, FullyCharged: UPowerDeviceState.FullyCharged, PendingCharge: UPowerDeviceState.PendingCharge})
    property real secondsRemaining: 0
    property var profiles: []
    property string activeProfile: ""
    property bool busy: false
    property string error: ""
    property bool chargeLimitSupported: false
    property bool chargeLimitEnabled: false
    property bool topUpOnce: false
    property string chargeLimitLabel: "Charge to only 80%"
    signal profileApplied(bool success)
    function refresh() {}
    function toggleChargeLimit() { scene.calls = scene.calls.concat(["limit"]); chargeLimitEnabled = !chargeLimitEnabled }
    function toggleTopUpOnce() { scene.calls = scene.calls.concat(["topup"]); topUpOnce = !topUpOnce }
  }
  Commons.Translations { id: translations; directory: Qt.resolvedUrl("Island/i18n") }
  FloatingWindow {
    visible: true; implicitWidth: 420; implicitHeight: 240
    Island.BatteryOverview {
      id: row
      anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top; anchors.margins: 16
      strings: translations; active: true; power: limitPower
    }
  }
  TestCase {
    id: test; when: false
    function check(ok, msg) { if (!ok) { console.log("BATTERY_LIMIT_FAIL:", msg); Qt.quit(); throw new Error(msg) } }
    function run() {
      wait(80)
      var limitRow = findChild(row, "batteryChargeLimitRow")
      var limitBtn = findChild(row, "batteryChargeLimitButton")
      var topUpBtn = findChild(row, "batteryTopUpButton")
      var errTxt = findChild(row, "batteryChargeLimitError")
      check(!limitRow.visible, "Charge limit row shown when unsupported")
      limitPower.chargeLimitSupported = true; wait(20)
      check(limitRow.visible && limitBtn.visible, "Charge limit row hidden when supported")
      check(limitBtn.activeFocusOnTab && limitBtn.Accessible.name === "Charge to only 80%", "Charge limit button missing accessibility or focus")
      check(!topUpBtn.visible, "Top-up button shown while charge limit is off")
      limitBtn.forceActiveFocus(); keyClick(Qt.Key_Return); wait(20)
      check(limitPower.chargeLimitEnabled && topUpBtn.visible && scene.calls[0] === "limit", "Charge limit toggle failed")
      topUpBtn.forceActiveFocus(); keyClick(Qt.Key_Space); wait(20)
      check(limitPower.topUpOnce && topUpBtn.selected && scene.calls[1] === "topup", "Top-up once toggle failed")
      row.minimal = true; wait(20)
      check(!limitRow.visible, "Charge limit row shown in minimal mode")
      row.minimal = false; limitPower.error = "chargeLimit"; wait(20)
      check(errTxt.visible && errTxt.text !== "", "Charge limit error not shown")
      console.log("BATTERY_LIMIT_PASS"); Qt.quit()
    }
  }
  Timer { interval: 150; running: true; onTriggered: test.run() }
}
''')
    lr = subprocess.run(['qs', '-p', str(limit_qml), '--no-color'], env=env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, timeout=12)
    print(lr.stdout)
    assert_qml_pass(lr, 'BATTERY_LIMIT_PASS')
