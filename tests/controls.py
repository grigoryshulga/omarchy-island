#!/usr/bin/env python3
"""Exercise inline native panels without changing radios, devices or connections."""
from qml_result import assert_qml_pass
from session import ensure
ensure()
import os,subprocess,tempfile,json,stat
from pathlib import Path
project=Path(__file__).resolve().parents[1]
with tempfile.TemporaryDirectory(prefix='island-controls-') as temporary:
    root=Path(temporary)
    for name in ['Commons','Ui']:(root/name).symlink_to(Path('/usr/share/omarchy/shell')/name)
    (root/'Island').symlink_to(project/'plugin')
    helpers=root/'bin'
    helpers.mkdir()
    (helpers/'omarchy-audio-output-sink').write_text('#!/bin/sh\nprintf "test-output\\n"\n')
    (helpers/'tailscale').write_text("#!/usr/bin/env python3\nimport json,os,sys\nfrom pathlib import Path\nstate=Path(os.environ['ISLAND_TEST_TAILSCALE_STATE'])\nif sys.argv[1]=='status':\n    print(json.dumps({'BackendState':state.read_text() if state.exists() else 'Running'}))\nelse:\n    state.write_text('Stopped' if sys.argv[1]=='down' else 'Running')\n")
    for helper in helpers.iterdir():helper.chmod(0o755)
    system=root/'system'
    (system/'bin').mkdir(parents=True)
    (system/'shell').symlink_to('/usr/share/omarchy/shell')
    external=root/'external';external.mkdir()
    (external/'Panel.qml').write_text("""import QtQuick
import QtQuick.Controls as Controls
import qs.Commons as Theme
import qs.Ui as Native
Native.Panel {
  id:root
  moduleName:"fixture.control"
  Native.BarIconButton {id:icon; bar:root.bar; text:"VPN"}
  Native.KeyboardPanel {
    id:panel
    anchorItem:icon
    bar:root.bar
    open:root.opened
    focusTarget:keys
    contentHeight:fittedContentHeight(layout.implicitHeight)
    Native.PanelKeyCatcher {
      id:keys
      anchors.fill:parent
      onActivateRequested:action.clicked()
      onCloseRequested:root.close()
      Column {
        id:layout
        Native.Button {
          id:action
          objectName:"fixtureAction"
          fontSize:Theme.Style.font.body
          text:"Refresh"
          onClicked:foreign.highlighted=true
        }
        Item {width:1; height:foreign.highlighted ? 1000 : 0}
        Controls.Button {id:foreign; objectName:"fixtureForeignButton"; text:"Region"}
      }
    }
  }
}
""")
    (external/'Bad.qml').write_text('import QtQuick\nItem {}')
    catalog=[{'id':'fixture.control','name':'Fixture','sourceDir':str(external),'entryPoints':{'barWidget':'Panel.qml'},'barWidget':{'defaults':{'exampleValue':7}}},
             {'id':'fixture.unsupported','sourceDir':str(external),'entryPoints':{'panel':'Bad.qml'}}]
    helper=system/'bin/omarchy-plugin-catalog'
    helper.write_text('#!/usr/bin/env python3\nprint('+repr(json.dumps(catalog))+')\n')
    helper.chmod(0o755)
    (root/'shell.qml').write_text((project/'tests/Controls.qml').read_text())
    env=dict(os.environ,QT_QPA_PLATFORM='offscreen',QT_QUICK_BACKEND='software',XDG_CACHE_HOME=str(root/'cache'))
    env.update(OMARCHY_PATH=str(system),PATH=str(helpers)+os.pathsep+env['PATH'],ISLAND_TEST_TAILSCALE_STATE=str(root/'tailscale-state'))
    env.setdefault('XDG_RUNTIME_DIR',f'/run/user/{os.getuid()}')
    # Verify opt-in built-in quick actions, whitelist expansion, and overlay signals.
    actions_qml = root / 'quick_actions.qml'
    actions_qml.write_text('''import QtQuick
import QtTest
import Quickshell
import qs.Commons as Commons
import "Island" as Island
ShellRoot {
  id: scene
  property var commands: []
  property int dismissed: 0
  property var overlays: []
  QtObject { id: service; property var indicators: ({}); property bool doNotDisturb: false }
  Island.ControlsState { id: state; allowed: true }
  Commons.Translations { id: translations; directory: Qt.resolvedUrl("Island/i18n") }
  FloatingWindow {
    visible: true; implicitWidth: 480; implicitHeight: 520
    Island.ControlsView {
      id: view
      anchors.fill: parent
      service: service
      strings: translations
      controlState: state
      active: true
      execute: function(argv) { scene.commands = scene.commands.concat([argv]) }
      onDismissRequested: scene.dismissed++
      onOverlayRequested: function(name) { scene.overlays = scene.overlays.concat([name]) }
    }
  }
  TestCase {
    id: test; when: false
    function check(ok, msg) { if (!ok) { console.log("QUICK_ACTIONS_FAIL:", msg); Qt.quit(); throw new Error(msg) } }
    function run() {
      tryVerify(function() { return state.layoutState.ready }, 3000)
      var addable = view.addableControls("")
      var expected = ["clipboard","emojis","screenshot","ocr","colorPicker","themes","wallpapers","speedtest","diskSpeedtest","wifiQr","omarchyMenu"]
      for (var i = 0; i < expected.length; i++) {
        var k = expected[i]
        check(addable.some(function(r) { return r.key === k }), "Missing addable quick action: " + k)
        check(view.controlTitle(k) !== "", "Empty title for " + k)
      }
      view.addControl("clipboard")
      check(view.controlLayout.main.indexOf("clipboard") >= 0, "addControl did not add clipboard")
      check(view.controlIcon("clipboard") !== "󰒓", "clipboard missing built-in icon")
      view.openSection("clipboard")
      view.openSection("emojis")
      view.openSection("screenshot")
      view.openSection("ocr")
      view.openSection("colorPicker")
      view.openSection("speedtest")
      view.openSection("diskSpeedtest")
      view.openSection("wifiQr")
      view.openSection("omarchyMenu")
      view.openSection("themes")
      view.openSection("wallpapers")
      check(scene.dismissed === 11, "Quick actions did not dismiss popup before executing: " + scene.dismissed)
      check(scene.overlays.join(",") === "themes,wallpapers", "overlayRequested mismatch: " + scene.overlays.join(","))
      check(scene.commands[0].join(" ") === "omarchy-shell shell summon omarchy.clipboard", "clipboard cmd: " + scene.commands[0])
      check(scene.commands[1].join(" ") === "omarchy-shell shell summon omarchy.emojis", "emojis cmd")
      check(scene.commands[2].join(" ") === "omarchy-capture-screenshot", "screenshot cmd")
      check(scene.commands[3].join(" ") === "omarchy-capture-text", "ocr cmd")
      check(scene.commands[4].join(" ") === "hyprpicker -a", "colorPicker cmd")
      check(scene.commands[5].join(" ") === "omarchy-shell shell summon omarchy.speedtest", "speedtest cmd")
      check(scene.commands[6].join(" ") === "omarchy-shell shell summon omarchy.disk-speedtest", "diskSpeedtest cmd")
      check(scene.commands[7].join(" ") === "omarchy-shell shell summon omarchy.wifiqr", "wifiQr cmd")
      check(scene.commands[8].join(" ") === "omarchy-shell shell summon omarchy.menu", "omarchyMenu cmd")
      check(scene.commands[9].join(" ") === "omarchy-shell island themes", "themes fallback cmd")
      check(scene.commands[10].join(" ") === "omarchy-shell island wallpapers", "wallpapers fallback cmd")
      view.handlesOverlays = true
      var countBefore = scene.commands.length
      view.openSection("themes")
      check(scene.commands.length === countBefore && scene.overlays.length === 3, "handlesOverlays still ran fallback command")
      console.log("QUICK_ACTIONS_PASS"); Qt.quit()
    }
  }
  Timer { interval: 150; running: true; onTriggered: test.run() }
}
''')
    qa_home = root / 'home-quick-actions'
    (qa_home / '.config/omarchy').mkdir(parents=True)
    (qa_home / '.config/omarchy/language').write_text('en')
    qa_result = subprocess.run(['qs', '-p', str(actions_qml), '--no-color'],
                               env=dict(env, HOME=str(qa_home)),
                               stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, timeout=15)
    print(qa_result.stdout)
    assert_qml_pass(qa_result, 'QUICK_ACTIONS_PASS')

    for language, missing in [("en", False), ("ru", False), ("en", True)]:
        home=root / ("home-"+language+str(missing))
        (home / '.config/omarchy').mkdir(parents=True)
        (home / '.config/omarchy/language').write_text(language)
        run_env = dict(env, HOME=str(home))
        if missing:
            run_env.update(OMARCHY_PATH=str(root/'missing-system'), ISLAND_TEST_MISSING_SYSTEM='1')
        try:result=subprocess.run(['qs','-p',str(root),'--no-color'],env=run_env,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,text=True,timeout=30)
        except subprocess.TimeoutExpired as error:
            print((error.stdout or b" ").decode());raise
        print(result.stdout)
        if not missing:
            state=home/'.local/state/omarchy/island/controls.json'
            data=json.loads(state.read_text())
            assert data['layout']['main'][0]=='network' and 'microphone' in data['layout']['hidden']
            assert stat.S_IMODE(state.stat().st_mode)==0o600
            assert stat.S_IMODE(state.parent.stat().st_mode)==0o700
            restored=subprocess.run(['qs','-p',str(root),'--no-color'],env=dict(run_env,ISLAND_TEST_RESTORE='1'),stdout=subprocess.PIPE,stderr=subprocess.STDOUT,text=True,timeout=10)
            assert_qml_pass(restored, 'CONTROLS_PASS')
        assert_qml_pass(result, 'CONTROLS_PASS')
