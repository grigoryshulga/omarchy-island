import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts
import qs.Commons
import qs.Commons as Commons
import ".." as Island
import "Layout.js" as Model

ColumnLayout {
  id:root
  required property var host
  readonly property var backend:host.layoutState
  readonly property var layout:host.controlLayout
  readonly property var placements:Model.tiles(layout)
  readonly property int contentRows:placements.reduce(function(rows,p){return Math.max(rows,p.row+p.height)},0)
  readonly property int gridRows:Math.max(1,dragKey!=="" && dragTile ? Math.max(contentRows+1,dropRow+dragTile.height) : contentRows)
  property string editKey:""
  property string editKind:"name"
  property string draftName:""
  property string draftIcon:""
  property bool editCanceled:false
  property rect editTileRect:Qt.rect(0,0,0,0)
  property string menuKey:""
  property point menuPoint
  readonly property real gridGap:Island.Design.gap.small
  function placementFor(key) {
    for(var i=0;i<placements.length;i++) if(placements[i].key===key) return placements[i]
    return null
  }
  function beginEdit(key,kind) {
    menu.close()
    selectedKey=key;editKind=kind;editCanceled=false;editKey=key
    draftName=root.host.controlTitle(key)
    draftIcon=Model.sectionKey(key) ? "" : ((root.layout.labels[key] || {}).icon || "")
    for(var i=0;i<tiles.count;i++) if(tiles.itemAt(i).modelData.key===key) {
      var item=tiles.itemAt(i)
      var pt=item.mapToItem(root,0,0)
      editTileRect=Qt.rect(pt.x,pt.y,item.width,item.height)
      break
    }
    editNameField.text=draftName
    editIconField.text=draftIcon
    editPopup.open()
    Qt.callLater(function(){
      if(root.editKey!==key) return
      var field=kind==="icon" && !Model.sectionKey(key) ? editIconField : editNameField
      field.forceActiveFocus();field.selectAll()
    })
  }
  function saveEdit() {
    var key=editKey
    if(!key) return
    var nameText=editNameField.text
    var iconText=editIconField.text
    editCanceled=true
    editKey=""
    editPopup.close()
    if(Model.sectionKey(key)) backend.section(key,nameText,(layout.sections[key] || {}).gap || 0)
    else backend.label(key,nameText,iconText)
    focusTile(key)
  }
  function dismissEditor() {
    if(editKey) {
      var key=editKey
      editCanceled=true
      editKey=""
      editPopup.close()
      focusTile(key)
      return true
    }
    if(menu.opened) {menu.close();return true}
    return false
  }
  function showMenu(key,item) {
    if(editKey) dismissEditor()
    menu.page="actions";selectedKey=key;menuKey=key
    menuPoint=item.mapToItem(root,0,item.height)
    menu.open()
  }
  function addSection(before) {
    var old=layout.order.slice()
    backend.addSection(before,host.strings.t("controls.section"))
    var added=backend.layout.order.filter(function(key){return old.indexOf(key)<0})
    if(added.length) beginEdit(added[0],"name")
  }
  function setGap(value) {
    backend.section(menuKey,(layout.sections[menuKey] || {}).title || "",value)
  }
  property string selectedKey:"audio"
  property string dragKey:""
  property var dragTile:null
  property int dropColumn:0
  property int dropRow:0
  property point dragPoint
  property point dragOffset
  property string resizeKey:""
  property int previewWidth:2
  property int previewHeight:1
  readonly property var resizePlacement:resizeKey ? Model.tiles(Model.resize(layout,resizeKey,previewWidth,previewHeight)).filter(function(p){return p.key===root.resizeKey})[0] : null
  readonly property bool selectedSection:Model.sectionKey(selectedKey)
  function cancelGesture() {dragKey="";dragTile=null;resizeKey=""}
  Connections {
    target:root.host
    function onEditingChanged(){root.cancelGesture();root.dismissEditor();menu.close()}
  }
  readonly property real rowHeight:Math.max(Island.Design.controlHeight,Style.space(52))
  spacing:root.gridGap
  function focusFirst() {
    selectedKey=placements.length ? placements[0].key : ""
    focusTile(selectedKey)
  }
  function tileFor(key) {
    for (var i=0;i<tiles.count;i++) {
      var entry=tiles.itemAt(i)
      if (entry.modelData.key===key) return entry.tile
    }
    return null
  }
  function focusTile(key) {
    if(!host.editing && Model.sectionKey(key)) {
      var next=layout.order.slice(layout.order.indexOf(key)+1).filter(function(k){return !Model.sectionKey(k) && root.layout.hidden.indexOf(k)<0})
      key=next.length ? next[0] : ""
    }
    if(!key) {host.forceActiveFocus();return}
    Qt.callLater(function(){var tile=root ? root.tileFor(key) : null;if(tile) tile.forceActiveFocus()})
  }
  function resize(key,w,h) {if(backend) backend.resize(key,w,h);focusTile(key)}
  function placeBy(key,col,row) {
    if(backend) backend.place(key,col,row)
    focusTile(key)
  }
  function updateDrop(point) {
    if(!dragTile) return
    var stepX=grid.unit+root.gridGap
    var stepY=root.rowHeight+root.gridGap
    var tileW=dragTile.width*grid.unit+(dragTile.width-1)*root.gridGap
    var visualX=point.x-dragOffset.x
    var rawCol=Commons.I18n.rightToLeft ? Math.round((grid.width-visualX-tileW)/stepX) : Math.round(visualX/stepX)
    dropColumn=dragTile.section ? 0 : Math.max(0,Math.min(4-dragTile.width,rawCol))
    var visualY=point.y-dragOffset.y
    var maxDropRow=Math.min(Model.MAX_ROW,Math.max(contentRows,dragTile.row+1))
    dropRow=Math.max(0,Math.min(maxDropRow,Math.round(visualY/stepY)))
  }
  // The popup owns scrolling; only scroll that ancestor during a pointer drag.
  Timer {
    interval:40;repeat:true;running:root.visible && root.dragKey!==""
    onTriggered:{
      var viewport=root.parent
      while(viewport && !("contentY" in viewport && "contentHeight" in viewport)) viewport=viewport.parent
      if(!viewport) return
      var point=grid.mapToItem(viewport,root.dragPoint.x,root.dragPoint.y)
      var edge=Style.space(32),step=point.y<edge ? -Style.space(12) : point.y>viewport.height-edge ? Style.space(12) : 0
      var previous=viewport.contentY
      viewport.contentY=Math.max(0,Math.min(Math.max(0,viewport.contentHeight-viewport.height),previous+step))
      if(viewport.contentY!==previous) {
        root.dragPoint=Qt.point(root.dragPoint.x,root.dragPoint.y+viewport.contentY-previous)
        root.updateDrop(root.dragPoint)
      }
    }
  }
  function finishDrag() {
    var key=dragKey,col=dropColumn,row=dropRow
    dragKey="";dragTile=null
    if(key && backend) backend.place(key,col,row)
    focusTile(key)
  }
  onVisibleChanged:if(!visible) {cancelGesture();dismissEditor()}
  Item {
    id:grid
    objectName:"controlMainGrid"
    Layout.fillWidth:true
    implicitHeight:root.placements.length ? root.gridRows*(root.rowHeight+root.gridGap)-root.gridGap : 0
    readonly property real unit:(width-root.gridGap*3)/4
    Repeater {
      model:root.host.editing ? root.gridRows*4 : 0
      Item {
        id:cell
        required property int index
        x:(index%4)*(grid.unit+root.gridGap)
        y:Math.floor(index/4)*(root.rowHeight+root.gridGap)
        width:grid.unit;height:root.rowHeight
        visible:!root.placements.some(function(p){return p.section && p.row===Math.floor(cell.index/4)})
        // Quiet registration points show the snap grid without boxing in empty space.
        Repeater {
          model:4
          Rectangle {
            required property int index
            width:Math.max(1,Style.space(2));height:width;radius:width/2
            x:index%2 ? cell.width-width : 0
            y:index<2 ? 0 : cell.height-height
            color:Island.Design.secondaryText;opacity:0.35
          }
        }
      }
    }
    Rectangle {
      id:dropPreview
      objectName:"controlDropTarget"
      visible:root.dragKey!=="" && !!root.dragTile
      z:15
      x:root.dragTile ? (Commons.I18n.rightToLeft ? 4-root.dropColumn-root.dragTile.width : root.dropColumn)*(grid.unit+root.gridGap) : 0
      y:root.dropRow*(root.rowHeight+root.gridGap)
      width:root.dragTile ? root.dragTile.width*grid.unit+(root.dragTile.width-1)*root.gridGap : 0
      height:root.dragTile ? root.dragTile.height*root.rowHeight+(root.dragTile.height-1)*root.gridGap : 0
      color:Qt.rgba(Island.Design.accent.r,Island.Design.accent.g,Island.Design.accent.b,0.14)
      border.width:2;border.color:Island.Design.accent;radius:Island.Design.controlRadius
    }
    Repeater {
      id:tiles
      model:root.placements
      Item {
        id:entry
        required property var modelData
        property alias tile:tile
        readonly property bool quick:Model.quickDefaults.indexOf(modelData.key)>=0
        readonly property bool editing:root.host.editing
        readonly property bool beingEdited:root.editKey===modelData.key
        x:(Commons.I18n.rightToLeft ? 4-modelData.column-modelData.width : modelData.column)*(grid.unit+root.gridGap)
        y:modelData.row*(root.rowHeight+root.gridGap)
        width:modelData.width*grid.unit+(modelData.width-1)*root.gridGap
        height:modelData.height*root.rowHeight+(modelData.height-1)*root.gridGap
        opacity:root.dragKey===modelData.key ? 0.35 : 1
        Island.ControlTile {
          id:tile
          objectName:entry.quick ? "control"+modelData.key.charAt(0).toUpperCase()+modelData.key.slice(1) : "controlOpen-"+modelData.key
          anchors.fill:parent
          visible:!entry.modelData.section || entry.editing
          effectsActive:root.host.active && !root.host.section
          background:entry.modelData.section ? "transparent" : Island.Design.surface
          compact:entry.quick
          iconOnly:entry.modelData.width===1
          title:entry.beingEdited && root.draftName.trim()!=="" ? root.draftName.trim() : root.host.controlTitle(entry.modelData.key)
          glyph:entry.modelData.section ? "" : (entry.beingEdited && root.draftIcon.trim()!=="" ? root.draftIcon.trim() : (root.layout.labels[entry.modelData.key] || {}).icon || ({audio:"󰕾",bluetooth:"󰂯",network:"󰤨",tailscale:"󰖂",monitors:"󰍺",microphone:"󰍭",dnd:"󰂛",nightLight:"󰔎",stayAwake:"",recording:"󰻂",remote:"󰢹"})[entry.modelData.key] || "󰒓")
          drillDown:!entry.quick && !entry.editing
          showLed:entry.quick || !!root.host.controlState && root.host.controlState.available(entry.modelData.key)
          ledInteractive:showLed && !entry.editing
          ledTooltip:root.host.strings.t("controls.toggleState").arg(title)
          selected:showLed && root.host.enabledState(entry.modelData.key)
          enabled:entry.editing || (entry.modelData.key!=="remote" && (entry.modelData.key!=="microphone" || !!root.host.microphone))
          glyphColor:entry.modelData.key==="recording" && selected ? Island.Design.danger : selected ? Island.Design.accent : Island.Design.text
          feedback:root.host.externalFeedback
          tooltipText:entry.editing ? title+" · "+root.host.strings.t("controls.editHint") : title+(showLed ? " · "+root.host.modeState(selected) : "")
          onClicked: {
            if(entry.editing) {root.showMenu(entry.modelData.key,entry);return}
            if(entry.modelData.section) return
            if(entry.quick) root.host.toggleMode(entry.modelData.key)
            else root.host.openSection(entry.modelData.key)
          }
          onRightClicked: {
            if(entry.editing) return
            if(entry.quick) root.host.toggleMode(entry.modelData.key)
            else if(root.host.controlState) root.host.controlState.toggle(entry.modelData.key)
          }
          onActiveFocusChanged:if(activeFocus) root.selectedKey=entry.modelData.key
          Keys.onPressed:event=>{
            if(!entry.editing) {event.accepted=false;return}
            var p=entry.modelData
            if(event.key===Qt.Key_F2) {root.beginEdit(p.key,"name");event.accepted=true;return}
            if(event.key===Qt.Key_Menu) {root.showMenu(p.key,entry);event.accepted=true;return}
            if(event.modifiers & Qt.ShiftModifier) {
              if(event.key===Qt.Key_Left) root.resize(p.key,p.width-1,p.height)
              else if(event.key===Qt.Key_Right) root.resize(p.key,p.width+1,p.height)
              else if(event.key===Qt.Key_Up) root.resize(p.key,p.width,p.height-1)
              else if(event.key===Qt.Key_Down) root.resize(p.key,p.width,p.height+1)
              else {event.accepted=false;return}
            } else if(event.modifiers & Qt.ControlModifier) {
              var dir=Commons.I18n.rightToLeft ? -1 : 1
              if(event.key===Qt.Key_Left) root.placeBy(p.key,p.column-dir,p.row)
              else if(event.key===Qt.Key_Right) root.placeBy(p.key,p.column+dir,p.row)
              else if(event.key===Qt.Key_Up) root.placeBy(p.key,p.column,p.row-1)
              else if(event.key===Qt.Key_Down) root.placeBy(p.key,p.column,p.row+1)
              else {event.accepted=false;return}
            } else {event.accepted=false;return}
            event.accepted=true
          }
        }
        Island.PlainText {
          anchors.fill:parent;verticalAlignment:Text.AlignVCenter
          visible:!!entry.modelData.section && !entry.editing
          text:root.host.controlTitle(entry.modelData.key);typeRole:"section";elide:Text.ElideRight
        }
        Rectangle {anchors.fill:parent;visible:entry.editing;color:"transparent";radius:Island.Design.controlRadius;border.width:1;border.color:root.selectedKey===entry.modelData.key || entry.beingEdited ? Island.Design.accent : "transparent"}
        MouseArea {
          id:grip
          objectName:"controlDrag-"+entry.modelData.key
          visible:entry.editing
          anchors.fill:parent
          hoverEnabled:true;acceptedButtons:Qt.LeftButton | Qt.RightButton
          preventStealing:true;cursorShape:pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
          onPressed:mouse=>{
            moved=false;tile.forceActiveFocus();root.selectedKey=entry.modelData.key
            origin=mapToItem(grid,mouse.x,mouse.y)
            pressOffset=Qt.point(mouse.x,mouse.y)
          }
          property point origin
          property point pressOffset
          onPositionChanged:mouse=>{
            if(!pressed || pressedButtons!==Qt.LeftButton) return
            var current=mapToItem(grid,mouse.x,mouse.y)
            if(!root.dragKey && Math.abs(current.x-origin.x)+Math.abs(current.y-origin.y)<Style.space(8)) return
            if(!root.dragKey) {
              root.dragKey=entry.modelData.key
              root.dragTile=entry.modelData
              root.dragOffset=pressOffset
            }
            root.dragPoint=current
            root.updateDrop(current)
          }
          property bool moved:false
          onClicked:mouse=>{
            if(moved) {moved=false;return}
            if(mouse.button===Qt.RightButton) {root.showMenu(entry.modelData.key,entry);return}
            var iconHit=Commons.I18n.rightToLeft ? mouse.x>width-Style.space(44) : mouse.x<Style.space(44)
            if(iconHit && !entry.modelData.section) root.beginEdit(entry.modelData.key,"icon")
          }
          onDoubleClicked:mouse=>{if(mouse.button===Qt.LeftButton) root.beginEdit(entry.modelData.key,"name")}
          onReleased:{moved=root.dragKey!=="";if(moved) root.finishDrag()}
          onCanceled:{root.dragKey="";root.dragTile=null}
        }
        MouseArea {
          objectName:"controlResize-"+entry.modelData.key
          visible:entry.editing && !entry.modelData.section && (root.selectedKey===entry.modelData.key || grip.containsMouse || pressed)
          anchors.right:Commons.I18n.rightToLeft ? undefined : parent.right;anchors.left:Commons.I18n.rightToLeft ? parent.left : undefined;anchors.bottom:parent.bottom
          width:Style.space(24);height:width;preventStealing:true;cursorShape:Qt.SizeFDiagCursor
          property point start
          property int startWidth
          property int startHeight
          Island.PlainText {anchors.centerIn:parent;text:"⌟";typeRole:"caption";color:Island.Design.accent}
          onPressed:mouse=>{start=mapToItem(grid,mouse.x,mouse.y);startWidth=entry.modelData.width;startHeight=entry.modelData.height;root.selectedKey=entry.modelData.key;root.resizeKey=entry.modelData.key;root.previewWidth=startWidth;root.previewHeight=startHeight}
          function updateSize(px,py) {
            var end=mapToItem(grid,px,py)
            root.previewWidth=Model.span(startWidth+(Commons.I18n.rightToLeft ? -1 : 1)*Math.round((end.x-start.x)/(grid.unit+root.gridGap)),4,2)
            root.previewHeight=Model.span(startHeight+Math.round((end.y-start.y)/(root.rowHeight+root.gridGap)),4,1)
          }
          onPositionChanged:mouse=>{if(pressed) updateSize(mouse.x,mouse.y)}
          onReleased:mouse=>{updateSize(mouse.x,mouse.y);var key=root.resizeKey;root.resizeKey="";if(key) root.resize(key,root.previewWidth,root.previewHeight)}
          onCanceled:root.resizeKey=""
        }
        Island.FeedbackButton {
          objectName:"controlMore-"+entry.modelData.key
          visible:entry.editing && root.selectedKey===entry.modelData.key && root.editKey!==entry.modelData.key
          anchors.right:parent.right;anchors.top:parent.top
          width:Style.space(28);height:width;implicitHeight:height
          horizontalPadding:0;verticalPadding:0;iconText:"⋯";focusable:true
          tooltipText:root.host.strings.t("controls.tileActions")
          onClicked:root.showMenu(entry.modelData.key,entry)
        }
        Rectangle {
          visible:root.resizeKey===entry.modelData.key
          width:root.previewWidth*grid.unit+(root.previewWidth-1)*root.gridGap
          height:root.previewHeight*root.rowHeight+(root.previewHeight-1)*root.gridGap
          x:root.resizePlacement ? (Commons.I18n.rightToLeft ? 4-root.resizePlacement.column-root.previewWidth : root.resizePlacement.column)*(grid.unit+root.gridGap)-entry.x : 0
          y:root.resizePlacement ? root.resizePlacement.row*(root.rowHeight+root.gridGap)-entry.y : 0
          color:"transparent";border.width:2;border.color:Island.Design.accent;radius:Island.Design.controlRadius;z:10
          Island.PlainText {anchors.centerIn:parent;text:Commons.I18n.formatNumber(root.previewWidth)+" × "+Commons.I18n.formatNumber(root.previewHeight)}
        }
      }
    }
    Rectangle {
      visible:root.dragKey!=="" && !!root.dragTile;z:20
      width:root.dragTile ? root.dragTile.width*grid.unit+(root.dragTile.width-1)*root.gridGap : grid.unit*2
      height:root.dragTile ? root.dragTile.height*root.rowHeight+(root.dragTile.height-1)*root.gridGap : root.rowHeight
      x:Math.max(0,Math.min(grid.width-width,root.dragPoint.x-root.dragOffset.x))
      y:Math.max(0,root.dragPoint.y-root.dragOffset.y)
      color:Island.Design.raised;radius:Island.Design.controlRadius;border.width:2;border.color:Island.Design.accent;opacity:0.9
      Island.PlainText {anchors.fill:parent;anchors.margins:root.gridGap;verticalAlignment:Text.AlignVCenter;text:root.host.controlTitle(root.dragKey);elide:Text.ElideRight}
    }
  }
  Controls.Popup {
    id:editPopup
    objectName:"controlEditPopup"
    parent:root
    width:Math.min(root.width,Style.space(300))
    padding:Island.Design.gap.small
    margins:0
    x:Math.max(0,Math.min(root.width-width,root.editTileRect.x))
    y: {
      var below=root.editTileRect.y+root.editTileRect.height+root.gridGap
      var above=root.editTileRect.y-root.gridGap-height
      var limit=Math.max(root.height,grid.implicitHeight)
      return (below+height<=limit || above<0) ? below : above
    }
    focus:true
    closePolicy:Controls.Popup.CloseOnEscape | Controls.Popup.CloseOnPressOutside
    onClosed:{
      if(!root.editCanceled && root.editKey) root.saveEdit()
      else if(root.editKey) {var key=root.editKey;root.editKey="";root.focusTile(key)}
    }
    background:Rectangle {color:Island.Design.opaqueCanvas;radius:Island.Design.controlRadius;border.width:1;border.color:Island.Design.fieldBorder}
    contentItem:RowLayout {
      spacing:Island.Design.gap.tight
      Keys.onEscapePressed:event=>{root.dismissEditor();event.accepted=true}
      Island.DesignTextField {
        id:editIconField
        objectName:root.editKey ? "controlEditIcon-"+root.editKey : "controlEditIcon"
        visible:!Model.sectionKey(root.editKey)
        Layout.preferredWidth:Style.space(52)
        horizontalAlignment:Text.AlignHCenter
        maximumLength:16
        placeholderText:"◇"
        Accessible.name:root.host.strings.t("controls.tileIcon")
        onTextChanged:if(root.editKey) root.draftIcon=text
        onAccepted:root.saveEdit()
        Keys.onEscapePressed:event=>{root.dismissEditor();event.accepted=true}
      }
      Island.DesignTextField {
        id:editNameField
        objectName:root.editKey ? "controlEdit-"+root.editKey : "controlEdit"
        Layout.fillWidth:true
        maximumLength:80
        placeholderText:root.host.strings.t("controls.tileName")
        Accessible.name:root.host.strings.t("controls.tileName")
        onTextChanged:if(root.editKey) root.draftName=text
        onAccepted:root.saveEdit()
        Keys.onEscapePressed:event=>{root.dismissEditor();event.accepted=true}
      }
      Island.FeedbackButton {
        objectName:"controlEditSave"
        iconText:"✓";compact:true;focusable:true
        tooltipText:root.host.strings.t("controls.save")
        onClicked:root.saveEdit()
      }
    }
  }
  component Stepper: RowLayout {
    id:stepper
    required property string label
    required property int value
    required property int maximum
    signal step(int delta)
    Layout.fillWidth:true
    Island.PlainText {text:stepper.label;Layout.fillWidth:true;wrapMode:Text.Wrap;typeRole:"label"}
    Island.FeedbackButton {
      objectName:stepper.objectName+"Less";iconText:"−";compact:true;focusable:true
      enabled:stepper.value>1
      tooltipText:root.host.strings.t("controls.decrease").arg(stepper.label)
      onClicked:stepper.step(-1)
    }
    Island.PlainText {text:Commons.I18n.formatNumber(stepper.value);typeRole:"label"}
    Island.FeedbackButton {
      objectName:stepper.objectName+"More";iconText:"+";compact:true;focusable:true
      enabled:stepper.value<stepper.maximum
      tooltipText:root.host.strings.t("controls.increase").arg(stepper.label)
      onClicked:stepper.step(1)
    }
  }
  Controls.Popup {
    id:menu
    property string page:"actions"
    readonly property var tilePlacement:root.placementFor(root.menuKey)
    readonly property var tileSize:root.layout.sizes[root.menuKey] || {width:2,height:1}
    readonly property int favoriteIndex:root.layout.favorites.indexOf(root.menuKey)
    function arrange() {
      page="arrange"
      Qt.callLater(function(){arrangeBack.forceActiveFocus()})
    }
    parent:root
    x:Math.max(0,Math.min(root.width-width,root.menuPoint.x))
    y: {
      var below=root.menuPoint.y
      var above=root.menuPoint.y - root.rowHeight - height
      var limit=Math.max(root.height,grid.implicitHeight)
      return Math.max(0, (below+height<=limit || above<0) ? Math.min(below, Math.max(0, limit-height)) : above)
    }
    margins:0
    width:Math.min(root.width,Style.space(280));padding:Island.Design.gap.small
    focus:true
    closePolicy:Controls.Popup.CloseOnEscape | Controls.Popup.CloseOnPressOutside
    onClosed:if(!root.editKey) root.focusTile(root.menuKey)
    background:Rectangle {color:Island.Design.opaqueCanvas;radius:Island.Design.controlRadius;border.width:1;border.color:Island.Design.fieldBorder}
    contentItem:ColumnLayout {
      spacing:0
      ColumnLayout {
        visible:menu.page==="actions";Layout.fillWidth:true;spacing:0
        Island.FeedbackButton {
          objectName:"controlRename";Layout.fillWidth:true;leftAlign:true
          text:root.host.strings.t("controls.rename");iconText:"✎";focusable:true
          onClicked:root.beginEdit(root.menuKey,"name")
        }
        Island.FeedbackButton {
          visible:!Model.sectionKey(root.menuKey);Layout.fillWidth:true;leftAlign:true
          text:root.host.strings.t("controls.tileIcon");iconText:"◇";focusable:true
          onClicked:root.beginEdit(root.menuKey,"icon")
        }
        RowLayout {
          visible:Model.sectionKey(root.menuKey)
          Island.PlainText {Layout.fillWidth:true;text:root.host.strings.t("controls.spacing");typeRole:"caption"}
          Island.FeedbackButton {objectName:"controlGapLess";iconText:"−";focusable:true;tooltipText:root.host.strings.t("controls.lessSpacing");enabled:((root.layout.sections[root.menuKey] || {}).gap || 0)>0;onClicked:root.setGap((root.layout.sections[root.menuKey] || {}).gap-1)}
          Island.FeedbackButton {objectName:"controlGapMore";iconText:"+";focusable:true;tooltipText:root.host.strings.t("controls.moreSpacing");enabled:((root.layout.sections[root.menuKey] || {}).gap || 0)<4;onClicked:root.setGap(((root.layout.sections[root.menuKey] || {}).gap || 0)+1)}
        }
        Island.FeedbackButton {
          objectName:"controlFavoriteToggle";visible:!Model.sectionKey(root.menuKey);Layout.fillWidth:true;leftAlign:true
          text:root.host.strings.t("controls.favorite");iconText:root.layout.favorites.indexOf(root.menuKey)>=0 ? "★" : "☆";focusable:true
          enabled:menu.favoriteIndex>=0 || root.layout.favorites.length<32
          onClicked:{
            var adding=menu.favoriteIndex<0
            root.backend.favorite(root.menuKey)
            if(adding) menu.arrange()
            else menu.close()
          }
        }
        Island.FeedbackButton {
          id:arrangeOpener;objectName:"controlArrange";Layout.fillWidth:true;leftAlign:true;focusable:true
          text:root.host.strings.t("controls.arrange");iconText:"↕"
          onClicked:menu.arrange()
        }
        Island.FeedbackButton {
          objectName:"controlHide";Layout.fillWidth:true;leftAlign:true;focusable:true
          text:root.host.strings.t(Model.sectionKey(root.menuKey) ? "controls.deleteSection" : "overview.hide");iconText:"−"
          onClicked:{var key=root.menuKey;menu.close();if(Model.sectionKey(key)) root.backend.removeSection(key);else root.backend.toggle(key);root.focusFirst()}
        }
        Island.FeedbackButton {
          objectName:"controlLayoutReset";Layout.fillWidth:true;leftAlign:true;focusable:true
          text:root.host.strings.t("controls.resetLayout");iconText:"󰑓"
          onClicked:{menu.page="reset";resetCancel.forceActiveFocus(Qt.TabFocusReason)}
        }
      }
      ColumnLayout {
        visible:menu.page==="arrange";Layout.fillWidth:true;spacing:Island.Design.gap.small
        Island.FeedbackButton {
          id:arrangeBack;Layout.fillWidth:true;leftAlign:true;focusable:true
          LayoutMirroring.enabled:Commons.I18n.rightToLeft
          LayoutMirroring.childrenInherit:true
          text:root.host.controlTitle(root.menuKey);iconText:LayoutMirroring.enabled ? "󰁔" : "󰁍"
          tooltipText:root.host.strings.t("controls.tileActions")
          onClicked:{menu.page="actions";arrangeOpener.forceActiveFocus()}
        }
        Stepper {
          objectName:"controlColumn";label:root.host.strings.t("controls.tileColumn")
          visible:!Model.sectionKey(root.menuKey)
          value:menu.tilePlacement ? menu.tilePlacement.column+1 : 1
          maximum:5-menu.tileSize.width
          onStep:delta=>{if(menu.tilePlacement) root.backend.place(root.menuKey,menu.tilePlacement.column+delta,menu.tilePlacement.row)}
        }
        Stepper {
          objectName:"controlRow";label:root.host.strings.t("controls.tileRow")
          value:menu.tilePlacement ? menu.tilePlacement.row+1 : 1
          maximum:Math.min(Model.MAX_ROW+1,Math.max(root.contentRows+1,(menu.tilePlacement ? menu.tilePlacement.row : 0)+2))
          onStep:delta=>{if(menu.tilePlacement) root.backend.place(root.menuKey,menu.tilePlacement.column,menu.tilePlacement.row+delta)}
        }
        Stepper {
          objectName:"controlWidth";label:root.host.strings.t("controls.tileWidth")
          visible:!Model.sectionKey(root.menuKey);value:menu.tileSize.width;maximum:4
          onStep:delta=>root.backend.resize(root.menuKey,value+delta,menu.tileSize.height)
        }
        Stepper {
          objectName:"controlHeight";label:root.host.strings.t("controls.tileHeight")
          visible:!Model.sectionKey(root.menuKey);value:menu.tileSize.height;maximum:4
          onStep:delta=>root.backend.resize(root.menuKey,menu.tileSize.width,value+delta)
        }
        Stepper {
          objectName:"controlFavoriteOrder";label:root.host.strings.t("controls.favoritePosition")
          visible:menu.favoriteIndex>=0;value:menu.favoriteIndex+1;maximum:root.layout.favorites.length
          onStep:delta=>root.backend.move("favorites",root.menuKey,root.layout.favorites[menu.favoriteIndex+delta])
        }
        Island.PlainText {
          visible:menu.favoriteIndex>=0;Layout.fillWidth:true;wrapMode:Text.Wrap
          typeRole:"caption";color:Island.Design.secondaryText
          text:root.host.strings.t("controls.favoriteLimit").arg(Commons.I18n.formatNumber(Model.favoriteLimit(root.host.favoriteSize)))
        }
      }
      ColumnLayout {
        visible:menu.page==="reset";Layout.fillWidth:true;spacing:Island.Design.gap.small
        Island.PlainText {
          id:resetQuestion;Layout.fillWidth:true;wrapMode:Text.Wrap
          text:root.host.strings.t("controls.resetConfirm")
        }
        RowLayout {
          Island.FeedbackButton {
            id:resetCancel;objectName:"controlResetCancel";text:root.host.strings.t("bulk.cancel")
            Accessible.description:resetQuestion.text;focusable:true;onClicked:menu.close()
          }
          Island.FeedbackButton {
            objectName:"controlResetConfirm";text:root.host.strings.t("controls.confirmReset")
            Accessible.description:resetQuestion.text;foreground:Island.Design.danger;focusable:true
            onClicked:{root.backend.reset();root.menuKey=root.placements[0].key;menu.close()}
          }
        }
      }
    }
  }
}
