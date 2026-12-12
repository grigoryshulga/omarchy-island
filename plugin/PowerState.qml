import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower
import qs.Commons
import "PowerModel.js" as Model

Item {
  id:root
  property bool allowed:true
  property bool active:false
  property var consumers:[]
  function watch(item,visible) {
    var next=consumers.filter(function(consumer){return consumer!==item})
    if(visible) next.push(item)
    consumers=next;active=allowed && consumers.length>0
  }
  property var device:UPower.displayDevice
  property bool onBattery:UPower.onBattery
  readonly property bool present:!!device && device.isPresent
  readonly property bool lowCharge:Model.lowBattery(device,onBattery)
  readonly property real fraction:Model.batteryFraction(device)
  readonly property string icon:Model.batteryIcon(device,onBattery,states)
  readonly property var states:({Charging:UPowerDeviceState.Charging,Discharging:UPowerDeviceState.Discharging,FullyCharged:UPowerDeviceState.FullyCharged,PendingCharge:UPowerDeviceState.PendingCharge})
  readonly property real secondsRemaining:device && device.state!==UPowerDeviceState.FullyCharged && !Model.chargeThresholdActive(device,onBattery,states) ? Number(onBattery ? device.timeToEmpty : device.timeToFull) || 0 : 0
  property var profiles:[]
  property string activeProfile:""
  property string error:""
  property bool refreshPending:false
  readonly property bool busy:profileAction.running || profileRead.running
  readonly property bool chargeLimitBusy:limitAction.running || limitRead.running
  property var listCommand:["omarchy-powerprofiles-list","--active-state"]
  property var setCommand:["omarchy-powerprofiles-set"]
  readonly property string stateDir: {
    var stateHome=Quickshell.env("XDG_STATE_HOME")
    if(!stateHome) stateHome=Quickshell.env("HOME")+"/.local/state"
    return stateHome+"/omarchy/battery"
  }
  readonly property string topUpOncePath:stateDir+"/top-up-once"
  property var limitStatusCommand:["omarchy-battery-limit","status","--shell"]
  property var limitSetCommand:["omarchy-battery-limit"]
  property bool chargeLimitSupported:false
  property string activeChargeLimit:"unsupported"
  readonly property bool chargeLimitEnabled:chargeLimitSupported && (activeChargeLimit==="on" || activeChargeLimit==="once")
  readonly property bool topUpOnce:chargeLimitSupported && (activeChargeLimit==="once" || topUpOnceFile.text.trim().length>0)
  property bool limitRefreshPending:false
  WatchedFile {
    id:topUpOnceFile
    path:root.active && root.present ? root.topUpOncePath : ""
    onTextChanged:if(root.active && root.present) root.refreshChargeLimit()
  }
  signal profileApplied(bool success)
  function refresh() {
    if(!active || !present || profileAction.running) return
    if(profileRead.running) refreshPending=true
    else {refreshPending=false;profileRead.running=true}
    refreshChargeLimit()
  }
  function refreshChargeLimit() {
    if(!active || !present || limitAction.running) return
    topUpOnceFile.reread()
    if(limitRead.running) {limitRefreshPending=true;return}
    limitRefreshPending=false;limitRead.running=true
  }
  function updateChargeLimit(raw) {
    var parsed=Model.parseKeyValue(String(raw).slice(0,4096))
    if(parsed.supported==="1") {
      chargeLimitSupported=true
      activeChargeLimit=parsed.state || "off"
    } else {
      chargeLimitSupported=false
      activeChargeLimit="unsupported"
    }
  }
  function setChargeLimit(mode) {
    if(!active || !present || !chargeLimitSupported || ["on","off","once"].indexOf(mode)<0 || limitAction.running) return
    error=""
    limitAction.command=limitSetCommand.concat([mode])
    limitAction.running=true
  }
  function toggleChargeLimit() {setChargeLimit(chargeLimitEnabled ? "off" : "on")}
  function toggleTopUpOnce() {setChargeLimit(topUpOnce ? "on" : "once")}
  function updateProfiles(raw) {
    var parsed=Model.parseProfiles(String(raw).slice(0,4096),0)
    var available=parsed.profiles.filter(function(name){return ["performance","balanced","power-saver"].indexOf(name)>=0})
    profiles=available.filter(function(name,index){return available.indexOf(name)===index})
    activeProfile=profiles.indexOf(parsed.activeProfile)>=0 ? parsed.activeProfile : ""
  }
  function setProfile(profile) {
    if(!active || !present || busy || profiles.indexOf(profile)<0) return
    error=""
    profileAction.command=setCommand.concat([onBattery ? "battery" : "ac",profile])
    profileAction.running=true
  }
  onActiveChanged:if(active) refresh();else {profileRead.running=false;profileAction.running=false;refreshPending=false;limitRead.running=false;limitAction.running=false;limitRefreshPending=false}
  onAllowedChanged:active=allowed && consumers.length>0
  onPresentChanged:refresh()
  onOnBatteryChanged:Qt.callLater(refresh)
  Connections {target:PowerProfiles;function onProfileChanged(){root.refresh()}}
  Process {
    id:profileRead
    command:root.listCommand
    stdout:StdioCollector {waitForEnd:true;onStreamFinished:root.updateProfiles(text)}
    onExited:code=>{
      if(code!==0) {root.profiles=[];root.activeProfile=""}
      if(root.refreshPending) Qt.callLater(root.refresh)
    }
  }
  Process {
    id:profileAction
    onExited:code=>{
      root.error=code===0 ? "" : "profile"
      root.profileApplied(code===0)
      Qt.callLater(root.refresh)
    }
  }
  Process {
    id:limitRead
    command:root.limitStatusCommand
    stdout:StdioCollector {waitForEnd:true;onStreamFinished:root.updateChargeLimit(text)}
    onExited:code=>{
      if(code!==0) {root.chargeLimitSupported=false;root.activeChargeLimit="unsupported"}
      if(root.limitRefreshPending) Qt.callLater(root.refreshChargeLimit)
    }
  }
  Process {
    id:limitAction
    onExited:code=>{
      if(code!==0) root.error="chargeLimit"
      Qt.callLater(root.refreshChargeLimit)
    }
  }
  Timer {
    interval:8000;running:profileRead.running || profileAction.running || limitRead.running || limitAction.running
    onTriggered:{
      if(profileRead.running) {profileRead.running=false;root.profiles=[]}
      if(profileAction.running) {profileAction.running=false;root.error="profile";root.profileApplied(false)}
      if(limitRead.running) {limitRead.running=false;root.chargeLimitSupported=false;root.activeChargeLimit="unsupported"}
      if(limitAction.running) {limitAction.running=false;root.error="chargeLimit"}
    }
  }
}
