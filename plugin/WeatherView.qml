import QtQuick
import QtQuick.Layouts
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "WeatherModel.js" as Model

Item {
  id: root
  required property var strings
  property var weather: null
  property bool active: true
  property bool radialBraille: true
  property var externalFeedback: null
  readonly property var feedback: externalFeedback || weatherFeedback
  property bool showBack: true
  property bool editing: false
  property bool draftAuto: false
  property bool shortQuery:false
  readonly property string searchMessage: shortQuery ? "weather.searchMin" : !weather ? "" : weather.searching ? "weather.searching"
    : weather.searchStatus==="empty" ? "weather.searchEmpty" : weather.searchStatus==="error" ? "weather.searchError" : ""
  readonly property var report: weather ? weather.report : null
  readonly property var current: report ? report.current : null
  readonly property bool imperial: weather ? weather.useImperial : false
  readonly property string temperatureUnit: weather ? weather.temperatureUnit : "celsius"
  readonly property int condition: current ? Model.kind(current.code) : -1
  readonly property var forecast: Model.temperatureRanges(report ? report.days.slice(1,8) : [])
  readonly property var solar: Model.solarEvents(clockNow,report)
  LayoutMirroring.enabled: Commons.I18n.rightToLeft
  LayoutMirroring.childrenInherit: true
  TextMetrics {
    id: forecastMetrics
    font.family: Design.fontFamily
    font.pixelSize: Design.type.caption
    text: root.temp(-100)
  }
  signal backRequested()
  signal settingsRequested()
  signal temperatureUnitRequested(string value)
  implicitHeight: body.implicitHeight
  onActiveChanged: { if(!active) cancelEditing(); else clockNow=Date.now() }
  function cancelEditing(restoreFocus) {
    editing=false;shortQuery=false;searchDelay.stop();draftAuto=false
    if(weather) weather.cancelSearch()
    city.text=""
    if(restoreFocus && active && visible) locationButton.forceActiveFocus(Qt.TabFocusReason)
  }
  function startEditing() {
    cancelEditing();editing=true
    Qt.callLater(function(){if(root.editing && root.active && root.visible) city.forceActiveFocus()})
  }
  function commitCity() {
    if(!weather) return
    if(draftAuto) weather.autoLocate()
    else {
      if(weather.suggestions.length>1) {
        cityResults.itemAt(0).forceActiveFocus(Qt.TabFocusReason)
        return
      }
      var place=weather.suggestions[0]
      if(!place) {
        shortQuery=city.text.trim().length<2
        if(!shortQuery && !weather.searching && (searchDelay.running || weather.searchStatus==="error")) {
          searchDelay.stop()
          weather.search(city.text)
        }
        return
      }
      weather.choose(place)
    }
    cancelEditing(true)
  }
  function inside(item,position) {
    var at=item.mapFromItem(root,position.x,position.y)
    return item.visible && at.x>=0 && at.y>=0 && at.x<=item.width && at.y<=item.height
  }
  function temp(value) { var n=Model.temperature(value,temperatureUnit); return n===null ? "—" : Commons.I18n.formatNumber(n)+(temperatureUnit==="kelvin" ? " K" : "°") }
  function cycleTemperatureUnit() {temperatureUnitRequested(Model.nextTemperatureUnit(temperatureUnit))}
  function stat(value,suffix) { return value===null || value===undefined ? "—" : Commons.I18n.formatNumber(Math.round(value))+suffix }
  function solarLabel(key,value) { return strings.t(key).arg(value ? value.toLocaleTimeString(Qt.locale(Commons.I18n.formatLocale),Locale.ShortFormat) : "—") }
  property double clockNow: Date.now()
  Timer {
    interval: 30000
    running: root.active && root.visible
    repeat: true
    onTriggered: root.clockNow=Date.now()
  }
  onReportChanged: clockNow=Date.now()
  onVisibleChanged: if(visible) clockNow=Date.now()
  HoverHandler { id: hover }
  BrailleFeedback { id: weatherFeedback; surface: root; effect: glow; hover: hover }
  BrailleSpotlight { id: glow; surfaceRoot: root; objectName: "weatherSpotlight"; anchors.fill: parent; active: !root.externalFeedback && hover.hovered; pointer: hover.point.position; adaptive: root.radialBraille }
  Flickable {
    id: viewport
    objectName: "weatherScroll"
    anchors.fill: parent
    clip: true
    contentWidth: width
    contentHeight: body.height
    flickableDirection: Flickable.VerticalFlick
    boundsBehavior: Flickable.StopAtBounds
    Keys.onPressed: event => {
      if(root.editing || (event.key!==Qt.Key_PageUp && event.key!==Qt.Key_PageDown)) return
      var step=event.key===Qt.Key_PageDown ? height : -height
      contentY=Math.max(0,Math.min(contentHeight-height,contentY+step))
      event.accepted=true
    }
  ColumnLayout {
    id: body
    TapHandler {
      acceptedButtons: Qt.AllButtons
      onPressedChanged: if(pressed && root.editing) {
        var position=body.mapToItem(root,point.position.x,point.position.y)
        if(!root.inside(locationSlot,position) && !root.inside(suggestions,position) && !root.inside(autoButton,position)) root.cancelEditing()
      }
    }
    width: viewport.width
    height:Math.max(implicitHeight,root.height)
    spacing:Design.gap.section
    ColumnLayout {
      Layout.fillWidth: true
      spacing: Design.gap.small
      RowLayout {
        Layout.fillWidth: true
        spacing:Design.gap.tight
        NavigationBackButton {
          objectName:"weatherBack";visible:root.showBack
          strings:root.strings;feedback:root.feedback
          onClicked:root.backRequested()
        }
        Item {
          id: locationSlot
          Layout.fillWidth: true
          Layout.minimumWidth: 0
          implicitHeight: Math.max(locationButton.implicitHeight,city.implicitHeight)
          FeedbackButton {
            id: locationButton
            objectName: "weatherLocation"
            anchors.fill: parent
            visible: !root.editing
            feedback: root.feedback
            text: root.report && root.report.location ? root.report.location : root.strings.t("weather.title")
            fontSize: Design.type.section
            fontWeight: Design.weight("section")
            radius: Design.controlRadius
            leftAlign: true
            focusable: true
            tooltipText: root.strings.t("weather.changeCity")
            onClicked: root.startEditing()
          }
          DesignTextField {
            id: city
            objectName: "weatherCityInput"
            anchors.fill: parent
            visible: root.editing
            placeholderText: root.strings.t("weather.searchCity")
            Accessible.name:placeholderText
            Accessible.description:root.searchMessage ? root.strings.t(root.searchMessage) : ""
            onTextChanged: if(root.editing) {root.shortQuery=false;root.draftAuto=false;root.weather.cancelSearch();searchDelay.restart()}
            Keys.onReturnPressed: root.commitCity()
            Keys.onEnterPressed: root.commitCity()
            Keys.onEscapePressed: event => {root.cancelEditing(true);event.accepted=true}
          }
        }
        ActionButton {
          id: autoButton
          objectName: "weatherAuto"
          visible: root.editing
          feedback: root.feedback
          text: root.strings.t("weather.auto")
          onClicked: {city.text=root.strings.t("weather.auto");searchDelay.stop();root.draftAuto=true;city.forceActiveFocus()}
        }
        PlainText {
          objectName: "weatherUpdated"
          Layout.maximumWidth: root.width*0.45
          visible: !root.editing && text!==""
          text: root.weather && root.weather.loading ? root.strings.t("weather.loading") : root.report ? root.strings.t("weather.updated").arg(new Date(root.report.fetchedAt*1000).toLocaleTimeString(Qt.locale(Commons.I18n.formatLocale),"HH:mm")) : ""
          color: Design.secondaryText
          typeRole:"caption"
        }
        FeedbackButton { objectName: "weatherRefresh"; feedback: root.feedback; compact: true; iconText: "󰑐"; tooltipText: root.strings.t("weather.refresh"); radius: Design.controlRadius; horizontalPadding: 0; implicitWidth: Design.compactControlHeight; implicitHeight: Design.compactControlHeight; focusable: true; enabled: root.weather!==null && !root.weather.loading; onClicked: root.weather.refresh() }
        FeedbackButton { objectName: "weatherSettings"; feedback: root.feedback; compact: true; iconText: "󰒓"; tooltipText: root.strings.t("settings.title"); radius: Design.controlRadius; horizontalPadding: 0; implicitWidth: Design.compactControlHeight; implicitHeight: Design.compactControlHeight; focusable: true; onClicked: root.settingsRequested() }
      }
      ColumnLayout {
        id: suggestions
        Layout.fillWidth: true
        visible: root.editing && root.weather && (root.weather.suggestions.length>0 || root.searchMessage!=="")
        spacing:Design.gap.small
        Repeater {
          id: cityResults
          model: root.weather ? root.weather.suggestions : []
          FeedbackButton {
            required property var modelData
            required property int index
            objectName: "weatherCityResult-"+index
            feedback: root.feedback
            Layout.fillWidth: true
            text: modelData.name+" · "+modelData.description
            leftAlign: true
            fontSize: Design.type.label
            radius: Design.controlRadius
            focusable: true
            onClicked: {root.weather.choose(modelData);root.cancelEditing(true)}
          }
        }
        PlainText {
          objectName:"weatherSearchStatus"
          Layout.fillWidth:true
          visible:root.searchMessage!==""
          text:visible ? root.strings.t(root.searchMessage) : ""
          wrapMode:Text.Wrap;maximumLineCount:3
          color:Design.secondaryText;typeRole:"caption"
        }
      }
    }
    Item {
      id: hero
      objectName: "weatherHero"
      Layout.fillWidth: true
      Layout.fillHeight: true
      implicitHeight: Math.max(Style.space(152),summary.implicitHeight)
      ColumnLayout {
        id: summary
        objectName: "weatherSummary"
        width: Math.max(temperatureRow.implicitWidth,(hero.width-Design.gap.large)/2)
        height: implicitHeight
        x: Commons.I18n.rightToLeft ? hero.width-width : 0
        y: (hero.height-height)/2
        spacing: Design.gap.small
        PlainText {
          Layout.fillWidth: true
          text: root.strings.t("weather.now")
          typeRole: "caption"
          color: Design.secondaryText
          horizontalAlignment: Text.AlignLeft
          visible: root.current!==null
        }
        RowLayout {
          id: temperatureRow
          visible: root.current!==null
          spacing: 0
          // Keep the number and its unit together in both text directions.
          LayoutMirroring.enabled: false
          LayoutMirroring.childrenInherit: true
          PlainText {
            objectName: "weatherTemperature"
            text: Commons.I18n.formatNumber(Model.temperature(root.current ? root.current.temperature : null,root.temperatureUnit))
            typeRole: "hero"
          }
          FeedbackButton {
            objectName: "weatherUnit"
            text: Model.unitSymbol(root.temperatureUnit)
            tooltipText: root.strings.t("weather.changeUnit").arg(text)
            Accessible.name: tooltipText
            fontSize: Design.type.page
            fontWeight: Design.weight("page")
            horizontalPadding: Design.gap.micro
            verticalPadding: 0
            compact: true
            focusable: true
            feedback: root.feedback
            Layout.alignment: Qt.AlignTop
            onClicked: root.cycleTemperatureUnit()
          }
        }
        PlainText {
          objectName: "weatherCondition"
          Layout.fillWidth: true
          text: root.current ? root.strings.t(root.condition<0 ? "weather.unknown" : "weather.condition."+root.condition)
            : root.strings.t(root.weather && root.weather.loading ? "weather.loading" : "weather.noData")
          typeRole: root.current ? "body" : "caption"
          color: root.current ? Design.text : Design.secondaryText
          wrapMode: Text.Wrap
          horizontalAlignment: Text.AlignLeft
        }
      }
      WeatherScene {
        objectName: "weatherHeroScene"
        width: Math.max(0,hero.width-summary.width-Design.gap.large)
        height: Style.space(152)
        x: Commons.I18n.rightToLeft ? 0 : summary.width+Design.gap.large
        y: (hero.height-height)/2
        condition: root.condition<0 ? 2 : root.condition
        isDay: root.current ? root.current.isDay : true
        animated: root.active && root.visible && root.current!==null
          && hero.y+hero.height>viewport.contentY && hero.y<viewport.contentY+viewport.height
        opacity: root.current ? 1 : 0.25
      }
    }
    RowLayout {
      Layout.fillWidth: true
      visible: root.current!==null
      uniformCellSizes: true
      spacing:Design.gap.small
      Repeater {
        model: [
          {label:root.strings.t("weather.feels"),value:root.temp(root.current ? root.current.feels : null)},
          {label:root.strings.t("weather.wind"),value:root.stat(root.current && root.current.wind!==null ? root.current.wind*(root.imperial ? 0.621371 : 1) : null,root.strings.t(root.imperial ? "weather.mph" : "weather.kmh"))},
          {label:root.strings.t("weather.humidity"),value:root.stat(root.current ? root.current.humidity : null,"%")}
        ]
        Item {
          id: statItem
          required property var modelData
          required property int index
          Layout.fillWidth: true
          Layout.preferredWidth: 1
          Layout.minimumWidth: 0
          implicitHeight: statColumn.implicitHeight
          ColumnLayout {
            id: statColumn
            width: parent.width
            spacing:Design.gap.tight
            PlainText { Layout.fillWidth: true; horizontalAlignment: Text.AlignLeft; wrapMode: Text.Wrap; text: modelData.label; color: Design.secondaryText; typeRole:"caption" }
            PlainText { objectName: "weatherStat-"+statItem.index; Layout.fillWidth: true; horizontalAlignment: Text.AlignLeft; wrapMode: Text.Wrap; text: modelData.value; typeRole:"body" }
          }
        }
      }
    }

    ColumnLayout {
      Layout.fillWidth: true
      visible: root.forecast.length>0
      spacing: Design.gap.medium
      PlainText {
        Layout.fillWidth: true
        text: root.strings.t("weather.forecast")
        typeRole: "caption"
        color: Design.secondaryText
        horizontalAlignment: Text.AlignLeft
      }
      GridLayout {
        objectName: "weatherForecastGrid"
        Layout.fillWidth: true
        columns: Math.min(7,Math.max(1,Math.floor((width+columnSpacing)/(forecastMetrics.advanceWidth+columnSpacing))))
        columnSpacing: Design.gap.tight
        rowSpacing: Design.gap.medium
        uniformCellWidths: true
        Repeater {
          objectName: "weatherForecast"
          model: root.forecast
          Item {
            id: forecastDay
            required property var modelData
            required property int index
            objectName: "weatherDay-"+index
            Layout.fillWidth: true
            Layout.preferredWidth: 1
            Layout.minimumWidth: 0
            implicitHeight: dayColumn.implicitHeight
            ColumnLayout {
              id: dayColumn
              width: parent.width
              spacing: Design.gap.tight
              PlainText { Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter; text: new Date(modelData.date+"T12:00:00").toLocaleDateString(Qt.locale(Commons.I18n.formatLocale),"ddd"); color: Design.secondaryText; typeRole: "caption" }
              WeatherScene { Layout.alignment: Qt.AlignHCenter; Layout.preferredWidth: Math.min(forecastDay.width,Style.space(48)); Layout.preferredHeight: Style.space(32); condition: Model.kind(modelData.code)<0 ? 2 : Model.kind(modelData.code); animated: false }
              PlainText { objectName: "weatherDayHigh"; Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter; text: root.temp(modelData.max); typeRole: "caption" }
              Rectangle {
                id: rangeTrack
                objectName: "weatherRangeTrack"
                Layout.alignment: Qt.AlignHCenter
                Layout.preferredWidth: Style.space(4)
                Layout.preferredHeight: Style.space(40)
                color: Design.raised
                radius: Math.min(Design.controlRadius,width/2)
                Rectangle {
                  objectName: "weatherRange"
                  readonly property real markerHeight: Math.min(parent.height, Design.gap.micro)
                  width: parent.width
                  y: modelData.rangeTop*(parent.height-markerHeight)
                  height: markerHeight+modelData.rangeHeight*(parent.height-markerHeight)
                  radius: parent.radius
                  color: Design.accent
                }
              }
              PlainText { objectName: "weatherDayLow"; Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter; text: root.temp(modelData.min); color: Design.secondaryText; typeRole: "caption" }
            }
          }
        }
      }
    }
    RowLayout {
      Layout.fillWidth: true
      visible: root.current!==null
      spacing: Design.gap.medium
      PlainText {
        objectName: "weatherSunrise"
        Layout.fillWidth: true
        Layout.preferredWidth: 1
        text: root.solarLabel("weather.sunrise",root.solar.sunrise)
        typeRole: "caption"
        color: Design.secondaryText
        wrapMode: Text.Wrap
        horizontalAlignment: Text.AlignLeft
      }
      PlainText {
        objectName: "weatherSunset"
        Layout.fillWidth: true
        Layout.preferredWidth: 1
        text: root.solarLabel("weather.sunset",root.solar.sunset)
        typeRole: "caption"
        color: Design.secondaryText
        wrapMode: Text.Wrap
        horizontalAlignment: Text.AlignRight
      }
    }
    PlainText {
      Layout.fillWidth: true
      visible: root.weather!==null && (root.weather.error!=="" || root.weather.stale)
      text: root.strings.t(root.report ? "weather.stale" : "weather.failure")
      color: Design.secondaryText
      wrapMode: Text.Wrap
      typeRole:"caption"
      horizontalAlignment: Text.AlignHCenter
    }
  }
  }
  Timer { id: searchDelay; interval: 300; onTriggered: if(root.weather && root.editing) root.weather.search(city.text) }
}
