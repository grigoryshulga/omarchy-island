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
  readonly property var palette: wallpaperMode ? [] : theme.palette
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
          // Counter-skew the wallpaper, title and swatches.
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

          Rectangle {
            visible: themeCaption.visible
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.leftMargin: -cover.inset
            anchors.rightMargin: -cover.inset
            height: Math.min(parent.height, themeCaption.height + Design.gap.section * 2)
            gradient: Gradient {
              GradientStop { position: 0; color: Qt.alpha(Design.opaqueCanvas, 0) }
              GradientStop { position: 0.46; color: Qt.alpha(Design.opaqueCanvas, 0.86) }
              GradientStop { position: 1; color: Qt.alpha(Design.opaqueCanvas, 0.92) }
            }
          }

          Column {
            id: themeCaption
            width: Math.max(0, artwork.width - 2 * (cover.inset + Design.gap.medium))
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: Design.gap.medium
            spacing: Design.gap.small
            visible: !root.wallpaperMode && width > 0
              && artwork.height >= titleRow.height + anchors.bottomMargin

            Row {
              id: titleRow
              anchors.horizontalCenter: parent.horizontalCenter
              spacing: Design.gap.tight

              PlainText {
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
              readonly property real diameter: Math.max(0, Math.min(Style.space(12),
                (themeCaption.width - spacing * (root.palette.length - 1)) / Math.max(1, root.palette.length),
                artwork.height - themeCaption.anchors.bottomMargin - titleRow.height - themeCaption.spacing))
              anchors.horizontalCenter: parent.horizontalCenter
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
        }

        Rectangle {
          anchors.fill: parent
          color: "transparent"
          border.color: Design.fieldBorder
        }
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
  }
}
