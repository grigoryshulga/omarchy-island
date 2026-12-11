import QtQuick
import "../.." as Island

Island.ModuleView {
  id: root
  available: !!backend && backend.allowed
  implicitHeight: content.implicitHeight
  onVisibleChanged: if (visible && backend) backend.loadCatalog()
  Component.onCompleted: if (visible && backend) backend.loadCatalog()
  Column {
    id: content
    width: parent.width
    spacing: Island.Design.gap.small
    Island.SectionHeading {
      width: parent.width
      title: root.presentation && root.presentation.strings ? root.presentation.strings.t("limits.tab.providers") : ""
    }
    Island.AgentLimitsProviders {
      objectName: "settingsAgentLimitsProviders"
      width: parent.width
      backend: root.backend
      strings: root.presentation ? root.presentation.strings : null
      feedback: root.presentation ? root.presentation.feedback : null
    }
  }
}
