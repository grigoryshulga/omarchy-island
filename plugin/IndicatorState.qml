import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Networking
import Quickshell.Services.Pipewire
import qs.Commons
import qs.Commons as Commons
import "Osd.js" as Osd
import "osd-bridge/OsdModel.js" as NativeOsd
import "SettingsModel.mjs" as Settings

Item {
  id: root
  property var consumers: []
  property var nightLightService: null
  property var idleService: null
  property var remoteService: null
  property bool updateAvailable: false
  property bool updateRefreshPending: false
  function refreshUpdate() {
    if(updateProbe.running) {updateRefreshPending=true;return}
    updateRefreshPending=false;updateProbe.running=true
  }
  function clearUpdate() {updateAvailable=false}
  property bool recording: false
  property bool remoteActive: false
  property var remotePeers: []
  property bool nightLight: false
  property bool stayAwake: false
  property var appInhibitors: []
  property bool passwordlessSudo: false
  property bool passwordlessLogin: false
  property bool sudoRefreshPending: false
  property bool loginRefreshPending: false
  property bool nightLightKnown: false
  property bool stayAwakeKnown: false
  Commons.Translations {id:strings;directory:Qt.resolvedUrl("i18n")}
  function announceMode(mode,on) {
    var icons={dnd:on ? "󰂛" : "󰂚",nightLight:"󰔎",stayAwake:""}
    if(Preferences.get("osdModes")) showOsd(JSON.stringify({icon:icons[mode],message:strings.t("osd."+mode+(on ? ".on" : ".off")),duration:1400}))
  }
  readonly property var microphone: Pipewire.defaultAudioSource
  readonly property bool microphoneMuted: !!microphone && (UntypedInput.active ? (UntypedInput.known && UntypedInput.muted) : (!!microphone.audio && microphone.audio.muted))
  property bool downloading: false
  function showDownload() {if(downloading && !osdActive) showOsd(JSON.stringify({icon:"download",message:strings.t("downloads.downloading"),duration:1400}))}
  onDownloadingChanged: {if(downloading) showDownload();else if(osdKind==="download") hideOsd()}
  property bool osdActive: false
  property string osdKind: "volume"
  property real osdValue: 0
  property bool osdMuted: false
  property bool osdHasProgress: true
  property string osdIcon: ""
  property string osdMessage: ""
  property string osdProgressText: ""
  property string osdScreen: ""
  property int osdSerial: 0

  function attach(item) {
    if(consumers.indexOf(item)<0) consumers=consumers.concat([item])
    if(consumers.length===1) {
      refreshAll()
      showDownload()
    } else {
      refresh()
    }
  }
  function detach(item) {consumers=consumers.filter(function(c){return c!==item});if(!consumers.length) hideOsd()}
  function status(target) {
    var reply=IpcRegistry.call(target,"status",[])
    try {return reply.ran ? JSON.parse(reply.output) : {}} catch(e) {return {}}
  }
  function syncNightLight(night) {
    if(typeof night!=="boolean") return
    if(nightLightKnown && night!==nightLight) announceMode("nightLight",night)
    nightLight=night;nightLightKnown=true
  }
  function syncIdle(awake,inhibitors) {
    if(typeof awake==="boolean") {
      if(stayAwakeKnown && awake!==stayAwake) announceMode("stayAwake",awake)
      stayAwake=awake;stayAwakeKnown=true
    }
    if(Array.isArray(inhibitors)) appInhibitors=inhibitors
  }
  function syncRemote(active,peers) {
    remoteActive=!!active
    remotePeers=Array.isArray(peers) ? peers : []
  }
  onNightLightServiceChanged:if(nightLightService) syncNightLight(nightLightService.enabled)
  onIdleServiceChanged:if(idleService) syncIdle(idleService.stayAwake,Array.isArray(idleService.appInhibitors) ? idleService.appInhibitors : [])
  onRemoteServiceChanged:if(remoteService) syncRemote(remoteService.active,remoteService.peers)
  function refreshControls() {
    if(nightLightService) syncNightLight(nightLightService.enabled)
    else syncNightLight(status("nightlight").enabled)
    if(idleService) {
      syncIdle(idleService.stayAwake,Array.isArray(idleService.appInhibitors) ? idleService.appInhibitors : undefined)
    } else {
      var idleStatus=status("idle")
      syncIdle(idleStatus.stayAwake,Array.isArray(idleStatus.appInhibitors) ? idleStatus.appInhibitors : undefined)
    }
  }
  function refreshSudo() {
    if(sudoProbe.running) {sudoRefreshPending=true;return}
    sudoRefreshPending=false;sudoProbe.running=true
  }
  function refreshLogin() {
    if(loginProbe.running) {loginRefreshPending=true;return}
    loginRefreshPending=false;loginProbe.running=true
  }
  function refreshSecurity() {
    refreshSudo()
    refreshLogin()
  }
  function scheduleSecurityRefresh() {
    securityRefreshDelay.restart()
  }
  function refresh() {
    if(!consumers.length) return
    refreshControls()
    if(!recordingProbe.running) recordingProbe.running=true
    if(!remoteService && !remoteProbe.running) remoteProbe.running=true
  }
  function refreshAll() {
    refreshControls()
    if(!recordingProbe.running) recordingProbe.running=true
    if(remoteService && typeof remoteService.refresh==="function") remoteService.refresh()
    else if(!remoteService && !remoteProbe.running) remoteProbe.running=true
    refreshSecurity()
  }
  function hideOsd() {osdLife.stop();osdActive=false}
  function showOsd(raw) {
    if(!consumers.length) return false
    var next=Osd.parse(raw)
    if(!next) return false
    // A disabled Island event is handled silently; do not re-open the native
    // fallback OSD through the bridge's "unavailable" result.
    if(!Settings.osdAllowed(Preferences.values,next.kind)) return true
    osdValue=next.value
    osdKind=next.kind
    osdMuted=next.muted
    osdHasProgress=next.hasProgress
    osdIcon=next.kind==="layout" ? "󰌌" : NativeOsd.iconFor(next.iconName,next.hasProgress ? Math.round(next.value*100) : -1)
    osdMessage=next.message
    osdProgressText=next.progressText
    osdScreen=Hyprland.focusedMonitor ? Hyprland.focusedMonitor.name : ""
    osdActive=true;osdSerial++
    osdLife.stop()
    if(next.duration>0) {osdLife.interval=next.duration;osdLife.start()}
    return true
  }
  readonly property alias layouts:layoutState
  Connections {
    target:Preferences
    function onValuesChanged() {if(!Settings.osdAllowed(Preferences.values,root.osdKind)) root.hideOsd()}
  }
  KeyboardLayoutState {
    id:layoutState
    active:root.consumers.length>0
    onSwitched:language=>root.showOsd(JSON.stringify({icon:"layout",message:language,duration:1200}))
  }
  Connections {
    target:root.nightLightService
    ignoreUnknownSignals:true
    function onEnabledChanged() {if(root.nightLightService) root.syncNightLight(root.nightLightService.enabled)}
  }
  Connections {
    target:root.idleService
    ignoreUnknownSignals:true
    function onStayAwakeChanged() {if(root.idleService) root.syncIdle(root.idleService.stayAwake,undefined)}
    function onAppInhibitorsChanged() {if(root.idleService && Array.isArray(root.idleService.appInhibitors)) root.appInhibitors=root.idleService.appInhibitors}
  }
  Connections {
    target:root.remoteService
    ignoreUnknownSignals:true
    function onActiveChanged() {if(root.remoteService) root.remoteActive=!!root.remoteService.active}
    function onPeersChanged() {if(root.remoteService) root.remotePeers=Array.isArray(root.remoteService.peers) ? root.remoteService.peers : []}
  }
  PwObjectTracker {objects:root.microphone ? [root.microphone] : []}
  Timer {id:osdLife;interval:1200;onTriggered:root.osdActive=false}
  Timer {interval:500;repeat:true;running:root.consumers.length>0 && (!root.nightLightService || !root.idleService);onTriggered:root.refreshControls()}
  Timer {interval:root.recording || root.remoteActive ? 2000 : 10000;repeat:true;running:root.consumers.length>0;onTriggered:root.refresh()}
  FileView {
    path:Quickshell.env("HOME") ? Quickshell.env("HOME")+"/.local/state/omarchy/indicators" : ""
    watchChanges:true;printErrors:false
    onFileChanged:if(root.consumers.length) {root.refreshControls();root.refreshSecurity()}
  }
  Timer {id:securityRefreshDelay;interval:450;onTriggered:if(root.consumers.length) root.refreshSecurity()}
  Connections {target:Hyprland;function onRawEvent(event) {if(event && event.name==="screencast") captureChange.restart()}}
  Timer {id:captureChange;interval:150;onTriggered:root.refresh()}
  FileView {
    path:Quickshell.env("XDG_RUNTIME_DIR") ? Quickshell.env("XDG_RUNTIME_DIR")+"/omarchy-screenrecord-pid" : ""
    watchChanges:true;printErrors:false
    onFileChanged:{reload();captureChange.restart()}
    onLoaded:captureChange.restart()
    onLoadFailed:captureChange.restart()
  }
  // Match the default widget's six-hour check; package changes refresh sooner.
  Timer {interval:21600000;repeat:true;triggeredOnStart:true;running:root.consumers.length>0;onTriggered:root.refreshUpdate()}
  FileView {
    path:"/var/log/pacman.log"
    watchChanges:true;printErrors:false
    onFileChanged: {reload();updateDebounce.restart()}
  }
  Timer {id:updateDebounce;interval:3000;onTriggered:if(root.consumers.length) root.refreshUpdate()}
  readonly property bool online: Networking.connectivity === NetworkConnectivity.Full
  onOnlineChanged: if(online && consumers.length>0) refreshUpdate()
  Process {
    id:updateProbe
    command:["omarchy-update-available"]
    // QProcess::NormalExit is 0; Quickshell does not export its enum.
    onExited:(code,status)=>{
      if(status===0 && (code===0 || code===1)) root.updateAvailable=code===0
      if(root.updateRefreshPending) Qt.callLater(root.refreshUpdate)
    }
  }
  Process {
    id:recordingProbe
    command:["omarchy-capture-screenrecording","--status"]
    onExited:code=>{if(code===0 || code===1) root.recording=code===0}
  }
  Process {
    id:remoteProbe
    command:["bash",(Quickshell.env("OMARCHY_PATH") || "/usr/share/omarchy") + "/shell/plugins/services/remote-session/probe.sh"]
    property string output: ""
    onStarted:output=""
    stdout:StdioCollector {waitForEnd:true;onStreamFinished:remoteProbe.output=text}
    onExited:code=>Qt.callLater(function(){
      if(code===0 && !root.remoteService) {
        var active=false,peers=[]
        var lines=remoteProbe.output.split("\n")
        for(var i=0;i<lines.length;i++) {
          var parts=lines[i].trim().split(/\s+/)
          if(!/^\d+$/.test(parts[0])) continue
          active=true
          var peer=parts[1] || ""
          if(peer!=="" && peers.indexOf(peer)===-1) peers.push(peer)
        }
        root.remoteActive=active
        root.remotePeers=peers
      }
    })
  }
  Process {
    id:sudoProbe
    command:["omarchy-sudo-passwordless","--active"]
    onExited:(code,status)=>{
      root.passwordlessSudo=code===0 && status===0
      if(root.sudoRefreshPending) Qt.callLater(root.refreshSudo)
    }
  }
  Process {
    id:loginProbe
    command:["omarchy-setup-security-passwordless-login","--active"]
    onExited:(code,status)=>{
      root.passwordlessLogin=code===0 && status===0
      if(root.loginRefreshPending) Qt.callLater(root.refreshLogin)
    }
  }
  Timer {
    interval:6000
    running:recordingProbe.running || remoteProbe.running || sudoProbe.running || loginProbe.running
    onTriggered:{recordingProbe.running=false;remoteProbe.running=false;sudoProbe.running=false;loginProbe.running=false}
  }
}
