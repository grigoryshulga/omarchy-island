import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "." as Island
import "PanelGeometry.js" as Geometry
import "PanelLayoutModel.js" as PanelLayout
import "SettingsModel.mjs" as Settings
import "DesignTokens.js" as Tokens

Item {
  id: root

  property var shell: null
  property var barConfig: ({})
  property var barWidgetRegistry: null
  readonly property bool sessionLocked: !!(shell && shell.sessionLocked)
  property string consoleMonitor: ""
  property string transparentContrast: ""
  property var displayCutouts: []

  readonly property string islandId: "gshulga.island"
  readonly property bool panelHostBarWidgets: islandSettings && islandSettings.panelHostBarWidgets === true
  readonly property bool panelWorkspaces: islandSettings && islandSettings.panelWorkspaces === true
  readonly property bool panelTray: islandSettings && islandSettings.panelTray === true
  readonly property bool panelActiveWindow: islandSettings && islandSettings.panelActiveWindow === true
  readonly property bool panelCamera: islandSettings && islandSettings.panelCamera === true
  readonly property var hostedZones: PanelLayout.resolveZones(
    barConfig && barConfig.layout ? barConfig.layout : ({}),
    islandId,
    {
      hostBarWidgets: panelHostBarWidgets,
      panelShape: panelShape,
      panelWorkspaces: panelWorkspaces,
      panelTray: panelTray,
      panelActiveWindow: panelActiveWindow,
      panelCamera: panelCamera
    })
  readonly property var leftLayoutEntries: hostedZones.left
  readonly property var centerBeginEntries: hostedZones.centerBegin
  readonly property var centerEndEntries: hostedZones.centerEnd
  readonly property var rightLayoutEntries: hostedZones.right
  function entryId(entry) { return PanelLayout.entryId(entry) }
  function entrySettings(entry) { return PanelLayout.entrySettings(entry) }
  function moveBarWidget(id, targetZone, targetIndex) {
    if (!shell || typeof shell.mutateShellConfig !== "function") return false
    var result = shell.mutateShellConfig(config => {
      if (!config.bar) config.bar = {}
      config.bar.layout = PanelLayout.moveWidget(config.bar.layout, id, targetZone, targetIndex, root.islandId)
    })
    return result !== false
  }
  function reorderBarWidget(id, delta) {
    if (!shell || typeof shell.mutateShellConfig !== "function") return false
    var result = shell.mutateShellConfig(config => {
      if (!config.bar) config.bar = {}
      config.bar.layout = PanelLayout.reorderWidget(config.bar.layout, id, delta, root.islandId)
    })
    return result !== false
  }
  function removeBarWidget(id) {
    if (!shell || typeof shell.mutateShellConfig !== "function") return false
    var result = shell.mutateShellConfig(config => {
      if (!config.bar) config.bar = {}
      config.bar.layout = PanelLayout.removeWidget(config.bar.layout, id, root.islandId)
    })
    return result !== false
  }
  function barWidgetTitle(id) {
    var meta = barWidgetRegistry && typeof barWidgetRegistry.metadataFor === "function"
      ? barWidgetRegistry.metadataFor(id) : null
    return PanelLayout.displayName(id, meta)
  }
  function availableBarWidgets() {
    if (!barWidgetRegistry) return []
    var ids = typeof barWidgetRegistry.availableIds === "function"
      ? barWidgetRegistry.availableIds()
      : (barWidgetRegistry.widgets ? Object.keys(barWidgetRegistry.widgets) : [])
    var placed = {}
    placed[islandId] = true
    var layout = barConfig && barConfig.layout ? barConfig.layout : ({})
    for (var s = 0; s < PanelLayout.SECTIONS.length; s++) {
      var list = Array.isArray(layout[PanelLayout.SECTIONS[s]]) ? layout[PanelLayout.SECTIONS[s]] : []
      for (var i = 0; i < list.length; i++) {
        var pid = PanelLayout.entryId(list[i])
        if (pid) placed[pid] = true
      }
    }
    var out = []
    for (var j = 0; j < ids.length; j++) {
      var wid = String(ids[j] || "")
      if (!wid || placed[wid]) continue
      out.push({ id: wid, name: barWidgetTitle(wid) })
    }
    out.sort(function(a, b) { return a.name.localeCompare(b.name) })
    return out
  }
  property bool traySectionDragActive: false
  property bool traySectionPopoutOpen: false
  property var clickTargets: []
  readonly property var layoutConfig: barConfig && barConfig.layout ? barConfig.layout : ({})
  function registerClickTarget(target) {}
  function unregisterClickTarget(target) {}
  function notePopoutCard(card) {}
  function popoutCardFor(owner) { return null }
  function switchPanelFrom(owner, direction) { return false }
  function targetBelongsToWindow(target, window) {
    return !!target && !!window && !!target.QsWindow && target.QsWindow.window === window
  }
  readonly property var panelHotkeys: [
    "omarchy.audio", "omarchy.bluetooth", "omarchy.network", "omarchy.monitor",
    "omarchy.power", "omarchy.elsewhen", "omarchy.weather", "omarchy.clock", "omarchy.agents"
  ]
  readonly property var islandSettings: {
    const layout = barConfig.layout || {}
    for (const section of Util.barSections) {
      const entries = Array.isArray(layout[section]) ? layout[section] : []
      for (const entry of entries) {
        if (entry === islandId) return { id: islandId }
        if (entry && entry.id === islandId) return entry
      }
    }
    return {}
  }
  readonly property string position: Geometry.positions.includes(barConfig.position) ? barConfig.position : "top"
  readonly property bool vertical: Geometry.vertical(position)
  readonly property int baseBarSize: vertical ? Style.bar.sizeVertical : Style.bar.sizeHorizontal
  readonly property string panelShape: Settings.get(islandSettings, "panelShape")
  readonly property string panelBackground: Settings.get(islandSettings, "panelBackground")
  readonly property bool panelAutoHide: Settings.get(islandSettings, "panelAutoHide")
  readonly property var islandMetrics: Geometry.islandMetrics(panelShape, baseBarSize, vertical, Style.cornerRadius, Design.gap.medium, Design.gap.small)
  readonly property int barSize: islandMetrics.thickness
  readonly property int edgeInset: islandMetrics.edgeInset
  readonly property real pillRadius: islandMetrics.radius
  readonly property real notchShoulderRadius: islandMetrics.shoulderRadius
  readonly property real pillEndPadding: islandMetrics.endPadding
  readonly property real pillMinCoreLength: islandMetrics.minCoreLength
  readonly property real pillMinVerticalLength: islandMetrics.minVerticalLength
  readonly property real wingPadding: islandMetrics.wingPadding
  readonly property real wingRadius: islandMetrics.wingRadius
  readonly property int panelSize: barSize + edgeInset
  readonly property var screenBarSizes: {
    const sizes = {}
    for (const screen of Quickshell.screens) sizes[screen.name] = panelSize
    return sizes
  }
  readonly property string fontFamily: Style.font.family
  readonly property color barForeground: {
    if (panelBackground === "oledBlack") return Design.color(Tokens.readable(Commons.Color.bar.text, background, 7))
    if (panelBackground === "transparent" && transparentContrast === "dark") return "#111111"
    if (panelBackground === "transparent" && transparentContrast === "light") return "#ffffff"
    return Commons.Color.bar.text
  }
  readonly property color foreground: barForeground
  readonly property color background: {
    const theme = Commons.Color.bar.background
    switch (panelBackground) {
    case "oledBlack": return "black"
    case "transparent": return Qt.rgba(theme.r, theme.g, theme.b, 0)
    case "hyprland": return Qt.rgba(theme.r, theme.g, theme.b, hyprlandOpacity)
    default: return theme
    }
  }
  readonly property color urgent: Commons.Color.bar.active
  readonly property bool foregroundAnimationEnabled: !Style.reduceMotion
  readonly property bool transparent: panelBackground === "transparent"

  property bool barHidden: false
  property real hyprlandOpacity: 1
  property var activePopout: null
  property Item tooltipTarget: null
  property string tooltipText: ""

  function setPosition(edge) {
    if (shell && edge !== position && Geometry.positions.includes(edge))
      shell.mutateShellConfig(config => { config.bar.position = edge })
  }

  function drawn() {
    return panels.instances.length > 0 && panels.instances.every(panel =>
      panel.visible || root.barHidden || panel.fullscreen)
  }

  function cycleBackground() {
    const order = ["theme", "hyprland", "transparent", "oledBlack"]
    const next = order[(order.indexOf(panelBackground) + 1) % order.length]
    const widget = islandForIpc(false)
    if (widget) widget.updateSetting("panelBackground", next)
    return next
  }

  function panelWidgetIdAt(region, index) {
    const slot = Math.round(Number(index)) - 1
    if (slot < 0 || slot >= panelHotkeys.length) return ""
    return panelHotkeys[slot]
  }

  function notchFloorFor(screen) {
    if (vertical || position !== "top" || !screen || !Array.isArray(displayCutouts)) return 0
    for (let i = 0; i < displayCutouts.length; i++) {
      const entry = displayCutouts[i]
      if (!entry || !entry.height) continue
      if (entry.output && entry.output !== screen.name) continue
      const scale = screen.devicePixelRatio || 1
      return Math.ceil(Number(entry.height) / scale)
    }
    return 0
  }

  function thicknessFor(screen) {
    if (vertical || !screen) return barSize
    return Math.max(barSize, notchFloorFor(screen))
  }

  function requestPopout(owner) {
    if (activePopout && activePopout !== owner) activePopout.close()
    activePopout = owner
  }

  function releasePopout(owner) {
    if (activePopout === owner) activePopout = null
  }

  function moduleWidgets(id) {
    if (id === islandId) return panels.instances.map(panel => panel.widget)
    var found = []
    for (var i = 0; i < panels.instances.length; i++) {
      var panel = panels.instances[i]
      if (!panel || typeof panel.hostedWidgets !== "function") continue
      var items = panel.hostedWidgets(id)
      for (var j = 0; j < items.length; j++) found.push(items[j])
    }
    return found
  }

  function hostedWidgetForScreen(id) {
    var list = moduleWidgets(id)
    if (!list.length) return null
    var focusedScreen = Hyprland.focusedMonitor ? Hyprland.focusedMonitor.name : ""
    return list.find(w => w.QsWindow && w.QsWindow.window && w.QsWindow.window.screen && w.QsWindow.window.screen.name === focusedScreen) || list[0]
  }

  function islandForIpc(preferFocused) {
    const widgets = moduleWidgets(islandId)
    const focusedScreen = Hyprland.focusedMonitor ? Hyprland.focusedMonitor.name : ""
    const focused = widgets.find(widget => widget.screenName === focusedScreen)
    const opened = widgets.find(widget => widget.opened)
    return (preferFocused ? (focused || opened) : (opened || focused)) || widgets[0]
  }

  function openMappedWidget(widget, id) {
    switch (id) {
    case islandId: widget.open(); return true
    case "omarchy.audio": widget.openModuleDetails("controls", { section: "audio" }); return true
    case "omarchy.bluetooth": widget.openModuleDetails("controls", { section: "bluetooth" }); return true
    case "omarchy.monitor": widget.openModuleDetails("controls", { section: "monitors" }); return true
    case "omarchy.network": widget.openModuleDetails("controls", { section: "network" }); return true
    case "omarchy.power": widget.openModuleDetails("controls", { section: "plugin:omarchy.power" }); return true
    case "omarchy.agents": widget.openModuleDetails("agentLimits"); return true
    case "omarchy.clock": widget.openCalendar(); return true
    case "omarchy.elsewhen": widget.openModuleDetails("timers", { tab: "world" }); return true
    case "omarchy.weather": widget.openWeather(); return true
    default: return false
    }
  }

  function summonBarWidget(id) {
    if (id !== islandId) {
      var hosted = hostedWidgetForScreen(id)
      if (hosted && typeof hosted.open === "function") { hosted.open(); return true }
    }
    const widget = islandForIpc(true)
    if (!widget) return false
    return openMappedWidget(widget, id)
  }

  function hideBarWidget(id) {
    if (id !== islandId) {
      var hosted = hostedWidgetForScreen(id)
      if (hosted && typeof hosted.close === "function") { hosted.close(); return true }
    }
    const widget = islandForIpc(false)
    if (!widget) return false
    if (id !== islandId && panelHotkeys.indexOf(id) < 0) return false
    widget.close()
    return true
  }

  function isBarWidgetOpen(id) {
    if (id !== islandId) {
      var hosted = hostedWidgetForScreen(id)
      if (hosted && "opened" in hosted) return !!hosted.opened
    }
    const widget = islandForIpc(false)
    if (!widget || !widget.opened) return false
    if (id === islandId) return true
    if (id === "omarchy.clock") return widget.calendarMode
    if (id === "omarchy.weather") return widget.weatherMode
    if (id === "omarchy.audio" || id === "omarchy.bluetooth" || id === "omarchy.monitor" || id === "omarchy.network" || id === "omarchy.power") return widget.controlsMode
    if (id === "omarchy.agents") return widget.detailPage === "agentLimits"
    if (id === "omarchy.elsewhen") return widget.detailPage === "timers"
    return panelHotkeys.indexOf(id) >= 0 && widget.opened
  }

  function registryComponentFor(id) {
    if (!barWidgetRegistry || !barWidgetRegistry.widgets) return null
    const entry = barWidgetRegistry.widgets[id]
    return entry && entry.component ? entry.component : null
  }

  function bindFirstPartyServices() {
    const svc = Preferences.service
    if (!svc || !shell || typeof shell.firstPartyServiceFor !== "function") return
    if (svc.indicators) {
      if ("nightLightService" in svc.indicators) svc.indicators.nightLightService = shell.firstPartyServiceFor("omarchy.nightlight")
      if ("idleService" in svc.indicators) svc.indicators.idleService = shell.firstPartyServiceFor("omarchy.idle")
      if ("remoteService" in svc.indicators) svc.indicators.remoteService = shell.firstPartyServiceFor("omarchy.remote-session")
    }
    if (svc.mediaState && "nativeMediaService" in svc.mediaState) {
      svc.mediaState.nativeMediaService = shell.firstPartyServiceFor("omarchy.media")
    }
  }

  onShellChanged: bindFirstPartyServices()
  onSessionLockedChanged: {
    if (sessionLocked) panels.instances.forEach(panel => panel.widget.close())
    if (Preferences.service && Preferences.service.notifications && "sessionLocked" in Preferences.service.notifications) {
      Preferences.service.notifications.sessionLocked = sessionLocked
    }
  }
  Connections {
    target: Preferences
    function onServiceChanged() { root.bindFirstPartyServices() }
  }

  // Embedded native panels use the same command interface as on the stock bar.
  function run(command) {
    if (command) Util.execDetached(command)
  }

  function showTooltip(target, text) {
    tooltipDelay.stop()
    tooltipTarget = target
    tooltipText = ""
    if (text) tooltipDelay.restart()
  }

  function hideTooltip(target) {
    if (tooltipTarget !== target) return
    tooltipDelay.stop()
    tooltipTarget = null
    tooltipText = ""
  }

  Timer {
    id: tooltipDelay
    interval: 400
    onTriggered: if (root.tooltipTarget && root.tooltipTarget.tooltipHovered)
      root.tooltipText = root.tooltipTarget.tooltipText
  }

  Process {
    id: hiddenProbe
    running: true
    command: ["test", "-f", togglesFile.path + "/bar-off"]
    onExited: code => { root.barHidden = code === 0 }
  }

  FileView {
    id: togglesFile
    path: Quickshell.env("HOME") + "/.local/state/omarchy/toggles"
    watchChanges: true
    printErrors: false
    onFileChanged: hiddenProbe.running = true
  }

  ShellIpc {
    target: "omarchy.bar"
    function syncHidden(): void { hiddenProbe.running = true }
  }
  IslandIpc { widget: root.islandForIpc(false); focusedWidget: root.islandForIpc(true) }
  ShellIpc {
    target: "omarchy.clock"
    function resync(): void { root.moduleWidgets(root.islandId).forEach(w => w.resyncClock()) }
    function refresh(): void { root.moduleWidgets(root.islandId).forEach(w => w.resyncClock()) }
    function cycleFormat(): void { const w = root.islandForIpc(true); if (w) w.cycleClockFormat() }
    function toggleWeekStart(): void {
      const w = root.islandForIpc(true)
      if (!w) return
      const cur = Settings.get(w.settings, "calendarWeekStart")
      w.updateSetting("calendarWeekStart", cur === "sunday" ? "monday" : "sunday")
    }
    function open(): void { const w = root.islandForIpc(true); if (w) w.openCalendar() }
    function close(): void { const w = root.islandForIpc(false); if (w) w.close() }
    function toggle(): void { const w = root.islandForIpc(false); if (w) w.toggleCalendar() }
  }

  FileView {
    id: cutoutsFile
    path: "/usr/share/omarchy-platform/display-cutouts.json"
    watchChanges: true
    printErrors: false
    function parse(raw) {
      try { const data = JSON.parse(raw); return Array.isArray(data) ? data : (data && Array.isArray(data.cutouts) ? data.cutouts : []) }
      catch (e) { return [] }
    }
    onLoaded: root.displayCutouts = parse(text())
    onLoadFailed: root.displayCutouts = []
    onFileChanged: reload()
  }

  function refreshOpacity() {
    if (panelBackground === "hyprland") opacityQuery.running = true
    if (panelBackground === "transparent") contrastQuery.running = true
    else transparentContrast = ""
  }
  Component.onCompleted: { refreshOpacity(); bindFirstPartyServices() }
  onPanelBackgroundChanged: refreshOpacity()
  Process {
    id: opacityQuery
    command: ["hyprctl", "-j", "getoption", "decoration:active_opacity"]
    stdout: StdioCollector {
      onStreamFinished: root.hyprlandOpacity = Geometry.parseOpacity(text, root.hyprlandOpacity)
    }
  }
  Process {
    id: contrastQuery
    command: ["omarchy-bar-text-color"]
    stdout: StdioCollector {
      onStreamFinished: {
        const value = text.trim().toLowerCase()
        root.transparentContrast = (value === "dark" || value === "light") ? value : ""
      }
    }
  }

  Connections {
    target: Hyprland
    function onRawEvent(event) {
      const name = event ? String(event.name || "") : ""
      if (name === "fullscreen" || name === "activewindowv2" || name === "moveworkspacev2" || name === "openwindow" || name === "closewindow") {
        Hyprland.refreshToplevels()
        Hyprland.refreshWorkspaces()
      } else if (name === "activespecial") {
        const data = String(event.data || "")
        const comma = data.lastIndexOf(",")
        const ws = comma >= 0 ? data.slice(0, comma) : data
        const mon = comma >= 0 ? data.slice(comma + 1) : ""
        if (ws === "special:qconsole") root.consoleMonitor = mon
        else if (root.consoleMonitor === mon) root.consoleMonitor = ""
        Hyprland.refreshMonitors()
        Hyprland.refreshToplevels()
      } else if (name === "configreloaded") {
        root.refreshOpacity()
      }
    }
  }

  Variants {
    id: panels
    model: Quickshell.screens

    PanelWindow {
      id: panel
      required property var modelData
      readonly property alias widget: island
      readonly property var monitor: Hyprland.monitorFor(screen)
      readonly property real screenBarSize: root.thicknessFor(screen)
      readonly property real screenPanelSize: screenBarSize + root.edgeInset
      readonly property bool consoleActive: root.consoleMonitor !== "" && root.consoleMonitor === (screen ? screen.name : "")
      readonly property color panelSurfaceColor: consoleActive ? Commons.Color.bar.background : root.background
      readonly property bool fullscreen: {
        const activeId = monitor && monitor.activeWorkspace ? monitor.activeWorkspace.id : null
        const specialId = monitor && monitor.specialWorkspace ? monitor.specialWorkspace.id : null
        if (activeId === null && specialId === null) return false
        return Hyprland.toplevels.values.some(window =>
          window.workspace && (window.workspace.id === activeId || (specialId !== null && window.workspace.id === specialId))
          && window.lastIpcObject && (Number(window.lastIpcObject.fullscreen) & 2) !== 0)
      }
      readonly property bool showingPill: !root.barHidden && !fullscreen && !root.sessionLocked
      property string draggingWidgetId: ""
      property string dragSourceZone: ""
      property string dragTargetZone: ""
      property int dragTargetIndex: -1
      property point dragPoint: Qt.point(0, 0)
      readonly property bool widgetDragging: draggingWidgetId !== ""
      function slotBoundsFor(wing) {
        if (!wing || typeof wing.slotBounds !== "function") return []
        return wing.slotBounds(panel.contentItem)
      }
      function beginWidgetDrag(widgetId, sourceZone, sourceItem, localPoint) {
        if (!widgetId || !root.panelHostBarWidgets) return
        if (sourceItem && sourceItem.item && sourceItem.item.opened === true && typeof sourceItem.item.close === "function")
          sourceItem.item.close()
        root.hideTooltip(root.tooltipTarget)
        draggingWidgetId = widgetId
        dragSourceZone = sourceZone
        var pt = sourceItem ? sourceItem.mapToItem(panel.contentItem, localPoint.x, localPoint.y) : Qt.point(0, 0)
        updateWidgetDrag(pt)
      }
      function updateWidgetDrag(scenePoint) {
        if (!widgetDragging) return
        dragPoint = scenePoint
        var slotsByZone = {
          left: slotBoundsFor(leftWing),
          centerBegin: slotBoundsFor(centerBeginWing),
          centerEnd: slotBoundsFor(centerEndWing),
          right: slotBoundsFor(rightWing)
        }
        var drop = PanelLayout.resolveBarDrop(
          root.vertical ? scenePoint.y : scenePoint.x,
          root.vertical ? panel.height : panel.width,
          root.vertical ? pill.y : pill.x,
          root.vertical ? (pill.y + pill.height) : (pill.x + pill.width),
          slotsByZone,
          draggingWidgetId)
        dragTargetZone = drop.zone
        dragTargetIndex = drop.index
      }
      function finishWidgetDrag() {
        var id = draggingWidgetId
        var zone = dragTargetZone
        var index = dragTargetIndex
        cancelWidgetDrag()
        if (id && zone) root.moveBarWidget(id, zone, index)
      }
      function cancelWidgetDrag() {
        draggingWidgetId = ""
        dragSourceZone = ""
        dragTargetZone = ""
        dragTargetIndex = -1
      }
      readonly property bool revealWanted: !root.panelAutoHide || panel.widgetDragging || hotEdgeHover.hovered
        || leftWing.hovered || centerBeginWing.hovered || centerEndWing.hovered || rightWing.hovered
        || island.barPointerHovered || island.popupOpen || island.showOsd || island.showAlert || island.hoverOpen || island.pinned || root.activePopout !== null
      property bool revealHeld: false
      onRevealWantedChanged: {
        if (revealWanted) {
          autoHideGrace.stop()
          revealHeld = true
        } else if (root.panelAutoHide) {
          autoHideGrace.restart()
        } else {
          revealHeld = false
        }
      }
      Timer {
        id: autoHideGrace
        interval: 320
        onTriggered: if (!panel.revealWanted) panel.revealHeld = false
      }
      readonly property bool panelRevealed: !root.panelAutoHide || revealWanted || revealHeld
      property real revealProgress: panelRevealed ? 1 : 0
      Behavior on revealProgress {
        NumberAnimation {
          duration: Preferences.panelDuration(panel.panelRevealed ? 220 : 180)
          easing.type: Easing.OutCubic
        }
      }
      readonly property real autoHideTravel: panel.screenPanelSize + Style.space(4)
      readonly property real autoHideShiftX: root.vertical ? (root.position === "right" ? 1 : -1) * (1 - revealProgress) * autoHideTravel : 0
      readonly property real autoHideShiftY: root.vertical ? 0 : (root.position === "bottom" ? 1 : -1) * (1 - revealProgress) * autoHideTravel
      readonly property real autoHideOpacity: root.panelAutoHide ? Math.min(1, revealProgress * 1.4) : 1
      property bool remapping: false
      onShowingPillChanged: if (!showingPill) island.close()
      onScreenChanged: if (visible && !remapping) {
        remapping = true
        Qt.callLater(function() { if (panel) panel.remapping = false })
      }

      screen: modelData
      visible: !root.barHidden && !remapping
      color: "transparent"
      anchors {
        top: root.vertical || root.position === "top"
        bottom: root.vertical || root.position === "bottom"
        left: !root.vertical || root.position === "left"
        right: !root.vertical || root.position === "right"
      }
      implicitWidth: root.vertical ? panel.screenPanelSize : 0
      implicitHeight: root.vertical ? 0 : panel.screenPanelSize
      exclusionMode: ExclusionMode.Normal
      exclusiveZone: root.panelAutoHide ? 0 : panel.screenPanelSize
      WlrLayershell.namespace: "omarchy-bar"
      WlrLayershell.layer: root.panelAutoHide ? WlrLayer.Overlay : WlrLayer.Top
      mask: Region {
        regions: [
          Region { item: panel.widgetDragging ? panel.contentItem : null },
          Region { item: hotEdge.visible ? hotEdge : null },
          Region { item: panel.revealProgress > 0.05 && pill.visible && island.pillInteractive ? pill : null },
          Region { item: panel.revealProgress > 0.05 && leftWing.visible ? leftWing : null },
          Region { item: panel.revealProgress > 0.05 && centerBeginWing.visible ? centerBeginWing : null },
          Region { item: panel.revealProgress > 0.05 && centerEndWing.visible ? centerEndWing : null },
          Region { item: panel.revealProgress > 0.05 && rightWing.visible ? rightWing : null }
        ]
      }

      Item {
        id: hotEdge
        objectName: "islandAutoHideHotEdge"
        visible: root.panelAutoHide && panel.showingPill
        x: root.vertical ? (root.position === "right" ? parent.width - Style.space(4) : 0) : 0
        y: root.vertical ? 0 : (root.position === "bottom" ? parent.height - Style.space(4) : 0)
        width: root.vertical ? Style.space(4) : parent.width
        height: root.vertical ? parent.height : Style.space(4)
        HoverHandler { id: hotEdgeHover }
      }

      Rectangle {
        objectName: "islandBarBackdrop"
        anchors.fill: parent
        visible: root.panelShape === "bar" && panel.showingPill && (!root.panelAutoHide || panel.revealProgress > 0)
        opacity: panel.autoHideOpacity
        color: panel.panelSurfaceColor
        transform: Translate { x: panel.autoHideShiftX; y: panel.autoHideShiftY }
      }

      function hostedWidgets(id) {
        var out = []
        for (var w of [leftWing, centerBeginWing, centerEndWing, rightWing]) {
          var found = w.widgetsFor(id)
          for (var i = 0; i < found.length; i++) out.push(found[i])
        }
        return out
      }

      readonly property real centerWingGap: root.panelShape === "notch"
        ? root.notchShoulderRadius + Design.gap.small
        : root.panelShape === "pill" ? Design.gap.small : Design.gap.tight

      WidgetWing {
        id: leftWing
        objectName: "islandPanelLeftWing"
        hostPanel: panel
        zoneName: "left"
        entries: root.leftLayoutEntries
        fixedEdgeValue: "start"
        x: root.vertical ? (root.position === "left" ? root.edgeInset : 0) : Style.gapsOut
        y: root.vertical ? Style.gapsOut : (root.position === "top" ? root.edgeInset : 0)
      }

      WidgetWing {
        id: centerBeginWing
        objectName: "islandPanelCenterBeginWing"
        hostPanel: panel
        zoneName: "centerBegin"
        entries: root.centerBeginEntries
        fixedEdgeValue: "end"
        x: root.vertical
          ? (root.position === "left" ? root.edgeInset : 0)
          : Math.max(leftWing.visible ? leftWing.x + leftWing.width + Design.gap.small : Style.gapsOut,
                     pill.x - panel.centerWingGap - width)
        y: root.vertical
          ? Math.max(leftWing.visible ? leftWing.y + leftWing.height + Design.gap.small : Style.gapsOut,
                     pill.y - panel.centerWingGap - height)
          : (root.position === "top" ? root.edgeInset : 0)
      }

      WidgetWing {
        id: centerEndWing
        objectName: "islandPanelCenterEndWing"
        hostPanel: panel
        zoneName: "centerEnd"
        entries: root.centerEndEntries
        fixedEdgeValue: "start"
        x: root.vertical
          ? (root.position === "left" ? root.edgeInset : 0)
          : Math.min((rightWing.visible ? rightWing.x - Design.gap.small : parent.width - Style.gapsOut) - width,
                     pill.x + pill.width + panel.centerWingGap)
        y: root.vertical
          ? Math.min((rightWing.visible ? rightWing.y - Design.gap.small : parent.height - Style.gapsOut) - height,
                     pill.y + pill.height + panel.centerWingGap)
          : (root.position === "top" ? root.edgeInset : 0)
      }

      WidgetWing {
        id: rightWing
        objectName: "islandPanelRightWing"
        hostPanel: panel
        zoneName: "right"
        entries: root.rightLayoutEntries
        fixedEdgeValue: "end"
        x: root.vertical ? (root.position === "left" ? root.edgeInset : 0) : (parent.width - width - Style.gapsOut)
        y: root.vertical ? (parent.height - height - Style.gapsOut) : (root.position === "top" ? root.edgeInset : 0)
      }

      // Drop-zone highlights shown along the bar while dragging a widget.
      DropZoneCue {
        objectName: "islandDropCue-left"
        hostPanel: panel; zone: "left"; anchorWing: leftWing
        fallbackX: root.vertical ? (root.position === "left" ? root.edgeInset : 0) : Style.gapsOut
        fallbackY: root.vertical ? Style.gapsOut : (root.position === "top" ? root.edgeInset : 0)
      }
      DropZoneCue {
        objectName: "islandDropCue-centerBegin"
        hostPanel: panel; zone: "centerBegin"; anchorWing: centerBeginWing
        fallbackX: root.vertical ? (root.position === "left" ? root.edgeInset : 0)
          : Math.max(Style.gapsOut, pill.x - panel.centerWingGap - Style.space(64))
        fallbackY: root.vertical
          ? Math.max(Style.gapsOut, pill.y - panel.centerWingGap - Style.space(56))
          : (root.position === "top" ? root.edgeInset : 0)
      }
      DropZoneCue {
        objectName: "islandDropCue-centerEnd"
        hostPanel: panel; zone: "centerEnd"; anchorWing: centerEndWing
        fallbackX: root.vertical ? (root.position === "left" ? root.edgeInset : 0)
          : Math.min(parent.width - Style.gapsOut - Style.space(64), pill.x + pill.width + panel.centerWingGap)
        fallbackY: root.vertical
          ? Math.min(parent.height - Style.gapsOut - Style.space(56), pill.y + pill.height + panel.centerWingGap)
          : (root.position === "top" ? root.edgeInset : 0)
      }
      DropZoneCue {
        objectName: "islandDropCue-right"
        hostPanel: panel; zone: "right"; anchorWing: rightWing
        fallbackX: root.vertical ? (root.position === "left" ? root.edgeInset : 0)
          : (parent.width - Style.space(64) - Style.gapsOut)
        fallbackY: root.vertical
          ? (parent.height - Style.space(56) - Style.gapsOut)
          : (root.position === "top" ? root.edgeInset : 0)
      }

      Rectangle {
        id: dragGhost
        objectName: "islandBarDragGhost"
        z: 30
        visible: panel.widgetDragging
        width: root.vertical ? root.barSize : (dragGhostLabel.implicitWidth + 2 * Design.gap.medium)
        height: root.vertical ? Math.max(Style.space(34), dragGhostLabel.implicitHeight + 2 * Design.gap.small) : Math.max(Style.space(22), panel.screenBarSize - Style.space(4))
        x: root.vertical
          ? (root.position === "left" ? root.edgeInset : 0)
          : Math.max(Style.gapsOut, Math.min(parent.width - width - Style.gapsOut, panel.dragPoint.x - width / 2))
        y: root.vertical
          ? Math.max(Style.gapsOut, Math.min(parent.height - height - Style.gapsOut, panel.dragPoint.y - height / 2))
          : (root.position === "top" ? root.edgeInset : 0) + (panel.screenBarSize - height) / 2
        radius: root.pillRadius > 0 ? Math.min(root.pillRadius, height / 2) : Design.controlRadius
        color: Design.opaqueCanvas
        border.width: 1
        border.color: Design.accent
        opacity: 0.94
        PlainText {
          id: dragGhostLabel
          anchors.centerIn: parent
          text: root.vertical ? "󰇜" : ("󰇜  " + root.barWidgetTitle(panel.draggingWidgetId))
          typeRole: "caption"
          color: Design.text
        }
      }

      NotchEar {
        id: notchEarStart
        objectName: "islandNotchEarStart"
        visible: pill.visible && root.panelShape === "notch" && root.notchShoulderRadius > 0 && panel.panelSurfaceColor.a > 0
        opacity: pill.opacity
        size: root.notchShoulderRadius
        fillColor: panel.panelSurfaceColor
        x: root.vertical ? (root.position === "right" ? parent.width - size : 0) : pill.x - size
        y: root.vertical ? pill.y - size : (root.position === "bottom" ? parent.height - size : 0)
        rotation: root.position === "top" ? 0 : root.position === "bottom" ? 90 : root.position === "left" ? 180 : 90
        transform: Translate { x: panel.autoHideShiftX; y: panel.autoHideShiftY }
      }

      NotchEar {
        id: notchEarEnd
        objectName: "islandNotchEarEnd"
        visible: pill.visible && root.panelShape === "notch" && root.notchShoulderRadius > 0 && panel.panelSurfaceColor.a > 0
        opacity: pill.opacity
        size: root.notchShoulderRadius
        fillColor: panel.panelSurfaceColor
        x: root.vertical ? (root.position === "right" ? parent.width - size : 0) : pill.x + pill.width
        y: root.vertical ? pill.y + pill.height : (root.position === "bottom" ? parent.height - size : 0)
        rotation: root.position === "top" ? 270 : root.position === "bottom" ? 180 : root.position === "left" ? 270 : 0
        transform: Translate { x: panel.autoHideShiftX; y: panel.autoHideShiftY }
      }

      Item {
        id: pill
        objectName: "islandPill"
        readonly property real dpr: panel.devicePixelRatio || 1
        width: root.vertical ? root.barSize : Math.min(parent.width, Math.ceil(island.implicitWidth))
        height: root.vertical ? Math.min(parent.height, Math.ceil(island.implicitHeight)) : panel.screenBarSize
        x: root.vertical ? (root.position === "left" ? root.edgeInset : 0) : Math.round((parent.width - width) / 2 * dpr) / dpr
        y: root.vertical ? Math.round((parent.height - height) / 2 * dpr) / dpr : (root.position === "top" ? root.edgeInset : 0)
        opacity: island.pillOpacity * panel.autoHideOpacity
        visible: panel.showingPill && opacity > 0
        transform: Translate { x: panel.autoHideShiftX; y: panel.autoHideShiftY }

        ContainerSurface {
          objectName: "islandPillBackdrop"
          anchors.fill: parent
          visible: root.panelShape === "pill"
          color: panel.panelSurfaceColor
          roundingPower: 2
          radius: root.pillRadius
          border.width: root.panelBackground === "oledBlack" && !panel.consoleActive ? 1 : 0
          border.color: Qt.rgba(1, 1, 1, 0.10)
        }

        Rectangle {
          objectName: "islandNotchBackdrop"
          anchors.fill: parent
          visible: root.panelShape === "notch"
          color: panel.panelSurfaceColor
          radius: root.pillRadius
          topLeftRadius: root.position === "top" || root.position === "left" ? 0 : radius
          topRightRadius: root.position === "top" || root.position === "right" ? 0 : radius
          bottomLeftRadius: root.position === "bottom" || root.position === "left" ? 0 : radius
          bottomRightRadius: root.position === "bottom" || root.position === "right" ? 0 : radius
        }

        Island.BarWidget {
          id: island
          bar: root
          service: Preferences.service
          standalone: true
          ipcEnabled: false
          anchors.fill: parent
          settings: root.islandSettings
          Connections {
            target: root
            // Local edits are immediate, then the shell broadcasts the saved
            // settings to every output.
            function onIslandSettingsChanged() { island.settings = root.islandSettings }
          }
        }
      }

      PopupWindow {
        visible: panel.showingPill && !island.popupOpen && root.tooltipText !== "" && !!root.tooltipTarget
          && root.tooltipTarget.QsWindow && root.tooltipTarget.QsWindow.window === panel
        color: "transparent"
        implicitWidth: tooltip.implicitWidth
        implicitHeight: tooltip.implicitHeight
        anchor {
          id: tooltipAnchor
          window: panel
          adjustment: PopupAdjustment.Slide | PopupAdjustment.Flip
          edges: root.position === "bottom" ? Edges.Top : root.position === "left" ? Edges.Right
            : root.position === "right" ? Edges.Left : Edges.Bottom
          gravity: tooltipAnchor.edges
          rect: {
            if (root.tooltipTarget && root.tooltipTarget.QsWindow && root.tooltipTarget.QsWindow.window === panel) {
              var pt = root.tooltipTarget.mapToItem(panel.contentItem, 0, 0)
              return Qt.rect(pt.x, pt.y, Math.max(1, root.tooltipTarget.width), Math.max(1, root.tooltipTarget.height))
            }
            return Qt.rect(pill.x, pill.y, pill.width, pill.height)
          }
        }
        BorderSurface {
          id: tooltip
          implicitWidth: label.implicitWidth + 2 * Style.spacing.controlPaddingX
          implicitHeight: label.implicitHeight + 2 * Style.spacing.controlPaddingY
          color: Commons.Color.tooltip.background
          borderSpec: Border.surfaceSpec("tooltip", "border", Commons.Color.tooltip.border, 1)
          radius: Style.cornerRadius
          PlainText {
            id: label
            anchors.centerIn: parent
            typeRole: "caption"
            color: Commons.Color.tooltip.text
            text: root.tooltipText
          }
        }
      }
    }
  }

  component WidgetWing: Rectangle {
    id: wing
    required property var hostPanel
    property string zoneName: ""
    property var entries: []
    property string fixedEdgeValue: "start"
    readonly property bool hovered: wingHover.hovered
    function widgetsFor(id) {
      var out = []
      for (var i = 0; i < wingRepeater.count; i++) {
        var loader = wingRepeater.itemAt(i)
        if (loader && loader.widgetId === id && loader.item) out.push(loader.item)
      }
      return out
    }
    function slotBounds(container) {
      var out = []
      if (!container) return out
      for (var i = 0; i < wingRepeater.count; i++) {
        var loader = wingRepeater.itemAt(i)
        if (!loader || !loader.visible) continue
        var pt = loader.mapToItem(container, 0, 0)
        var start = root.vertical ? pt.y : pt.x
        var size = root.vertical ? loader.height : loader.width
        out.push({ id: loader.widgetId, start: start, end: start + size })
      }
      return out
    }
    visible: hostPanel.showingPill && (!root.panelAutoHide || hostPanel.revealProgress > 0)
      && (root.vertical ? wingRow.implicitHeight > 0 : wingRow.implicitWidth > 0)
    opacity: hostPanel.autoHideOpacity
    transform: Translate { x: hostPanel.autoHideShiftX; y: hostPanel.autoHideShiftY }
    HoverHandler { id: wingHover }
    width: root.vertical ? root.barSize : (wingRow.implicitWidth + 2 * root.wingPadding)
    height: root.vertical ? (wingRow.implicitHeight + 2 * root.wingPadding) : hostPanel.screenBarSize
    color: root.panelShape === "bar" ? "transparent" : hostPanel.panelSurfaceColor
    radius: root.panelShape === "bar" ? 0 : root.wingRadius
    topLeftRadius: root.panelShape === "notch" && (root.position === "top" || root.position === "left") ? 0 : radius
    topRightRadius: root.panelShape === "notch" && (root.position === "top" || root.position === "right") ? 0 : radius
    bottomLeftRadius: root.panelShape === "notch" && (root.position === "bottom" || root.position === "left") ? 0 : radius
    bottomRightRadius: root.panelShape === "notch" && (root.position === "bottom" || root.position === "right") ? 0 : radius
    border.width: root.panelShape === "pill" && root.panelBackground === "oledBlack" && !hostPanel.consoleActive ? 1 : 0
    border.color: Qt.rgba(1, 1, 1, 0.10)
    Grid {
      id: wingRow
      anchors.centerIn: parent
      columns: root.vertical ? 1 : -1
      rows: root.vertical ? -1 : 1
      columnSpacing: Design.gap.tight
      rowSpacing: Design.gap.tight
      Repeater {
        id: wingRepeater
        model: wing.entries
        Loader {
          id: widgetLoader
          required property var modelData
          readonly property string widgetId: modelData.id
          readonly property var widgetComp: root.registryComponentFor(widgetId)
          active: !!widgetComp
          sourceComponent: widgetComp
          opacity: hostPanel.draggingWidgetId === widgetId ? 0.35 : 1
          DragHandler {
            id: widgetDrag
            target: null
            acceptedButtons: Qt.LeftButton
            dragThreshold: Style.space(6)
            enabled: root.panelHostBarWidgets && !!root.shell && typeof root.shell.mutateShellConfig === "function"
            onActiveChanged: {
              if (active) hostPanel.beginWidgetDrag(widgetLoader.widgetId, wing.zoneName, widgetLoader, centroid.position)
              else if (hostPanel.draggingWidgetId === widgetLoader.widgetId) hostPanel.finishWidgetDrag()
            }
            onCentroidChanged: {
              if (active && hostPanel.draggingWidgetId === widgetLoader.widgetId)
                hostPanel.updateWidgetDrag(widgetLoader.mapToItem(hostPanel.contentItem, centroid.position.x, centroid.position.y))
            }
          }
          function applyProps() {
            if (typeof root === "undefined" || !root || typeof wing === "undefined" || !wing || !item || !modelData) return
            if ("fixedEdge" in item) item.fixedEdge = wing.fixedEdgeValue
            if ("inTraySection" in item) item.inTraySection = modelData.section === "tray"
            if ("bar" in item) item.bar = root
            if ("moduleName" in item) item.moduleName = modelData.id
            if ("settings" in item) item.settings = modelData.settings || ({})
          }
          onLoaded: { applyProps(); Qt.callLater(applyProps) }
        }
      }
    }
  }

  component DropZoneCue: Rectangle {
    id: cue
    required property var hostPanel
    required property string zone
    required property Item anchorWing
    property real fallbackX: 0
    property real fallbackY: 0
    readonly property bool targeted: hostPanel.dragTargetZone === zone
    z: 20
    visible: hostPanel.widgetDragging
    x: anchorWing.visible ? anchorWing.x : fallbackX
    y: anchorWing.visible ? anchorWing.y : fallbackY
    width: anchorWing.visible ? anchorWing.width : (root.vertical ? root.barSize : Style.space(64))
    height: anchorWing.visible ? anchorWing.height : (root.vertical ? Style.space(56) : hostPanel.screenBarSize)
    radius: root.panelShape === "bar" ? Design.controlRadius : root.wingRadius
    color: Qt.rgba(Design.accent.r, Design.accent.g, Design.accent.b, targeted ? 0.28 : 0.10)
    border.width: targeted ? 2 : 1
    border.color: Qt.rgba(Design.accent.r, Design.accent.g, Design.accent.b, targeted ? 0.95 : 0.45)
  }

  component NotchEar: Shape {
    id: ear
    property real size: 10
    property color fillColor: "black"
    width: size
    height: size
    transformOrigin: Item.Center
    preferredRendererType: Shape.CurveRenderer
    ShapePath {
      strokeWidth: 0
      strokeColor: "transparent"
      fillColor: ear.fillColor
      startX: 0; startY: 0
      PathLine { x: ear.size; y: 0 }
      PathLine { x: ear.size; y: ear.size }
      PathArc {
        x: 0; y: 0
        radiusX: ear.size; radiusY: ear.size
        direction: PathArc.Counterclockwise
      }
    }
  }
}
