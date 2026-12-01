import QtQuick
import QtQuick.Layouts
import qs.Commons
import qs.Commons as Commons
import qs.Ui

Item {
  id: root
  required property var theme
  required property var strings
  property bool selected: false
  property real offsetFromCenter: 0
  readonly property real travel: Preferences.reduceMotion ? 0 : Math.max(-1, Math.min(1, offsetFromCenter))
  readonly property real depth: 1 - Math.abs(travel)
  signal clicked()

  // Keep each card the same size as the gallery scrolls through it.
  opacity: Preferences.reduceMotion ? (selected ? 1 : 0.58) : 0.58 + 0.42 * depth
  scale: 0.92 + 0.08 * depth
  transform: Translate { y: Style.space(5) * (1 - root.depth) }

  ColumnLayout {
    anchors.fill: parent
    spacing: Design.gap.small

    Rectangle {
      id: artwork
      Layout.fillWidth: true
      Layout.fillHeight: true
      Layout.minimumHeight: 0
      color: root.theme.palette[0] || Design.raised
      clip: true

      PlainText {
        anchors.centerIn: parent
        text: "⠐⠠⠤⠴⠶⠾⠿⠿⠷⠶⠦⠤⠄⠂"
        typeRole: "metric"
        color: root.theme.palette[2] || Design.accent
        opacity: 0.8
        visible: wallpaper.opacity < 1
        Accessible.ignored: true
      }
      Image {
        id: wallpaper
        objectName: "themeWallpaper"
        property real revealed: status === Image.Ready ? 1 : 0
        anchors.fill: parent
        source: root.theme.wallpaper ? Util.fileUrl(root.theme.wallpaper) : ""
        asynchronous: true
        sourceSize: Qt.size(Math.max(1, Math.ceil(width * 2)), 0)
        fillMode: Image.PreserveAspectCrop
        opacity: Preferences.reduceMotion ? Number(status === Image.Ready) : revealed
        Behavior on revealed {
          enabled: !Preferences.reduceMotion
          NumberAnimation { duration: Preferences.duration(160); easing.type: Easing.OutCubic }
        }
        // The image travels slightly against the card, clipped by its frame.
        scale: Preferences.reduceMotion ? 1 : 1.10
        transform: Translate { x: -root.travel * artwork.width * 0.045 }
        Accessible.ignored: true
      }
    }

    RowLayout {
      Layout.fillWidth: true
      spacing: Design.gap.tight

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
        Accessible.name: root.strings.t("themes.current")
      }
    }

    RowLayout {
      Layout.fillWidth: true
      spacing: Design.gap.micro

      Repeater {
        model: root.theme.palette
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
  Accessible.name: theme.current ? theme.label + " · " + strings.t("themes.current") : theme.label
  Accessible.selected: selected
  Accessible.onPressAction: clicked()
  HoverHandler { cursorShape: Qt.PointingHandCursor }
  TapHandler { onTapped: root.clicked() }
}
