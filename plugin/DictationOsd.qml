import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.Pipewire
import Quickshell.Wayland
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "PanelGeometry.js" as Geometry
import "Dictation.js" as Model

Item {
  id: root
  required property var dictation
  required property Item anchorItem
  required property QtObject bar
  property bool open:dictation.showing
  property bool dismissed:false
  readonly property bool presented:open && !dismissed
  readonly property bool inputMeterWanted:presented && card.opacity>0 && !Preferences.reduceMotion
    && dictation.recording && (dictation.source==="hex"
      || (dictation.source==="superwhisper" && !!dictation.superwhisperInputMeter))
  PwNodePeakMonitor {
    id:inputMeter
    node:root.inputMeterWanted ? Model.captureInput(Pipewire.linkGroups.values,root.dictation.source) : null
    enabled:root.inputMeterWanted && !!node
  }
  onOpenChanged:if(!open) dismissed=false
  Connections {
    target:root.dictation
    function onSessionIdChanged() {root.dismissed=false}
  }
  readonly property var anchorWindow:anchorItem ? anchorItem.QsWindow.window : null
  readonly property string position:bar ? bar.position : "top"
  readonly property bool notchMode:!!bar && "panelShape" in bar && bar.panelShape === "notch"
  readonly property real notchShoulderRadius:notchMode && "notchShoulderRadius" in bar ? bar.notchShoulderRadius : 0
  readonly property real notchRadius:notchMode && Style.cornerRadius > 0 ? Math.max(Design.cardRadius, "pillRadius" in bar ? bar.pillRadius : 0) : Design.cardRadius
  readonly property real thickness:bar ? ("panelSize" in bar ? bar.panelSize : bar.barSize) : Style.bar.sizeHorizontal
  readonly property point anchorPosition: {
    anchorWatcher.transform
    return anchorWindow ? anchorItem.mapToItem(anchorWindow.contentItem,0,0) : Qt.point(0,0)
  }
  TransformWatcher {id:anchorWatcher;a:root.anchorWindow ? root.anchorWindow.contentItem : null;b:root.anchorItem}
  readonly property bool panelConfigured: !!panel.screen && panel.width === panel.screen.width && panel.height === panel.screen.height
  readonly property real shown: Preferences.reduceMotion ? (presented ? 1 : 0) : animatedShown
  property real animatedShown: 0
  Component.onCompleted:animatedShown=Qt.binding(function(){return root.presented && root.panelConfigured ? 1 : 0})
  Behavior on animatedShown {
    NumberAnimation {
      duration:Preferences.duration(root.presented ? 280 : 190)
      easing.type:root.presented ? Easing.OutCubic : Easing.InOutQuad
    }
  }
  property var visibleState: ({recording:true,elapsed:0})
  // A provider can reset its timer before clearing showing in the same turn.
  // Commit its updates together and retain the last displayed state on exit.
  Binding on visibleState {
    when: root.presented
    value: ({recording:root.dictation.recording,elapsed:root.dictation.elapsed})
    delayed: true
    restoreMode: Binding.RestoreNone
  }
  Commons.Translations {id:strings;directory:Qt.resolvedUrl("i18n")}
  PanelWindow {
    id: panel
    objectName:"islandDictationSurface"
    visible:root.presented || root.shown>0
    screen:root.anchorWindow ? root.anchorWindow.screen : null
    anchors {top:true;bottom:true;left:true;right:true}
    color:"transparent"
    exclusionMode:ExclusionMode.Ignore
    WlrLayershell.namespace:"omarchy-island-popup"
    WlrLayershell.layer:WlrLayer.Overlay
    WlrLayershell.keyboardFocus:WlrKeyboardFocus.None
    mask:Region {item:root.presented && card.opacity>0 ? card : null}
    NotchShape {
      objectName:"islandDictationNotchShape"
      visible:root.notchMode
      x:card.x
      y:card.y
      width:card.width
      height:card.height
      opacity:card.opacity
      transformOrigin:card.transformOrigin
      scale:card.scale
      edge:root.position
      radius:root.notchRadius
      shoulderRadius:root.notchShoulderRadius
      fillColor:Design.canvas
      borderColor:Border.color(Design.popupBorder)
      borderWidth:Math.max(Border.bottom(Design.popupBorder), Border.left(Design.popupBorder))
    }
    ContainerSurface {
      id:card
      objectName:"islandDictationOsd"
      readonly property real gap:Style.gapsOut
      readonly property var available:Geometry.available(root.position,parent.width,parent.height,root.thickness,gap)
      readonly property var targetOrigin:Geometry.origin(root.position,parent.width,parent.height,root.thickness,gap,width,height,root.anchorPosition.x+root.anchorItem.width/2,root.anchorPosition.y+root.anchorItem.height/2)
      x:Math.round(root.notchMode && Geometry.vertical(root.position) ? (root.position === "right" ? parent.width - width : 0) : targetOrigin.x)
      y:Math.round(root.notchMode && !Geometry.vertical(root.position) ? (root.position === "bottom" ? parent.height - height : 0) : targetOrigin.y)
      width:Math.min(Style.space(256),available.width)
      height:Math.min(Math.max(Style.space(40),Design.lineHeight("caption")+2*Design.gap.tight),available.height)
      radius:Design.cardRadius
      color:root.notchMode ? "transparent" : Design.canvas
      borderSpec:root.notchMode ? Border.flat("transparent", 0) : Design.popupBorder
      transformOrigin:root.notchMode ? (root.position === "bottom" ? Item.Bottom : root.position === "left" ? Item.Left : root.position === "right" ? Item.Right : Item.Top) : Item.Center
      scale:0.93+0.07*root.shown
      opacity:root.panelConfigured ? root.shown : 0
      RowLayout {
        anchors.fill:parent
        anchors.leftMargin:Design.gap.medium
        anchors.rightMargin:Design.gap.medium
        spacing:Design.gap.tight
        LayoutMirroring.enabled:Commons.I18n.rightToLeft
        OpticalGlyph {
          objectName:"islandDictationIcon"
          Layout.preferredWidth:paintedSize
          Layout.preferredHeight:paintedSize
          Layout.alignment:Qt.AlignVCenter
          text:root.visibleState.recording ? "󰍬" : "󰔟"
          color:root.visibleState.recording ? Design.danger : Design.accent
          fontSize:Design.type.iconSmall
          paintedSize:Design.type.iconSmall
          Accessible.role:Accessible.StaticText
          Accessible.name:strings.t(root.visibleState.recording ? "dictation.listening" : "dictation.transcribing")
        }
        DictationField {
          objectName:"islandDictationField"
          Layout.fillWidth:true
          Layout.preferredHeight:Math.max(0,Math.min(Style.space(28),card.height-2*Design.gap.tight))
          peak:Model.meterPeak(root.dictation.history[47],inputMeter.enabled ? inputMeter.peak : 0)
          processing:!root.visibleState.recording
          active:root.presented && card.opacity>0
          reveal:root.shown
        }
        PlainText {
          objectName:"islandDictationTime"
          Layout.preferredWidth:Math.max(implicitWidth,Style.space(30))
          horizontalAlignment:Text.AlignTrailing
          readonly property var locale:Qt.locale(Commons.I18n.formatLocale)
          readonly property int seconds:root.visibleState.elapsed%60
          text:Math.floor(root.visibleState.elapsed/60).toLocaleString(locale,"f",0)+":"
            +(seconds<10 ? (0).toLocaleString(locale,"f",0) : "")+seconds.toLocaleString(locale,"f",0)
          color:Design.secondaryText
          font.features:({"tnum":1})
          typeRole:"caption"
        }
      }
      MouseArea {
        anchors.fill:parent
        enabled:root.presented
        acceptedButtons:Qt.RightButton
        onClicked:root.dismissed=true
      }
    }
  }
}
