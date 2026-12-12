import QtQuick
import QtQuick.Layouts
import qs.Commons
import qs.Commons as Commons
import "../.." as Island
import "../../Model.js" as Model
import "../../OpenBotModel.js" as OpenBot

Island.ModuleView {
  id:root
  objectName:"openbotSection"
  readonly property var rows:backend ? backend.rows : []
  readonly property bool showUnread:backend ? backend.showUnread : true
  readonly property var counts:backend ? backend.counts : OpenBot.counts([],true)
  readonly property var summaryList:OpenBot.summaryRows(rows,showUnread,3)
  readonly property var orderedRows: {
    if(!presentation.detail) return summaryList
    return rows.slice().sort(OpenBot.compareRows)
  }
  available:(presentation.expanded || presentation.hovering) && !!backend && backend.allowed
    && (presentation.detail || (backend.connected && (presentation.expanded ? rows.length>0 : summaryList.length>0)))
  implicitHeight:content.implicitHeight

  function sync() {
    var list=orderedRows
    var ids=list.map(function(row){return row.id})
    for(var i=rowItems.count-1;i>=0;i--) if(ids.indexOf(rowItems.get(i).entryKey)<0) rowItems.remove(i)
    for(var j=0;j<ids.length;j++) {
      var index=-1
      for(var k=j;k<rowItems.count;k++) if(rowItems.get(k).entryKey===ids[j]) {index=k;break}
      var group=OpenBot.statusGroup(list[j])
      var start=j===0 || OpenBot.statusGroup(list[j-1])!==group
      if(index<0) rowItems.insert(j,{entryKey:ids[j],groupKey:group,groupStart:start})
      else {
        if(index!==j) rowItems.move(index,j,1)
        rowItems.setProperty(j,"groupKey",group)
        rowItems.setProperty(j,"groupStart",start)
      }
    }
  }
  onOrderedRowsChanged:sync()
  Component.onCompleted:sync()

  ListModel {id:rowItems}

  Column {
    id:content;width:parent.width;spacing:Island.Design.gap.small
    Item {
      visible:!root.presentation.detail
      width:parent.width
      implicitHeight:Math.max(headingCounts.implicitHeight,sectionTitle.implicitHeight)
      Island.SectionLink {
        id:sectionTitle;objectName:"openbotOpenDetails"
        anchors.left:parent.left;anchors.verticalCenter:parent.verticalCenter
        width:Math.max(0,parent.width-headingCounts.implicitWidth-(headingCounts.implicitWidth>0 ? Island.Design.gap.small : 0))
        focusable:root.presentation.expanded;feedback:root.presentation.feedback
        title:"OpenBot"
        onClicked:root.detailsRequested()
      }
      Flow {
        id:headingCounts
        objectName:"openbotSummaryHeading"
        anchors.right:parent.right;anchors.verticalCenter:parent.verticalCenter
        width:Math.max(0,parent.width-sectionTitle.implicitWidth-Island.Design.gap.small)
        layoutDirection:Qt.RightToLeft
        spacing:Island.Design.gap.small
        Repeater {
          model:[
            {key:"attention",icon:"󰋗",role:"warning"},
            {key:"failed",icon:"󰅙",role:"danger"},
            {key:"working",icon:"◷",role:"info"},
            {key:"unread",icon:"󰍡",role:"secondaryText"}
          ]
          Island.FeedbackButton {
            id:badge
            required property var modelData
            readonly property int count:root.counts[modelData.key] || 0
            readonly property color tint:Island.Design[modelData.role]
            objectName:"openbotCount-"+modelData.key
            visible:count>0
            compact:true;focusable:root.presentation.expanded;feedback:root.presentation.feedback
            horizontalPadding:Island.Design.gap.tight
            implicitWidth:badgeContent.implicitWidth+2*horizontalPadding
            tooltipText:root.presentation.strings.t("overview.openbot"+modelData.key.charAt(0).toUpperCase()+modelData.key.slice(1)).arg(Commons.I18n.formatNumber(count))
            Accessible.name:tooltipText
            onClicked:root.detailsRequested()
            RowLayout {
              id:badgeContent
              anchors.centerIn:parent
              spacing:Island.Design.gap.micro
              Island.PlainText {text:badge.modelData.icon;typeRole:"caption";color:badge.tint}
              Island.PlainText {text:Commons.I18n.formatNumber(badge.count);typeRole:"caption";color:badge.tint}
            }
          }
        }
      }
    }
    Island.PlainText {
      objectName:"openbotEmptyState"
      width:parent.width
      visible:root.presentation.detail && (!root.backend || !root.backend.connected || !root.rows.length)
      text:root.presentation.strings.t(!root.backend || !root.backend.connected ? "openbot.unavailable" : "openbot.empty")
      typeRole:"caption";color:Island.Design.secondaryText;wrapMode:Text.Wrap
    }
    Repeater {
      model:rowItems
      Column {
        required property string entryKey
        required property string groupKey
        required property bool groupStart
        required property int index
        readonly property var rowData:root.rows.find(function(item){return item.id===entryKey}) || ({id:entryKey,title:"",subtitle:"",status:"idle",unread:0})
        width:parent.width;spacing:Island.Design.gap.tight
        Island.PlainText {
          visible:root.presentation.detail && groupStart
          width:parent.width
          topPadding:index>0 ? Island.Design.gap.small : 0
          text:root.presentation.strings.t("openbot.group."+groupKey)
          typeRole:"caption";color:Island.Design.secondaryText
        }
        Island.OpenBotSessionCard {
          width:parent.width
          row:rowData
          state:root.backend
          strings:root.presentation.strings
          compactOverview:!root.presentation.detail
          expanded:root.presentation.expanded
          active:root.visible && root.available && root.presentation.active
          feedback:root.presentation.feedback
          onOverviewDetailsRequested:root.detailsRequested()
          onExpandRequested:root.expandRequested()
        }
      }
    }
  }
}
