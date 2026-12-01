import QtQuick
import qs.Commons

// Switch content within the existing Island popup surface.
Item {
  id: root
  required property var strings
  required property var execute
  property var feedback: null
  property string activeOverlay: ""
  property bool interactive: false
  property bool presenting: false
  property real bleed: 0
  property real maximumHeight: Style.space(640)

  readonly property bool active: loader.sourceComponent !== null
  readonly property real preferredWidth: loader.item ? loader.item.preferredWidth : Style.space(408)
  implicitHeight: loader.item ? loader.item.implicitHeight : 0
  signal backRequested()
  signal closeRequested()

  Loader {
    id: loader
    anchors.fill: parent
    sourceComponent: root.activeOverlay === "system" ? system
      : root.activeOverlay === "themes" ? themes : root.activeOverlay === "wallpapers" ? wallpapers : null
  }

  Component {
    id: system

    SystemOverlay {
      strings: root.strings
      feedback: root.feedback
      interactive: root.interactive
      presenting: root.presenting
      bleed: root.bleed
      maximumHeight: root.maximumHeight
      execute: root.execute
      onBackRequested: root.backRequested()
      onCloseRequested: root.closeRequested()
    }
  }

  component Gallery: ThemeOverlay {
    strings: root.strings
    feedback: root.feedback
    interactive: root.interactive
    maximumHeight: root.maximumHeight
    execute: root.execute
    onBackRequested: root.backRequested()
    onCloseRequested: root.closeRequested()
  }

  Component { id: themes; Gallery {} }
  Component { id: wallpapers; Gallery { wallpaperMode: true } }
}
