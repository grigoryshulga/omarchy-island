import QtQuick
import QtQuick.Layouts
import qs.Commons
import qs.Commons as Commons
import "PanelLayoutModel.js" as PanelLayout
import "SettingsModel.mjs" as Settings

Column {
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
  readonly property bool ownsKeys: openPopups > 0
  function closeEditors() {
    addWidgetChoice.close()
    addZoneChoice.close()
    for (var i = 0; i < zoneCards.count; i++) {
      var z = zoneCards.itemAt(i)
      if (z) z.closeEditors()
    }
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

  spacing: Design.gap.medium
  visible: available

  SectionHeading {
    width: root.width
    title: root.strings.t("settings.panelLayout.title")
  }

  PlainText {
    width: root.width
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
      function closeEditors() {
        for (var i = 0; i < widgetRows.count; i++) {
          var row = widgetRows.itemAt(i)
          if (row && row.zoneDropdown) row.zoneDropdown.close()
        }
      }
      objectName: "panelZone-" + modelData
      width: root.width
      color: Design.surface
      radius: Design.cardRadius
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
    width: root.width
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
