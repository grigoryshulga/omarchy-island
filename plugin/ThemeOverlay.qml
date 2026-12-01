import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "ThemePickerModel.js" as Model

Item {
  id: root
  objectName: "themeOverlay"
  required property var strings
  required property var execute
  property var feedback: null
  property bool interactive: false
  property real maximumHeight: Style.space(640)

  property var themes: []
  property bool loaded: false
  property bool failed: false
  property bool applying: false
  readonly property real preferredWidth: Style.space(500)
  readonly property var selection: gallery.currentIndex < 0 ? null : gallery.model[gallery.currentIndex] || null

  signal backRequested()
  signal closeRequested()

  implicitHeight: Math.min(maximumHeight, Style.space(358))
  LayoutMirroring.enabled: Commons.I18n.rightToLeft
  LayoutMirroring.childrenInherit: true

  function enter() {
    if (!interactive) return
    applying = false
    loaded = false
    failed = false
    themes = []
    search.text = ""
    updateResults(false)
    reader.running = true
    search.forceActiveFocus(Qt.TabFocusReason)
  }

  function updateResults(preserve) {
    const id = preserve && selection ? selection.id : ""
    const matches = Model.filter(themes, search.text)
    gallery.model = matches
    gallery.currentIndex = matches.length ? Math.max(0, matches.findIndex(theme => theme.id === id)) : -1
    if (gallery.count) gallery.positionViewAtIndex(gallery.currentIndex, ListView.Center)
  }

  function move(amount) {
    if (!gallery.count) return
    const index = gallery.currentIndex + amount
    select(amount === 1 || amount === -1 ? (index + gallery.count) % gallery.count : index)
  }

  function select(index) {
    if (!gallery.count) return
    gallery.currentIndex = Math.max(0, Math.min(gallery.count - 1, index))
    if (Preferences.reduceMotion) gallery.positionViewAtIndex(gallery.currentIndex, ListView.Center)
  }

  function accept() {
    const theme = selection
    if (!interactive || applying || !theme) return
    applying = true
    if (!theme.current) execute(["omarchy-theme-set", theme.id])
    closeRequested()
  }

  function back() {
    if (search.text) {
      search.clear()
      search.forceActiveFocus(Qt.TabFocusReason)
    } else {
      backRequested()
    }
  }

  function handleKey(event, editing) {
    if (event.modifiers & (Qt.AltModifier | Qt.ControlModifier | Qt.MetaModifier)) return
    switch (event.key) {
    case Qt.Key_Up: move(-1); break
    case Qt.Key_Down: move(1); break
    case Qt.Key_PageUp: move(-5); break
    case Qt.Key_PageDown: move(5); break
    case Qt.Key_Left: if (editing) return; move(Commons.I18n.rightToLeft ? 1 : -1); break
    case Qt.Key_Right: if (editing) return; move(Commons.I18n.rightToLeft ? -1 : 1); break
    case Qt.Key_Home: if (editing) return; select(0); break
    case Qt.Key_End: if (editing) return; select(gallery.count - 1); break
    case Qt.Key_Return:
    case Qt.Key_Enter: if (!event.isAutoRepeat) accept(); break
    case Qt.Key_Escape: back(); break
    default: return
    }
    event.accepted = true
  }

  onInteractiveChanged: if (interactive) Qt.callLater(enter)
  Component.onCompleted: if (interactive) Qt.callLater(enter)
  Keys.onPressed: event => handleKey(event, false)
  Shortcut { sequence: "Ctrl+F"; enabled: root.interactive; onActivated: search.forceActiveFocus() }
  Connections {
    target: Preferences
    function onReduceMotionChanged() {
      if (!Preferences.reduceMotion) return
      gallery.cancelFlick()
      if (gallery.count) gallery.positionViewAtIndex(gallery.currentIndex, ListView.Center)
    }
  }

  Process {
    id: reader
    property var result: null
    command: ["python3", decodeURIComponent(String(Qt.resolvedUrl("bin/theme-catalog")).replace(/^file:\/\//, ""))]
    onStarted: result = null
    stdout: StdioCollector {
      onStreamFinished: {
        try { reader.result = JSON.parse(text) } catch (error) { reader.result = null }
      }
    }
    onExited: code => Qt.callLater(function() {
      if (!root.interactive) return
      root.failed = code !== 0 || !Array.isArray(reader.result)
      root.themes = root.failed ? [] : reader.result
      root.loaded = true
      root.updateResults(false)
    })
  }

  ColumnLayout {
    anchors.fill: parent
    spacing: Design.gap.small

    RowLayout {
      Layout.fillWidth: true
      spacing: Design.gap.small

      NavigationBackButton {
        strings: root.strings
        feedback: root.feedback
        onClicked: root.backRequested()
      }
      PlainText {
        Layout.fillWidth: true
        Layout.minimumWidth: 0
        typeRole: "section"
        text: root.strings.t("themes.title")
        Accessible.role: Accessible.Heading
      }
      FeedbackButton {
        objectName: "themeApply"
        focusable: true
        compact: true
        variant: "primary"
        enabled: !!root.selection
        text: root.strings.t("themes.apply")
        feedback: root.feedback
        onClicked: root.accept()
      }
    }

    DesignTextField {
      id: search
      objectName: "themeSearch"
      Layout.fillWidth: true
      placeholderText: root.strings.t("themes.search")
      Accessible.name: placeholderText
      selectByMouse: true
      onTextChanged: root.updateResults(true)
      Keys.onPressed: event => root.handleKey(event, true)
    }

    Item {
      Layout.fillWidth: true
      Layout.fillHeight: true
      Layout.minimumHeight: 0

      ListView {
        id: gallery
        objectName: "themeGallery"
        anchors.fill: parent
        clip: true
        activeFocusOnTab: count > 0
        orientation: ListView.Horizontal
        spacing: Design.gap.small
        boundsBehavior: Flickable.StopAtBounds
        keyNavigationEnabled: false
        snapMode: ListView.SnapOneItem
        highlightRangeMode: ListView.StrictlyEnforceRange
        preferredHighlightBegin: (width - cardWidth) / 2
        preferredHighlightEnd: preferredHighlightBegin + cardWidth
        highlightMoveDuration: Preferences.duration(180)
        cacheBuffer: 0
        model: []
        readonly property real cardWidth: Math.max(1, Math.min(Style.space(296), width * 0.73))
        Accessible.name: root.strings.t("themes.title")
        Keys.onPressed: event => root.handleKey(event, false)
        WheelHandler {
          target: null
          orientation: Qt.Vertical
          acceptedDevices: PointerDevice.Mouse
          onWheel: event => {
            if (event.angleDelta.y) root.move(event.angleDelta.y > 0 ? -1 : 1)
            else event.accepted = false
          }
        }

        delegate: ThemePreview {
          required property var modelData
          required property int index
          objectName: "theme-" + theme.id
          width: gallery.cardWidth
          height: gallery.height
          offsetFromCenter: (x - gallery.contentX + (width - gallery.width) / 2) / (width + gallery.spacing)
          theme: modelData
          strings: root.strings
          selected: ListView.isCurrentItem
          onClicked: {
            root.select(index)
            gallery.forceActiveFocus(Qt.MouseFocusReason)
          }
        }
      }

      PlainText {
        anchors.centerIn: parent
        width: parent.width
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.Wrap
        visible: gallery.count === 0
        text: root.strings.t(!root.loaded ? "themes.loading" : root.failed ? "themes.error"
          : root.themes.length ? "themes.noMatches" : "themes.empty")
        color: root.failed ? Design.danger : Design.secondaryText
      }
    }

    RowLayout {
      Layout.fillWidth: true
      spacing: Design.gap.small

      FeedbackButton {
        objectName: "themePrevious"
        compact: true
        focusable: true
        iconText: Commons.I18n.rightToLeft ? "󰅂" : "󰅁"
        tooltipText: root.strings.t("themes.previous")
        enabled: gallery.count > 1
        feedback: root.feedback
        onClicked: root.move(-1)
      }
      PlainText {
        Layout.fillWidth: true
        horizontalAlignment: Text.AlignHCenter
        typeRole: "caption"
        color: Design.secondaryText
        text: gallery.count ? root.strings.t("themes.position")
          .arg(Commons.I18n.formatNumber(gallery.currentIndex + 1))
          .arg(Commons.I18n.formatNumber(gallery.count)) : ""
      }
      FeedbackButton {
        objectName: "themeNext"
        compact: true
        focusable: true
        iconText: Commons.I18n.rightToLeft ? "󰅁" : "󰅂"
        tooltipText: root.strings.t("themes.next")
        enabled: gallery.count > 1
        feedback: root.feedback
        onClicked: root.move(1)
      }
    }
  }
}
