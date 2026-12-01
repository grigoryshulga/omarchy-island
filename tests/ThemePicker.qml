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
      anchors.leftMargin: test.narrow ? parent.width * 0.32 : 0
      anchors.rightMargin: anchors.leftMargin
      strings: translations
      activeOverlay: test.open ? (test.wallpapers ? "wallpapers" : "themes") : ""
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
    property bool wallpapers: false
    property bool narrow: false
    property var commands: []

    function checkCenter(gallery) {
      const current = gallery.currentItem
      tryVerify(function() {
        return current && Math.abs(current.mapToItem(gallery, current.width / 2, 0).x - gallery.width / 2) < 1
      }, 1000)
    }

    function checkDeck(gallery) {
      const front = gallery.currentItem
      tryVerify(() => !!gallery.itemAtIndex(1), 1000)
      const next = gallery.itemAtIndex(1)
      const frontFrame = findChild(front, "galleryPreviewFrame")
      const nextFrame = findChild(next, "galleryPreviewFrame")
      const edge = frontFrame.mapToItem(gallery, frontFrame.width, frontFrame.height / 2)
      const behind = nextFrame.mapToItem(gallery, 0, nextFrame.height / 2)
      fuzzyCompare(frontFrame.mapToItem(gallery, 0, 0).x,
        frontFrame.mapToItem(gallery, 0, frontFrame.height).x, 0.1)
      fuzzyCompare(findChild(front, "galleryPreviewShade").amount, 0, 0.01)
      verify(findChild(next, "galleryPreviewShade").amount > 0.9)
      verify(edge.x > behind.x, "Adjacent preview frames must overlap")
      verify(front.z > next.z, "The centered preview must be in front")
      mouseClick(gallery, (edge.x + behind.x) / 2, edge.y)
      compare(gallery.currentIndex, 0, "A click on the overlap must select the top card")
      mouseClick(gallery, (edge.x + gallery.width) / 2, edge.y)
      compare(gallery.currentIndex, 1, "The exposed part of a neighbor must remain clickable")
      keyClick(Qt.Key_Home)
      tryCompare(gallery, "currentIndex", 0)
      checkCenter(gallery)
    }

    function typeText(text) {
      for (let character of text) keyClick(character === " " ? Qt.Key_Space : character.toUpperCase().charCodeAt(0))
    }

    function item(name) { return findChild(host, name) }

    function paste(text, useInsert) {
      const search = item(wallpapers ? "wallpaperSearch" : "themeSearch")
      search.forceActiveFocus()
      search.text = text
      search.selectAll()
      search.copy()
      search.clear()
      if (useInsert) keyClick(Qt.Key_Insert, Qt.ShiftModifier)
      else keyClick(Qt.Key_V, Qt.ControlModifier)
    }

    function test_themes() {
      open = true
      const search = findChild(host, "themeSearch")
      const gallery = findChild(host, "themeGallery")
      const apply = findChild(host, "themeApply")
      tryCompare(search, "activeFocus", true, 500)
      compare(search.parent, apply.parent)
      verify(Math.abs(search.y + search.height / 2 - apply.y - apply.height / 2) < 1)
      tryCompare(gallery, "count", 4, 1000)
      compare(gallery.currentItem.theme.id, "nord")
      checkCenter(gallery)
      checkDeck(gallery)
      search.forceActiveFocus()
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
      const preview = gallery.currentItem
      const wallpaper = findChild(preview, "themeWallpaper")
      tryCompare(wallpaper, "status", Image.Ready, 500)
      compare(wallpaper.revealed, 1, "Reduce Motion must reveal the entire image when it loads")
      const frame = findChild(preview, "galleryPreviewFrame")
      const palette = findChild(preview, "themePalette")
      const title = findChild(preview, "themePreviewTitle")
      const swatches = palette.children.filter(child => child.objectName === "themeSwatch")
      verify(palette.visible)
      compare(title.text, "Tokyo Night")
      verify(title.visible)
      const titleBottom = title.mapToItem(frame, title.width / 2, title.height).y
      const paletteTop = palette.mapToItem(frame, palette.width / 2, 0).y
      verify(titleBottom > 0 && titleBottom < paletteTop && paletteTop < frame.height)
      compare(swatches.length, preview.theme.palette.length)
      const paletteCenter = palette.mapToItem(preview, palette.width / 2, palette.height / 2)
      const frameBottom = frame.mapToItem(preview, frame.width / 2, frame.height).y
      fuzzyCompare(paletteCenter.x, preview.width / 2, 1)
      verify(paletteCenter.y < frameBottom && frameBottom - paletteCenter.y < palette.height * 2)
      for (let swatch of swatches) {
        compare(swatch.height, swatch.width)
        compare(swatch.radius, swatch.width / 2)
      }
      narrow = true
      tryVerify(() => gallery.width < 200 && title.visible && palette.visible)
      const titleEdges = [title.mapToItem(frame, 0, title.height), title.mapToItem(frame, title.width, title.height)]
      verify(titleEdges.every(point => point.x >= 0 && point.x <= frame.width))
      narrow = false

      Island.Preferences.values = {animationsEnabled: true}
      search.text = "unavailable"
      tryCompare(gallery, "count", 0)
      search.text = "night"
      tryVerify(() => gallery.currentItem?.theme.id === "tokyo-night")
      const reloaded = findChild(gallery.currentItem, "themeWallpaper")
      tryVerify(() => reloaded.status === Image.Ready && reloaded.revealed > 0 && reloaded.revealed < 1)
      tryCompare(reloaded, "revealed", 1)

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

    function test_remove() {
      open = true
      tryVerify(() => item("themeSearch")?.activeFocus && item("themeGallery")?.count === 6, 1500)
      verify(!item("themeRemove").visible, "The active theme must be protected")
      typeText("new wave")
      tryVerify(() => item("themeGallery")?.currentItem?.theme.id === "new-wave", 500)
      verify(item("themeRemove").enabled)
      keyClick(Qt.Key_Escape)
      compare(item("themeGallery").currentItem.theme.id, "new-wave")
      keyClick(Qt.Key_Delete, Qt.AltModifier)
      tryCompare(item("themeRemoveConfirmCancel"), "activeFocus", true, 500)
      verify(item("themeRemoveConfirmQuestion").text.includes("New Wave"))
      verify(!item("themeApply").enabled)
      keyClick(Qt.Key_Return)
      verify(!item("themeRemoveConfirm").visible)
      compare(Island.ThemeLibraryState.status, "")

      item("themeGallery").forceActiveFocus()
      keyClick(Qt.Key_Delete)
      tryCompare(item("themeRemoveConfirmCancel"), "activeFocus", true, 500)
      keyClick(Qt.Key_Escape)
      verify(!item("themeRemoveConfirm").visible)
      keyClick(Qt.Key_Delete, Qt.AltModifier)
      tryCompare(item("themeRemoveConfirmCancel"), "activeFocus", true, 500)
      keyClick(Qt.Key_Tab)
      verify(item("themeRemoveConfirmDelete").activeFocus)
      keyClick(Qt.Key_Return)
      tryCompare(Island.ThemeLibraryState, "status", "removed", 2000)
      tryCompare(item("themeGallery"), "count", 5, 1000)
      verify(item("themeGallery").currentItem.theme.id !== "new-wave")
      keyClick(Qt.Key_Escape)
      verify(!open)
      compare(commands.length, 1)
    }

    function test_wallpapers() {
      wallpapers = true
      open = true
      const search = item("wallpaperSearch")
      const gallery = item("wallpaperGallery")
      const apply = item("wallpaperApply")
      tryCompare(search, "activeFocus", true, 500)
      tryCompare(gallery, "count", 3, 1500)
      compare(gallery.currentItem.theme.label, "Aurora Sky")
      verify(gallery.currentItem.theme.current)
      verify(!findChild(gallery.currentItem, "themePalette").visible)
      verify(!findChild(gallery.currentItem, "themePreviewTitle").visible)
      checkCenter(gallery)
      checkDeck(gallery)
      compare(search.parent, apply.parent)
      verify(!item("themeRemove").visible)

      paste("https://github.com/island/example-theme")
      compare(Island.ThemeLibraryState.status, "")
      compare(gallery.count, 0)
      keyClick(Qt.Key_Escape)
      compare(gallery.count, 3)

      typeText("loop")
      tryCompare(gallery, "count", 1, 500)
      const selected = gallery.currentItem.theme
      verify(selected.video && !selected.current)
      tryCompare(findChild(gallery.currentItem, "wallpaperThumbnail"), "status", Image.Ready, 500)
      verify(selected.wallpaper.endsWith("video-preview.png"))
      verify(selected.id.endsWith("City Loop.mp4"))
      keyClick(Qt.Key_Return)
      compare(commands[1], ["omarchy-theme-bg-set", selected.id])
      verify(!open)
    }

    function test_install() {
      Island.Preferences.values = {animationsEnabled: true}
      open = true
      tryVerify(() => item("themeSearch")?.activeFocus && item("themeGallery")?.count === 4, 1500)
      paste("https://github.com/owner/omarchy-new-wave-theme.git")
      tryCompare(Island.ThemeLibraryState, "busy", true, 500)
      tryVerify(() => item("themeInstallProgress").visible && item("themeInstallProgress").phase > 0, 500)
      verify(!item("themeApply").enabled)
      keyClick(Qt.Key_Escape)
      verify(!open)
      verify(Island.ThemeLibraryState.busy)

      open = true
      tryVerify(() => item("themeSearch")?.activeFocus && item("themeInstallProgress")?.visible, 500)
      Island.Preferences.values = {animationsEnabled: false}
      tryCompare(Island.ThemeLibraryState, "status", "installed", 2500)
      tryVerify(() => item("themeGallery")?.currentItem?.theme.id === "new-wave", 1000)
      verify(item("themeApply").enabled)
      compare(commands.length, 1, "Installation applied a theme to the desktop")
      keyClick(Qt.Key_Escape)
      verify(!open)
      compare(Island.ThemeLibraryState.status, "")

      open = true
      tryVerify(() => item("themeSearch")?.activeFocus && item("themeGallery")?.count === 5, 1500)
      paste("https://github.com/another/omarchy-new-wave-theme", true)
      tryCompare(Island.ThemeLibraryState, "status", "exists", 1000)
      tryVerify(() => item("themeGallery")?.currentItem?.theme.id === "new-wave", 1000)
      paste("https://github.com/owner/not-a-theme")
      tryCompare(Island.ThemeLibraryState, "status", "invalidTheme", 2500)
      verify(item("themeInstallMessage").visible)
      paste("https://github.com/owner/external-link")
      tryCompare(Island.ThemeLibraryState, "status", "invalidTheme", 2500)
      paste("https://github.com/owner/try-again")
      tryCompare(Island.ThemeLibraryState, "status", "downloadFailed", 1500)
      tryVerify(() => item("themeInstallRetry").visible, 500)
      keyClick(Qt.Key_Return)
      tryCompare(Island.ThemeLibraryState, "status", "installed", 2500)
      tryVerify(() => item("themeGallery")?.currentItem?.theme.id === "try-again", 1000)
      paste("file:///tmp/theme")
      verify(item("themeInstallMessage").visible)
      compare(Island.ThemeLibraryState.status, "")
      compare(commands.length, 1)
      keyClick(Qt.Key_Escape)
      verify(open)
      keyClick(Qt.Key_Escape)
      verify(!open)
    }
  }

  Timer {
    running: true
    interval: 120
    onTriggered: {
      try {
        test.test_themes()
        test.test_install()
        test.test_remove()
        test.test_wallpapers()
        console.log("THEME_PICKER_PASS")
      } catch (error) {
        console.log("THEME_PICKER_FAIL", error, error.stack)
      }
      Qt.quit()
    }
  }
}
