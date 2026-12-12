import QtQuick
import QtQuick.Layouts
import qs.Commons
import "../.." as Island

Island.ModuleView {
  id: root
  available: !!backend && Array.isArray(backend.mutedSources) && backend.mutedSources.length > 0
  implicitHeight: content.implicitHeight

  ColumnLayout {
    id: content
    width: parent.width
    spacing: Island.Design.gap.small

    Island.PlainText {
      Layout.fillWidth: true
      text: root.presentation.strings.t("settings.mutedSources")
      typeRole: "caption"
      color: Island.Design.secondaryText
    }

    Flow {
      Layout.fillWidth: true
      spacing: Island.Design.gap.tight
      Repeater {
        model: root.backend ? root.backend.mutedSources : []
        Island.FeedbackButton {
          required property string modelData
          objectName: "settingsUnmute-" + modelData
          compact: true
          focusable: true
          feedback: root.presentation.feedback
          text: "󰂛 " + modelData.replace(/[<>]/g, "") + " 󰅖"
          tooltipText: root.presentation.strings.t("unmute") + " · " + modelData
          Accessible.name: tooltipText
          onActiveFocusChanged: if (activeFocus && root.presentation && root.presentation.revealFocus) root.presentation.revealFocus(this)
          onClicked: if (root.backend) root.backend.mute(modelData)
        }
      }
    }
  }
}
