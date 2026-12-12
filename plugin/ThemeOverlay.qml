import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "ThemePickerModel.js" as Model
import "Security.js" as Security

Item {
  id: root
  objectName: wallpaperMode ? "wallpaperOverlay" : "themeOverlay"
  required property var strings
  required property var execute
  property var feedback: null
  property bool interactive: false
  property bool wallpaperMode: false
  property real maximumHeight: Style.space(640)

  property var themes: []
  property bool loaded: false
  property bool failed: false
  property bool applying: false
  property bool invalidRepository: false
  property bool refreshQueued: false
  property string preferredTheme: ""
  property string lastEdit: ""
  property string afterRemoval: ""
  readonly property bool modifying: !wallpaperMode && ThemeLibraryState.busy
  readonly property string libraryStatus: wallpaperMode ? "" : ThemeLibraryState.status
  readonly property bool operationError: ["invalidTheme", "downloadFailed", "installFailed",
    "removeUnavailable", "removeFailed"].includes(libraryStatus)
  readonly property bool showOperation: modifying || invalidRepository || operationError
  readonly property bool canRetry: !invalidRepository && ["downloadFailed", "installFailed"].includes(libraryStatus)
  readonly property bool canRemove: !wallpaperMode && interactive && loaded && !showOperation
    && !!selection && selection.removable
  readonly property string operationName: ThemeLibraryState.target
    ? ThemeLibraryState.target.label || ThemeLibraryState.target.id : ""
  readonly property real preferredWidth: Style.space(wallpaperMode ? 540 : 500)
  readonly property var selection: gallery.currentIndex < 0 ? null : gallery.model[gallery.currentIndex] || null

  signal backRequested()
  signal closeRequested()

  implicitHeight: Math.min(maximumHeight, Style.space(wallpaperMode ? 388 : 358))
  LayoutMirroring.enabled: Commons.I18n.rightToLeft
  LayoutMirroring.childrenInherit: true

  function copyFor(key) {
    return strings.t((wallpaperMode ? "wallpapers." : "themes.") + key)
  }

  function enter() {
    if (!interactive) return
    applying = false
    loaded = false
    failed = false
    themes = []
    invalidRepository = false
    clearQuery()
    updateResults(false)
    reloadThemes(libraryStatus === "installed" || libraryStatus === "exists" ? operationName : "")
    search.forceActiveFocus(Qt.TabFocusReason)
  }

  function reloadThemes(id) {
    preferredTheme = id
    loaded = false
    if (reader.running) refreshQueued = true
    else reader.running = true
  }

  function updateResults(preserve, preferred) {
    const id = preferred || (preserve && selection ? selection.id : "")
    const matches = Model.filter(themes, search.text)
    gallery.model = matches
    gallery.currentIndex = matches.length ? Math.max(0, matches.findIndex(theme => theme.id === id)) : -1
    if (gallery.count) gallery.positionViewAtIndex(gallery.currentIndex, ListView.Center)
  }

  function clearQuery() {
    search.clear()
    lastEdit = search.text
  }

  function installFrom(raw) {
    if (!ThemeLibraryState.install(raw)) return false
    invalidRepository = false
    clearQuery()
    search.forceActiveFocus(Qt.TabFocusReason)
    return true
  }

  function edited(text) {
    if (wallpaperMode) return
    const inserted = Model.insertedText(lastEdit, text)
    lastEdit = text
    invalidRepository = false
    ThemeLibraryState.clear()
    if (inserted.length > 1 && Model.resemblesRepository(text)) {
      invalidRepository = !installFrom(text)
    }
  }

  function move(amount) {
    if (!gallery.count) return
    const index = gallery.currentIndex + amount
    select(amount === 1 || amount === -1 ? (index + gallery.count) % gallery.count : index)
  }

  function select(index) {
    if (!gallery.count || showOperation || removeConfirm.opened) return
    gallery.currentIndex = Math.max(0, Math.min(gallery.count - 1, index))
    if (Preferences.reduceMotion) gallery.positionViewAtIndex(gallery.currentIndex, ListView.Center)
  }

  function accept() {
    const theme = selection
    if (!interactive || applying || modifying || removeConfirm.opened) return
    if (!wallpaperMode && Model.resemblesRepository(search.text)) {
      invalidRepository = !installFrom(search.text)
      return
    }
    if (canRetry) {
      installFrom(ThemeLibraryState.target.url)
      return
    }
    if (!loaded || !theme || showOperation) return
    const target = wallpaperMode ? Security.localImagePath(theme.id) : theme.id
    if (!target) return
    applying = true
    if (wallpaperMode || !theme.current) execute([wallpaperMode ? "omarchy-theme-bg-set" : "omarchy-theme-set", target])
    closeRequested()
  }

  function back() {
    if (removeConfirm.cancel(true)) return
    if (search.text) {
      invalidRepository = false
      clearQuery()
      search.forceActiveFocus(Qt.TabFocusReason)
    } else {
      backRequested()
    }
  }

  function handleKey(event, editing) {
    if (event.modifiers & (Qt.AltModifier | Qt.ControlModifier | Qt.MetaModifier)) return
    if (removeConfirm.opened && event.key !== Qt.Key_Escape) return
    switch (event.key) {
    case Qt.Key_Up: move(-1); break
    case Qt.Key_Down: move(1); break
    case Qt.Key_PageUp: move(-5); break
    case Qt.Key_PageDown: move(5); break
    case Qt.Key_Left: if (editing) return; move(Commons.I18n.rightToLeft ? 1 : -1); break
    case Qt.Key_Right: if (editing) return; move(Commons.I18n.rightToLeft ? -1 : 1); break
    case Qt.Key_Home: if (editing) return; select(0); break
    case Qt.Key_End: if (editing) return; select(gallery.count - 1); break
    case Qt.Key_Delete: if (editing || !canRemove) return; removeConfirm.ask(); break
    case Qt.Key_Return:
    case Qt.Key_Enter: if (!event.isAutoRepeat) accept(); break
    case Qt.Key_Escape: back(); break
    default: return
    }
    event.accepted = true
  }

  onInteractiveChanged: {
    if (interactive) Qt.callLater(enter)
    else if (!wallpaperMode) ThemeLibraryState.clear()
  }
  onLibraryStatusChanged: {
    if (!interactive) return
    if (libraryStatus === "installed" || libraryStatus === "exists") reloadThemes(operationName)
    else if (libraryStatus === "removed") reloadThemes(afterRemoval)
    else if (libraryStatus === "removeUnavailable") reloadThemes(selection ? selection.id : "")
  }
  Component.onCompleted: if (interactive) Qt.callLater(enter)
  Component.onDestruction: if (interactive && !wallpaperMode) ThemeLibraryState.clear()
  Keys.onPressed: event => handleKey(event, false)
  Shortcut { sequence: "Ctrl+F"; enabled: root.interactive; onActivated: search.forceActiveFocus() }
  Shortcut {
    sequence: "Alt+Delete"
    enabled: root.canRemove && !removeConfirm.opened
    onActivated: removeConfirm.ask()
  }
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
    command: ["python3", decodeURIComponent(String(Qt.resolvedUrl(root.wallpaperMode
      ? "bin/wallpaper-catalog" : "bin/theme-catalog")).replace(/^file:\/\//, ""))]
    onStarted: result = null
    stdout: StdioCollector {
      onStreamFinished: {
        try { reader.result = JSON.parse(text) } catch (error) { reader.result = null }
      }
    }
    onExited: code => Qt.callLater(function() {
      if (!root.interactive) return
      if (root.refreshQueued) {
        root.refreshQueued = false
        reader.running = true
        return
      }
      root.failed = code !== 0 || !Array.isArray(reader.result)
      const rows = root.failed ? [] : reader.result
      root.themes = root.wallpaperMode ? rows.filter(row => Security.localImagePath(row.id)) : rows
      root.updateResults(false, root.preferredTheme)
      root.loaded = true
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
        text: root.copyFor("title")
        Accessible.role: Accessible.Heading
      }
      FeedbackButton {
        id: removeButton
        objectName: "themeRemove"
        visible: !root.wallpaperMode && !!root.selection && root.selection.removable
        enabled: root.canRemove && !removeConfirm.opened
        focusable: true
        compact: true
        iconText: "󰆴"
        foreground: Design.danger
        tooltipText: root.strings.t("themes.remove")
        feedback: root.feedback
        onClicked: removeConfirm.ask()
      }
    }

    RowLayout {
      Layout.fillWidth: true
      spacing: Design.gap.small

      DesignTextField {
        id: search
        objectName: root.wallpaperMode ? "wallpaperSearch" : "themeSearch"
        Layout.fillWidth: true
        Layout.minimumWidth: 0
        placeholderText: root.copyFor("search")
        Accessible.name: placeholderText
        selectByMouse: true
        readOnly: root.modifying || removeConfirm.opened
        invalid: root.invalidRepository
        onTextChanged: root.updateResults(true)
        onTextEdited: root.edited(text)
        Keys.onPressed: event => root.handleKey(event, true)
      }
      FeedbackButton {
        objectName: root.wallpaperMode ? "wallpaperApply" : "themeApply"
        focusable: true
        Layout.preferredHeight: search.implicitHeight
        variant: "primary"
        enabled: root.loaded && !!root.selection && !root.showOperation && !removeConfirm.opened
        text: root.strings.t("themes.apply")
        feedback: root.feedback
        onClicked: root.accept()
      }
    }

    Item {
      Layout.fillWidth: true
      Layout.fillHeight: true
      Layout.minimumHeight: 0

      ListView {
        id: gallery
        objectName: root.wallpaperMode ? "wallpaperGallery" : "themeGallery"
        anchors.fill: parent
        visible: !root.showOperation && !removeConfirm.opened
        clip: true
        activeFocusOnTab: count > 0
        orientation: ListView.Horizontal
        spacing: -cardOverlap
        boundsBehavior: Flickable.StopAtBounds
        keyNavigationEnabled: false
        snapMode: ListView.SnapOneItem
        highlightRangeMode: ListView.StrictlyEnforceRange
        preferredHighlightBegin: (width - cardWidth) / 2
        preferredHighlightEnd: preferredHighlightBegin + cardWidth
        highlightMoveDuration: Preferences.duration(180)
        cacheBuffer: 0
        model: []
        readonly property real cardWidth: Math.max(1, Math.min(Style.space(root.wallpaperMode ? 414 : 350), width * 0.81))
        readonly property real cardOverlap: Math.min(Style.space(36), cardWidth * 0.22)
        Accessible.name: root.copyFor("title")
        Keys.onPressed: event => root.handleKey(event, false)
        property real wheelAccum: 0
        Timer { id: galleryWheelReset; interval: 180; onTriggered: gallery.wheelAccum = 0 }
        WheelHandler {
          target: null
          acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
          onWheel: event => {
            const hasPixel = !!(event.pixelDelta.x || event.pixelDelta.y)
            const raw = hasPixel
              ? (Math.abs(event.pixelDelta.x) > Math.abs(event.pixelDelta.y) ? event.pixelDelta.x : event.pixelDelta.y)
              : (Math.abs(event.angleDelta.x) > Math.abs(event.angleDelta.y) ? event.angleDelta.x : event.angleDelta.y)
            if (!raw) { event.accepted = false; return }
            gallery.wheelAccum += raw
            galleryWheelReset.restart()
            const threshold = hasPixel ? 48 : 90
            if (Math.abs(gallery.wheelAccum) < threshold) return
            const step = gallery.wheelAccum > 0 ? -1 : 1
            gallery.wheelAccum = 0
            root.move(step)
          }
        }

        delegate: ThemePreview {
          required property var modelData
          required property int index
          objectName: "theme-" + theme.id
          width: gallery.cardWidth
          height: gallery.height
          overlap: gallery.cardOverlap
          offsetFromCenter: (x - gallery.contentX + (width - gallery.width) / 2) / (width + gallery.spacing)
          theme: modelData
          wallpaperMode: root.wallpaperMode
          strings: root.strings
          selected: ListView.isCurrentItem
          onClicked: {
            root.select(index)
            gallery.forceActiveFocus(Qt.MouseFocusReason)
          }
          onDoubleClicked: {
            root.select(index)
            root.accept()
          }
        }
      }

      PlainText {
        anchors.centerIn: parent
        width: parent.width
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.Wrap
        visible: gallery.count === 0 && !root.showOperation && !removeConfirm.opened
        text: root.copyFor(!root.loaded ? "loading" : root.failed ? "error"
          : root.themes.length ? "noMatches" : "empty")
        color: root.failed ? Design.danger : Design.secondaryText
      }

      ClearConfirmation {
        id: removeConfirm
        objectName: "themeRemoveConfirm"
        anchors.centerIn: parent
        width: Math.min(parent.width, Style.space(330))
        strings: root.strings
        trigger: removeButton
        fallback: search
        targetIds: root.canRemove ? [root.selection.id] : []
        permitted: root.canRemove
        questionKey: "themes.removeQuestion"
        questionArgument: root.selection ? root.selection.label : ""
        onConfirmed: {
          const adjacent = gallery.model[gallery.currentIndex - 1] || gallery.model[gallery.currentIndex + 1]
          root.afterRemoval = adjacent ? adjacent.id : ""
          ThemeLibraryState.remove(root.selection)
        }
      }

      ColumnLayout {
        objectName: "themeInstallPanel"
        anchors.centerIn: parent
        width: Math.min(parent.width, Style.space(330))
        spacing: Design.gap.medium
        visible: root.showOperation

        PlainText {
          objectName: "themeInstallMessage"
          Layout.fillWidth: true
          typeRole: "title"
          horizontalAlignment: Text.AlignHCenter
          wrapMode: Text.Wrap
          color: root.modifying ? Design.text : Design.danger
          text: {
            const status = root.libraryStatus
            if (status === "installing" || status === "removing") return root.strings.t("themes." + status).arg(root.operationName)
            if (root.invalidRepository) return root.strings.t("themes.invalidRepository")
            return root.operationError ? root.strings.t("themes.result." + status) : ""
          }
          Accessible.role: Accessible.StaticText
        }
        DownloadProgress {
          objectName: "themeInstallProgress"
          Layout.fillWidth: true
          Layout.maximumWidth: Style.space(244)
          Layout.alignment: Qt.AlignHCenter
          visible: root.modifying
          active: visible && root.interactive
        }
        FeedbackButton {
          objectName: "themeInstallRetry"
          visible: root.canRetry
          Layout.alignment: Qt.AlignHCenter
          compact: true
          focusable: true
          feedback: root.feedback
          text: root.strings.t("themes.retry")
          onClicked: if (ThemeLibraryState.target) root.installFrom(ThemeLibraryState.target.url)
        }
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
        tooltipText: root.copyFor("previous")
        enabled: gallery.count > 1 && !root.showOperation && !removeConfirm.opened
        feedback: root.feedback
        onClicked: root.move(-1)
      }
      PlainText {
        Layout.fillWidth: true
        horizontalAlignment: Text.AlignHCenter
        typeRole: "caption"
        color: Design.secondaryText
        text: ["installed", "exists", "removed"].includes(root.libraryStatus) && !removeConfirm.opened
          ? root.strings.t("themes.result." + root.libraryStatus)
          : gallery.count && !root.showOperation ? root.strings.t("themes.position")
            .arg(Commons.I18n.formatNumber(gallery.currentIndex + 1))
            .arg(Commons.I18n.formatNumber(gallery.count)) : ""
      }
      FeedbackButton {
        objectName: "themeNext"
        compact: true
        focusable: true
        iconText: Commons.I18n.rightToLeft ? "󰅁" : "󰅂"
        tooltipText: root.copyFor("next")
        enabled: gallery.count > 1 && !root.showOperation && !removeConfirm.opened
        feedback: root.feedback
        onClicked: root.move(1)
      }
    }
  }
}
