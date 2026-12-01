import QtQuick

ShaderEffect {
  id: root
  required property int scene
  property real renderedScene: 0
  property real previousScene: 0
  property real morph: 1
  property bool confirming: false
  property real emphasis: confirming ? 1 : 0
  property bool animated: false
  readonly property bool motionRunning: visible && animated && !Preferences.reduceMotion
  readonly property vector2d size: Qt.vector2d(width, height)
  property real phase: 0
  readonly property real reducedMotion: Preferences.reduceMotion ? 1 : 0
  readonly property color accent: Design.accent
  readonly property color danger: Design.danger
  readonly property color foreground: Design.text
  readonly property color muted: Design.secondaryText

  function syncScene() {
    if (!motionRunning) {
      transition.stop()
      previousScene = renderedScene = scene
      morph = 1
    } else if (!transition.running && renderedScene !== scene) {
      // Finish the current blend before following the latest hovered tile.
      previousScene = renderedScene
      morph = 0
      renderedScene = scene
      transition.start()
    }
  }

  onSceneChanged: syncScene()
  onMotionRunningChanged: syncScene()
  Component.onCompleted: syncScene()

  NumberAnimation {
    id: transition
    target: root
    property: "morph"
    from: 0
    to: 1
    duration: Preferences.duration(180)
    onFinished: root.syncScene()
  }

  Behavior on emphasis {
    enabled: root.motionRunning
    NumberAnimation { duration: Preferences.duration(160); easing.type: Easing.OutCubic }
  }

  NumberAnimation on phase {
    running: root.motionRunning
    from: 0
    to: 7200
    duration: 7200000
    loops: Animation.Infinite
  }

  vertexShader: Qt.resolvedUrl("shaders/system-scene.vert.qsb")
  fragmentShader: Qt.resolvedUrl("shaders/system-scene.frag.qsb")
}
