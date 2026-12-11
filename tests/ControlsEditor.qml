import QtQuick
import QtTest
import Quickshell
import qs.Commons as Commons
import "Island" as Island

ShellRoot {
  id: scene
  property var commands: []
  QtObject {
    id: states
    property bool recording: false
    property bool remoteActive: false
    property bool microphoneMuted: false
    property var microphone: ({})
    property bool nightLight: false
    property bool stayAwake: false
  }
  QtObject {
    id: tileState
    property var layoutState: actions.layoutState
    property bool on: true
    property bool known: true
    property var toggled: []
    property var panelCommand: []
    function watch(item, visible) {}
    function execute(argv) { scene.commands = scene.commands.concat([argv]) }
    function systemCall(target, method, args) { return { ran: true } }
    function available(key) { return known && ["audio", "bluetooth", "network", "tailscale"].indexOf(key) >= 0 }
    function enabledState(key) { return on }
    function toggle(key) { if (available(key)) { toggled = toggled.concat([key]); on = !on } }
  }
  Island.ControlsState { id: actions }
  QtObject {
    id: service
    property var modules: ({ controls: tileState })
    property var indicators: states
    property bool doNotDisturb: false
    function setDoNotDisturb(value) { doNotDisturb = value }
  }
  QtObject { id: shell; function firstPartyServiceFor(id) { return null } }
  QtObject {
    id: bar
    property var shell: shell
    property string position: "top"
    property bool vertical: false
    property int barSize: 30
    property color background: "#101315"
    property color foreground: "white"
    property color barForeground: "white"
    property color urgent: "red"
    property string fontFamily: "monospace"
    property bool foregroundAnimationEnabled: true
    property bool transparent: false
    function registerClickTarget(t) {}
    function unregisterClickTarget(t) {}
    function showTooltip(t, s) {}
    function hideTooltip(t) {}
    function moduleWidgets(id) { return [] }
    function run(command) { scene.commands = scene.commands.concat([command]) }
  }
  FloatingWindow {
    id: win
    visible: true; implicitWidth: 520; implicitHeight: 620
    Rectangle { anchors.fill: parent; color: Island.Design.opaqueCanvas }
    Island.PopupPages {
      id: overviewPages
      anchors.fill: parent; anchors.margins: 16; visible: false
      expanded: false; hovering: true
      service: service; strings: translations; bar: bar
      onPageRequested: index => selectedPage = index
      onExpandRequested: expanded = true
    }
    Island.ControlsView {
      id: view
      anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top; anchors.bottom: parent.bottom; anchors.margins: 16
      controlState: tileState
      service: service; bar: bar; strings: translations; active: true
    }
  }
  Commons.Translations { id: translations; directory: Qt.resolvedUrl("Island/i18n") }
  TestCase {
    id: test
    when: false
    function check(ok, message) {
      if (!ok) { console.log("CONTROLS_EDITOR_FAIL:", message); Qt.quit(); throw new Error(message) }
    }
    function test_editor() {
      Commons.Style.fontFamily = "monospace"
      Commons.Style.fontOverrides = ({})
      Commons.Style.fontBaseSize = 12
      wait(80)
      tryVerify(function() { return actions.layoutState.ready }, 3000)

      if (Quickshell.env("ISLAND_TEST_RESTORE") === "1") {
        check(view.controlLayout.positions.audio && view.controlLayout.positions.audio.column === 2 && view.controlLayout.positions.audio.row === 5, "free-grid position did not survive restart")
        check(view.controlLayout.labels.audio && view.controlLayout.labels.audio.title === "Speakers" && view.controlLayout.labels.audio.icon === "♪", "label did not survive restart")
        console.log("CONTROLS_EDITOR_PASS"); Qt.quit(); return
      }

      var beforeEditWidth = findChild(view, "controlOpen-audio").width
      var beforeEditHeight = view.implicitHeight
      view.configure(); wait(60)
      check(findChild(view, "controlOpen-audio").width === beforeEditWidth && view.implicitHeight === beforeEditHeight, "entering edit mode changed grid geometry")

      // 1. Free-grid drag into an empty cell (row 5, col 2) preserves empty space at (0,0).
      var grip = findChild(view, "controlDrag-audio")
      var remoteTile = findChild(view, "controlRemote")
      var emptyRight = remoteTile.mapToItem(grip, remoteTile.width + remoteTile.width / 2, remoteTile.height / 2)
      mousePress(grip, grip.width / 2, grip.height / 2)
      mouseMove(grip, emptyRight.x, emptyRight.y, 80)
      mouseRelease(grip, emptyRight.x, emptyRight.y); wait(40)
      check(view.controlLayout.positions.audio.column === 2 && view.controlLayout.positions.audio.row === 5, "drag did not place tile into empty cell")
      check(view.controlLayout.positions.bluetooth.column === 2 && view.controlLayout.positions.bluetooth.row === 0, "dragging to empty cell compacted unrelated tiles")

      // Capture screenshot of free-grid edit mode if requested.
      var shotDir = Quickshell.env("ISLAND_EDITOR_CAPTURE")
      if (shotDir) grabImage(win.contentItem).save(shotDir + "/free-grid.png")

      // 2. Keyboard Ctrl+Arrow moves freely on 2D grid.
      findChild(view, "controlOpen-audio").forceActiveFocus(); wait(10)
      keyClick(Qt.Key_Up, Qt.ControlModifier); wait(20)
      check(view.controlLayout.positions.audio.row === 4, "Ctrl+Up did not move tile freely")
      keyClick(Qt.Key_Down, Qt.ControlModifier); wait(20)
      check(view.controlLayout.positions.audio.row === 5, "Ctrl+Down did not move tile freely")

      // 3. Click-only Column & Row steppers in Position and Size menu.
      findChild(view, "controlMore-bluetooth").clicked(); wait(20)
      findChild(view, "controlArrange").clicked(); wait(20)
      mouseClick(findChild(view, "controlColumnLess")); wait(20)
      check(view.controlLayout.positions.bluetooth.column === 1, "Column stepper did not move tile freely")
      mouseClick(findChild(view, "controlColumnMore")); wait(20)
      check(view.controlLayout.positions.bluetooth.column === 2, "Column stepper More failed")
      view.back(); wait(20)

      // 4. Non-overlapping edit popover with live preview, Escape cancel, Enter save, icon edit.
      var audioGrip = findChild(view, "controlDrag-audio")
      mouseDoubleClickSequence(audioGrip, audioGrip.width / 2, audioGrip.height / 2); wait(30)
      var editPopup = findChild(view, "controlEditPopup")
      var nameField = findChild(editPopup.contentItem, "controlEdit-audio")
      var iconField = findChild(editPopup.contentItem, "controlEditIcon-audio")
      check(editPopup.opened && nameField && nameField.visible && nameField.activeFocus, "edit popover did not open and focus name field")
      var audioTile = findChild(view, "controlOpen-audio")
      var tilePos = audioTile.mapToItem(view, 0, 0)
      var popPos = editPopup.contentItem.mapToItem(view, 0, 0)
      var overlaps = popPos.x < tilePos.x + audioTile.width && popPos.x + editPopup.width > tilePos.x && popPos.y < tilePos.y + audioTile.height && popPos.y + editPopup.height > tilePos.y
      check(!overlaps, "edit popover overlapped the edited tile (tile y=" + tilePos.y + ".." + (tilePos.y + audioTile.height) + ", popup y=" + popPos.y + ".." + (popPos.y + editPopup.height) + ")")
      nameField.text = "Discard"; wait(20)
      check(audioTile.title === "Discard", "live preview did not update tile title")
      if (shotDir) grabImage(win.contentItem).save(shotDir + "/edit-popover.png")
      keyClick(Qt.Key_Escape); wait(20)
      check(view.editing && !editPopup.opened && !view.controlLayout.labels.audio, "Escape did not cancel rename")

      audioTile.forceActiveFocus(); keyClick(Qt.Key_F2); wait(20)
      nameField.text = "Speakers"; keyClick(Qt.Key_Return); wait(20)
      check(findChild(view, "controlOpen-audio").title === "Speakers", "Enter did not save tile title")

      audioGrip = findChild(view, "controlDrag-audio")
      mouseClick(audioGrip, 16, audioGrip.height / 2); wait(20)
      check(editPopup.opened && iconField.visible && iconField.activeFocus, "icon click did not focus icon field")
      iconField.text = "♪"; keyClick(Qt.Key_Return); wait(20)
      check(findChild(view, "controlOpen-audio").glyph === "♪", "icon was not saved")

      // 5. Hover preview interactivity: settings gear visible, favorites & arrow clickable.
      view.visible = false; overviewPages.visible = true; wait(40)
      var gear = findChild(overviewPages, "overviewCustomize")
      check(gear && gear.visible, "Settings gear is not visible during hover preview")
      var hoverDnd = findChild(overviewPages, "controlFavorite-dnd")
      var hoverAll = findChild(overviewPages, "controlAll")
      check(hoverDnd && hoverDnd.enabled && hoverAll && hoverAll.enabled, "Favorites or All button disabled during hover preview")
      if (shotDir) grabImage(win.contentItem).save(shotDir + "/hover-preview.png")
      var prevDnd = service.doNotDisturb
      hoverDnd.clicked(); wait(20)
      check(service.doNotDisturb !== prevDnd, "Clicking favorite quick toggle on hover did not toggle state")
      hoverAll.clicked()
      tryVerify(function() { return overviewPages.expanded && overviewPages.controls }, 2000)

      wait(50)
      console.log("CONTROLS_EDITOR_PASS"); Qt.quit()
    }
  }
  Timer { interval: 200; running: true; onTriggered: test.test_editor() }
}
