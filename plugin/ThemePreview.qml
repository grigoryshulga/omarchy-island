import QtQuick
import QtQuick.Layouts
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "Security.js" as Security

Item {
  id: root
  required property var theme
  required property var strings
  property bool wallpaperMode: false
  property bool selected: false
  property real offsetFromCenter: 0
  property real overlap: 0
  readonly property real travel: Preferences.reduceMotion ? 0 : Math.max(-1, Math.min(1, offsetFromCenter))
  readonly property real depth: 1 - Math.abs(travel)
  readonly property real leftCaptionMargin: overlap * Math.max(0, Math.min(1, offsetFromCenter))
  readonly property real rightCaptionMargin: overlap * Math.max(0, Math.min(1, -offsetFromCenter))
  readonly property string currentLabel: strings.t(wallpaperMode ? "wallpapers.current" : "themes.current")
  readonly property var palette: wallpaperMode ? [] : theme.palette
  signal clicked()
  signal doubleClicked()

  // Stack cards in visual order while the list moves between selections.
  z: -Math.abs(offsetFromCenter) + (selected ? 0.001 : 0)
  scale: 0.92 + 0.08 * depth
  transform: Translate { y: Style.space(5) * (1 - root.depth) }

  ColumnLayout {
    anchors.fill: parent
    spacing: Design.gap.small

    Rectangle {
      id: artwork
      objectName: "galleryPreviewFrame"
      Layout.fillWidth: true
      Layout.fillHeight: true
      Layout.minimumHeight: 0
      color: !root.wallpaperMode && root.theme.palette[0] || Design.raised
      clip: true

      PlainText {
        anchors.centerIn: parent
        text: "⠐⠠⠤⠴⠶⠾⠿⠿⠷⠶⠦⠤⠄⠂"
        typeRole: "metric"
        color: !root.wallpaperMode && root.theme.palette[2] || Design.accent
        opacity: 0.8
        visible: wallpaper.opacity < 1
        Accessible.ignored: true
      }
      Image {
        id: wallpaper
        objectName: root.wallpaperMode ? "wallpaperThumbnail" : "themeWallpaper"
        property real revealed: 0
        readonly property bool ready: status === Image.Ready

        function settleReveal() {
          appearance.stop()
          revealed = ready ? 1 : 0
        }

        function beginReveal() {
          if (!ready || !visible || Preferences.reduceMotion) {
            settleReveal()
            return
          }
          appearance.stop()
          revealed = 0
          appearance.start()
        }

        anchors.fill: parent
        source: root.wallpaperMode ? Security.localImageUrl(root.theme.wallpaper)
          : root.theme.wallpaper ? Util.fileUrl(root.theme.wallpaper) : ""
        asynchronous: true
        sourceSize: Qt.size(Math.max(1, Math.ceil(width * 2)), 0)
        fillMode: Image.PreserveAspectCrop
        opacity: !ready ? 0 : shade.software && !Preferences.reduceMotion ? revealed : 1
        onReadyChanged: beginReveal()
        Component.onCompleted: if (ready && !appearance.running) beginReveal()
        onVisibleChanged: if (!visible) settleReveal()
        Connections {
          target: Preferences
          function onReduceMotionChanged() { if (Preferences.reduceMotion) wallpaper.settleReveal() }
        }
        NumberAnimation {
          id: appearance
          target: wallpaper
          property: "revealed"
          to: 1
          duration: Preferences.duration(340)
          easing.type: Easing.InOutSine
        }
        scale: Preferences.reduceMotion ? 1 : 1.10
        transform: Translate { x: -root.travel * artwork.width * 0.045 }
        Accessible.ignored: true
      }

      Item {
        id: shade
        objectName: "galleryPreviewShade"
        anchors.fill: parent
        readonly property real amount: Preferences.reduceMotion ? (root.selected ? 0 : 1) : Math.abs(root.travel)
        readonly property bool software: GraphicsInfo.api === GraphicsInfo.Software
        readonly property real reveal: wallpaper.ready && !Preferences.reduceMotion ? wallpaper.revealed : 1
        visible: amount > 0 || (!software && reveal < 1)

        ShaderEffect {
          anchors.fill: parent
          visible: !shade.software
          readonly property vector2d size: Qt.vector2d(width, height)
          readonly property real pitch: Math.max(2, Style.space(3))
          readonly property real amount: shade.amount
          readonly property real reveal: shade.reveal
          readonly property color veilColor: artwork.color
          vertexShader: Qt.resolvedUrl("shaders/gallery-shade.vert.qsb")
          fragmentShader: Qt.resolvedUrl("shaders/gallery-shade.frag.qsb")
        }

        Rectangle {
          anchors.fill: parent
          visible: shade.software && shade.amount > 0
          color: Qt.rgba(0, 0, 0, 0.49 * shade.amount)
        }
      }

      Rectangle {
        visible: themeCaption.visible
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: Math.min(parent.height, themeCaption.height + Design.gap.section * 2)
        gradient: Gradient {
          GradientStop { position: 0; color: Qt.alpha(Design.opaqueCanvas, 0) }
          GradientStop { position: 0.46; color: Qt.alpha(Design.opaqueCanvas, 0.86) }
          GradientStop { position: 1; color: Qt.alpha(Design.opaqueCanvas, 0.92) }
        }
      }

      Item {
        id: themeCaption
        width: Math.max(0, artwork.width - Design.gap.medium * 2)
        height: titleRow.contentHeight + (swatches.visible ? Design.gap.small + swatches.height : 0)
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: Design.gap.medium
        visible: !root.wallpaperMode && width > 0
          && artwork.height >= titleRow.contentHeight + anchors.bottomMargin

        Row {
          id: titleRow
          anchors.horizontalCenter: parent.horizontalCenter
          anchors.top: parent.top
          readonly property real contentHeight: Math.max(titleLabel.implicitHeight, currentMark.visible ? currentMark.implicitHeight : 0)
          height: contentHeight
          spacing: Design.gap.tight

          PlainText {
            id: titleLabel
            objectName: "themePreviewTitle"
            anchors.verticalCenter: parent.verticalCenter
            width: Math.min(implicitWidth, Math.max(0, themeCaption.width
              - (currentMark.visible ? currentMark.implicitWidth + titleRow.spacing : 0)))
            typeRole: "title"
            elide: Text.ElideRight
            text: root.theme.label
            color: Design.text
          }
          PlainText {
            id: currentMark
            anchors.verticalCenter: parent.verticalCenter
            visible: root.theme.current
            text: "󰄬"
            color: Design.accent
            Accessible.name: root.currentLabel
          }
        }

        Row {
          id: swatches
          objectName: "themePalette"
          anchors.horizontalCenter: parent.horizontalCenter
          anchors.bottom: parent.bottom
          readonly property real diameter: Math.max(0, Math.min(Style.space(12),
            (themeCaption.width - spacing * (root.palette.length - 1)) / Math.max(1, root.palette.length),
            artwork.height - themeCaption.anchors.bottomMargin - titleRow.contentHeight - Design.gap.small))
          width: root.palette.length > 0 ? root.palette.length * diameter + Math.max(0, root.palette.length - 1) * spacing : 0
          height: diameter
          spacing: Math.min(Design.gap.tight, themeCaption.width / Math.max(1, 2 * root.palette.length))
          visible: root.palette.length > 0 && diameter > 0

          Repeater {
            model: root.palette
            Rectangle {
              required property string modelData
              objectName: "themeSwatch"
              width: swatches.diameter
              height: width
              radius: width / 2
              color: modelData
              border.color: Design.fieldBorder
              Accessible.name: modelData
            }
          }
        }
      }

      Rectangle {
        anchors.fill: parent
        color: "transparent"
        border.color: Design.fieldBorder
      }
    }

    RowLayout {
      visible: root.wallpaperMode
      Layout.leftMargin: root.leftCaptionMargin
      Layout.rightMargin: root.rightCaptionMargin
      Layout.fillWidth: true
      spacing: Design.gap.tight

      PlainText {
        visible: !!root.theme.video
        text: "󰕧"
        color: Design.secondaryText
        Accessible.name: root.strings.t("wallpapers.video")
      }
      PlainText {
        Layout.fillWidth: true
        Layout.minimumWidth: 0
        typeRole: "title"
        elide: Text.ElideRight
        text: root.theme.label
      }
      PlainText {
        visible: root.theme.current
        text: "󰄬"
        color: Design.accent
        Accessible.name: root.currentLabel
      }
    }
  }

  Accessible.role: Accessible.Button
  Accessible.name: theme.current ? theme.label + " · " + currentLabel : theme.label
  Accessible.selected: selected
  Accessible.onPressAction: clicked()
  HoverHandler { cursorShape: Qt.PointingHandCursor }
  TapHandler {
    gesturePolicy: TapHandler.ReleaseWithinBounds
    onTapped: root.clicked()
    onDoubleTapped: root.doubleClicked()
  }
}
