import QtQuick
import QtTest
import Quickshell
import qs.Commons as Commons
import "Island" as Island

ShellRoot {
  Commons.Translations { id: translations; directory: Qt.resolvedUrl("Island/i18n") }

  FloatingWindow {
    visible: true
    implicitWidth: 460
    implicitHeight: 490

    Island.OverlayHost {
      id: host
      width: test.compact ? 240 : parent.width
      height: test.compact ? 190 : parent.height
      strings: translations
      execute: argv => test.commands.push(argv)
      activeOverlay: test.open ? "system" : ""
      interactive: test.open
      presenting: true
      onBackRequested: { test.backCount++; test.open = false }
      onCloseRequested: test.open = false
    }
  }

  TestCase {
    id: test
    when: false
    property bool open: false
    property bool compact: false
    property var commands: []
    property int backCount: 0

    function test_system() {
      open = true
      const lock = () => findChild(host, "systemAction-lock")
      tryVerify(() => lock() && lock().activeFocus, 1000)
      tryVerify(() => findChild(host, "systemAction-hibernate"), 1000)
      verify(!findChild(host, "systemAction-suspend"))
      verify(lock().iconText.length > 0)

      const screensaver = findChild(host, "systemAction-screensaver")
      const scene = findChild(host, "systemBrailleScene")
      keyClick(Qt.Key_Right)
      verify(screensaver.activeFocus)
      tryCompare(scene, "renderedScene", 1, 500)
      keyClick(Qt.Key_Tab)
      verify(findChild(host, "systemAction-hibernate").activeFocus)

      keyClick(Qt.Key_7)
      const cancel = findChild(host, "systemConfirmCancel")
      const confirm = findChild(host, "systemConfirmExecute")
      tryCompare(cancel, "activeFocus", true, 500)
      compare(commands.length, 0)
      keyClick(Qt.Key_Escape)
      tryCompare(findChild(host, "systemAction-shutdown"), "activeFocus", true, 500)
      compare(commands.length, 0)

      keyClick(Qt.Key_Return)
      tryCompare(cancel, "activeFocus", true, 500)
      keyClick(Qt.Key_Return)
      tryCompare(findChild(host, "systemAction-shutdown"), "activeFocus", true, 500)
      compare(commands.length, 0)

      Island.Preferences.values = {animationsEnabled: false}
      tryCompare(scene, "motionRunning", false, 500)
      compare(scene.morph, 1)
      keyClick(Qt.Key_6)
      verify(cancel.activeFocus)
      keyClick(Qt.Key_Tab)
      verify(confirm.activeFocus)
      keyClick(Qt.Key_Space)
      compare(commands, [["omarchy-system", "reboot"]])
      verify(!open)

      compact = true
      open = true
      tryVerify(() => lock() && lock().activeFocus, 1000)
      keyClick(Qt.Key_Down)
      verify(findChild(host, "systemAction-screensaver").activeFocus)
      keyClick(Qt.Key_Down)
      keyClick(Qt.Key_Down)
      keyClick(Qt.Key_Down)
      keyClick(Qt.Key_Down)
      verify(findChild(host, "systemAction-shutdown").activeFocus)
      const button = findChild(host, "systemAction-shutdown")
      verify(button.mapToItem(host, 0, button.height).y <= host.height)
      keyClick(Qt.Key_Escape)
      compare(backCount, 1)
      verify(!open)
      compare(commands.length, 1)
    }
  }

  Timer {
    running: true
    interval: 120
    onTriggered: {
      try {
        test.test_system()
        console.log("SYSTEM_ACTIONS_PASS")
      } catch (error) {
        console.log("SYSTEM_ACTIONS_FAIL", error, error.stack)
      }
      Qt.quit()
    }
  }
}
