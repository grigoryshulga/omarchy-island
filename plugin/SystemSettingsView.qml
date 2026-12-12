import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.Commons

ColumnLayout {
  id: root
  required property var strings
  property var feedback: null
  property bool active: true
  property var revealFocus: null

  property bool loading: false
  property bool busy: false
  property string errorText: ""
  property var statusData: ({})

  readonly property string setupScript: decodeURIComponent(Qt.resolvedUrl("../bin/setup").toString().replace(/^file:\/\//, ""))

  function refreshStatus() {
    if (statusProbe.running || actionRunner.running) return
    loading = true
    errorText = ""
    statusProbe.running = true
  }

  function runSetup(args) {
    if (actionRunner.running) return
    busy = true
    errorText = ""
    actionRunner.command = ["python3", setupScript].concat(args)
    actionRunner.running = true
  }

  onVisibleChanged: if (visible && active) refreshStatus()
  Component.onCompleted: if (visible && active) refreshStatus()
  Component.onDestruction: statusProbe.running = false

  Process {
    id: statusProbe
    command: ["python3", root.setupScript, "--status"]
    property string output: ""
    onStarted: output = ""
    stdout: StdioCollector { waitForEnd: true; onStreamFinished: statusProbe.output = text }
    onExited: code => Qt.callLater(function() {
      if (!root) return
      root.loading = false
      if (code !== 0) {
        root.errorText = root.strings.t("settings.system.unavailable")
        return
      }
      try {
        root.statusData = JSON.parse(statusProbe.output)
      } catch (e) {
        root.errorText = root.strings.t("settings.system.unavailable")
      }
    })
  }

  Process {
    id: actionRunner
    property string errOut: ""
    onStarted: errOut = ""
    stderr: StdioCollector { waitForEnd: true; onStreamFinished: actionRunner.errOut = text }
    onExited: code => Qt.callLater(function() {
      if (!root) return
      root.busy = false
      if (code !== 0) root.errorText = actionRunner.errOut.trim() || root.strings.t("settings.system.failed")
      root.refreshStatus()
    })
  }

  spacing: Design.gap.medium

  PlainText {
    Layout.fillWidth: true
    text: root.strings.t("settings.group.system")
    typeRole: "settingsHeading"
    Accessible.role: Accessible.Heading
  }

  PlainText {
    Layout.fillWidth: true
    text: root.strings.t("settings.description.system")
    typeRole: "caption"
    color: Design.secondaryText
    wrapMode: Text.Wrap
  }

  component IntegrationRow: ContainerSurface {
    id: card
    required property string title
    required property string detail
    required property bool enabledState
    required property var applyArgs
    property string actionObjectName: ""
    Layout.fillWidth: true
    color: Design.surface
    radius: Design.cardRadius
    implicitHeight: rowLayout.implicitHeight + 2 * Design.gap.medium

    RowLayout {
      id: rowLayout
      anchors.left: parent.left; anchors.right: parent.right
      anchors.verticalCenter: parent.verticalCenter
      anchors.leftMargin: Design.cardPadding; anchors.rightMargin: Design.cardPadding
      spacing: Design.gap.medium

      ColumnLayout {
        Layout.fillWidth: true
        spacing: Design.gap.micro
        PlainText {
          Layout.fillWidth: true
          text: card.title
          typeRole: "title"
          wrapMode: Text.Wrap
        }
        PlainText {
          Layout.fillWidth: true
          text: card.detail
          typeRole: "caption"
          color: Design.secondaryText
          wrapMode: Text.Wrap
        }
      }

      PlainText {
        text: root.strings.t(card.enabledState ? "settings.system.active" : "settings.system.inactive")
        typeRole: "caption"
        color: card.enabledState ? Design.success : Design.secondaryText
      }

      FeedbackButton {
        objectName: card.actionObjectName
        compact: true
        focusable: true
        enabled: !root.busy && !root.loading && !card.enabledState
        variant: card.enabledState ? "quiet" : "soft"
        text: root.strings.t(card.enabledState ? "settings.system.applied" : "settings.system.apply")
        feedback: root.feedback
        onActiveFocusChanged: if (activeFocus && root.revealFocus) root.revealFocus(this)
        onClicked: root.runSetup(card.applyArgs)
      }
    }
  }

  readonly property bool dictationDeduped: {
    var d = root.statusData && root.statusData.dictation_osd
    if (!d) return false
    var anyInstalled = false
    for (var k of ["hex", "voxtype", "superwhisper"]) {
      if (d[k] && d[k].installed) {
        anyInstalled = true
        if (!d[k].disabled_by_setup) return false
      }
    }
    return anyInstalled
  }

  IntegrationRow {
    actionObjectName: "systemApplyHyprland"
    title: root.strings.t("settings.system.hyprland")
    detail: root.strings.t("settings.system.hyprlandDetail")
    enabledState: !!(root.statusData && root.statusData.hyprland)
    applyArgs: ["--hyprland"]
  }

  IntegrationRow {
    actionObjectName: "systemApplyThemesBinds"
    title: root.strings.t("settings.system.themesBinds")
    detail: root.strings.t("settings.system.themesBindsDetail")
    enabledState: !!(root.statusData && root.statusData.themes_binds)
    applyArgs: ["--hyprland", "--themes-binds"]
  }

  IntegrationRow {
    actionObjectName: "systemApplyMenu"
    title: root.strings.t("settings.system.menu")
    detail: root.strings.t("settings.system.menuDetail")
    enabledState: !!(root.statusData && root.statusData.menu)
    applyArgs: ["--menu"]
  }

  IntegrationRow {
    actionObjectName: "systemApplyDictation"
    title: root.strings.t("settings.system.dictation")
    detail: root.strings.t("settings.system.dictationDetail")
    enabledState: root.dictationDeduped
    applyArgs: ["--dictation-osd"]
  }

  IntegrationRow {
    actionObjectName: "systemApplyIndicators"
    title: root.strings.t("settings.system.indicators")
    detail: root.strings.t("settings.system.indicatorsDetail")
    enabledState: !!(root.statusData && root.statusData.indicators)
    applyArgs: ["--indicators"]
  }

  IntegrationRow {
    actionObjectName: "systemApplyPanel"
    title: root.strings.t("settings.system.panel")
    detail: root.strings.t("settings.system.panelDetail")
    enabledState: !!(root.statusData && root.statusData.panel)
    applyArgs: ["--panel"]
  }

  RowLayout {
    Layout.fillWidth: true
    spacing: Design.gap.small

    FeedbackButton {
      objectName: "systemApplyAll"
      variant: "primary"
      focusable: true
      enabled: !root.busy && !root.loading
      text: root.strings.t("settings.system.applyAll")
      feedback: root.feedback
      onActiveFocusChanged: if (activeFocus && root.revealFocus) root.revealFocus(this)
      onClicked: root.runSetup(["--all", "--themes-binds"])
    }

    FeedbackButton {
      objectName: "systemRestore"
      variant: "soft"
      focusable: true
      enabled: !root.busy && !root.loading
      text: root.strings.t("settings.system.restore")
      feedback: root.feedback
      onActiveFocusChanged: if (activeFocus && root.revealFocus) root.revealFocus(this)
      onClicked: root.runSetup(["--restore"])
    }

    Item { Layout.fillWidth: true }

    FeedbackButton {
      objectName: "systemRefresh"
      compact: true
      horizontalPadding: 0
      implicitWidth: Design.compactControlHeight
      iconText: "󰑐"
      tooltipText: root.strings.t("limits.refresh")
      focusable: true
      enabled: !root.busy && !root.loading
      feedback: root.feedback
      onActiveFocusChanged: if (activeFocus && root.revealFocus) root.revealFocus(this)
      onClicked: root.refreshStatus()
    }
  }

  PlainText {
    Layout.fillWidth: true
    visible: root.errorText !== ""
    text: root.errorText
    typeRole: "caption"
    color: Design.danger
    wrapMode: Text.Wrap
  }
}
