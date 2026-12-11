import QtQuick
import "../.." as Island
Island.ModuleView {
  id:root
  available:!!presentation && (presentation.expanded || presentation.hovering) && !!backend
  implicitHeight:content.implicitHeight
  readonly property bool editing:content.editing
  readonly property bool inPanel:content.section!==""
  readonly property bool adding:content.adding
  function focusActivity(navigation) {
    var target=presentation.activityTarget
    if (target.section) {
      content.openSection(target.section,false)
      return true
    }
    return content.focusIndicatorTile(target.tile,navigation)
  }
  function configure(){content.configure()}
  function showAdd(){content.showAdd()}
  property var observedBackend:null
  readonly property bool observing:visible && !!presentation && presentation.active && content.section===""
  function sync(){
    if(observedBackend && observedBackend!==backend) observedBackend.watch(root,false)
    observedBackend=backend
    if(backend) backend.watch(root,observing)
  }
  onBackendChanged:sync()
  onObservingChanged:sync()
  Component.onCompleted:sync()
  Component.onDestruction:if(observedBackend) observedBackend.watch(root,false)
  property string pendingSection:""
  readonly property bool inDetail:!!presentation && presentation.detail
  onInDetailChanged: {
    if(inDetail && pendingSection!=="") {
      var key=pendingSection
      pendingSection=""
      Qt.callLater(function(){if(root.inDetail) content.openSection(key,true)})
    } else if(!inDetail) pendingSection=""
  }
  function back(){if(content.section || content.editing || content.adding) {content.back();return true}return false}
  Island.ControlsView {
    id:content;objectName:"islandControls"
    anchors { top: parent.top; left: parent.left; right: parent.right }
    // The grid reports its preferred size to the popup. An open native
    // panel can fill a larger viewport without feeding it back into sizing.
    height:root.inPanel ? Math.max(root.height,root.presentation.pageHeight) : root.height
    service:root.presentation.service;strings:root.presentation.strings;bar:root.presentation.bar
    settings:root.presentation.settings;externalFeedback:root.presentation.feedback
    favoritesInteractive:root.presentation.expanded || root.presentation.hovering
    favoriteMode:!root.presentation.detail
    favoriteSize:root.presentation.size || "standard"
    onSectionRequested:key=>{
      root.pendingSection=key
      if(root.inDetail) {root.pendingSection="";content.openSection(key,true)}
      else root.detailsRequested()
    }
    onSummaryRequested:if(root.presentation.detail) root.detailsRequested()
    onAllRequested:root.detailsRequested()
    active:root.presentation.active
    controlState:root.backend
    panelCommand:root.backend ? root.backend.panelCommand : []
    execute:function(argv){
      if(root.backend) root.backend.execute(argv)
      else if(root.presentation.service && typeof root.presentation.service.execute==="function") root.presentation.service.execute(argv)
    }
    systemCall:function(target,method,args){
      var owner=root.backend || root.presentation.service
      return owner && typeof owner.systemCall==="function" ? owner.systemCall(target,method,args) : {ran:false}
    }
    onDismissRequested:root.closeRequested()
    onSettingRequested:(key,value)=>root.settingRequested(key,value)
  }
}
