import QtQuick
import QtQuick.Layouts
import qs.Commons
import qs.Commons as Commons
import qs.Ui

ContainerSurface {
  id: root
  readonly property bool islandSpotlightSurface: true
  required property var row
  required property var strings
  property bool expanded: false
  property bool active: true
  property bool compactToast: false
  property var feedback: null
  property bool focusable: true

  readonly property string stateName: row && row.state ? row.state : "running"
  readonly property bool hasProgress: !!row && typeof row.progress === "number" && isFinite(row.progress)
  readonly property real progressValue: hasProgress ? Math.max(0, Math.min(1, row.progress)) : 0
  readonly property color stateColor: stateName === "error" ? Design.danger
    : stateName === "done" ? Design.success
    : stateName === "attention" ? Design.warning
    : Design.accent
  readonly property bool hasAction: !!row && !!(row.url || row.appId)
  readonly property string stateLabel: {
    var defaults = {
      running: "Running",
      attention: "Needs attention",
      done: "Done",
      error: "Error"
    }
    var fallback = defaults[stateName] || stateName
    return strings.t("external.state." + stateName, fallback)
  }
  readonly property string actionText: row && row.actionLabel
    ? row.actionLabel
    : strings.t(row && row.url ? "openLink" : "openApp", row && row.url ? "Open link" : "Open app")
  readonly property var statusIcon: runningSpinner.visible ? runningSpinner : stateIcon

  signal closeRequested()
  signal dismissRequested(string id)
  signal activateRequested(var row)

  objectName: "externalActivity-" + (row && row.id ? row.id : "")
  color: compactToast ? "transparent" : Design.surface
  border.width: 0
  radius: Design.cardRadius
  implicitHeight: content.implicitHeight + 2 * Design.cardPadding
  LayoutMirroring.enabled: Commons.I18n.rightToLeft
  LayoutMirroring.childrenInherit: true

  MouseArea {
    anchors.fill: parent
    enabled: root.hasAction
    cursorShape: root.hasAction ? Qt.PointingHandCursor : Qt.ArrowCursor
    onClicked: {
      if (root.row) {
        root.activateRequested(root.row)
        root.closeRequested()
      }
    }
  }

  ColumnLayout {
    id: content
    anchors.left: parent.left
    anchors.right: parent.right
    anchors.top: parent.top
    anchors.margins: Design.cardPadding
    spacing: Design.gap.tight

    RowLayout {
      Layout.fillWidth: true
      spacing: Design.gap.small

      Item {
        id: statusSlot
        objectName: "externalActivityStatusSlot"
        implicitWidth: Math.max(Style.space(20), Style.font.iconLarge)
        implicitHeight: titleText.implicitHeight
        Layout.minimumWidth: implicitWidth
        Layout.maximumWidth: implicitWidth
        Layout.alignment: Qt.AlignVCenter

        T3Spinner {
          id: runningSpinner
          objectName: "externalActivitySpinner"
          anchors.centerIn: parent
          visible: root.stateName === "running" && !root.hasProgress
          active: root.active && root.visible && root.stateName === "running" && !root.hasProgress && !Preferences.reduceMotion
          tint: root.stateColor
        }

        PlainText {
          id: stateIcon
          objectName: "externalActivityIcon"
          anchors.fill: parent
          visible: !runningSpinner.visible
          text: root.row && root.row.icon
            ? root.row.icon
            : (root.stateName === "attention" ? "󰋗"
              : root.stateName === "error" ? "󰅙"
              : root.stateName === "done" ? "✓"
              : "·")
          font.pixelSize: Style.font.iconLarge
          color: root.stateColor
          horizontalAlignment: Text.AlignHCenter
          verticalAlignment: Text.AlignVCenter
          Accessible.name: root.stateLabel
        }
      }

      PlainText {
        id: titleText
        objectName: "externalActivityTitle"
        Layout.fillWidth: true
        Layout.minimumWidth: 0
        text: root.row && root.row.title ? root.row.title : ""
        typeRole: "title"
        elide: Text.ElideRight
        maximumLineCount: 1
      }

      PlainText {
        id: metaBadge
        objectName: "externalActivityMeta"
        visible: text !== ""
        typeRole: "caption"
        color: root.stateColor
        text: root.hasProgress
          ? Commons.I18n.formatNumber(Math.round(root.progressValue * 100)) + "%"
          : (root.stateName !== "running" ? root.stateLabel : "")
      }

      FeedbackButton {
        id: actionButton
        objectName: "externalActivityAction"
        visible: root.hasAction
        compact: true
        focusable: root.focusable
        feedback: root.feedback
        variant: root.stateName === "attention" || root.stateName === "error" ? "primary" : "soft"
        text: root.actionText
        onClicked: {
          if (root.row) {
            root.activateRequested(root.row)
            root.closeRequested()
          }
        }
      }

      ActionButton {
        id: dismissButton
        objectName: "externalActivityDismiss"
        iconText: "󰅖"
        tooltipText: root.strings.t("external.dismiss", root.strings.t("close"))
        horizontalPadding: Design.gap.tight
        verticalPadding: 0
        implicitHeight: Design.inlineControlHeight
        focusable: root.focusable
        feedback: root.feedback
        onClicked: if (root.row && root.row.id) root.dismissRequested(root.row.id)
      }
    }

    PlainText {
      id: subtitleText
      objectName: "externalActivitySubtitle"
      Layout.fillWidth: true
      visible: text !== ""
      typeRole: "caption"
      color: Design.secondaryText
      wrapMode: Text.Wrap
      maximumLineCount: 2
      elide: Text.ElideRight
      text: {
        if (!root.row) return ""
        var parts = []
        if (root.row.source) parts.push(root.row.source)
        if (root.row.subtitle) parts.push(root.row.subtitle)
        return parts.join(" · ")
      }
    }

    BrailleProgress {
      id: progressBar
      objectName: "externalActivityProgress"
      Layout.fillWidth: true
      Layout.preferredHeight: implicitHeight
      visible: root.hasProgress
      value: root.progressValue
      accent: root.stateColor
    }
  }
}
