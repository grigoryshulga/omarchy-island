import QtQuick
import QtTest
import Quickshell
import qs.Commons as Commons
import "Island" as Island
import "Island/modules/openbot" as OpenBot

ShellRoot {
  property var openedUrls:[]
  Island.OpenBotState {
    id:state;allowed:false;snapshotCommand:["/bin/sleep","60"]
    openUrl:function(url) {openedUrls.push(url);return true}
  }
  Commons.Translations {id:translations;directory:Qt.resolvedUrl("Island/i18n")}
  QtObject {
    id:context
    property var strings:translations
    property bool expanded:true
    property bool hovering:false
    property bool detail:false
    property bool vertical:false
    property bool showAlert:false
    property bool active:true
    property var bar:null
    property int barSize:32
    property int barHeight:32
    property var feedback:null
    function revealFocus(item) {}
  }
  FloatingWindow {
    visible:true;implicitWidth:400;implicitHeight:700
    Column {
      width:parent.width
      OpenBot.Overview {id:overview;width:parent.width;backend:state;presentation:context}
      OpenBot.Indicator {id:indicator;backend:state;presentation:context}
      OpenBot.Settings {id:settingsView;width:parent.width;backend:state;presentation:context}
      Island.OpenBotSessionCard {
        id:card;active:true;width:parent.width;strings:translations;state:state
        row:({id:"agent-1",kind:"agent",title:"Pulse",subtitle:"System engineer",status:"attention",unread:3,waiting:1,activeRoutine:""})
      }
      Flickable {
        id:scroll;width:parent.width;height:80;contentHeight:400;clip:true
        Island.OpenBotSessionCard {
          id:scrollCard;width:parent.width;y:200;active:true;strings:translations;state:state
          row:({id:"agent-bg",kind:"agent",title:"Background",subtitle:"Worker",status:"working",unread:0,waiting:0,activeRoutine:""})
        }
      }
    }
    TestCase {
      id:ui;name:"OpenBotCards";when:false
      function checkCards() {
        var title=findChild(card,"openbotSessionTitle")
        var originalTitleX=title.mapToItem(card,0,0).x,originalHeight=card.implicitHeight
        for(var status of ["working","attention","failed","done","idle"]) {
          card.row={id:"agent-1",kind:"agent",title:"Pulse",subtitle:"System engineer",status:status,unread:0,waiting:0,activeRoutine:""}
          wait(20)
          compare(title.mapToItem(card,0,0).x,originalTitleX,"Status shifted the title")
          compare(card.implicitHeight,originalHeight,"Status changed card height")
          var icon=card.statusIcon
          verify(Math.abs(icon.mapToItem(card,icon.width/2,icon.height/2).y-title.mapToItem(card,0,title.height/2).y)<1,"Status lost title alignment")
          compare(findChild(card,"openbotStatusLabel").color.toString(),card.statusColor.toString())
        }
        card.width=220
        card.row={id:"agent-1",kind:"agent",title:"A very long OpenBot agent name that must elide cleanly",subtitle:"Long routine description for metadata row",status:"attention",unread:4,waiting:1,activeRoutine:""}
        wait(20)
        verify(title.truncated,"Narrow title did not elide")
        var meta=findChild(card,"openbotMetaLabel"),label=findChild(card,"openbotStatusLabel")
        verify(meta.mapToItem(card,meta.width,0).x<=label.mapToItem(card,0,0).x,"Metadata overlaps status")
        card.expanded=true;card.compactOverview=true;wait(20)
        var action=findChild(card,"openbotDetails")
        action.forceActiveFocus();keyClick(Qt.Key_Return);wait(20)
        compare(details.count,1,"Keyboard did not open OpenBot details")
        card.row={id:"agent-1",kind:"agent",title:"Pulse",subtitle:"System engineer",status:"working",unread:0,waiting:0,activeRoutine:""}
        Island.Preferences.values={animationsEnabled:true};Commons.Style.reduceMotion=false
        wait(30)
        var spinner=findChild(card,"openbotSessionSpinner")
        verify(spinner.animating,"Visible work spinner is stopped")
        card.active=false;wait(20);verify(!spinner.animating,"Inactive spinner kept running")
        card.active=true;Commons.Style.reduceMotion=true;wait(20)
        verify(!spinner.animating && spinner.frame===0,"Reduced motion did not stop spinner")
        Commons.Style.reduceMotion=false;wait(20)
        var scrollSpinner=findChild(scrollCard,"openbotSessionSpinner")
        verify(!scrollSpinner.animating,"Offscreen spinner kept running")
        scroll.contentY=180;wait(20)
        verify(scrollSpinner.animating,"Scrolling work into view did not start spinner")
        Commons.Style.cornerRadius=0;wait(20)
        compare(card.radius,0,"Card did not respect square corners")
      }
      function checkFocusAndOpen() {
        var retained=findChild(overview,"openbotSession-agent-a")
        verify(retained,"Missing compact OpenBot card")
        var action=findChild(retained,"openbotDetails")
        action.forceActiveFocus()
        state.receive(JSON.stringify({status:"connected",appRunning:true,appVersion:"0.87.0",rows:JSON.parse(JSON.stringify(state.rows))}))
        wait(20)
        action=findChild(findChild(overview,"openbotSession-agent-a"),"openbotDetails")
        verify(action.activeFocus,"Polling lost keyboard focus")
        context.detail=true;wait(20)
        action=findChild(findChild(overview,"openbotSession-agent-a"),"openbotDetails")
        action.forceActiveFocus();keyClick(Qt.Key_Return);wait(20)
        compare(openedUrls.length,1,"Detail activation did not open OpenBot deep link")
        compare(openedUrls[0],"openbot://agents/agent-a")
        context.detail=false;wait(20)
      }
    }
  }
  SignalSpy {id:details;target:card;signalName:"overviewDetailsRequested"}
  SignalSpy {id:activity;target:state;signalName:"activityChanged"}
  Timer {
    interval:200;running:true
    onTriggered: {
      try {
        ui.checkCards()
        state.allowed=true
        state.accepting=true
        state.receive(JSON.stringify({
          status:"connected",appRunning:true,appVersion:"0.87.0",
          rows:[
            {id:"agent-a",kind:"agent",title:"Pulse",subtitle:"Ops",status:"working",unread:0,waiting:0,activeRoutine:"",updatedAt:200},
            {id:"agent-b",kind:"agent",title:"Skipper",subtitle:"Release",status:"done",unread:4,waiting:0,activeRoutine:"",updatedAt:100}
          ]
        }))
        if(state.workingCount!==1 || state.unreadCount!==4) throw new Error("counts")
        if(!overview.available || !indicator.available) throw new Error("available")
        if(activity.count!==0) throw new Error("initial alert")
        ui.checkFocusAndOpen()
        var nextRows=JSON.parse(JSON.stringify(state.rows))
        nextRows[0].status="attention"
        nextRows[0].waiting=1
        state.receive(JSON.stringify({status:"connected",appRunning:true,appVersion:"0.87.0",rows:nextRows}))
        if(activity.count!==1 || state.attentionCount!==1) throw new Error("attention alert")
        state.receive(JSON.stringify({status:"connected",appRunning:true,appVersion:"0.87.0",rows:nextRows}))
        if(activity.count!==1) throw new Error("duplicate alert")
        state.receive(JSON.stringify({status:"unavailable",reason:"not_found",appRunning:false,rows:[]}))
        state.receive(JSON.stringify({status:"connected",appRunning:true,appVersion:"0.87.0",rows:nextRows}))
        if(activity.count!==1) throw new Error("reconnect alert")
        state.allowed=false
        if(state.rows.length!==0 || state.alertBaseline!==null) throw new Error("cleanup")
        if(overview.available || indicator.available) throw new Error("disabled view")
        console.log("OPENBOT_PASS")
      } catch(e) {console.error("OPENBOT_FAIL",e,e.stack)}
      Qt.quit()
    }
  }
}
