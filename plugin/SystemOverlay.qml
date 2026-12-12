import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "SystemModel.js" as SystemModel

Item {
  id: root
  objectName: "systemOverlay"
  required property var strings
  required property var execute
  property var feedback: null
  property bool interactive: false
  property bool presenting: false
  property real bleed: 0
  property real maximumHeight: Style.space(640)

  property var capabilities: ({})
  property string focusedId: "lock"
  property string hoveredId: ""
  property var confirmation: null
  readonly property var actions: SystemModel.visibleActions(capabilities)
  readonly property var displayAction: confirmation
    || actions.find(action => action.id === hoveredId)
    || actions.find(action => action.id === focusedId)
    || actions[0]
  readonly property real preferredWidth: Style.space(408)
  readonly property real tileFontSize: {
    var colWidth = actionGrid.columns > 1 ? (actionGrid.width - actionGrid.columnSpacing) / 2 : actionGrid.width
    if (colWidth <= 0) return Design.type.label
    var maxLabelWidth = 0
    for (var i = 0; i < root.actions.length; i++) {
      var singleSpan = !(i === root.actions.length - 1 && root.actions.length % actionGrid.columns === 1)
      if (!singleSpan && actionGrid.columns > 1) continue
      var w = tileMetrics.advanceWidth(root.strings.t("system." + root.actions[i].id))
      if (w > maxLabelWidth) maxLabelWidth = w
    }
    var chrome = Design.gap.medium * 2 + keyMetrics.advanceWidth("8") + Design.gap.small + Style.font.icon + Style.spacing.controlGap + 4
    var room = Math.max(1, colWidth - chrome)
    if (maxLabelWidth <= room) return Design.type.label
    return Math.max(Math.round(Design.type.label * 0.75), Math.floor(Design.type.label * room / maxLabelWidth))
  }
  FontMetrics { id: tileMetrics; font.family: Design.fontFamily; font.pixelSize: Design.type.label; font.weight: Font.DemiBold }
  FontMetrics { id: keyMetrics; font.family: Design.fontFamily; font.pixelSize: Design.type.caption }

  signal backRequested()
  signal closeRequested()

  implicitHeight: Math.min(maximumHeight, contentColumn.implicitHeight)
  LayoutMirroring.enabled: Commons.I18n.rightToLeft
  LayoutMirroring.childrenInherit: true

  function enter() {
    if (!interactive) return
    confirmation = null
    focusedId = "lock"
    hoveredId = ""
    viewport.contentY = 0
    capabilityProbe.running = true
    Qt.callLater(focusAction)
  }

  function focusAction() {
    if (!interactive || confirmation) return
    const index = actions.findIndex(action => action.id === focusedId)
    navigation.focusItem(tiles.itemAt(Math.max(0, index)))
  }

  function back() {
    if (!confirmation) {
      backRequested()
      return
    }
    focusedId = confirmation.id
    confirmation = null
    hoveredId = ""
    Qt.callLater(focusAction)
  }

  function activate(action) {
    if (!interactive || confirmation) return
    if (action.confirm) {
      confirmation = action
      navigation.focusItem(cancelButton)
    } else {
      runAndClose(action)
    }
  }

  function runAndClose(action) {
    if (!interactive || !action) return
    closeRequested()
    execute(action.argv.slice())
  }

  onInteractiveChanged: if (interactive) Qt.callLater(enter)
  Component.onCompleted: if (interactive) Qt.callLater(enter)

  Process {
    id: capabilityProbe
    command: ["bash", decodeURIComponent(String(Qt.resolvedUrl("bin/system-actions-capabilities")).replace(/^file:\/\//, ""))]
    stdout: StdioCollector {
      onStreamFinished: {
        if (!root.interactive) return
        let result
        try { result = JSON.parse(text) } catch (error) { return }
        const restoreTile = navigation.contains(actionGrid, navigation.focused)
        root.capabilities = result
        if (restoreTile) Qt.callLater(root.focusAction)
      }
    }
  }

  KeyboardNavigation { id: navigation; scope: root; containers: [contentColumn] }
  Shortcut {
    sequence: "Tab"
    enabled: root.interactive && navigation.contains(root, navigation.focused)
    onActivated: navigation.tab(1)
  }
  Shortcut {
    sequence: "Shift+Tab"
    enabled: root.interactive && navigation.contains(root, navigation.focused)
    onActivated: navigation.tab(-1)
  }
  Keys.onEscapePressed: root.back()
  Keys.onPressed: event => {
    const direction = navigation.direction(event)
    if (direction) {
      event.accepted = navigation.move(direction.x, direction.y)
      return
    }
    if (root.confirmation || event.isAutoRepeat || event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier)) return
    const action = root.actions.find(entry => entry.shortcut === event.text
      || Commons.I18n.formatNumber(Number(entry.shortcut)) === event.text)
    if (action) {
      event.accepted = true
      root.activate(action)
    }
  }

  SystemScene {
    objectName: "systemBrailleScene"
    anchors.left: parent.left
    anchors.right: parent.right
    anchors.top: parent.top
    anchors.leftMargin: -root.bleed
    anchors.rightMargin: -root.bleed
    anchors.topMargin: -root.bleed
    height: Style.space(210) + root.bleed
    scene: root.displayAction.scene
    confirming: !!root.confirmation
    animated: root.interactive && root.presenting
  }

  Flickable {
    id: viewport
    anchors.fill: parent
    contentWidth: width
    contentHeight: contentColumn.implicitHeight
    interactive: contentHeight > height
    clip: true
    flickableDirection: Flickable.VerticalFlick
    boundsBehavior: Flickable.StopAtBounds

    ColumnLayout {
      id: contentColumn
      width: viewport.width
      spacing: Design.gap.medium

      NavigationBackButton {
        id: systemBack
        objectName: "systemBack"
        property bool islandTabOnly: true
        strings: root.strings
        feedback: root.feedback
        visible: !root.confirmation
        onClicked: root.back()
      }

      PlainText {
        objectName: "systemHeroTitle"
        Layout.fillWidth: true
        Layout.topMargin: root.confirmation ? Style.space(72) + systemBack.implicitHeight + contentColumn.spacing : Style.space(72)
        horizontalAlignment: Text.AlignHCenter
        typeRole: "section"
        wrapMode: Text.Wrap
        color: root.displayAction.confirm ? Design.danger : Design.text
        text: root.strings.t((root.confirmation ? "system.confirm." : "system.") + root.displayAction.id)
        Accessible.role: Accessible.Heading
      }

      GridLayout {
        id: actionGrid
        objectName: "systemActionGrid"
        visible: !root.confirmation
        Layout.fillWidth: true
        columns: viewport.width >= Style.space(300) ? 2 : 1
        uniformCellWidths: true
        columnSpacing: Design.gap.small
        rowSpacing: Design.gap.small

        Repeater {
          id: tiles
          model: root.actions

          FeedbackButton {
            id: tile
            required property var modelData
            required property int index
            objectName: "systemAction-" + modelData.id
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            Layout.columnSpan: index === tiles.count - 1 && tiles.count % actionGrid.columns === 1 ? 2 : 1
            Layout.preferredHeight: Math.max(implicitHeight, Style.space(40))
            leftAlign: true
            focusable: true
            fontSize: root.tileFontSize
            feedback: root.feedback
            iconText: modelData.icon
            text: root.strings.t("system." + modelData.id)
            foreground: modelData.confirm && (hot || activeFocus) ? Design.danger : Design.text
            rightPadding: horizontalPadding + keyLabel.implicitWidth + Design.gap.small
            Accessible.name: text + " (" + keyLabel.text + ")"
            onHovered: hovered => {
              if (hovered && root.interactive) root.hoveredId = modelData.id
              else if (root.hoveredId === modelData.id) root.hoveredId = ""
            }
            onActiveFocusChanged: if (activeFocus) root.focusedId = modelData.id
            onClicked: root.activate(modelData)

            PlainText {
              id: keyLabel
              anchors.right: parent.right
              anchors.rightMargin: Design.gap.medium
              anchors.verticalCenter: parent.verticalCenter
              typeRole: "caption"
              color: Design.secondaryText
              text: Commons.I18n.formatNumber(Number(tile.modelData.shortcut))
              Accessible.ignored: true
            }
          }
        }
      }

      GridLayout {
        visible: !!root.confirmation
        Layout.fillWidth: true
        columns: actionGrid.columns
        uniformCellWidths: true
        columnSpacing: Design.gap.small
        rowSpacing: Design.gap.small

        FeedbackButton {
          id: cancelButton
          objectName: "systemConfirmCancel"
          Layout.fillWidth: true
          Layout.minimumWidth: 0
          variant: "soft"
          focusable: true
          feedback: root.feedback
          text: root.strings.t("system.cancel")
          onClicked: root.back()
        }

        FeedbackButton {
          objectName: "systemConfirmExecute"
          Layout.fillWidth: true
          Layout.minimumWidth: 0
          variant: "soft"
          focusable: true
          feedback: root.feedback
          foreground: Design.danger
          iconText: root.confirmation ? root.confirmation.icon : ""
          text: root.confirmation ? root.strings.t("system." + root.confirmation.id) : ""
          onClicked: root.runAndClose(root.confirmation)
        }
      }
    }
  }
}
