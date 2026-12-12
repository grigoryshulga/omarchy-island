import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.Commons

Item {
  id:root
  property var shell: null
  Component.onCompleted: { Preferences.service = root; syncNotificationFullscreen() }
  Component.onDestruction: if (Preferences.service === root) Preferences.service = null
  property var moduleStateProperties:({})
  ModuleRegistry {id:moduleRegistry;stateProperties:root.moduleStateProperties;host:root}
  readonly property var modules:moduleRegistry.backends
  // Existing activity/IPC consumers retain their established names.
  readonly property var t3:modules.t3 || null
  property var latestT3:null
  property string t3TargetScreen:""
  property string activeAppId:ToplevelManager.activeToplevel ? ToplevelManager.activeToplevel.appId : ""
  readonly property bool t3Focused:activeAppId.toLowerCase()==="com.t3tools.t3code"
  onT3FocusedChanged:if(t3Focused) latestT3=null
  signal t3Arrival()
  Connections {
    target:root.t3
    function onActivityChanged(session) {
      if(root.doNotDisturb || root.t3Focused) return
      root.t3TargetScreen=Hyprland.focusedMonitor ? Hyprland.focusedMonitor.name : ""
      root.latestT3=session
      root.t3Arrival()
    }
  }
  readonly property var herdr:modules.herdr || null
  property var latestHerdr:null
  property string herdrTargetScreen:""
  signal herdrArrival()
  Connections {
    target:root.herdr
    function onActivityChanged(session) {
      if(root.doNotDisturb) return
      root.herdrTargetScreen=Hyprland.focusedMonitor ? Hyprland.focusedMonitor.name : ""
      root.latestHerdr=session
      root.herdrArrival()
    }
    function onAllowedChanged() {if(!root.herdr.allowed) root.latestHerdr=null}
  }
  readonly property var openbot:modules.openbot || null
  property var latestOpenBot:null
  property string openbotTargetScreen:""
  readonly property bool openbotFocused:activeAppId.toLowerCase()==="openbot"
  onOpenbotFocusedChanged:if(openbotFocused) latestOpenBot=null
  signal openbotArrival()
  Connections {
    target:root.openbot
    function onActivityChanged(session) {
      if(root.doNotDisturb || root.openbotFocused) return
      root.openbotTargetScreen=Hyprland.focusedMonitor ? Hyprland.focusedMonitor.name : ""
      root.latestOpenBot=session
      root.openbotArrival()
    }
    function onAllowedChanged() {if(!root.openbot.allowed) root.latestOpenBot=null}
  }
  readonly property alias indicators: indicatorState
  IndicatorState {id:indicatorState;downloading:root.activeDownloads>0}
  DictationState {id:dictationState;active:indicatorState.consumers.length>0}
  readonly property alias dictation:dictationState
  ExternalActivitiesState { id: externalState }
  readonly property alias external: externalState
  readonly property bool externalActivitiesEnabled: Preferences.get("externalActivitiesEnabled") !== false
  onExternalActivitiesEnabledChanged: if (!externalActivitiesEnabled) latestExternal = null
  readonly property var externalActivities: externalActivitiesEnabled ? externalState.activities : []
  property var latestExternal: null
  property string externalTargetScreen: ""
  signal externalArrival()
  Connections {
    target: root.external
    function onAlertArrived(activity) {
      if (root.doNotDisturb || !root.externalActivitiesEnabled) return
      root.externalTargetScreen = Hyprland.focusedMonitor ? Hyprland.focusedMonitor.name : ""
      root.latestExternal = activity
      root.externalArrival()
    }
  }
  function screenHasFullscreen(name) {
    if (Preferences.get("suppressFullscreenToasts") === false) return false
    var targetName = name || focusedScreenName
    if (!targetName) return false
    var mon = null
    for (var i = 0; i < Hyprland.monitors.values.length; i++) {
      if (Hyprland.monitors.values[i].name === targetName) { mon = Hyprland.monitors.values[i]; break }
    }
    if (!mon) return false
    var activeId = mon.activeWorkspace ? mon.activeWorkspace.id : null
    var specialId = mon.specialWorkspace ? mon.specialWorkspace.id : null
    if (activeId === null && specialId === null) return false
    return Hyprland.toplevels.values.some(function(w) {
      return w.workspace && (w.workspace.id === activeId || (specialId !== null && w.workspace.id === specialId))
        && w.lastIpcObject && (Number(w.lastIpcObject.fullscreen) & 2) !== 0
    })
  }
  ShellIpc {
    target: "island-update"
    function refresh(): void {indicatorState.refreshUpdate()}
    function clear(): void {indicatorState.clearUpdate()}
  }
  ShellIpc {
    target: "omarchy.system-update"
    function refresh(): void {indicatorState.refreshUpdate()}
    function clear(): void {indicatorState.clearUpdate()}
  }
  ShellIpc {
    target: "omarchy.indicators"
    function refresh(): void {
      indicatorState.refreshAll()
      if (root.reminders && typeof root.reminders.refresh === "function") root.reminders.refresh()
    }
  }
  ShellIpc {
    target: "island-osd"
    function show(payload: string): string {return indicatorState.showOsd(payload) ? "ok" : "unavailable"}
    function hide(): string {indicatorState.hideOsd();return "ok"}
  }
  readonly property var notifications:modules.notifications || null
  readonly property var downloadsState:modules.downloads || null
  // Cross-module presentation belongs to the host, not either backend.
  property var latestDownload:null
  property bool downloadAlert:false
  property string downloadTargetScreen:""
  property int arrival:0
  Connections {
    target:root.downloadsState
    function onCompleted(row) {
      if(root.doNotDisturb) return
      root.latestDownload=row
      root.downloadAlert=true
      root.downloadTargetScreen=Hyprland.focusedMonitor ? Hyprland.focusedMonitor.name : ""
      root.arrival++
    }
    function onLatestChanged(){if(!root.downloadsState.latest) root.latestDownload=null}
    function onAllowedChanged(){if(!root.downloadsState.allowed) root.latestDownload=null}
  }
  signal notificationHistoryRequested()
  signal notificationKeyboardRequested()
  function syncNotificationFullscreen() {
    if (!notifications) return
    if ("isScreenFullscreen" in notifications && !notifications.isScreenFullscreen) {
      notifications.isScreenFullscreen = function(screen) { return root.screenHasFullscreen(screen) }
    }
    if ("suppressFullscreenToasts" in notifications) {
      notifications.suppressFullscreenToasts = Qt.binding(function() { return Preferences.get("suppressFullscreenToasts") !== false })
    }
  }
  onNotificationsChanged: syncNotificationFullscreen()
  Connections {
    target:root.notifications
    ignoreUnknownSignals: true
    function onArrivalChanged(){root.downloadAlert=false;root.latestDownload=null;root.arrival++}
    function onHistoryRequested(){root.notificationHistoryRequested()}
    function onKeyboardRequested(){root.notificationKeyboardRequested()}
  }
  onDoNotDisturbChanged:if(doNotDisturb) {latestDownload=null;latestHerdr=null;latestOpenBot=null;latestExternal=null}
  readonly property string focusedScreenName: Hyprland.focusedMonitor ? Hyprland.focusedMonitor.name
    : Quickshell.screens.length ? Quickshell.screens[0].name : ""
  readonly property var mediaState:modules.media || null
  readonly property var weather:modules.weather || null
  readonly property var calendars:modules.calendar ? modules.calendar.calendars : null
  readonly property var reminders:modules.calendar ? modules.calendar.reminders : null
  readonly property var entries:notifications ? notifications.entries : []
  readonly property var history:notifications ? notifications.history : []
  readonly property var refs:notifications ? notifications.refs : ({})
  readonly property var sessionKey:notifications ? notifications.sessionKey : ""
  readonly property var mutedSources:notifications ? notifications.mutedSources : []
  readonly property var doNotDisturb:notifications ? notifications.doNotDisturb : false
  readonly property var ready:notifications ? notifications.ready : false
  readonly property var loaded:notifications ? notifications.loaded : false
  readonly property var latest:downloadAlert ? latestDownload : (notifications ? notifications.latest : null)
  readonly property var targetScreen:downloadAlert ? downloadTargetScreen : (notifications ? notifications.targetScreen : "")
  readonly property string error:moduleRegistry.error
  readonly property var activeEntries:notifications ? notifications.activeEntries : []
  readonly property var historyEntries:notifications ? notifications.historyEntries : []
  readonly property var allEntries:notifications ? notifications.allEntries : []
  readonly property var downloads:downloadsState ? downloadsState.downloads : []
  readonly property var downloadsDir:downloadsState ? downloadsState.downloadsDir : ""
  readonly property var activeDownloads:downloadsState ? downloadsState.activeDownloads : 0
  readonly property var players:mediaState ? mediaState.players : []
  readonly property var player:mediaState ? mediaState.player : null
  readonly property var playing:mediaState ? mediaState.playing : false
  readonly property var hasMedia:mediaState ? mediaState.hasMedia : false
  readonly property var track:mediaState ? mediaState.track : ""
  readonly property var visualPhase:mediaState ? mediaState.visualPhase : 0
  readonly property var visualImpulses:mediaState ? mediaState.visualImpulses : null
  readonly property var audioLevel:mediaState ? mediaState.audioLevel : 0
  readonly property var audioBass:mediaState ? mediaState.audioBass : 0
  readonly property var audioTreble:mediaState ? mediaState.audioTreble : 0
  readonly property var audioFailed:mediaState ? mediaState.audioFailed : false
  function setDoNotDisturb(value) {return notifications ? notifications.setDoNotDisturb(value) : undefined}
  function remove(key) {if(downloadsState && downloads.some(function(row){return row.key===key})) return downloadsState.remove(key);return notifications ? notifications.remove(key) : undefined}
  function clear() {return notifications ? notifications.clear() : undefined}
  function clearHistory() {return notifications ? notifications.clearHistory() : undefined}
  function mute(source) {return notifications ? notifications.mute(source) : undefined}
  function actions(row) {if(row.downloadPath) return downloadsState && downloadsState.allowed ? [{id:"openFolder",text:"Open folder"}] : [];return notifications ? notifications.actions(row) : []}
  function invoke(row,identifier) {if(row.downloadPath) return identifier==="openFolder" && openDownload(row);return notifications ? notifications.invoke(row,identifier) : false}
  function activate(row) {if(row.downloadPath) return openDownload(row);return notifications ? notifications.activate(row) : undefined}
  function execAction(row,index) {return notifications ? notifications.execAction(row,index) : undefined}
  function copyCode(row,code) {return notifications ? notifications.copyCode(row,code) : undefined}
  function save() {return notifications ? notifications.save() : undefined}
  function pruneHistory() {return notifications ? notifications.pruneHistory() : undefined}
  function media(action) {if(mediaState) mediaState.media(action)}
  function selectPlayer(name) {if(mediaState) mediaState.selectPlayer(name)}
  function downloadEvent(data) {if(downloadsState) downloadsState.downloadEvent(data)}
  function openDownload(row) {return downloadsState ? downloadsState.openDownload(row) : false}
}
