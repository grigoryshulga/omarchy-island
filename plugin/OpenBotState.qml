import QtQuick
import Quickshell
import Quickshell.Io
import "OpenBotModel.js" as OpenBot
import "Security.js" as Security

Item {
  id:root
  property bool allowed:Preferences.get("openbotEnabled")
  property bool showUnread:Preferences.get("openbotShowUnread")
  property var snapshotCommand:["python3",String(Qt.resolvedUrl("bin/openbot-snapshot")).replace(/^file:\/\//,"")]
  property var openUrl:function(url) {return Qt.openUrlExternally(url)}
  property var clock:function() {return Date.now()}
  property bool accepting:false
  property bool snapshotReceived:false
  property string status:"offline"
  property string reason:""
  property bool appRunning:false
  property string appVersion:""
  property double heartbeatAt:0
  property double lastConnectedAt:0
  property var rows:[]
  property var alertBaseline:null
  readonly property bool connected:allowed && status==="connected"
  readonly property var counts:OpenBot.counts(rows,showUnread)
  readonly property int attentionCount:counts.attention
  readonly property int failedCount:counts.failed
  readonly property int workingCount:counts.working
  readonly property int unreadCount:counts.unread
  signal activityChanged(var session)

  function row(id) {
    return rows.find(function(item){return item.id===id}) || null
  }

  function openApp(agentId) {
    if(!allowed) return false
    var url=Security.openbotUrl(agentId || "")
    return url ? !!openUrl(url) : false
  }

  function receive(data) {
    if(!allowed || !accepting || data.length>4194304) return
    try {
      var event=JSON.parse(data)
      if(!event || typeof event!=="object") return
      var nextStatus=event.status==="connected" ? "connected" : "unavailable"
      snapshotReceived=true
      status=nextStatus
      reason=typeof event.reason==="string" ? event.reason : ""
      appRunning=!!event.appRunning
      appVersion=typeof event.appVersion==="string" ? event.appVersion : ""
      heartbeatAt=Number(event.heartbeatAt) || 0
      if(nextStatus==="connected") {
        lastConnectedAt=clock()
        var nextRows=Array.isArray(event.rows) ? event.rows : []
        var result=OpenBot.transitions(alertBaseline,{status:"connected",rows:nextRows})
        rows=nextRows
        alertBaseline=result.baseline
        if(result.alerts.length) activityChanged(result.alerts[0])
      } else {
        rows=[]
        alertBaseline=null
      }
    } catch(e) {}
  }

  function refresh() {
    if(allowed && !reader.running) {accepting=true;snapshotReceived=false;reader.running=true}
  }

  function reset() {
    accepting=false;snapshotReceived=false;rows=[];alertBaseline=null
    status=allowed ? "offline" : "offline";reason="";appRunning=false;appVersion="";heartbeatAt=0
    retry.stop()
    if(reader.running) reader.running=false
    else if(allowed) retry.restart()
  }

  onAllowedChanged:reset()

  Process {
    id:reader
    command:root.snapshotCommand
    running:root.allowed
    onStarted: {root.accepting=true;root.snapshotReceived=false}
    onExited: {
      if(root.allowed && root.accepting && !root.snapshotReceived) {
        root.status="unavailable"
        root.reason="collector"
        root.appRunning=false
        root.rows=[]
        root.alertBaseline=null
      }
      if(root.allowed && !root.accepting) retry.restart()
    }
    stdout:StdioCollector {onStreamFinished:root.receive(text)}
  }

  Timer {id:retry;interval:100;onTriggered:root.refresh()}
  Timer {interval:5000;repeat:true;running:root.allowed;onTriggered:root.refresh()}
}
