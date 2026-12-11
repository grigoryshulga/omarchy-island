import QtQuick
import QtTest
import Quickshell
import Quickshell.Networking
import qs.Commons as Commons
import "Island" as Island

ShellRoot {
  id:scene
  property var calls:[]
  property var commands:[]
  property var preferences:[]
  QtObject {
    id:states
    property bool recording:false
    property bool remoteActive:false
    property bool microphoneMuted:false
    property var microphone:({})
    property bool nightLight:false
    property bool stayAwake:false
  }
  QtObject {
    id:tileState
    property var layoutState:actions.layoutState
    property bool on:true
    property bool known:true
    property var toggled:[]
    property var panelCommand:actions.panelCommand
    function watch(item,visible){}
    function execute(argv){scene.commands=scene.commands.concat([argv])}
    function systemCall(target,method,args){return {ran:true}}
    function available(key){return known && ["audio","bluetooth","network","tailscale"].indexOf(key)>=0}
    function enabledState(key){return on}
    function toggle(key){if(available(key)) {toggled=toggled.concat([key]);on=!on}}
  }
  QtObject {id:fakeAdapter;property bool enabled:true}
  QtObject {id:fakeAudio;property bool muted:false}
  QtObject {id:fakeOutput;property var audio:fakeAudio}
  QtObject {id:fakeNetwork;property var backend:NetworkBackendType.NetworkManager;property bool wifiEnabled:true}
  Island.ControlsState {
    id:actions
    adapter:fakeAdapter;output:fakeOutput;networking:fakeNetwork
    execute:function(command){scene.commands=scene.commands.concat([command])}
  }
  QtObject {
    id:service
    property var modules:({controls:tileState})
    property var indicators:states
    property bool doNotDisturb:false
    function setDoNotDisturb(value){doNotDisturb=value}
  }
  QtObject {id:shell;function firstPartyServiceFor(id){return null}}
  QtObject {
    id:bar
    property var shell:shell
    property string position:"top"
    property bool vertical:false
    property int barSize:30
    property color background:"#101315"
    property color foreground:"white"
    property color barForeground:"white"
    property color urgent:"red"
    property string fontFamily:"monospace"
    property bool foregroundAnimationEnabled:true
    property bool transparent:false
    function registerClickTarget(t){}
    function unregisterClickTarget(t){}
    function showTooltip(t,s){}
    function hideTooltip(t){}
    function moduleWidgets(id){return []}
    function run(command){scene.commands=scene.commands.concat([command])}
  }
  FloatingWindow {
    id:controlsWindow
    visible:true;implicitWidth:520;implicitHeight:620
    // Offscreen windows need not apply implicit-size requests after creation.
    // Exercise responsive content directly within a stable window surface.
    property int testWidth:520
    Island.PopupPages {
      id:overviewPages;anchors.fill:parent;visible:false
      expanded:true;service:service;strings:translations;bar:bar
      onPageRequested:index=>selectedPage=index
      onExpandRequested:expanded=true
    }
    Island.IslandContent {
      id:settingsHost;anchors.fill:view;visible:false
      expanded:true;service:service;strings:translations;settings:view.settings
      onSettingRequested:(key,value)=>{scene.preferences=[key,value]}
    }
    Island.ControlsView {
      id:view;anchors.left:parent.left;anchors.top:parent.top;anchors.bottom:parent.bottom;anchors.margins:16
      width:controlsWindow.testWidth-32
      controlState:tileState
      panelCommand:actions.panelCommand
      service:service;bar:bar;strings:translations;active:true
      onSettingRequested:(key,value)=>{scene.preferences=[key,value]}
      execute:function(command){scene.commands=scene.commands.concat([command])}
      systemCall:function(target,method,args){scene.calls=scene.calls.concat([{target:target,method:method}]);return {ran:true}}
    }
  }
  Commons.Translations {id:translations;directory:Qt.resolvedUrl("Island/i18n")}
  TestCase {
    id:test
    when:false
    function check(ok,message){if(!ok){console.log("CONTROLS_FAIL:",message);Qt.quit();throw new Error(message)}}
    function test_controls(){
      Commons.Style.fontFamily="monospace"
      Commons.Style.fontOverrides=({})
      Commons.Style.fontBaseSize=12
      wait(80)
      tryVerify(function(){return actions.layoutState.ready},3000)
      if(Quickshell.env("ISLAND_TEST_RESTORE")==="1") {
        check(view.controlLayout.hidden.indexOf("microphone")>=0 && view.controlLayout.main[0]==="network","Controls layout did not survive restart")
        check(!findChild(view,"controlMicrophone") && !findChild(view,"controlOpen-settings") && findChild(view,"controlOpen-monitors"),"restored composition differs")
        check(view.controlLayout.sizes.network.width===3 && view.controlLayout.sizes.network.height===2,"tile dimensions did not survive restart")
        check(view.controlLayout.labels.network.title==="Connections" && view.controlLayout.labels.network.icon==="◎","tile metadata did not survive restart")
        var savedSection=view.controlLayout.order.filter(function(k){return k.indexOf("section:")===0})[0]
        check(savedSection && view.controlLayout.sections[savedSection].title==="Devices" && view.controlLayout.sections[savedSection].gap===1,"sections did not survive restart")
        check(view.controlLayout.positions.monitors && view.controlLayout.positions.monitors.column===2 && view.controlLayout.positions.monitors.row===7,"free-grid positions did not survive restart")
        console.log("CONTROLS_PASS");Qt.quit();return
      }
      check(view.section==="" && view.implicitHeight>0,"controls landing is empty")
      var loader=findChild(view,"islandNativeControl")
      if(Quickshell.env("ISLAND_TEST_MISSING_SYSTEM")==="1") {
        view.openSection("audio")
        tryVerify(function(){return view.error!==""},4000)
        check(!loader.item,"missing system loaded a stale panel")
        view.back()
        check(view.section==="" && view.error==="","failed panel cannot return to Controls")
        console.log("CONTROLS_PASS");Qt.quit();return
      }
      check(actions.enabledState("audio") && actions.enabledState("network") && actions.enabledState("bluetooth"),"native enabled state differs")
      actions.toggle("audio");check(fakeAudio.muted && !actions.enabledState("audio"),"audio mute did not follow real state")
      actions.toggle("audio");check(!fakeAudio.muted,"audio unmute failed")
      actions.toggle("network");check(!fakeNetwork.wifiEnabled && !actions.enabledState("network"),"Wi-Fi did not turn off")
      actions.toggle("network");check(fakeNetwork.wifiEnabled,"Wi-Fi did not turn on")
      actions.toggle("bluetooth");fakeAdapter.enabled=false;actions.toggle("bluetooth")
      check(scene.commands[0].join(" ")==="omarchy-bluetooth-power off" && scene.commands[1].join(" ")==="omarchy-bluetooth-power on","Bluetooth bypassed persistent native power helper")
      actions.adapter=null;actions.output=null
      check(!actions.available("audio") && !actions.available("bluetooth") && !actions.available("tailscale"),"unavailable device can toggle")
      actions.toggle("audio");actions.toggle("bluetooth");actions.toggle("tailscale");actions.toggle("settings")
      check(scene.commands.length===2,"unavailable function launched a command")
      actions.tailscaleKnown=true;actions.tailscaleEnabled=true
      check(actions.available("tailscale") && actions.enabledState("tailscale"),"authorized Tailscale state missing")
      actions.tailscaleKnown=false
      actions.active=true
      tryVerify(function(){return actions.tailscaleKnown && actions.outputName==="test-output"},3000)
      check(actions.tailscaleEnabled,"Tailscale JSON status was not read")
      actions.toggle("tailscale")
      tryVerify(function(){return !actions.tailscaleEnabled},3000)
      actions.toggle("tailscale")
      tryVerify(function(){return actions.tailscaleEnabled},3000)
      actions.active=false
      scene.commands=[]
      var main=findChild(view,"controlMainGrid")
      check(main && main.height>0,"four-column controls grid is empty")
      for(var key of ["audio","bluetooth","network","tailscale"]) {
        var tile=findChild(view,"controlOpen-"+key)
        check(tile.height<=Commons.Style.space(52),"main tile is not compact")
        check(tile.showLed && tile.selected,"enabled function has no indicator: "+key)
        mouseClick(tile,tile.width/2,tile.height/2,Qt.RightButton);wait(10)
        check(view.section==="" && !tile.selected && tileState.toggled.slice(-1)[0]===key,"right click did not toggle without opening: "+key)
        tileState.on=true;wait(10)
        var toggle=findChild(tile,"controlStateToggle")
        check(toggle && toggle.visible,"LED has no toggle button: "+key)
        mouseClick(toggle,toggle.width/2,toggle.height/2);wait(10)
        check(view.section==="" && !tile.selected,"LED click opened panel instead of toggling: "+key)
        toggle.forceActiveFocus();keyClick(Qt.Key_Space);wait(10)
        check(tile.selected,"Focused LED cannot toggle with Space: "+key)
        check(tile.selected,"indicator did not follow external state: "+key)
      }
      for(var key of ["monitors"]) {
        var tile=findChild(view,"controlOpen-"+key),count=tileState.toggled.length
        check(!tile.showLed,"non-toggle tile has an indicator")
        mouseClick(tile,tile.width/2,tile.height/2,Qt.RightButton)
        check(tileState.toggled.length===count && view.section==="","non-toggle right click changed state")
      }
      tileState.known=false;wait(10)
      check(!findChild(view,"controlOpen-bluetooth").showLed,"unavailable state shown as enabled")
      tileState.known=true
      var audioTile=findChild(view,"controlOpen-audio")
      mouseClick(audioTile,audioTile.width/2,audioTile.height/2,Qt.LeftButton)
      check(view.section==="audio","left click no longer opens panel")
      view.back();wait(50)
      var dnd=findChild(view,"controlDnd")
      mouseClick(dnd,dnd.width/2,dnd.height/2,Qt.RightButton)
      check(service.doNotDisturb,"quick control right click did not toggle")
      mouseClick(dnd,dnd.width/2,dnd.height/2,Qt.RightButton)
      view.toggleMode("dnd");check(service.doNotDisturb,"DND did not toggle")
      wait(190)
      check(findChild(findChild(view,"controlDnd"),"controlIndicatorGlow").shown>0.99,"active control has no braille status light")
      view.toggleMode("microphone");check(scene.commands[0][0]==="omarchy-audio-input-mute","microphone missed native LED-aware action")
      view.toggleMode("nightLight");view.toggleMode("stayAwake")
      check(scene.calls[0].target==="nightlight" && scene.calls[1].target==="idle","native indicator actions were not used")
      view.toggleMode("recording");states.recording=true;view.toggleMode("recording")
      check(scene.commands[1][0]==="omarchy-menu" && scene.commands[2][1]==="--stop-recording","capture actions differ from stock")
      var stableHeight=view.implicitHeight
      check(!findChild(view,"controlOpen-settings"),"Controls still has a Settings tile")
      view.openSection("settings");wait(20)
      check(view.section==="" && !loader.active,"Controls still opens the removed Settings route")
      view.visible=false;settingsHost.visible=true
      findChild(settingsHost,"overviewCustomize").clicked();wait(40)
      var settingsWindow=Island.IslandSettingsWindow,settingsView=settingsWindow.view
      check(settingsView.visible,"Customization did not open Settings")
      check(settingsView.sidebar && findChild(settingsView,"settingsTab-overview").y>findChild(settingsView,"settingsTab-general").y,"wide window did not arrange its sections vertically")
      var settingsHeight=settingsHost.implicitHeight
      for(var windowWidth of [520,360]) {
        settingsWindow.width=windowWidth;wait(40)
        check(settingsView.width===windowWidth-2*Island.Design.gap.large,"settings viewport did not reach requested width: "+windowWidth)
        for(var tabName of ["general","panel","alerts","modules","limits","overview"]) {
          var tab=findChild(settingsView,"settingsTab-"+tabName),label=findChild(tab,"tabLabel")
          check(label.text.length>0 && label.width>=label.implicitWidth,"settings tab label is clipped: "+tabName+" ("+label.width+" < "+label.implicitWidth+")")
          tab.forceActiveFocus();wait(20)
          var at=tab.mapToItem(settingsView,0,0)
          check(at.x>=-1 && at.x+tab.width<=settingsView.width+1 && at.y+tab.height<=findChild(settingsView,"settingsViewport").y,"focused settings tab was not revealed: "+tabName)
          check(at.y===0,"settings categories wrapped into another row")
        }
      }
      settingsWindow.width=520;controlsWindow.testWidth=520;wait(40)
      var hover=findChild(settingsView,"setting-hoverPreview")
      hover.toggled()
      check(scene.preferences[0]==="hoverPreview" && scene.preferences[1]===false,"toggle did not persist")
      for(var category of ["panel","modules","alerts","general"]) {
        findChild(settingsView,"settingsTab-"+category).clicked();wait(20)
        check(settingsHost.implicitHeight===settingsHeight,"settings category resized the popup")
        if(category==="panel") check(findChild(settingsView,"clockAdd") && !findChild(settingsView,"setting-overviewEnabled"),"Panel should contain the clock builder without Island pages")
        if(category==="modules") {
          var musicBackground=findChild(settingsView,"setting-musicVisualizationBackground")
          check(musicBackground && musicBackground.options.length===4,"music backgrounds are missing")
          for(var background of musicBackground.options) {
            musicBackground.changed(background.value)
            check(scene.preferences[0]==="musicVisualizationBackground" && scene.preferences[1]===background.value,"music background did not persist: "+background.value)
          }
          var musicStyle=findChild(settingsView,"setting-musicVisualizationStyle")
          check(musicStyle && musicStyle.options.length===10,"music styles are missing")
          for(var option of musicStyle.options) {
            musicStyle.changed(option.value)
            check(scene.preferences[0]==="musicVisualizationStyle" && scene.preferences[1]===option.value,"music style did not persist: "+option.value)
          }
        }
        if(category==="alerts") {
          var style=findChild(settingsView,"setting-notificationStyle")
          style.changed("bar")
          check(scene.preferences[0]==="notificationStyle" && scene.preferences[1]==="bar","notification style did not persist")
        }
      }
      var viewport=findChild(settingsView,"settingsViewport")
      var delay=findChild(settingsView,"setting-hoverDelay"),delayHeight=delay.parent.parent.implicitHeight
      view.settings={hoverPreview:false};wait(20)
      check(!delay.enabled && delay.parent.parent.implicitHeight===delayHeight,"dependent delay moved or stayed interactive")
      view.settings={};wait(20)
      check(delay.enabled,"delay did not follow its parent switch")
      var opening=findChild(settingsView,"setting-openingPage"),openingLabel=findChild(settingsView,"settingLabel-openingPage")
      check(opening.mapToItem(settingsView,0,0).y<openingLabel.mapToItem(settingsView,0,0).y+openingLabel.height,"wide choice did not stay inline")
      settingsWindow.width=360;controlsWindow.testWidth=360
      var fontSize=Commons.Style.fontBaseSize
      Commons.Style.fontOverrides=({});Commons.Style.fontBaseSize=fontSize*1.5;wait(40)
      check(view.width===328,"narrow fixture did not resize the tested content")
      console.log("CONTROLS_LAYOUT",Commons.I18n.language,openingLabel.font.family,openingLabel.font.pixelSize,view.width)
      check(opening.width<=settingsView.width && opening.mapToItem(settingsView,0,0).y>=openingLabel.mapToItem(settingsView,0,0).y+openingLabel.height,"narrow choice did not move below label")
      for(var tabName of ["general","panel","alerts","modules","limits","overview"]) {
        var tab=findChild(settingsView,"settingsTab-"+tabName)
        tab.forceActiveFocus();wait(20)
        var at=tab.mapToItem(settingsView,0,0)
        check(at.x>=-1 && at.x+tab.width<=settingsView.width+1,"large text tab cannot be reached")
      }
      Commons.Style.fontBaseSize=fontSize;settingsWindow.width=520;controlsWindow.testWidth=520;wait(40)
      findChild(settingsView,"settingsTab-modules").clicked();wait(20)
      check(viewport.contentHeight>viewport.height,"long settings category is not scrollable")
      viewport.contentY=viewport.contentHeight-viewport.height
      findChild(settingsView,"settingsTab-panel").clicked();wait(20)
      check(viewport.contentY===0,"category switch retained previous scroll position")
      findChild(settingsView,"settingsTab-limits").clicked();wait(20)
      var warning=findChild(settingsView,"setting-agentLimitsWarning"),critical=findChild(settingsView,"setting-agentLimitsCritical")
      check(warning && critical && warning.maximum===100 && warning.step===5 && critical.value===5,"agent limit thresholds were lost during regrouping")
      warning.moved(35)
      check(scene.preferences[0]==="agentLimitsWarning" && scene.preferences[1]===35,"agent limit threshold did not persist")
      findChild(settingsView,"settingsTab-modules").clicked();wait(20)
      var answer=findChild(settingsView,"setting-t3Responses"),answerHeight=answer.parent.parent.implicitHeight
      check(!answer.enabled,"T3 responses are interactive while integration is off")
      view.settings={t3Enabled:true};wait(20)
      check(answer.enabled && answer.parent.parent.implicitHeight===answerHeight,"T3 responses did not follow parent or moved form")
      view.settings={}
      settingsWindow.close();controlsWindow.contentItem.Window.window.requestActivate();settingsHost.visible=false;view.visible=true;wait(30)
      for(var section of ["audio","bluetooth","network","tailscale","monitors"]){
        view.openSection(section)
        check(view.implicitHeight===stableHeight,"opening a native section resized Controls: "+section)
        tryVerify(function(){return loader.item && loader.item.opened},4000)
        check(view.implicitHeight===stableHeight,"loading native content resized Controls: "+section)
        check(loader.status===Loader.Ready && loader.item && loader.item.opened,"native section did not load: "+section)
        tryVerify(function(){return loader.item.inlineContentHeight>0},2000)
        var power=findChild(loader.item,"controlPowerSwitch")
        if(power) check(power.trackHeight===Commons.Style.space(20),"native switch does not follow Island sizing: "+section)
        check(!loader.item.manageIpc,"native panel owns global IPC: "+section)
        check(view.section===section,"native section lost its selection")
        if(section!=="network") {
          var ownViewport=findChild(loader.item,"inlinePanelViewport")
          check(ownViewport.contentHeight===ownViewport.height,"host displaced native scrolling: "+section)
        }
        if(section==="network") {
          var viewport=findChild(loader.item,"inlinePanelViewport")
          check(viewport.contentHeight>=viewport.height && viewport.clip,"Network is not contained in a scroll viewport")
          if(viewport.contentHeight>viewport.height) {viewport.contentY=viewport.contentHeight-viewport.height;check(viewport.contentY>0,"Network cannot scroll");viewport.contentY=0}
        }
        if(section==="tailscale") {
          loader.item.persistRecentMullvad("NL")
          check(scene.preferences[0]==="recentMullvadRegions" && scene.preferences[1][0]==="NL","native preferences did not route to Island")
          view.settings={recentMullvadRegions:["NL"]}
          loader.item.persistRecentMullvad("DE")
          check(scene.preferences[1].join(",")==="DE,NL","native settings stopped following Island updates")
        }
        findChild(view,"controlBack").clicked();wait(30)
        check(view.section==="" && !loader.active,"back did not return to Controls or stop native backend")
      }
      // Editing preserves the actual layout, without inserting a form or row toolbars.
      var beforeEditWidth=findChild(view,"controlOpen-audio").width
      var beforeEditHeight=view.implicitHeight
      view.configure();wait(60)
      check(findChild(view,"controlOpen-audio").width===beforeEditWidth && view.implicitHeight===beforeEditHeight,"editing changed the layout geometry")
      check(view.editing && view.section==="" && !loader.active,"editing left the controls grid")
      check(findChild(view,"controlOpen-audio"),"editing hides actual tiles")
      check(!findChild(view,"controlOpen-settings"),"Editor restored the removed Settings tile")
      var tailscaleTile=findChild(view,"controlOpen-tailscale")
      tailscaleTile.clicked();wait(20)
      findChild(view,"controlFavoriteToggle").clicked();wait(30)
      check(view.controlLayout.favorites.indexOf("tailscale")===5,"new favorite missing from saved order")
      var earlier=findChild(view,"controlFavoriteOrderLess")
      check(earlier.visible,"new favorite has no placement controls")
      mouseClick(earlier);wait(30)
      check(view.favoriteTiles.keys.indexOf("tailscale")===4,"favorite did not move into the visible slots")
      mouseClick(findChild(view,"controlWidthMore"));mouseClick(findChild(view,"controlHeightMore"));wait(30)
      check(view.controlLayout.sizes.tailscale.width===3 && view.controlLayout.sizes.tailscale.height===2,"click-only sizing failed")
      mouseClick(findChild(view,"controlRowLess"));wait(30)
      check(view.controlLayout.positions.tailscale && view.controlLayout.positions.tailscale.row===0,"click-only free-grid positioning failed")
      view.back();wait(30)
      findChild(view,"controlOpen-tailscale").clicked();wait(20)
      findChild(view,"controlLayoutReset").clicked();wait(20)
      var resetCancel=findChild(view,"controlResetCancel")
      check(resetCancel.activeFocus && view.controlLayout.favorites.indexOf("tailscale")===4,"reset applied before confirmation or defaulted to destructive action")
      resetCancel.clicked();wait(30)
      check(view.controlLayout.sizes.tailscale.width===3,"cancelled reset changed layout")
      findChild(view,"controlOpen-tailscale").clicked();wait(20)
      findChild(view,"controlLayoutReset").clicked();findChild(view,"controlResetConfirm").clicked();wait(30)
      check(!view.controlLayout.sizes.tailscale && view.controlLayout.favorites.indexOf("tailscale")<0,"confirmed reset did not restore layout")
      var audio=findChild(view,"controlOpen-audio")
      audio.forceActiveFocus();wait(10)
      keyClick(Qt.Key_Left,Qt.ShiftModifier);wait(30)
      audio=findChild(view,"controlOpen-audio")
      check(audio.iconOnly && view.controlLayout.sizes.audio.width===1,"quarter tile does not use icon-only layout")
      check(audio.activeFocus,"resizing lost tile focus")
      keyClick(Qt.Key_Down,Qt.ShiftModifier);wait(30)
      check(view.controlLayout.sizes.audio.height===2,"keyboard height resize failed")
      var resize=findChild(view,"controlResize-audio")
      mousePress(resize,resize.width/2,resize.height/2)
      mouseMove(resize,resize.width/2+130,resize.height/2+55,30)
      check(view.controlLayout.sizes.audio.width===1,"resize persisted before pointer release")
      mouseRelease(resize,resize.width/2+130,resize.height/2+55);wait(30)
      check(view.controlLayout.sizes.audio.width===2 && view.controlLayout.sizes.audio.height===3,"pointer resize did not snap to grid")
      var fontSize=findChild(view,"controlOpen-audio").fontSize
      actions.layoutState.resize("audio",3,1);wait(20)
      check(!findChild(view,"controlOpen-audio").iconOnly && findChild(view,"controlOpen-audio").fontSize===fontSize,"three-quarter tile changed typography")
      actions.layoutState.resize("audio",4,1);wait(20)
      check(findChild(view,"controlOpen-audio").width===main.width,"full-row tile does not fill the grid")
      actions.layoutState.reset();wait(30)
      var grip=findChild(view,"controlDrag-audio"),target=findChild(view,"controlDrag-network")
      var point=target.mapToItem(grip,target.width/2,target.height/2)
      mousePress(grip,grip.width/2,grip.height/2)
      mouseMove(grip,point.x,point.y,80)
      mouseRelease(grip,point.x,point.y);wait(40)
      check(view.controlLayout.positions.audio.row===1 && view.controlLayout.positions.audio.column===0,"drag did not place tile onto target cell")
      check(view.controlLayout.positions.network.row===0 && view.controlLayout.positions.network.column===0,"drag onto occupied tile did not swap cleanly")
      // Dragging into an empty cell keeps empty space free without compacting.
      actions.layoutState.reset();wait(30)
      grip=findChild(view,"controlDrag-audio")
      var remoteTile=findChild(view,"controlRemote")
      var emptyRight=remoteTile.mapToItem(grip,remoteTile.width+remoteTile.width/2,remoteTile.height/2)
      mousePress(grip,grip.width/2,grip.height/2)
      mouseMove(grip,emptyRight.x,emptyRight.y,80)
      mouseRelease(grip,emptyRight.x,emptyRight.y);wait(40)
      check(view.controlLayout.positions.audio.column===2 && view.controlLayout.positions.audio.row===5,"drag did not place tile into empty cell")
      check(view.controlLayout.positions.bluetooth.column===2 && view.controlLayout.positions.bluetooth.row===0,"dragging to empty cell compacted unrelated tiles")
      // Keyboard Ctrl+Arrow moves tiles freely on the 2D grid.
      findChild(view,"controlOpen-audio").forceActiveFocus();wait(10)
      keyClick(Qt.Key_Up,Qt.ControlModifier);wait(20)
      check(view.controlLayout.positions.audio.row===4,"Ctrl+Up did not move tile freely")
      actions.layoutState.reset();wait(30)
      // The icon remains part of the drag surface; dragging must not open its editor.
      grip=findChild(view,"controlDrag-audio");target=findChild(view,"controlDrag-network")
      point=target.mapToItem(grip,target.width/2,target.height/2)
      mousePress(grip,16,grip.height/2)
      mouseMove(grip,point.x,point.y,80)
      mouseRelease(grip,point.x,point.y);wait(30)
      var editPopup=findChild(view,"controlEditPopup")
      check(view.controlLayout.positions.audio.row===1 && !editPopup.opened,"dragging by icon opened the editor")
      actions.layoutState.reset();wait(30)
      // Edit names in a non-overlapping popover; Escape cancels without leaving the grid.
      var audioGrip=findChild(view,"controlDrag-audio")
      mouseDoubleClickSequence(audioGrip,audioGrip.width/2,audioGrip.height/2);wait(30)
      var nameField=findChild(editPopup.contentItem,"controlEdit-audio")
      check(editPopup.opened && nameField && nameField.visible && nameField.activeFocus,"name editor popover did not open")
      var audioTileRect=findChild(view,"controlOpen-audio").mapToItem(view,0,0)
      var audioTileW=findChild(view,"controlOpen-audio").width,audioTileH=findChild(view,"controlOpen-audio").height
      var popupPos=editPopup.contentItem.mapToItem(view,0,0)
      var overlapsTile=popupPos.x<audioTileRect.x+audioTileW && popupPos.x+editPopup.width>audioTileRect.x && popupPos.y<audioTileRect.y+audioTileH && popupPos.y+editPopup.height>audioTileRect.y
      check(!overlapsTile,"edit popover overlapped the edited tile")
      nameField.text="Discard";wait(10)
      check(findChild(view,"controlOpen-audio").title==="Discard","edit popover did not live-preview title on the tile")
      keyClick(Qt.Key_Escape);wait(20)
      check(view.editing && !editPopup.opened && !view.controlLayout.labels.audio,"Escape did not cancel rename")
      findChild(view,"controlOpen-audio").forceActiveFocus();keyClick(Qt.Key_F2);wait(20)
      nameField=findChild(editPopup.contentItem,"controlEdit-audio")
      nameField.text="Speakers";keyClick(Qt.Key_Return);wait(20)
      check(findChild(view,"controlOpen-audio").title==="Speakers","rename was not applied")
      audioGrip=findChild(view,"controlDrag-audio")
      mouseClick(audioGrip,16,audioGrip.height/2);wait(20)
      var iconField=findChild(editPopup.contentItem,"controlEditIcon-audio")
      check(editPopup.opened && iconField && iconField.visible && iconField.activeFocus && iconField.maximumLength===16,"icon click did not focus icon editor")
      iconField.text="♪";keyClick(Qt.Key_Return);wait(20)
      check(findChild(view,"controlOpen-audio").glyph==="♪","custom tile icon was not applied")
      view.showAdd();wait(30)
      findChild(view.addMenuContent,"controlAddSection").clicked();wait(30)
      check(!view.adding,"adding a section left the add menu open")
      var sectionKey=view.controlLayout.order[0]
      check(sectionKey.indexOf("section:")===0,"section was not inserted before row")
      nameField=findChild(editPopup.contentItem,"controlEdit-"+sectionKey)
      check(editPopup.opened && nameField && nameField.visible && nameField.activeFocus,"new section did not begin rename")
      nameField.text="Devices";keyClick(Qt.Key_Return);wait(20)
      findChild(view,"controlMore-"+sectionKey).clicked();wait(20)
      findChild(view,"controlGapMore").clicked();findChild(view,"controlGapMore").clicked();wait(20)
      check(view.controlLayout.sections[sectionKey].title==="Devices" && view.controlLayout.sections[sectionKey].gap===2,"section title or spacing was not applied")
      findChild(view,"controlHide").clicked();wait(20)
      check(view.controlLayout.order.indexOf(sectionKey)<0 && findChild(view,"controlOpen-audio"),"deleting a heading deleted its tiles")
      actions.layoutState.reset();wait(30)
      tryVerify(function(){return view.externalControls.length===1},3000)
      check(view.externalControls[0].key==="plugin:fixture.control","catalog included incompatible plugins")
      view.showAdd();wait(30)
      check(findChild(view,"controlOpen-audio").visible,"add dropdown replaced the controls grid")
      keyClick(Qt.Key_Escape);wait(30)
      check(!view.adding && view.editing,"Escape did not close only the add dropdown")
      view.showAdd();wait(30)
      var search=findChild(view,"controlPluginSearch")
      search.text="no match";wait(20)
      check(!findChild(view.addMenuContent,"controlAdd-plugin:fixture.control"),"plugin search did not filter")
      search.text="Fixture";wait(20)
      findChild(view.addMenuContent,"controlAdd-plugin:fixture.control").clicked();wait(30)
      view.back();wait(30)
      check(!view.editing && findChild(view,"controlOpen-plugin:fixture.control"),"external plugin tile missing after inline editing")
      findChild(view,"controlOpen-plugin:fixture.control").clicked()
      tryVerify(function(){return !!view.error || loader.item && loader.item.opened},4000)
      check(!view.error,"catalogued external panel failed to load: "+view.error)
      check(loader.item && loader.item.moduleName==="fixture.control" && !loader.item.manageIpc,"external panel contract differs")
      check(loader.item.bar.pluginId==="fixture.control" && loader.item.settings.exampleValue===7 && loader.item.settings.recentMullvadRegions===undefined,"external panel received another module identity or settings")
      tryVerify(function(){return loader.item.keyboardTarget && loader.item.keyboardTarget.activeFocus})
      var action=findChild(loader.item,"fixtureAction")
      var foreign=findChild(loader.item,"fixtureForeignButton")
      check(action.visible && action.fontSize===Island.Design.type.body,"adapted external action is missing or uses the wrong font size")
      check(foreign.visible && !foreign.highlighted,"qualified Qt Controls button was not preserved")
      keyClick(Qt.Key_Return)
      tryVerify(function(){return foreign.highlighted})
      var externalViewport=findChild(loader.item,"inlinePanelViewport")
      tryVerify(function(){return externalViewport.interactive && externalViewport.contentHeight>externalViewport.height})
      externalViewport.contentY=externalViewport.contentHeight-externalViewport.height
      var foreignTop=foreign.mapToItem(externalViewport,0,0).y
      check(foreignTop>=0 && foreignTop+foreign.height<=externalViewport.height,"expanded external actions remain outside the viewport after scrolling")
      keyClick(Qt.Key_Escape)
      tryVerify(function(){return !view.section && !loader.item})
      actions.layoutState.reset();wait(30)
      // A helper finishing after navigation must not load its old section.
      view.openSection("audio");view.openSection("bluetooth");view.openSection("network")
      tryVerify(function(){return loader.item && loader.item.moduleName==="omarchy.network"},4000)
      loader.item.close()
      tryVerify(function(){return view.section==="" && !loader.item},1000)
      view.openSection("tailscale");view.back();wait(150)
      check(!loader.item && view.section==="","late helper reopened a closed panel")
      var commandCount=scene.commands.length
      view.launchExternalPanel("unknown.plugin","{}")
      check(scene.commands.length===commandCount,"unrecognized external panel was launched")
      view.launchExternalPanel("omarchy.wifiqr","{}")
      check(scene.commands[commandCount][0]==="omarchy-shell" && scene.commands[commandCount][3]==="omarchy.wifiqr","native Wi-Fi share card did not use the shell route")
      view.openSection("audio");tryVerify(function(){return loader.item && loader.item.opened},4000);view.active=false;wait(30)
      check(!loader.active,"closing Controls left native polling/scanning active")
      view.active=true;tryVerify(function(){return loader.item && loader.item.opened},4000)
      check(loader.item && loader.item.opened,"native detail did not resume on reopen")
      view.back();wait(30)
      view.active=false;view.visible=false;overviewPages.visible=true;wait(60)
      check(!findChild(overviewPages,"islandTabControls"),"Controls still has a separate tab")
      check(overviewPages.enabledPages.indexOf(0)<0,"Controls remains in page navigation")
      var favorites=findChild(overviewPages,"controlFavorites")
      check(favorites && favorites.visible && findChild(overviewPages,"controlFavorite-audio"),"Overview favorites strip is missing")
      var savedLayout=actions.layoutState.layout,savedPreferences=Island.Preferences.values
      var favoriteKeys=["audio","bluetooth","network","tailscale","monitors","microphone","dnd","nightLight","stayAwake","recording","remote"]
      actions.layoutState.commit(Object.assign({},savedLayout,{favorites:favoriteKeys}))
      overviewPages.anchors.fill=null;overviewPages.height=620
      for(var panelWidth of [328,520]) for(var mode of ["minimal","standard","large"]) {
        overviewPages.width=panelWidth
        Island.Preferences.values=Object.assign({},savedPreferences,{overviewLayout:[{id:"controls",visible:true,size:mode}]});wait(30)
        var columns=mode==="minimal" ? 3 : 5,count=mode==="large" ? 10 : columns
        var grid=findChild(overviewPages,"controlFavoritesGrid"),all=findChild(overviewPages,"controlAll")
        check(all.iconText!=="" && all.text==="","All controls must be an inline arrow tile")
        check(all.y===grid.y && all.x>=grid.x+grid.width,"Arrow tile is not beside favorites")
        for(var i=0;i<favoriteKeys.length;i++) {
          var favorite=findChild(overviewPages,"controlFavorite-"+favoriteKeys[i])
          check(i<count ? !!favorite : !favorite,"Incorrect favorite count for "+mode)
          if(favorite) {
            check(favorite.x>=0 && favorite.x+favorite.width<=grid.width+1,"Favorite overflows a narrow panel")
            check(Math.abs(favorite.y-Math.floor(i/columns)*(favorite.height+grid.rowSpacing))<1,"Favorites do not use the requested rows")
          }
        }
        check(actions.layoutState.layout.favorites.length===favoriteKeys.length,"Changing size discarded saved favorites")
        if(panelWidth===520 && Quickshell.env("ISLAND_CONTROLS_CAPTURE"))
          grabImage(controlsWindow.contentItem).save(Quickshell.env("ISLAND_CONTROLS_CAPTURE")+"-"+mode+".png")
      }
      actions.layoutState.commit(Object.assign({},savedLayout,{favorites:[]}));wait(30)
      check(findChild(overviewPages,"controlAll").visible,"Empty favorites hid access to all controls")
      actions.layoutState.commit(savedLayout);Island.Preferences.values=savedPreferences
      overviewPages.anchors.fill=controlsWindow.contentItem;wait(30)
      var previousDnd=service.doNotDisturb
      findChild(overviewPages,"controlFavorite-dnd").clicked()
      check(service.doNotDisturb!==previousDnd,"favorite quick control did not execute")
      actions.layoutState.favorite("audio");wait(20)
      check(!findChild(overviewPages,"controlFavorite-audio"),"favorite removal did not update Overview")
      actions.layoutState.favorite("audio");wait(20)
      var favoriteAudio=findChild(overviewPages,"controlFavorite-audio")
      favoriteAudio.forceActiveFocus();favoriteAudio.clicked();wait(50)
      var overviewControl=findChild(overviewPages,"islandNativeControl")
      tryVerify(function(){return overviewControl.item && overviewControl.item.opened},4000)
      check(overviewPages.controls && overviewPages.selectedPage===1,"favorite panel did not open within Overview")
      check(!findChild(overviewPages,"overviewBack").visible && findChild(overviewPages,"controlBack").visible,"native detail still has duplicate outer navigation")
      var nativeBack=findChild(overviewPages,"controlBack")
      compare(nativeBack.x,0,"Native panel Back must be at the leading edge")
      var panelViewport=findChild(overviewControl.item,"inlinePanelViewport")
      var overviewViewport=findChild(overviewPages,"overviewScroll")
      var panelBottom=panelViewport.mapToItem(overviewViewport,0,panelViewport.height).y
      check(Math.abs(panelBottom-overviewViewport.height)<1,"native panel clips before the Overview bottom: "+panelBottom+" < "+overviewViewport.height)
      findChild(overviewPages,"controlBack").clicked();wait(30)
      check(!overviewPages.controls && favorites.visible,"Controls did not restore Overview summary")
      check(favoriteAudio.activeFocus,"Direct panel Back lost its favorite focus")
      var beforeSettings=actions.layoutState.layout
      actions.layoutState.commit(Object.assign({},beforeSettings,{favorites:["settings"]}));wait(30)
      check(!findChild(overviewPages,"controlFavorite-settings"),"Legacy Settings favorite survived migration")
      actions.layoutState.commit(beforeSettings);wait(30)
      findChild(overviewPages,"controlAll").forceActiveFocus();keyClick(Qt.Key_Return);wait(30)
      check(overviewPages.controls && findChild(overviewPages,"controlOpen-audio").visible && !findChild(overviewPages,"controlOpen-settings"),"All controls did not open full controls")
      var gridBack=findChild(overviewPages,"overviewBack")
      compare(gridBack.x,0,"Controls grid moved Back away from the leading edge")
      findChild(overviewPages,"controlCustomize").clicked();wait(30)
      compare(gridBack.x,0,"Editing Controls moved Back")
      check(findChild(overviewPages,"controlAddMenu").visible,"editing has no add button beside the gear")
      check(overviewPages.back() && overviewPages.controls,"Back did not exit inline editing before leaving Controls")
      overviewPages.back();wait(20)
      // Hover preview exposes settings and interactive favorite controls.
      overviewPages.expanded=false;overviewPages.hovering=true;wait(30)
      check(findChild(overviewPages,"overviewCustomize").visible,"Settings gear is hidden during hover preview")
      var hoverDnd=findChild(overviewPages,"controlFavorite-dnd")
      var hoverAudio=findChild(overviewPages,"controlFavorite-audio")
      var hoverAll=findChild(overviewPages,"controlAll")
      check(hoverDnd.enabled && hoverAudio.enabled && hoverAll.enabled,"Favorite controls are not interactive during hover preview")
      var beforeHoverDnd=service.doNotDisturb
      hoverDnd.clicked();wait(20)
      check(service.doNotDisturb!==beforeHoverDnd,"Hover favorite quick toggle did not execute")
      hoverAudio.clicked()
      tryVerify(function(){return overviewPages.expanded && overviewPages.controls && overviewControl.item && overviewControl.item.opened},4000)
      findChild(overviewPages,"controlBack").clicked();wait(30)
      overviewPages.expanded=true;overviewPages.hovering=false;wait(20)
      actions.layoutState.move("main","network","audio")
      actions.layoutState.toggle("microphone")
      actions.layoutState.resize("network",3,2)
      actions.layoutState.label("network","Connections","◎")
      actions.layoutState.addSection("network","Devices")
      actions.layoutState.section(view.controlLayout.order[0],"Devices",1)
      actions.layoutState.place("monitors",2,7)
      wait(50)
      console.log("CONTROLS_PASS");Qt.quit()
    }
  }
  Timer {interval:200;running:true;onTriggered:test.test_controls()}
}
