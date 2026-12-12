import QtQuick
import Quickshell.Io
import Quickshell.Hyprland
import qs.Commons as Commons
import "KeyboardLayoutModel.js" as Model

Item {
  id:root
  property bool active:false
  property bool observeSystem:true
  property string currentLanguage:""
  property int revision:0
  property string lastInputMethodKey:""
  signal switched(string language)
  function seed(raw,requestRevision) {
    if(requestRevision!==revision) return
    try {
      var devices=JSON.parse(raw).keyboards
      if(!Array.isArray(devices)) return
      var typed=devices.filter(function(k){return k && Model.isTypedKeyboard(k.name)})
      var selected=Model.selectKeyboard(typed,"")
      if(selected && selected.active_keymap) currentLanguage=Model.languageName(selected.active_keymap,{})
    } catch(e) {}
  }
  function refreshKeyboards() {
    if(!active || !observeSystem || query.running) return
    query.requestRevision=revision
    query.running=true
  }
  function handleEvent(event) {
    if(!active) return
    var layout=Model.eventLayout(event)
    if(!layout) return
    revision++
    var language=Model.languageName(layout.description,{})
    if(language===currentLanguage) return
    currentLanguage=language
    switched(language)
  }
  function handleInputMethod(state) {
    if(!active || !state || typeof state!=="object") return
    var current=String(state.current || "")
    if(!current) return
    var rawName=current.indexOf("keyboard-")===0
      ? String(state.name || "").replace(/^Keyboard - /,"")
      : String(state.name || state.language || state.label || current)
    rawName=rawName.trim()
    if(!rawName) return
    var language=Model.languageName(rawName,{})
    if(!language) return
    var methodKey=current+":"+language
    if(!lastInputMethodKey) {
      lastInputMethodKey=methodKey
      if(!currentLanguage) currentLanguage=language
      return
    }
    if(methodKey===lastInputMethodKey) return
    lastInputMethodKey=methodKey
    revision++
    if(language===currentLanguage) return
    currentLanguage=language
    switched(language)
  }
  onActiveChanged:if(active && observeSystem) refreshKeyboards()
  Connections {target:Hyprland;function onRawEvent(event){if(root.observeSystem) root.handleEvent(event)}}
  Connections {
    target:root.observeSystem && root.active ? Commons.InputDevices : null
    ignoreUnknownSignals:true
    function onChanged(){root.refreshKeyboards()}
  }
  Connections {
    target:root.observeSystem && root.active ? Commons.InputMethodState : null
    ignoreUnknownSignals:true
    function onStateChanged(){root.handleInputMethod(Commons.InputMethodState.state)}
  }
  Process {
    id:query
    property int requestRevision:0
    command:["hyprctl","-j","devices"]
    stdout:StdioCollector {waitForEnd:true;onStreamFinished:root.seed(text,query.requestRevision)}
  }
  Timer {interval:5000;running:query.running;onTriggered:query.running=false}
}
