import QtQuick
import QtQuick.Layouts
import qs.Commons
import qs.Commons as Commons
import "../.."
import "../.." as Island

Island.ModuleView {
  id:root
  objectName:"islandOpenBotIndicator"
  readonly property var counts:backend ? backend.counts : null
  readonly property string category:counts && counts.attention ? "attention"
    : counts && counts.failed ? "failed"
    : counts && counts.working ? "working"
    : counts && counts.unread ? "unread" : ""
  readonly property int count:category && counts ? counts[category] : 0
  available:!!backend && backend.allowed && backend.connected && count>0
  readonly property string text:Commons.I18n.formatNumber(count)
  tooltip:category ? presentation.strings.t("overview.openbot"+category.charAt(0).toUpperCase()+category.slice(1)).arg(text) : ""
  readonly property color color:root.presentation.showAlert ? Commons.Color.accent : root.presentation.bar ? root.presentation.bar.barForeground : Commons.Color.foreground
  readonly property real sidePadding:presentation.vertical ? 0 : Island.Design.gap.tight
  implicitWidth:root.presentation.vertical ? Math.min(root.presentation.barSize-Style.space(4),openbotIndicatorBody.implicitWidth) : Math.ceil(openbotIndicatorBody.implicitWidth+2*sidePadding)
  implicitHeight:openbotIndicatorBody.implicitHeight

  GridLayout {
    id:openbotIndicatorBody
    columns:root.presentation.vertical ? 1 : -1
    rows:root.presentation.vertical ? -1 : 1
    anchors.centerIn:parent
    width:Math.max(0,parent.width-2*root.sidePadding)
    columnSpacing:Style.space(4);rowSpacing:Style.space(4)
    T3Spinner {
      objectName:"islandOpenBotSpinner"
      tint:root.color
      visible:root.category==="working"
      active:root.visible && root.available && visible
      implicitWidth:openbotCount.font.pixelSize*0.75
      Layout.alignment:Qt.AlignVCenter
    }
    PlainText {
      visible:root.category!=="working"
      text:root.category==="attention" ? "󰋗" : root.category==="failed" ? "󰅙" : "󰚩"
      color:root.color;typeRole:"bar"
      Layout.alignment:Qt.AlignVCenter;verticalAlignment:Text.AlignVCenter
    }
    PlainText {
      id:openbotCount;objectName:"islandOpenBotCount"
      Layout.maximumWidth:root.presentation.vertical ? root.presentation.barSize-Style.space(4) : Infinity
      elide:Text.ElideRight;text:root.text;color:root.color;typeRole:"bar"
      font.family:root.presentation.bar ? root.presentation.bar.fontFamily : Style.font.family
      Layout.preferredHeight:root.presentation.vertical ? Style.space(18) : root.presentation.barHeight
      verticalAlignment:Text.AlignVCenter
    }
  }

  FeedbackButton {
    objectName:"moduleIndicatorAction"
    anchors.fill:parent;focusable:true;focusOnClick:false
    tooltipEnabled:false;bar:root.presentation.bar;suppressBarTooltip:!!root.presentation.popupOpen
    horizontalPadding:0;verticalPadding:0
    tooltipText:root.tooltip ? "OpenBot · "+root.tooltip : root.presentation.strings.t("indicator.openModule").arg("OpenBot")
    onClicked:root.detailsRequested()
  }
}
