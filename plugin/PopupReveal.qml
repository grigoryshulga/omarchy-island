import QtQuick
import qs.Commons

// Shared entrance and exit for the main panel and smaller in-panel popovers.
// Geometry grows from a real seed rectangle; the content is clipped, not scaled.
Item {
  id: root
  property bool open: false
  property real targetWidth: 1
  property real targetHeight: 1
  property real seedWidth: Style.space(56)
  property real seedHeight: Style.space(24)
  property real fallDistance: Style.space(18)
  property real drop: 0
  property real stretch: 0
  property real shown: 0
  property real contentShown: 0
  property real closingScale: 1
  property real leaveDropTarget: 0.65
  property bool ready: false
  readonly property real drawnWidth: (Math.min(seedWidth,targetWidth)+(targetWidth-Math.min(seedWidth,targetWidth))*stretch)*closingScale
  readonly property real drawnHeight: (Math.min(seedHeight,targetHeight)+(targetHeight-Math.min(seedHeight,targetHeight))*stretch)*closingScale
  readonly property real offsetY: -fallDistance*(1-drop)

  function sync() {
    if (!ready) return
    if(Preferences.reduceMotion) {
      entering.stop();leaving.stop()
      shown=open ? 1 : 0;contentShown=shown;drop=shown;stretch=shown;closingScale=1
      return
    }
    if (open) {
      leaving.stop()
      if (shown <= 0) { drop = 0; stretch = 0; contentShown = 0; closingScale = 1 }
      entering.restart()
    } else {
      entering.stop()
      leaveDropTarget = Math.min(root.drop, 0.65)
      leaving.restart()
    }
  }
  Component.onCompleted: { ready = true; sync() }
  onOpenChanged: sync()
  Connections {target:Preferences;function onReduceMotionChanged(){root.sync()}}

  ParallelAnimation {
    id: entering
    NumberAnimation { target: root; property: "shown"; to: 1; duration: Preferences.duration(100); easing.type: Easing.OutCubic }
    NumberAnimation { target: root; property: "closingScale"; to: 1; duration: Preferences.duration(160); easing.type: Easing.OutCubic }
    NumberAnimation { target: root; property: "drop"; to: 1; duration: Preferences.duration(200); easing.type: Easing.Bezier; easing.bezierCurve: Style.easeOut }
    SequentialAnimation {
      PauseAnimation { duration: Preferences.duration(45) }
      NumberAnimation { target: root; property: "stretch"; to: 1; duration: Preferences.duration(230); easing.type: Easing.Bezier; easing.bezierCurve: Style.easeOut }
    }
    SequentialAnimation {
      PauseAnimation { duration: Preferences.duration(95) }
      NumberAnimation { target: root; property: "contentShown"; to: 1; duration: Preferences.duration(150); easing.type: Easing.OutCubic }
    }
  }
  SequentialAnimation {
    id: leaving
    ParallelAnimation {
      NumberAnimation { target: root; property: "shown"; to: 0; duration: Preferences.duration(200); easing.type: Easing.OutCubic }
      NumberAnimation { target: root; property: "closingScale"; to: 0.94; duration: Preferences.duration(200); easing.type: Easing.OutCubic }
      NumberAnimation { target: root; property: "drop"; to: root.leaveDropTarget; duration: Preferences.duration(200); easing.type: Easing.OutCubic }
    }
    ScriptAction { script: { root.stretch = 0; root.drop = 0; root.contentShown = 0 } }
  }
}
