import QtQuick
import QtQuick.Layouts
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "OpenBotModel.js" as OpenBot
import "Security.js" as Security
import "DesignTokens.js" as Tokens

ContainerSurface {
  id:root
  required property var row
  required property var strings
  property var state:null
  property bool expanded:false
  property bool active:false
  property bool compactOverview:false
  property var feedback:null
  readonly property string group:OpenBot.statusGroup(row)
  readonly property bool working:group==="working"
  readonly property bool needsAttention:group==="attention"
  readonly property bool failed:group==="failed"
  readonly property int unread:row && row.unread > 0 ? row.unread : 0
  readonly property color statusColor:Design[OpenBot.statusRole(group)]
  readonly property string statusText:strings.t("openbot.status."+group)
  readonly property string detailMeta: {
    var parts=[]
    if(row && row.activeRoutine) parts.push(row.activeRoutine)
    else if(row && row.subtitle) parts.push(row.subtitle)
    else if(row && row.model) parts.push(row.model)
    if(unread>0) parts.push(strings.t("openbot.unreadCount").arg(Commons.I18n.formatNumber(unread)))
    return parts.join(" · ")
  }
  readonly property string avatarUrl:row && row.avatarPath ? Security.localImageUrl(row.avatarPath) : ""
  readonly property int avatarHue:row && typeof row.avatarHue === "number" && row.avatarHue >= 0 ? row.avatarHue % 360 : -1
  readonly property string avatarInitial: {
    var t=row && row.title ? String(row.title).trim() : ""
    return t ? t.charAt(0).toUpperCase() : "󰚩"
  }
  readonly property color avatarFill:avatarHue>=0 ? Qt.hsla(avatarHue/360,0.55,0.48,0.22) : Design.hover
  readonly property color avatarInk:avatarHue>=0 ? Design.color(Tokens.readable(Qt.hsla(avatarHue/360,0.65,0.55,1.0),Tokens.opaque(avatarFill,Design.surface),4.5)) : Design.secondaryText
  readonly property var statusIcon:working ? workingIcon : stateIcon
  readonly property bool islandSpotlightSurface:true
  readonly property var viewport: {
    var item=parent
    while(item && !("contentY" in item && "contentItem" in item)) item=item.parent
    return item
  }
  readonly property bool inViewport: {
    if(!viewport) return true
    var top=viewport.contentY,position=mapToItem(viewport.contentItem,0,0).y
    return position+height>top && position<top+viewport.height
  }
  signal expandRequested()
  signal overviewDetailsRequested()
  objectName:"openbotSession-"+(row ? row.id : "")
  color:Design.surface
  border.width:0
  radius:Design.cardRadius
  implicitHeight:body.implicitHeight+2*Design.cardPadding

  FeedbackButton {
    id:detailsSurface
    objectName:"openbotDetails"
    anchors.fill:parent
    visible:root.compactOverview || !root.expanded || (!!root.state && root.state.allowed)
    tooltipText:root.strings.t(!root.expanded ? "openbot.expand" : root.compactOverview ? "openbot.details" : "openbot.openApp")
    Accessible.name:(root.row ? root.row.title : "")+" · "+tooltipText
    focusable:root.expanded;feedback:root.feedback
    radius:root.radius;borderSpec:Border.none()
    color:hot ? Design.hover : "transparent"
    onClicked: {
      if(!root.expanded) root.expandRequested()
      else if(root.compactOverview) root.overviewDetailsRequested()
      else if(root.state) root.state.openApp(root.row && root.row.kind==="agent" ? root.row.id : "")
    }
    Rectangle {
      objectName:"openbotFocusUnderline"
      x:Design.cardPadding;y:parent.height-Design.gap.small
      width:Math.min(Style.space(48),parent.width-2*Design.cardPadding)
      height:Math.max(1,Style.space(1));color:Design.focusRing;visible:detailsSurface.activeFocus
    }
  }

  ColumnLayout {
    id:body
    anchors.left:parent.left;anchors.right:parent.right;anchors.top:parent.top
    anchors.margins:Design.cardPadding
    spacing:Design.gap.medium
    RowLayout {
      Layout.fillWidth:true;spacing:Design.gap.medium
      Item {
        id:statusSlot
        objectName:"openbotStatusSlot"
        implicitWidth:Math.max(Style.space(20),Style.font.iconLarge)
        implicitHeight:titleRow.height
        Layout.minimumWidth:implicitWidth;Layout.maximumWidth:implicitWidth
        Layout.alignment:Qt.AlignTop
        T3Spinner {
          id:workingIcon;objectName:"openbotSessionSpinner"
          anchors.centerIn:parent;visible:root.working
          active:root.active && root.visible && root.inViewport
          tint:root.statusColor
        }
        PlainText {
          id:stateIcon
          anchors.fill:parent;visible:!root.working
          text:root.needsAttention ? "󰋗" : root.failed ? "󰅙" : root.group==="done" ? "✓" : "·"
          font.pixelSize:Style.font.iconLarge
          Accessible.name:root.statusText
          color:root.statusColor
          horizontalAlignment:Text.AlignHCenter;verticalAlignment:Text.AlignVCenter
        }
      }
      ColumnLayout {
        Layout.fillWidth:true;Layout.minimumWidth:0
        spacing:Design.gap.tight
        RowLayout {
          id:titleRow
          Layout.minimumHeight:root.compactOverview ? Design.controlHeight : 0
          Layout.fillWidth:true;spacing:Design.gap.small
          Rectangle {
            id:avatarBadge
            objectName:"openbotAvatar"
            readonly property real badgeSize:Math.max(Style.space(20),titleLabel.font.pixelSize+Style.space(6))
            implicitWidth:badgeSize;implicitHeight:badgeSize
            Layout.minimumWidth:badgeSize;Layout.maximumWidth:badgeSize
            Layout.minimumHeight:badgeSize;Layout.maximumHeight:badgeSize
            Layout.alignment:Qt.AlignVCenter
            radius:Style.cornerRadius>0 ? badgeSize/2 : 0
            color:root.avatarUrl && avatarImage.status===Image.Ready ? "transparent" : root.avatarFill
            clip:true
            Image {
              id:avatarImage
              anchors.fill:parent
              visible:!!root.avatarUrl && status===Image.Ready
              source:root.avatarUrl
              fillMode:Image.PreserveAspectCrop
              asynchronous:true
              smooth:true
              mipmap:true
            }
            PlainText {
              anchors.centerIn:parent
              visible:!avatarImage.visible
              text:root.row && root.row.kind==="workflow" ? "󰐊" : root.avatarInitial
              typeRole:"caption"
              font.weight:Font.Bold
              color:root.avatarInk
            }
          }
          Item {
            Layout.fillWidth:true;Layout.minimumWidth:0
            implicitHeight:titleLabel.implicitHeight+Design.gap.tight
            PlainText {
              id:titleLabel;objectName:"openbotSessionTitle"
              anchors.left:parent.left;anchors.right:parent.right;anchors.verticalCenter:parent.verticalCenter
              text:root.row ? root.row.title : "";typeRole:"body";font.weight:Font.DemiBold;elide:Text.ElideRight
            }
          }
          PlainText {
            objectName:"openbotCompactBadge"
            visible:root.compactOverview && (root.needsAttention || root.failed || root.unread>0)
            text:root.needsAttention || root.failed ? root.statusText : Commons.I18n.formatNumber(root.unread)
            typeRole:"caption"
            color:root.needsAttention || root.failed ? root.statusColor : Design.secondaryText
            Layout.maximumWidth:root.width*0.35;elide:Text.ElideRight
          }
        }
        RowLayout {
          visible:!root.compactOverview
          Layout.fillWidth:true;spacing:Design.gap.medium
          PlainText {
            objectName:"openbotMetaLabel"
            Layout.fillWidth:true;Layout.minimumWidth:0
            text:root.detailMeta || root.strings.t(root.row && root.row.kind==="workflow" ? "openbot.kind.workflow" : "openbot.kind.agent")
            typeRole:"caption";color:Design.secondaryText;elide:Text.ElideRight
          }
          PlainText {
            objectName:"openbotStatusLabel"
            Layout.maximumWidth:Math.max(Style.space(80),(root.width-Style.space(48))*0.65)
            text:root.statusText;typeRole:"caption";color:root.statusColor
            horizontalAlignment:Text.AlignRight;elide:Text.ElideRight
          }
        }
      }
    }
  }
}
