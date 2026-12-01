import QtQuick
import QtTest
import Quickshell
import qs.Commons as Commons
import "Island" as Island

ShellRoot {
  Commons.Translations { id: translations; directory: Qt.resolvedUrl("Island/i18n") }
  FloatingWindow {
    visible: true
    implicitWidth: 500
    implicitHeight: 370

    Island.OverlayHost {
      id: host
      anchors.fill: parent
      strings: translations
      activeOverlay: test.open ? "themes" : ""
      interactive: test.open
      execute: argv => test.commands.push(argv)
      onBackRequested: test.open = false
      onCloseRequested: test.open = false
    }
  }

  TestCase {
    id: test
    when: false
    property bool open: false
    property var commands: []

    function checkCenter(gallery) {
      const current = gallery.currentItem
      tryVerify(function() {
        return current && Math.abs(current.mapToItem(gallery, current.width / 2, 0).x - gallery.width / 2) < 1
      }, 1000)
    }
    function typeText(text) {
      for (let character of text) keyClick(character === " " ? Qt.Key_Space : character.toUpperCase().charCodeAt(0))
    }

    function test_themes() {
      open = true
      const search = findChild(host, "themeSearch")
      const gallery = findChild(host, "themeGallery")
      const apply = findChild(host, "themeApply")
      tryCompare(search, "activeFocus", true, 500)
      tryCompare(gallery, "count", 4, 1000)
      compare(gallery.currentItem.theme.id, "nord")
      checkCenter(gallery)
      keyClick(Qt.Key_Down)
      compare(gallery.currentItem.theme.id, "gruvbox-sample")
      checkCenter(gallery)
      compare(commands.length, 0)

      gallery.forceActiveFocus()
      keyClick(Qt.Key_Right)
      compare(gallery.currentItem.theme.id, "catppuccin")
      checkCenter(gallery)
      keyClick(Qt.Key_End)
      compare(gallery.currentItem.theme.id, "tokyo-night")
      keyClick(Qt.Key_Home)
      compare(gallery.currentItem.theme.id, "nord")
      checkCenter(gallery)
      mouseDrag(gallery, gallery.width / 2, gallery.height / 2, -gallery.width / 2, 0)
      tryCompare(gallery, "currentIndex", 1, 1000)
      checkCenter(gallery)
      compare(commands.length, 0)
      Island.Preferences.values = {animationsEnabled: false}
      keyClick(Qt.Key_PageDown)
      compare(gallery.currentIndex, 3)
      compare(gallery.currentItem.scale, 1)
      checkCenter(gallery)

      keyClick(Qt.Key_F, Qt.ControlModifier)
      verify(search.activeFocus)
      typeText("night")
      tryCompare(gallery, "count", 1, 500)
      compare(gallery.currentItem.theme.id, "tokyo-night")
      compare(gallery.currentItem.theme.palette[0], "#1a1b26")
      verify(gallery.currentItem.theme.wallpaper.endsWith("wallpaper.png"))
      tryCompare(findChild(gallery.currentItem, "themeWallpaper"), "status", Image.Ready, 500)
      keyClick(Qt.Key_Escape)
      compare(search.text, "")
      compare(gallery.count, 4)
      verify(open)

      typeText("unavailable")
      compare(gallery.count, 0)
      verify(!apply.enabled)
      keyClick(Qt.Key_Return)
      compare(commands.length, 0)
      keyClick(Qt.Key_Escape)
      keyClick(Qt.Key_Escape)
      verify(!open)
      compare(commands.length, 0)

      open = true
      tryVerify(() => findChild(host, "themeSearch")?.activeFocus, 500)
      typeText("Tokyo Night")
      tryVerify(() => findChild(host, "themeGallery")?.count === 1, 1000)
      keyClick(Qt.Key_Return)
      compare(commands, [["omarchy-theme-set", "tokyo-night"]])
      verify(!open)
    }
  }

  Timer {
    running: true
    interval: 120
    onTriggered: {
      try {
        test.test_themes()
        console.log("THEME_PICKER_PASS")
      } catch (error) {
        console.log("THEME_PICKER_FAIL", error, error.stack)
      }
      Qt.quit()
    }
  }
}
