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
  readonly property real captionInset: Math.max(0, overlap - cover.inset * 2)
  readonly property real leftCaptionMargin: cover.inset + captionInset * Math.max(0, Math.min(1, offsetFromCenter))
  readonly property real rightCaptionMargin: cover.inset + captionInset * Math.max(0, Math.min(1, -offsetFromCenter))
  readonly property string currentLabel: strings.t(wallpaperMode ? "wallpapers.current" : "themes.current")
  signal clicked()

  // Keep each card the same size as the gallery scrolls through it.
  opacity: Preferences.reduceMotion ? (selected ? 1 : 0.58) : 0.58 + 0.42 * depth
  // Stack cards in visual order while the list moves between selections.
  z: -Math.abs(offsetFromCenter) + (selected ? 0.001 : 0)
  scale: 0.92 + 0.08 * depth
  transform: Translate { y: Style.space(5) * (1 - root.depth) }

  ColumnLayout {
    anchors.fill: parent
    spacing: Design.gap.small

    Item {
      id: cover
      Layout.fillWidth: true
      Layout.fillHeight: true
      Layout.minimumHeight: 0
      // Leave enough room for both slanted sides, including on narrow outputs.
      readonly property real shear: (LayoutMirroring.enabled ? -1 : 1) * Math.min(0.12, width * 0.24 / Math.max(1, height))
      readonly property real inset: Math.abs(shear) * height / 2

      Rectangle {
        id: artwork
        objectName: "galleryPreviewFrame"
        x: cover.inset
        width: Math.max(0, cover.width - 2 * cover.inset)
        height: cover.height
        color: !root.wallpaperMode && root.theme.palette[0] || Design.raised
        clip: true
        transform: Matrix4x4 {
          matrix: Qt.matrix4x4(1, cover.shear, 0, -cover.shear * artwork.height / 2,
                               0, 1, 0, 0,
                               0, 0, 1, 0,
                               0, 0, 0, 1)
        }

        Item {
          anchors.fill: parent
          // Counter-skew the content to keep the wallpaper and dots upright.
          transform: Matrix4x4 {
            matrix: Qt.matrix4x4(1, -cover.shear, 0, cover.shear * artwork.height / 2,
                                 0, 1, 0, 0,
                                 0, 0, 1, 0,
                                 0, 0, 0, 1)
          }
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
            property real revealed: status === Image.Ready ? 1 : 0
            anchors.fill: parent
            anchors.leftMargin: -cover.inset
            anchors.rightMargin: -cover.inset
            source: root.wallpaperMode ? Security.localImageUrl(root.theme.wallpaper)
              : root.theme.wallpaper ? Util.fileUrl(root.theme.wallpaper) : ""
            asynchronous: true
            sourceSize: Qt.size(Math.max(1, Math.ceil(width * 2)), 0)
            fillMode: Image.PreserveAspectCrop
            opacity: Preferences.reduceMotion ? Number(status === Image.Ready) : revealed
            Behavior on revealed {
              enabled: !Preferences.reduceMotion
              NumberAnimation { duration: Preferences.duration(160); easing.type: Easing.OutCubic }
            }
            scale: Preferences.reduceMotion ? 1 : 1.10
            transform: Translate { x: -root.travel * artwork.width * 0.045 }
            Accessible.ignored: true
          }
        }

        Rectangle {
          anchors.fill: parent
          color: "transparent"
          border.color: Design.fieldBorder
        }
      }
    }

    RowLayout {
      Layout.leftMargin: root.leftCaptionMargin
      Layout.rightMargin: root.rightCaptionMargin
      Layout.fillWidth: true
      spacing: Design.gap.tight

      PlainText {
        visible: root.wallpaperMode && !!root.theme.video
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

    RowLayout {
      visible: !root.wallpaperMode
      Layout.leftMargin: root.leftCaptionMargin
      Layout.rightMargin: root.rightCaptionMargin
      Layout.fillWidth: true
      spacing: Design.gap.micro

      Repeater {
        model: root.wallpaperMode ? [] : root.theme.palette
        Rectangle {
          required property string modelData
          Layout.fillWidth: true
          Layout.preferredHeight: Style.space(13)
          radius: Math.min(Design.controlRadius, height / 2)
          border.color: Design.fieldBorder
          color: modelData
          Accessible.name: modelData
        }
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
  }
}
