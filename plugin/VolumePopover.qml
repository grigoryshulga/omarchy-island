import QtQuick
import QtQuick.Layouts
import qs.Commons
import qs.Commons as Commons
import qs.Ui

Item {
  id: root
  required property var player
  required property var strings
  property var bar: null
  property var feedback: null
  property real availableWidth: Style.space(420)
  property bool opened: false
  readonly property bool controllable: player !== null && player.volumeSupported
  readonly property bool hovering: trigger.hot || flyoutHover.hovered || volume.dragging
  implicitWidth: Style.space(30)
  implicitHeight: Style.space(32)
  z: 10
  onHoveringChanged: {
    if (hovering && controllable) { closeGrace.stop(); opened = true }
    else closeGrace.restart()
  }
  onVisibleChanged: if (!visible) opened = false
  onControllableChanged: if (!controllable) opened = false
  Timer { id: closeGrace; interval: 180; onTriggered: if (!root.hovering && !volume.activeFocus) root.opened = false }
  function openSlider() {
    if (!controllable) return
    opened = true
    volume.forceActiveFocus(Qt.TabFocusReason)
  }
  function dismiss(event) {
    if (!opened) { event.accepted = false; return }
    opened = false
    trigger.forceActiveFocus(Qt.BacktabFocusReason)
    event.accepted = true
  }
  FeedbackButton {
    id: trigger
    feedback: root.feedback
    objectName: "mediaVolumeTrigger"
    anchors.fill: parent
    radius: Design.controlRadius
    iconText: root.player && root.player.volumeSupported && root.player.volume === 0 ? "󰝟" : "󰕾"
    Accessible.name: root.strings.t("media.volume")
    Accessible.description: tooltipText
    Accessible.expandable: root.controllable
    Accessible.expanded: root.opened
    tooltipText: root.controllable ? "" : root.strings.t("noVolume")
    focusable: true
    enabled: root.player !== null
    onClicked: {
      if (pointerFocus) {
        root.opened = !root.opened
        pointerFocus = false
      } else root.openSlider()
    }
    Keys.onEscapePressed: event => root.dismiss(event)
  }
  PopupReveal {
    id: reveal
    open: root.opened
    targetWidth: Math.min(Style.space(225),Math.max(Style.space(120),root.availableWidth-root.width-Design.gap.small))
    targetHeight: root.height
    seedWidth: Style.space(30)
    seedHeight: Style.space(20)
    fallDistance: Design.gap.small
  }
  ContainerSurface {
    id: flyout
    objectName: "mediaVolumePopover"
    readonly property real shown: reveal.shown
    width: reveal.drawnWidth
    height: reveal.drawnHeight
    x: -reveal.targetWidth/2-width/2-Design.gap.small
    y: reveal.offsetY
    color: Design.canvas
    radius: Math.min(Design.controlRadius,height/2)
    borderSpec: Design.popupBorder
    opacity: shown
    visible: root.opened || shown > 0
    clip: true
    HoverHandler { id: flyoutHover }
    RowLayout {
      x: (flyout.width-reveal.targetWidth)/2+Design.gap.tight
      y: Design.gap.tight
      width: reveal.targetWidth-2*Design.gap.tight
      height: reveal.targetHeight-2*Design.gap.tight
      opacity: reveal.contentShown
      spacing:Design.gap.small
      IslandSlider {
        id: volume
        objectName: "mediaVolume"
        accessibleName: root.strings.t("media.volume")
        accessibleDescription: Commons.I18n.formatNumber(Math.round(liveValue*100))+"%"
        Layout.fillWidth: true
        Layout.preferredHeight: parent.height
        bar: root.bar
        enabled: root.opened && root.controllable
        Keys.onEscapePressed: event => root.dismiss(event)
        onActiveFocusChanged: if (!activeFocus && !root.hovering) closeGrace.restart()
        value: root.controllable ? root.player.volume : 0
        onClicked: position => { if(root.feedback) root.feedback.pulseFrom(volume,position) }
        onMoved: value => { if (root.controllable) root.player.volume = value }
      }
      PlainText {
        Layout.preferredWidth: Style.space(38)
        horizontalAlignment: Text.AlignRight
        text: root.controllable ? Commons.I18n.formatNumber(Math.round(root.player.volume*100))+"%" : "—"
        typeRole:"caption"
      }
    }
  }
}
