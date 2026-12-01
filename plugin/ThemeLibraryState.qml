pragma Singleton
import QtQuick
import Quickshell.Io
import "Security.js" as Security

QtObject {
  id: root

  property var target: null
  property string status: ""
  readonly property bool busy: status === "installing" || status === "removing"

  function install(raw) {
    if (busy) return false
    const repository = Security.themeRepository(raw)
    if (!repository) return false
    target = repository
    status = "installing"
    worker.running = true
    return true
  }

  function remove(theme) {
    if (busy || !theme || !theme.removable) return false
    target = theme
    status = "removing"
    worker.running = true
    return true
  }

  function clear() {
    if (busy) return
    status = ""
    target = null
  }

  readonly property Process worker: Process {
    command: root.target ? [
      "python3", decodeURIComponent(String(Qt.resolvedUrl("bin/theme-manage")).replace(/^file:\/\//, ""))
    ].concat(root.target.url ? ["install", root.target.url, root.target.id] : ["remove", root.target.id]) : []
    onExited: code => {
      if (root.status === "removing") {
        root.status = code === 0 ? "removed" : code === 6 ? "removeUnavailable" : "removeFailed"
        return
      }
      switch (code) {
      case 0: root.status = "installed"; break
      case 2: root.status = "invalidTheme"; break
      case 3: root.status = "exists"; break
      case 4: root.status = "downloadFailed"; break
      default: root.status = "installFailed"; break
      }
    }
  }
}
