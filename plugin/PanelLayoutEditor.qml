import QtQuick
import QtQuick.Layouts
import qs.Commons
import qs.Commons as Commons
import "PanelLayoutModel.js" as PanelLayout
import "SettingsModel.mjs" as Settings

Item {
  id: root
  objectName: "panelLayoutEditor"
  property var bar: null
  property var settings: ({})
  required property var strings
  property bool active: true
  readonly property bool vertical: !!bar && !!bar.vertical
  readonly property bool available: !!bar && typeof bar.moveBarWidget === "function" && Settings.get(settings, "panelHostBarWidgets")
  readonly property var rawLayout: bar && bar.barConfig && bar.barConfig.layout ? bar.barConfig.layout : ({})
  readonly property var grouped: PanelLayout.editorZones(rawLayout, bar && bar.islandId ? bar.islandId : "gshulga.island")
  readonly property var availableWidgets: bar && typeof bar.availableBarWidgets === "function" ? bar.availableBarWidgets() : []
  readonly property var zoneIds: {
    var hasTray = grouped.tray.length > 0
      || grouped.left.some(w => w.id === "omarchy.tray")
      || grouped.centerBegin.some(w => w.id === "omarchy.tray")
      || grouped.centerEnd.some(w => w.id === "omarchy.tray")
      || grouped.right.some(w => w.id === "omarchy.tray")
      || Settings.get(settings, "panelTray")
    return hasTray ? ["left", "centerBegin", "centerEnd", "right", "tray"] : ["left", "centerBegin", "centerEnd", "right"]
  }
  property string addWidgetId: availableWidgets.length ? availableWidgets[0].id : ""
  property string addZoneId: "right"
  property int openPopups: 0
  property string dragWidgetId: ""
  property string dragTargetZone: ""
  property int dragTargetIndex: -1
  property point dragPoint: Qt.point(0, 0)
  property real dropMarkerY: 0
  property real dropMarkerX: 0
  property real dropMarkerWidth: 0
  readonly property bool dragging: dragWidgetId !== ""
  readonly property bool ownsKeys: openPopups > 0 || dragging

  implicitHeight: available ? contentColumn.implicitHeight : 0
  height: implicitHeight
  visible: available

  function closeEditors() {
    cancelDrag()
    addWidgetChoice.close()
    addZoneChoice.close()
    for (var i = 0; i < zoneCards.count; i++) {
      var z = zoneCards.itemAt(i)
      if (z) z.closeEditors()
    }
  }

  function zoneGeometry() {
    var out = []
    for (var i = 0; i < zoneCards.count; i++) {
      var card = zoneCards.itemAt(i)
      if (!card || !card.visible) continue
      var topPt = card.mapToItem(root, 0, 0)
      var rows = card.rowBounds(root)
      out.push({
        zone: card.modelData,
        top: topPt.y,
        bottom: topPt.y + card.height,
        left: topPt.x + Design.cardPadding,
        width: Math.max(0, card.width - 2 * Design.cardPadding),
        rows: rows
      })
    }
    return out
  }

  function beginDrag(id, item, localPoint) {
    if (!id || !root.bar) return
    dragWidgetId = id
    var pt = item ? item.mapToItem(root, localPoint.x, localPoint.y) : Qt.point(0, 0)
    updateDrag(pt)
  }

  function updateDrag(point) {
    if (!dragging) return
    dragPoint = point
    var rects = zoneGeometry()
    var drop = PanelLayout.resolveEditorDrop(point.y, rects, dragWidgetId)
    if (!drop) return
    dragTargetZone = drop.zone
    dragTargetIndex = drop.index
    var targetCard = rects.find(function(r) { return r.zone === drop.zone })
    if (!targetCard) return
    dropMarkerX = targetCard.left
    dropMarkerWidth = targetCard.width
    var kept = targetCard.rows.filter(function(r) { return r.id !== dragWidgetId })
    if (kept.length === 0) {
      dropMarkerY = targetCard.bottom - Design.cardPadding
    } else if (drop.index <= 0) {
      dropMarkerY = kept[0].top - Design.gap.small / 2
    } else if (drop.index >= kept.length) {
      dropMarkerY = kept[kept.length - 1].bottom + Design.gap.small / 2
    } else {
      dropMarkerY = (kept[drop.index - 1].bottom + kept[drop.index].top) / 2
    }
  }

  function finishDrag() {
    var id = dragWidgetId
    var zone = dragTargetZone
    var idx = dragTargetIndex
    cancelDrag()
    if (id && zone && root.bar) root.bar.moveBarWidget(id, zone, idx)
  }

  function cancelDrag() {
    dragWidgetId = ""
    dragTargetZone = ""
    dragTargetIndex = -1
  }

  onAvailableWidgetsChanged: {
    if (!availableWidgets.some(w => w.id === addWidgetId))
      addWidgetId = availableWidgets.length ? availableWidgets[0].id : ""
  }

  function zoneLabel(zone) {
    var prefix = vertical ? "settings.panelLayout.vertical." : "settings.panelLayout.zone."
    return strings.t(prefix + zone)
  }

  function zoneOptions() {
    var list = ["left", "centerBegin", "centerEnd", "right", "tray"]
    return list.map(function(z) { return { value: z, label: zoneLabel(z) } })
  }

  function widgetTitle(id) {
    return bar && typeof bar.barWidgetTitle === "function" ? bar.barWidgetTitle(id) : PanelLayout.displayName(id, null)
  }

  Column {
    id: contentColumn
    width: root.width
    spacing: Design.gap.medium

    SectionHeading {
      width: contentColumn.width
      title: root.strings.t("settings.panelLayout.title")
    }

    PlainText {
      width: contentColumn.width
      text: root.strings.t("settings.panelLayout.description")
      typeRole: "caption"
      color: Design.secondaryText
      wrapMode: Text.Wrap
    }

    Repeater {
      id: zoneCards
      model: root.zoneIds
      ContainerSurface {
        id: zoneCard
        required property string modelData
        readonly property var items: root.grouped[modelData] || []
        readonly property bool dropTargeted: root.dragging && root.dragTargetZone === modelData
        function closeEditors() {
          for (var i = 0; i < widgetRows.count; i++) {
            var row = widgetRows.itemAt(i)
            if (row && row.zoneDropdown) row.zoneDropdown.close()
          }
        }
        function rowBounds(container) {
          var out = []
          for (var i = 0; i < widgetRows.count; i++) {
            var row = widgetRows.itemAt(i)
            if (!row || !row.visible) continue
            var pt = row.mapToItem(container, 0, 0)
            out.push({ id: row.modelData.id, top: pt.y, bottom: pt.y + row.height })
          }
          return out
        }
        objectName: "panelZone-" + modelData
        width: contentColumn.width
        color: dropTargeted ? Design.selection : Design.surface
        radius: Design.cardRadius
        border.width: dropTargeted ? 2 : 0
        border.color: Design.accent
        implicitHeight: zoneColumn.implicitHeight + 2 * Design.cardPadding

        Column {
          id: zoneColumn
          anchors.left: parent.left
          anchors.right: parent.right
          anchors.top: parent.top
          anchors.margins: Design.cardPadding
          spacing: Design.gap.small

          RowLayout {
            width: parent.width
            spacing: Design.gap.small
            PlainText {
              Layout.fillWidth: true
              text: root.zoneLabel(zoneCard.modelData)
              typeRole: "label"
              font.weight: Font.DemiBold
            }
            PlainText {
              text: Commons.I18n.formatNumber(zoneCard.items.length)
              typeRole: "caption"
              color: Design.secondaryText
            }
          }

          PlainText {
            width: parent.width
            visible: zoneCard.items.length === 0
            text: root.strings.t("settings.panelLayout.empty")
            typeRole: "caption"
            color: Design.secondaryText
          }

          Repeater {
            id: widgetRows
            model: zoneCard.items
            RowLayout {
              id: widgetRow
              required property var modelData
              required property int index
              property alias zoneDropdown: zoneDropdown
              objectName: "panelWidgetRow-" + modelData.id
              width: zoneColumn.width
              spacing: Design.gap.tight
              opacity: root.dragWidgetId === modelData.id ? 0.35 : 1

              PlainText {
                objectName: "panelWidgetGrip-" + widgetRow.modelData.id
                text: "󰇜"
                typeRole: "body"
                color: Design.secondaryText
                Layout.alignment: Qt.AlignVCenter
              }

              Column {
                Layout.fillWidth: true
                spacing: 1
                PlainText {
                  width: parent.width
                  text: root.widgetTitle(widgetRow.modelData.id)
                  typeRole: "body"
                  elide: Text.ElideRight
                }
                PlainText {
                  width: parent.width
                  visible: text !== root.widgetTitle(widgetRow.modelData.id)
                  text: widgetRow.modelData.id
                  typeRole: "caption"
                  color: Design.secondaryText
                  elide: Text.ElideRight
                }
              }

              DragHandler {
                id: rowDrag
                target: null
                acceptedButtons: Qt.LeftButton
                dragThreshold: Style.space(5)
                enabled: root.openPopups === 0
                onActiveChanged: {
                  if (active) root.beginDrag(widgetRow.modelData.id, widgetRow, centroid.position)
                  else if (root.dragWidgetId === widgetRow.modelData.id) root.finishDrag()
                }
                onCentroidChanged: {
                  if (active && root.dragWidgetId === widgetRow.modelData.id)
                    root.updateDrag(widgetRow.mapToItem(root, centroid.position.x, centroid.position.y))
                }
              }

              DesignDropdown {
                id: zoneDropdown
                objectName: "panelWidgetZone-" + widgetRow.modelData.id
                Layout.preferredWidth: Style.space(146)
                value: zoneCard.modelData
                options: root.zoneOptions()
                showLabel: false
                Accessible.name: root.widgetTitle(widgetRow.modelData.id) + " — " + root.strings.t("settings.panelLayout.zoneLabel")
                onPopupOpenChanged: root.openPopups = Math.max(0, root.openPopups + (popupOpen ? 1 : -1))
                Component.onDestruction: if (popupOpen) root.openPopups = Math.max(0, root.openPopups - 1)
                onChanged: nextZone => {
                  if (nextZone && nextZone !== zoneCard.modelData && root.bar)
                    root.bar.moveBarWidget(widgetRow.modelData.id, nextZone)
                }
              }

              ActionButton {
                objectName: "panelWidgetUp-" + widgetRow.modelData.id
                iconText: root.vertical ? "󰁝" : "󰁍"
                enabled: widgetRow.index > 0
                tooltipText: root.strings.t("settings.panelLayout.moveEarlier")
                Accessible.name: tooltipText
                onClicked: if (root.bar) root.bar.reorderBarWidget(widgetRow.modelData.id, -1)
              }

              ActionButton {
                objectName: "panelWidgetDown-" + widgetRow.modelData.id
                iconText: root.vertical ? "󰁅" : "󰁔"
                enabled: widgetRow.index < zoneCard.items.length - 1
                tooltipText: root.strings.t("settings.panelLayout.moveLater")
                Accessible.name: tooltipText
                onClicked: if (root.bar) root.bar.reorderBarWidget(widgetRow.modelData.id, 1)
              }

              ActionButton {
                objectName: "panelWidgetRemove-" + widgetRow.modelData.id
                iconText: "󰅖"
                tooltipText: root.strings.t("settings.panelLayout.remove")
                Accessible.name: tooltipText
                onClicked: if (root.bar) root.bar.removeBarWidget(widgetRow.modelData.id)
              }
            }
          }
        }
      }
    }

    ContainerSurface {
      objectName: "panelLayoutAddBar"
      width: contentColumn.width
      visible: root.availableWidgets.length > 0
      color: Design.surface
      radius: Design.cardRadius
      implicitHeight: addColumn.implicitHeight + 2 * Design.cardPadding

      Column {
        id: addColumn
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: Design.cardPadding
        spacing: Design.gap.small

        PlainText {
          width: parent.width
          text: root.strings.t("settings.panelLayout.addTitle")
          typeRole: "label"
          font.weight: Font.DemiBold
        }

        RowLayout {
          width: parent.width
          spacing: Design.gap.small

          DesignDropdown {
            id: addWidgetChoice
            objectName: "panelLayoutAddWidget"
            Layout.fillWidth: true
            value: root.addWidgetId
            options: root.availableWidgets.map(function(w) { return { value: w.id, label: w.name } })
            showLabel: false
            Accessible.name: root.strings.t("settings.panelLayout.addTitle")
            onPopupOpenChanged: root.openPopups = Math.max(0, root.openPopups + (popupOpen ? 1 : -1))
            onChanged: v => { root.addWidgetId = v }
          }

          DesignDropdown {
            id: addZoneChoice
            objectName: "panelLayoutAddZone"
            Layout.preferredWidth: Style.space(146)
            value: root.addZoneId
            options: root.zoneOptions()
            showLabel: false
            Accessible.name: root.strings.t("settings.panelLayout.zoneLabel")
            onPopupOpenChanged: root.openPopups = Math.max(0, root.openPopups + (popupOpen ? 1 : -1))
            onChanged: v => { root.addZoneId = v }
          }

          FeedbackButton {
            objectName: "panelLayoutAddButton"
            compact: true
            focusable: true
            text: root.strings.t("settings.panelLayout.addButton")
            enabled: root.addWidgetId !== ""
            onClicked: {
              if (root.bar && root.addWidgetId)
                root.bar.moveBarWidget(root.addWidgetId, root.addZoneId)
            }
          }
        }
      }
    }
  }

  Rectangle {
    objectName: "panelEditorDropMarker"
    z: 40
    visible: root.dragging && root.dropMarkerWidth > 0
    x: root.dropMarkerX
    y: root.dropMarkerY - height / 2
    width: root.dropMarkerWidth
    height: Math.max(2, Style.space(3))
    radius: Math.min(Design.controlRadius, height / 2)
    color: Design.accent
  }

  ContainerSurface {
    objectName: "panelEditorDragGhost"
    z: 50
    visible: root.dragging
    width: Math.min(root.width, ghostLabel.implicitWidth + 2 * Design.cardPadding)
    height: Math.max(Design.controlHeight, ghostLabel.implicitHeight + 2 * Design.gap.small)
    x: Math.max(0, Math.min(root.width - width, root.dragPoint.x - width / 2))
    y: Math.max(0, Math.min(root.height - height, root.dragPoint.y - height / 2))
    color: Design.opaqueCanvas
    radius: Design.controlRadius
    border.width: 1
    border.color: Design.accent
    opacity: 0.94
    PlainText {
      id: ghostLabel
      anchors.centerIn: parent
      text: "󰇜  " + root.widgetTitle(root.dragWidgetId)
      typeRole: "body"
      color: Design.text
    }
  }
}
