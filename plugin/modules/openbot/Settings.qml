import QtQuick
import QtQuick.Layouts
import qs.Commons
import qs.Commons as Commons
import "../.." as Island

Island.ModuleView {
  id:root
  available:!!backend
  implicitHeight:content.implicitHeight
  readonly property var strings:presentation ? presentation.strings : null
  readonly property string stateKey:!backend || !backend.allowed ? "disabled"
    : backend.connected ? (backend.appRunning ? "connected" : "snapshot") : "unavailable"

  Column {
    id:content
    width:parent.width
    spacing:Island.Design.gap.small
    GridLayout {
      width:parent.width
      columns:statusLabel.implicitWidth+refreshBtn.implicitWidth+columnSpacing<=width ? 2 : 1
      layoutDirection:Commons.I18n.rightToLeft ? Qt.RightToLeft : Qt.LeftToRight
      columnSpacing:Island.Design.gap.medium;rowSpacing:Island.Design.gap.small
      Island.PlainText {
        id:statusLabel;objectName:"openbotConnectionStatus"
        Layout.fillWidth:true;Layout.minimumWidth:0
        text: {
          if(!root.strings) return ""
          var base=root.strings.t("openbot.connection."+root.stateKey)
          return root.backend && root.backend.allowed && root.backend.appVersion ? base+" · v"+root.backend.appVersion : base
        }
        wrapMode:Text.Wrap;typeRole:"body"
        color:root.stateKey==="connected" ? Island.Design.success
          : root.stateKey==="unavailable" ? Island.Design.warning : Island.Design.secondaryText
      }
      Island.ActionButton {
        id:refreshBtn;objectName:"openbotRefresh"
        visible:!!root.backend && root.backend.allowed
        enabled:visible
        Layout.maximumWidth:parent.width
        variant:"soft";bordered:true;iconText:"󰑐"
        text:root.strings ? root.strings.t("openbot.refresh") : ""
        feedback:root.presentation ? root.presentation.feedback : null
        onActiveFocusChanged:if(activeFocus && root.presentation) root.presentation.revealFocus(refreshBtn)
        onClicked:root.backend.refresh()
      }
    }
    Island.PlainText {
      width:parent.width;wrapMode:Text.Wrap;typeRole:"caption";color:Island.Design.secondaryText
      text:root.strings ? root.strings.t("openbot.help") : ""
    }
  }
}
