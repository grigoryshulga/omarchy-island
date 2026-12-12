import QtQuick
import Quickshell
import qs.Commons
import "Security.js" as Security
import "ExternalActivities.js" as Model

Item {
  id: root
  property var activities: []
  property var latestAlert: null
  property var clock: function() { return Date.now() }
  property var execute: function(argv) { Util.execArgv(argv) }
  readonly property bool hasExpiring: activities.some(function(a) { return a && a.expiresAt > 0 })

  signal alertArrived(var activity)

  function _syncLatestAlert() {
    if (!latestAlert) return
    var match = activities.find(function(a) { return a && a.id === latestAlert.id })
    if (!match || (match.state !== "attention" && match.state !== "error")) {
      latestAlert = null
    } else if (match !== latestAlert) {
      latestAlert = match
    }
  }

  function prune() {
    var now = clock()
    var next = Model.prune(activities, now)
    if (next.length !== activities.length) {
      activities = next
      _syncLatestAlert()
    }
  }

  function upsert(rawJson) {
    var result = Model.upsert(activities, rawJson, clock())
    if (!result.ok) return JSON.stringify({ ok: false, error: result.error })
    activities = result.activities
    if (result.alert) {
      latestAlert = result.alert
      alertArrived(result.alert)
    } else {
      _syncLatestAlert()
    }
    return JSON.stringify({ ok: true, id: result.id })
  }

  function update(id, rawJson) {
    var result = Model.update(activities, id, rawJson, clock())
    if (!result.ok) {
      if (result.error === "not_found") prune()
      return JSON.stringify({ ok: false, error: result.error })
    }
    activities = result.activities
    if (result.alert) {
      latestAlert = result.alert
      alertArrived(result.alert)
    } else {
      _syncLatestAlert()
    }
    return JSON.stringify({ ok: true, id: result.id })
  }

  function dismiss(id) {
    var result = Model.dismiss(activities, id, clock())
    if (Array.isArray(result.activities) && result.activities.length !== activities.length) {
      activities = result.activities
      _syncLatestAlert()
    }
    if (!result.ok) return JSON.stringify({ ok: false, error: result.error })
    return JSON.stringify({ ok: true, id: result.id })
  }

  function clear() {
    activities = []
    latestAlert = null
    return JSON.stringify({ ok: true })
  }

  function listJson() {
    prune()
    return JSON.stringify(activities)
  }

  function activate(activity) {
    if (!activity) return false
    var target = activity
    if (!target.url && !target.appId && target.externalId) {
      target = activities.find(function(a) { return a && a.id === target.externalId }) || null
      if (!target) return false
    }
    if (target.url) {
      return !!Security.openExternalUrl(target.url)
    }
    if (target.appId && Model.APP_ID_RE.test(target.appId)) {
      execute(["omarchy-hyprland-focus-app", target.appId])
      return true
    }
    return false
  }

  Timer {
    interval: 1000
    repeat: true
    running: root.hasExpiring
    onTriggered: root.prune()
  }
}
