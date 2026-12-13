import QtQuick
import QtTest
import Quickshell
import qs.Commons
import "gshulga.island/plugin" as Island
import "gshulga.island-bar" as Adapter

ShellRoot {
  QtObject {
    id: host
    property var config: ({
      position: "top",
      layout: { left: [{ id: "omarchy.workspaces" }], right: [
        { id: "gshulga.island", format: "HH:mm", hoverDelay: 120, weatherEnabled: false,
          notificationDuration: 1000, clockLayout: [], osdModes: false }
      ] }
    })

    function updateEntryInline(id, entry) {
      if (id !== "gshulga.island") return false
      var next = JSON.parse(JSON.stringify(config))
      var replaced = false
      for (var sec of ["left", "centerBegin", "center", "centerEnd", "right", "tray"]) {
        if (!Array.isArray(next.layout[sec])) continue
        for (var i = 0; i < next.layout[sec].length; i++) {
          var item = next.layout[sec][i]
          if (item === id || (item && item.id === id)) {
            next.layout[sec][i] = entry
            replaced = true
          }
        }
      }
      if (!replaced) next.layout.right = [entry]
      config = next
      return true
    }
    function mutateShellConfig(mutate) {
      const next = {bar: JSON.parse(JSON.stringify(config))}
      mutate(next)
      config = next.bar
    }
    function firstPartyServiceFor(id) { return null }
  }

  Component {
    id: demoHostedWidget
    Item {
      property var bar: null
      property string moduleName: ""
      property var settings: ({})
      property string fixedEdge: ""
      property bool inTraySection: false
      implicitWidth: 22
      implicitHeight: 18
      width: implicitWidth
      height: implicitHeight
    }
  }
  QtObject {
    id: mockWidgetRegistry
    readonly property var widgets: ({
      "demo.badge": { component: demoHostedWidget, metadata: { name: "Demo Badge" } }
    })
    function metadataFor(id) { return widgets[id] ? widgets[id].metadata : null }
    function availableIds() { return Object.keys(widgets) }
  }

  Island.Service { id: service }
  Adapter.Bar { id: bar; shell: host; barConfig: host.config; barWidgetRegistry: mockWidgetRegistry }

  TestCase {
    id: test
    when: false

    function run() {
      try {
        tryVerify(() => bar.moduleWidgets("gshulga.island").length === Quickshell.screens.length, 1000)
        const widget = bar.moduleWidgets("gshulga.island")[0]
        verify(!!widget, "Island is missing from the output")
        compare(widget.service, service, "The existing service must power the standalone Island")
        compare(widget.configuredFormat, "HH:mm")
        compare(widget.fixedEdge, "center")
        compare(bar.moduleWidgets("omarchy.workspaces").length, 0)
        const pill = widget.parent
        const strip = pill.parent
        tryVerify(() => pill.width > 0 && pill.height > 0, 1000)
        verify(Math.abs(pill.x + pill.width / 2 - strip.width / 2) <= 1)
        verify(pill.y > 0 && pill.y + pill.height === strip.height)
        const compactWidth = pill.width
        widget.updateSetting("format", "dddd d MMMM yyyy HH:mm")
        tryVerify(() => pill.width > compactWidth + 30)
        widget.updateSetting("format", "HH:mm")
        tryCompare(pill, "width", compactWidth)
        verify(service.indicators.showOsd('{"icon":"audio-volume-high","value":50,"max":100}'))
        tryVerify(() => pill.width > compactWidth + 30)
        service.indicators.hideOsd()
        tryCompare(pill, "width", compactWidth)

        const popup = findChild(widget, "islandPopup")
        const clock = findChild(widget, "islandClock")
        const label = findChild(clock, "islandClockText")
        const idleMargin = label.mapToItem(pill, 0, 0).x
        widget.updateSetting("clockLayout", [{id:"dnd", kind:"indicator", side:"right"}])
        service.setDoNotDisturb(true)
        tryVerify(() => pill.width > compactWidth + 10)
        tryVerify(() => Math.abs(label.mapToItem(pill, 0, 0).x - idleMargin) <= 1,
          1000, "A right indicator should leave the left padding intact")
        service.setDoNotDisturb(false)
        tryCompare(pill, "width", compactWidth)
        mouseClick(clock)
        verify(widget.pinned, "Clicking the clock must pin the popup")
        verify(popup.pinned)
        tryVerify(() => popup.drawnWidth > compactWidth && popup.drawnWidth < popup.layoutWidth - 2)
        tryCompare(popup, "shown", 1)
        compare(pill.opacity, 0)
        compare(findChild(popup.contentItem, "islandPopupCard").y, pill.y)
        const outside = findChild(popup.contentItem, "islandOutside")
        mouseClick(outside, 2, 2)
        verify(!widget.pinned, "Clicking outside the capsule popup should dismiss it")
        tryCompare(pill, "opacity", 1)
        tryCompare(popup, "visible", false)
        compare(pill.width, compactWidth)

        const pages = findChild(widget, "islandPopupPages")
        // Parked Calendar and Weather pages may have no measured height yet.
        for (const index of [2, 3]) pages.pageObject(index).stableHeight = 0
        widget.openControls()
        const viewport = findChild(widget, "overviewScroll")
        tryVerify(() => widget.controlsMode && !!viewport)
        tryVerify(() => viewport.height > 100 && popup.drawnHeight > viewport.y + 100,
          1200, "The Controls grid must size the popup even when sibling pages are unmeasured")
        const audioTile = findChild(viewport, "controlOpen-audio")
        verify(!!audioTile && audioTile.visible)
        audioTile.clicked()
        const controlPanel = findChild(viewport, "islandNativeControl")
        tryVerify(() => controlPanel && controlPanel.visible && !!controlPanel.item, 3500)
        tryVerify(() => controlPanel.height >= Island.Design.controlHeight && popup.drawnHeight > 100,
          1200, "The embedded Controls panel must have room to display inside the popup")
        const otherWidget = bar.moduleWidgets("gshulga.island").find(candidate=>candidate!==widget)
        if (otherWidget) {
          service.latestT3 = {id:"background-request", title:"Background request", project:"Island",
            status:"working", requestId:"question", request:null, summary:""}
          service.t3TargetScreen = otherWidget.screenName
          service.t3Arrival()
          wait(100)
          verify(widget.pinned && popup.open && controlPanel.visible, "An event on another monitor replaced pinned details")
          verify(!findChild(otherWidget, "islandPopup").open)
          compare(service.latestT3.id, "background-request")
          service.latestT3 = null
        }
        widget.close()
        tryCompare(popup, "visible", false)

        widget.toggleHover()
        tryCompare(popup, "shown", 1)
        compare(pill.opacity, 1, "Hover preview should keep the clock visible")
        widget.toggleHover()
        tryCompare(popup, "visible", false)

        service.latestDownload = {
          key: "download-fixture", app: "Island", summary: "Download fixture",
          body: "Ready to open", ts: Date.now() / 1000, downloadPath: "/tmp/example.zip",
          filename: "example.zip", active: false, downloadedBytes: 1024
        }
        service.downloadsState.downloads = [service.latestDownload]
        service.downloadAlert = true
        service.downloadTargetScreen = widget.screenName
        service.arrival++
        verify(!widget.pinned && popup.open, "The notification should open its own card")
        tryVerify(() => popup.drawnWidth > compactWidth && popup.drawnWidth < popup.layoutWidth - 2)
        tryCompare(popup, "shown", 1)
        compare(pill.opacity, 0)
        verify(!!findChild(widget,"islandToastWaves").sourceIcon, "The download pulse should start at its icon")
        for (const other of bar.moduleWidgets("gshulga.island")) {
          if (other !== widget) compare(other.parent.opacity, 1)
        }

        const shortWidth = popup.drawnWidth
        const shortNotice = service.latestDownload
        service.latestDownload = Object.assign({}, shortNotice, {filename:"A considerably longer notification file name that takes more room.zip"})
        service.arrival++
        tryVerify(() => popup.drawnWidth > shortWidth + 2 && popup.drawnWidth < popup.layoutWidth - 2)
        const stoppedWidth=popup.drawnWidth
        const center=popup.cardOrigin.x+stoppedWidth/2
        service.latestDownload=shortNotice
        service.arrival++
        verify(Math.abs(popup.drawnWidth-stoppedWidth)<=1 && popup.shown===1,
          "Interrupting a resize should preserve the visible contour")
        tryVerify(() => Math.abs(popup.drawnWidth-shortWidth)<=1)
        verify(Math.abs(popup.cardOrigin.x+popup.drawnWidth/2-center)<=1, "The event card shifted away from its center")
        service.latestDownload = Object.assign({}, shortNotice, {filename:"A considerably longer notification file name that takes more room.zip"})
        service.arrival++
        tryVerify(() => popup.drawnWidth >= popup.layoutWidth - 1 && popup.drawnWidth > shortWidth + 30)
        compare(popup.shown, 1)
        compare(pill.opacity, 0)
        const longWidth = popup.drawnWidth
        service.latestDownload = shortNotice
        service.arrival++
        tryVerify(() => popup.drawnWidth < longWidth - 2 && popup.drawnWidth > shortWidth + 2)
        tryVerify(() => Math.abs(popup.drawnWidth - shortWidth) <= 1)
        compare(popup.shown, 1)

        tryCompare(popup, "open", false)
        tryVerify(() => popup.drawnWidth > compactWidth && popup.drawnWidth < popup.layoutWidth - 2)
        const returningWidth = popup.drawnWidth
        service.arrival++
        verify(Math.abs(popup.drawnWidth - returningWidth) <= 1,
          "Reopening changed the width from " + returningWidth + " to " + popup.drawnWidth)
        tryCompare(popup, "shown", 1)
        const folderButton = findChild(pages, "downloadOpenFolder")
        verify(folderButton && folderButton.visible)
        mouseClick(folderButton, folderButton.width / 2, folderButton.height / 2, Qt.RightButton)
        verify(!popup.open, "Right-clicking a download action should dismiss the toast immediately")
        compare(service.downloads[0].key, shortNotice.key, "Dismissing the toast should keep the download")
        tryCompare(pill, "opacity", 1)
        tryCompare(popup, "visible", false)
        service.latestT3 = {id:"activity-fixture", title:"Activity fixture", project:"Island",
          status:"completed", requestId:"", request:null, summary:""}
        service.t3TargetScreen = widget.screenName
        service.t3Arrival()
        tryCompare(popup, "shown", 1)
        const activityCard = findChild(pages, "t3ActivityToast")
        verify(activityCard && activityCard.visible)
        mouseClick(activityCard, activityCard.width / 2, activityCard.height / 2, Qt.RightButton)
        verify(!popup.open, "Right-clicking a T3 activity should dismiss its popup")
        compare(service.latestT3.id, "activity-fixture")
        tryCompare(popup, "visible", false)

        const notifications=service.notifications
        const batch=[1,2,3].map(index=>({key:"message-"+index,app:"Island fixture",summary:"Message "+index,
          body:"",ts:Date.now()/1000+index}))
        notifications.entries=batch
        notifications.latest=batch[2]
        notifications.targetScreen=widget.screenName
        notifications.toastKeys=batch.map(entry=>entry.key)
        notifications.arrival++
        tryCompare(popup,"shown",1)
        let count=findChild(pages,"notificationBatch")
        tryVerify(()=>count && count.visible)
        verify(count.text.includes("3"),"The toast should show an accessible count of the series")
        mouseClick(count)
        tryCompare(pages,"detailPage","notifications")
        compare(service.activeEntries.length,3)
        widget.close()
        tryCompare(popup,"visible",false)
        notifications.entries=[]
        notifications.latest=null

        const handlers = IpcRegistry.handlers.filter(handler => handler.target === "island" && handler.enabled)
        compare(handlers.length, 1, "IPC should be shared across outputs")
        verify(IpcRegistry.call("island", "open", []).ran)
        verify(JSON.parse(IpcRegistry.call("island", "status", []).output).pinned)
        verify(IpcRegistry.call("island", "close", []).ran)

        widget.updateSetting("hoverDelay", 300)
        compare(host.config.layout.right[0].hoverDelay, 300)
        widget.updateSetting("verticalFormat", "HH\nmm")
        widget.openSettings()
        tryVerify(() => !!Island.IslandSettingsWindow.view)
        const settings = Island.IslandSettingsWindow.view
        findChild(settings, "settingsTab-panel").clicked()
        const placement = findChild(settings, "setting-panelPosition")
        verify(!!placement, "Panel settings should offer an edge selector")
        const shape = findChild(settings, "setting-panelShape")
        const background = findChild(settings, "setting-panelBackground")
        verify(!!shape && !!background)
        shape.changed("notch")
        tryVerify(() => pill.y === 0 && findChild(pill, "islandNotchBackdrop").visible)
        const notch = findChild(pill, "islandNotchBackdrop")
        compare(notch.topLeftRadius, 0)
        compare(notch.topRightRadius, 0)
        verify(bar.summonBarWidget("gshulga.island"))
        tryCompare(popup, "shown", 1)
        const notchCard = findChild(popup.contentItem, "islandPopupCard")
        const notchShape = findChild(popup.contentItem, "islandPopupNotchShape")
        compare(notchCard.y, 0, "Notch popups must attach flush to the screen edge")
        verify(notchShape && notchShape.visible, "Notch popups must render the unified notch silhouette")
        verify(bar.hideBarWidget("gshulga.island"))
        tryCompare(popup, "visible", false)
        shape.changed("bar")
        const backdrop = findChild(strip, "islandBarBackdrop")
        verify(backdrop.visible && backdrop.width === strip.width && pill.width < backdrop.width)
        verify(bar.summonBarWidget("gshulga.island"))
        tryCompare(popup, "shown", 1)
        verify(backdrop.visible && backdrop.opacity === 1 && pill.opacity === 1,
          "Full bar mode must keep the bar visible when popups or alerts open")
        verify(bar.hideBarWidget("gshulga.island"))
        tryCompare(popup, "visible", false)
        background.changed("oledBlack")
        compare(backdrop.color, Qt.rgba(0,0,0,1))
        background.changed("transparent")
        compare(backdrop.color.a, 0)
        background.changed("hyprland")
        tryVerify(() => Math.abs(backdrop.color.a - 0.6) < 0.01)
        shape.changed("pill")
        background.changed("theme")
        compare(host.config.layout.right[0].panelShape, "pill")
        compare(host.config.layout.right[0].panelBackground, "theme")
        const autoHide = findChild(settings, "setting-panelAutoHide")
        verify(!!autoHide, "Panel settings should expose auto-hide toggle")
        const panelWin = widget.QsWindow.window
        widget.updateSetting("panelAutoHide", true)
        tryVerify(() => panelWin.exclusiveZone === 0 && findChild(strip, "islandAutoHideHotEdge").visible)
        widget.updateSetting("panelAutoHide", false)
        tryVerify(() => panelWin.exclusiveZone > 0)
        widget.updateSetting("panelHostBarWidgets", true)
        const layoutEditor = findChild(settings, "panelLayoutEditor")
        tryVerify(() => !!findChild(settings, "panelLayoutEditor"))
        verify(bar.moveBarWidget("demo.badge", "centerBegin"))
        const centerBeginWing = findChild(strip, "islandPanelCenterBeginWing")
        const centerEndWing = findChild(strip, "islandPanelCenterEndWing")
        const leftWing = findChild(strip, "islandPanelLeftWing")
        const rightWing = findChild(strip, "islandPanelRightWing")
        tryVerify(() => centerBeginWing.visible && centerBeginWing.x + centerBeginWing.width <= pill.x)
        compare(bar.moduleWidgets("demo.badge").length, Quickshell.screens.length)
        // Drag directly on the bar from centerBegin to centerEnd.
        panelWin.beginWidgetDrag("demo.badge", "centerBegin", centerBeginWing, Qt.point(8, 8))
        verify(panelWin.widgetDragging && findChild(strip, "islandBarDragGhost").visible)
        panelWin.updateWidgetDrag(Qt.point(pill.x + pill.width + 40, pill.y + pill.height / 2))
        compare(panelWin.dragTargetZone, "centerEnd")
        panelWin.finishWidgetDrag()
        tryVerify(() => !centerBeginWing.visible && centerEndWing.visible && centerEndWing.x >= pill.x + pill.width)
        // Drag inside PanelLayoutEditor from centerEnd to left.
        const editor = findChild(settings, "panelLayoutEditor")
        const leftZoneCard = findChild(editor, "panelZone-left")
        const leftZonePt = leftZoneCard.mapToItem(editor, leftZoneCard.width / 2, leftZoneCard.height / 2)
        editor.beginDrag("demo.badge", leftZoneCard, Qt.point(10, 10))
        verify(editor.dragging && findChild(editor, "panelEditorDragGhost").visible)
        editor.updateDrag(leftZonePt)
        compare(editor.dragTargetZone, "left")
        editor.finishDrag()
        tryVerify(() => !centerEndWing.visible && leftWing.visible && leftWing.x < pill.x)
        verify(bar.removeBarWidget("demo.badge"))
        tryVerify(() => !leftWing.visible)
        widget.updateSetting("panelHostBarWidgets", false)
        compare(placement.value, "top")
        placement.changed("left")
        tryCompare(widget, "configuredFormat", "HH\nmm")
        compare(host.config.position, "left")
        compare(widget.settings.hoverDelay, 300)
        tryVerify(() => pill.x > 0 && pill.x + pill.width === strip.width)
        verify(Math.abs(pill.y + pill.height / 2 - strip.height / 2) <= 1)
        Island.IslandSettingsWindow.close()

        Style.reduceMotion = true
        verify(bar.summonBarWidget("gshulga.island"))
        tryCompare(popup, "shown", 1)
        compare(pill.opacity, 0)
        verify(bar.hideBarWidget("gshulga.island"))
        compare(pill.opacity, 1)
        compare(popup.visible, false)

        verify(bar.summonBarWidget("gshulga.island"))
        bar.barHidden = true
        verify(!widget.visible && !widget.pinned)
        bar.barHidden = false
        verify(widget.visible)
        console.log("ISLAND_NATIVE_BAR_PASS")
      } catch (error) {
        console.log("ISLAND_NATIVE_BAR_FAIL", String(error), error.stack)
      }
      Qt.quit()
    }
  }
  Timer { interval: 250; running: true; onTriggered: test.run() }
}
