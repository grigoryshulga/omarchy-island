.pragma library
.import "Downloads.js" as Downloads
.import "modules/timers/Time.mjs" as Time

function externalStateText(strings, state) {
  var defaults = {
    running: "Running",
    attention: "Needs attention",
    done: "Done",
    error: "Error"
  }
  var fallback = defaults[state] || state || ""
  if (strings && typeof strings.t === "function") {
    var translated = strings.t("external.state." + state, fallback)
    if (translated && translated !== "external.state." + state) return translated
  }
  return fallback
}

function describe(activity, strings, formatNumber) {
  if (!activity) return {label:"", title:"", detail:""}
  var row = activity.row
  if (activity.kind === "t3") {
    var question = row.requestKind === "user_input"
    var label = strings.t(question ? "now.answer" : "now.action")
    var questions = row.request && row.request.questions || []
    var first = question && questions.length ? questions[0].text : ""
    return {label:label, title:label, detail:[row.project, first || row.title].filter(Boolean).join(" · ")}
  }
  if (activity.kind === "openbot") {
    var obLabel = strings.t("openbot.status.attention")
    return {label:obLabel, title:"OpenBot · " + (row.title || ""), detail:[row.activeRoutine || row.subtitle, obLabel].filter(Boolean).join(" · ")}
  }
  if (activity.kind === "timers") {
    var time = Time.format(row.seconds,formatNumber)
    return {label:time, title:strings.t("timers."+row.label), detail:time}
  }
  if (activity.kind === "downloads") {
    var bytes = Downloads.sizeText(row.downloadedBytes,formatNumber)
    return {label:bytes, title:strings.t("downloads.downloading"), detail:[row.filename, bytes].join(" · ")}
  }
  if (activity.kind === "external") {
    var extRow = row || {}
    var hasProgress = typeof extRow.progress === "number" && isFinite(extRow.progress)
    var pct = hasProgress ? Math.round(Math.max(0, Math.min(1, extRow.progress)) * 100) : null
    var pctText = pct !== null ? (typeof formatNumber === "function" ? formatNumber(pct) : String(pct)) + "%" : ""
    var extTitle = extRow.title || ""
    var extLabel = pctText ? (extTitle ? extTitle + " " + pctText : pctText) : extTitle
    var previewTitle = extRow.source ? extRow.source + " · " + extTitle : extTitle
    var detail = extRow.subtitle
      ? extRow.subtitle
      : [externalStateText(strings, extRow.state || "running"), pctText].filter(Boolean).join(" · ")
    return {label:extLabel, title:previewTitle, detail:detail}
  }
  return {label:"", title:"", detail:""}
}
