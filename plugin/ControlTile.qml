import QtQuick
import QtQuick.Layouts
import qs.Commons
import qs.Commons as Commons

FeedbackButton {
  id:root
  property string title: ""
  property string glyph: ""
  property bool iconOnly:false
  property bool drillDown: false
  property bool showLed: !drillDown
  property bool ledInteractive:false
  readonly property bool islandNavigationContainer:drillDown && showLed && ledInteractive
  property string ledTooltip:""
  property bool effectsActive: true
  property color glyphColor: selected ? Design.accent : Design.text
  implicitWidth:Style.space(compact ? 120 : 190)
  implicitHeight:Math.max(Design.controlHeight,Style.space(compact ? 44 : 52))
  Accessible.name:title
  Accessible.description:tooltipText
  focusable:true
  background:Design.surface
  RowLayout {
    anchors.fill:parent
    anchors.leftMargin:root.iconOnly ? Design.gap.tight : Design.gap.medium;anchors.rightMargin:root.iconOnly ? Design.gap.tight : Design.gap.medium
    anchors.topMargin:Design.gap.tight;anchors.bottomMargin:Design.gap.tight
    spacing:Design.gap.small
    Item {Layout.fillWidth:true;visible:root.iconOnly}
    PlainText {
      id:glyph
      Layout.alignment:Qt.AlignVCenter
      verticalAlignment:Text.AlignVCenter
      text:root.glyph;font.pixelSize:root.compact ? Style.font.icon : Style.font.iconLarge;color:root.glyphColor
      IndicatorGlow {anchors.centerIn:parent;active:root.effectsActive && root.selected && root.visible;accent:root.glyphColor;z:-1}
    }
    Rectangle {
      objectName:"controlStateLed"
      visible:root.showLed
      Layout.alignment:Qt.AlignVCenter
      width:Style.space(5);height:width;radius:Style.cornerRadius>0 ? width/2 : 0
      color:root.selected ? root.glyphColor : Design.secondaryText
      opacity:root.selected ? 1 : 0.35
      FeedbackButton {
        objectName:"controlStateToggle"
        readonly property bool islandTabOnly:true
        anchors.centerIn:parent
        width:Style.space(22);height:width
        visible:root.ledInteractive
        focusable:true
        horizontalPadding:0;verticalPadding:0
        tooltipText:root.ledTooltip
        Accessible.role:Accessible.CheckBox
        Accessible.checked:root.selected
        onClicked:root.rightClicked()
        onRightClicked:root.rightClicked()
      }
      IndicatorGlow {anchors.centerIn:parent;active:root.effectsActive && root.selected && root.visible;accent:root.glyphColor;width:Style.space(34);height:width}
    }
    Item {Layout.fillWidth:true;visible:root.iconOnly}
    PlainText {visible:!root.iconOnly;Layout.fillWidth:true;Layout.alignment:Qt.AlignVCenter;verticalAlignment:Text.AlignVCenter;text:root.title;typeRole:"title";font.pixelSize:root.compact ? Design.type.label : Design.type.title;elide:Text.ElideRight}
    PlainText {visible:root.drillDown && !root.iconOnly;Layout.alignment:Qt.AlignVCenter;verticalAlignment:Text.AlignVCenter;text:Commons.I18n.rightToLeft ? "󰅁" : "󰅂";color:Design.secondaryText;font.pixelSize:Style.font.iconSmall}
  }
}
