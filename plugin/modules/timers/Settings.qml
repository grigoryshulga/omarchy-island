import QtQuick
import QtQuick.Layouts
import qs.Commons
import "../.." as Island
import "." as Timers

Island.ModuleView {
  id: root
  available: !!backend && !!backend.ready
  implicitHeight: content.implicitHeight

  ColumnLayout {
    id: content
    width: parent.width
    spacing: Island.Design.gap.small

    Loader {
      Layout.fillWidth: true
      active: root.available
      sourceComponent: Timers.PomodoroSettings {
        backend: root.backend
        strings: root.presentation.strings
        showHeader: false
      }
    }
  }
}
