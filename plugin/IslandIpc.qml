import QtQuick
import qs.Commons
import "modules/timers/Time.mjs" as Time

QtObject {
  id: root
  property bool enabled: true
  property var widget: null
  property var focusedWidget: null
  function _target() { return root.focusedWidget || root.widget }

  function _timers() {
    return root.widget && root.widget.service && root.widget.service.modules
      ? root.widget.service.modules.timers || null
      : null
  }

  function _external() {
    return root.widget && root.widget.service && ("external" in root.widget.service)
      ? root.widget.service.external || null
      : null
  }

  function _jsonError(code) {
    return JSON.stringify({ ok: false, error: code })
  }

  readonly property ShellIpc handler: ShellIpc {
    enabled: root.enabled
    target: "island"

    function open(): void { var w = root._target(); if (w) w.open() }
    function close(): void { if (root.widget) root.widget.close() }
    function settings(): void { var w = root._target(); if (w) w.openSettings() }
    function timers(): void { var w = root._target(); if (w) w.openModuleDetails("timers") }
    function controls(): void { var w = root._target(); if (w) w.openControls() }
    function system(): void { var w = root._target(); if (w) w.openSystem() }
    function themes(): void { var w = root._target(); if (w) w.openThemes() }
    function wallpapers(): void { var w = root._target(); if (w) w.openWallpapers() }
    function calendar(): void { var w = root._target(); if (w) w.openCalendar() }
    function weather(): void { var w = root._target(); if (w) w.openWeather() }
    function toggle(): void { if (root.widget) root.widget.toggle() }
    function hover(): void { var w = root._target(); if (w) w.toggleHover() }
    function status(): string { return root.widget ? root.widget.ipcStatus() : "{}" }

    function controlsSection(section: string): void {
      var w = root._target()
      if (w && section) w.openModuleDetails("controls", { section: section })
    }
    function notifications(): void { var w = root._target(); if (w) w.openModuleDetails("notifications") }
    function downloads(): void { var w = root._target(); if (w) w.openModuleDetails("downloads") }
    function now(): void { var w = root._target(); if (w) w.openModuleDetails("now") }
    function agentLimits(): void { var w = root._target(); if (w) w.openModuleDetails("agentLimits") }
    function t3(): void { var w = root._target(); if (w) w.openModuleDetails("t3") }
    function herdr(): void { var w = root._target(); if (w) w.openModuleDetails("herdr") }
    function openbot(): void { var w = root._target(); if (w) w.openModuleDetails("openbot") }

    function timerStart(seconds: string, label: string): string {
      var t = root._timers()
      if (!t) return root._jsonError("unavailable")
      if (!t.ready) return root._jsonError("not_ready")
      var rec = t.records && t.records.timer ? t.records.timer : null
      if (!rec) return root._jsonError("unavailable")
      var cleanLabel = typeof label === "string" ? label.trim() : ""
      var rawSeconds = typeof seconds === "string" ? seconds.trim() : ""
      if (rawSeconds === "") {
        if (rec.status !== "running") {
          if (cleanLabel && typeof t.setTimerLabel === "function") t.setTimerLabel(cleanLabel)
          t.toggle("timer", rec.duration)
        }
        return JSON.stringify({ ok: true, status: t.records.timer.status, duration: t.records.timer.duration, label: cleanLabel })
      }
      var sec = Number(rawSeconds)
      if (!isFinite(sec) || sec < 1 || sec > 86400) return root._jsonError("invalid_duration")
      var ms = Math.round(sec) * 1000
      if (ms < 1000 || ms > 86400000) return root._jsonError("invalid_duration")
      if (typeof t.startTimer === "function") {
        t.startTimer(ms, cleanLabel)
      } else {
        if (rec.status !== "idle") t.reset("timer")
        if (cleanLabel && typeof t.setTimerLabel === "function") t.setTimerLabel(cleanLabel)
        t.toggle("timer", ms)
      }
      return JSON.stringify({ ok: true, status: t.records.timer.status, duration: t.records.timer.duration, label: cleanLabel })
    }

    function timerPause(): string {
      var t = root._timers()
      if (!t) return root._jsonError("unavailable")
      if (!t.ready) return root._jsonError("not_ready")
      var rec = t.records && t.records.timer ? t.records.timer : null
      if (!rec) return root._jsonError("unavailable")
      if (rec.status === "running") t.toggle("timer")
      return JSON.stringify({ ok: true, status: t.records.timer.status })
    }

    function timerReset(): string {
      var t = root._timers()
      if (!t) return root._jsonError("unavailable")
      if (!t.ready) return root._jsonError("not_ready")
      t.reset("timer")
      return JSON.stringify({ ok: true, status: t.records && t.records.timer ? t.records.timer.status : "idle" })
    }

    function pomodoroStart(): string {
      var t = root._timers()
      if (!t) return root._jsonError("unavailable")
      if (!t.ready) return root._jsonError("not_ready")
      var rec = t.records && t.records.pomodoro ? t.records.pomodoro : null
      if (!rec) return root._jsonError("unavailable")
      if (rec.status !== "running") t.toggle("pomodoro")
      var updated = t.records.pomodoro
      return JSON.stringify({ ok: true, status: updated.status, phase: Time.phase(updated), step: updated.step })
    }

    function pomodoroSkip(): string {
      var t = root._timers()
      if (!t) return root._jsonError("unavailable")
      if (!t.ready) return root._jsonError("not_ready")
      var rec = t.records && t.records.pomodoro ? t.records.pomodoro : null
      if (!rec) return root._jsonError("unavailable")
      if (typeof t.skipPomodoro === "function") t.skipPomodoro()
      else if (typeof t.replace === "function") t.replace("pomodoro", Time.complete("pomodoro", rec, t.pomodoroPlan))
      else return root._jsonError("unsupported")
      var updated = t.records.pomodoro
      return JSON.stringify({ ok: true, status: updated.status, phase: Time.phase(updated), step: updated.step })
    }

    function stopwatchToggle(): string {
      var t = root._timers()
      if (!t) return root._jsonError("unavailable")
      if (!t.ready) return root._jsonError("not_ready")
      t.toggle("stopwatch")
      return JSON.stringify({ ok: true, status: t.records && t.records.stopwatch ? t.records.stopwatch.status : "idle" })
    }

    function activityUpsert(payload: string): string {
      var ext = root._external()
      return ext ? ext.upsert(payload) : root._jsonError("unavailable")
    }

    function activityUpdate(id: string, payload: string): string {
      var ext = root._external()
      return ext ? ext.update(id, payload) : root._jsonError("unavailable")
    }

    function activityDismiss(id: string): string {
      var ext = root._external()
      return ext ? ext.dismiss(id) : root._jsonError("unavailable")
    }

    function activityClear(): string {
      var ext = root._external()
      return ext ? ext.clear() : root._jsonError("unavailable")
    }

    function activityList(): string {
      var ext = root._external()
      return ext ? ext.listJson() : "[]"
    }

    function state(): string {
      if (!root.widget) return "{}"
      return typeof root.widget.ipcState === "function" ? root.widget.ipcState() : root.widget.ipcStatus()
    }
  }
}
