.pragma library
.import "Security.js" as Security

var MAX_ACTIVITIES = 20
var MAX_PAYLOAD = 65536
var MAX_SOURCE = 64
var MAX_TITLE = 160
var MAX_SUBTITLE = 240
var MAX_ICON = 8
var MAX_ACTION_LABEL = 40
var MAX_TTL_MS = 3600000
var DEFAULT_DONE_TTL_MS = 30000
var DEFAULT_ERROR_TTL_MS = 60000

var ID_RE = /^[a-zA-Z0-9._:-]{1,64}$/
var APP_ID_RE = /^[a-zA-Z0-9._-]{1,128}$/
var VALID_STATES = { running: true, attention: true, done: true, error: true }
var STATE_ORDER = { attention: 0, error: 1, running: 2, done: 3 }

function hasOwn(obj, key) {
  return Object.prototype.hasOwnProperty.call(obj, key)
}

function cleanText(value, maxLen) {
  if (typeof value !== "string") return ""
  var cleaned = value.replace(/[\r\n\t]+/g, " ").replace(/[\x00-\x1f\x7f-\x9f]/g, "").trim()
  if (cleaned.length <= maxLen) return cleaned
  var sliced = cleaned.slice(0, maxLen)
  var last = sliced.charCodeAt(sliced.length - 1)
  if (last >= 0xd800 && last <= 0xdbff) sliced = sliced.slice(0, -1)
  return sliced
}

function defaultTtlForState(state) {
  if (state === "done") return DEFAULT_DONE_TTL_MS
  if (state === "error") return DEFAULT_ERROR_TTL_MS
  return 0
}

function isAlertState(state) {
  return state === "attention" || state === "error"
}

function parsePayload(rawJson) {
  if (typeof rawJson === "string") {
    if (rawJson.length > MAX_PAYLOAD) return { ok: false, error: "payload_too_large" }
    try {
      var parsed = JSON.parse(rawJson)
      if (!parsed || typeof parsed !== "object" || Array.isArray(parsed)) {
        return { ok: false, error: "invalid_payload" }
      }
      return { ok: true, data: parsed }
    } catch (e) {
      return { ok: false, error: "invalid_json" }
    }
  }
  if (rawJson && typeof rawJson === "object" && !Array.isArray(rawJson)) {
    return { ok: true, data: rawJson }
  }
  return { ok: false, error: "invalid_payload" }
}

function validateOptionalText(value, maxLen, errorCode) {
  if (value === undefined || value === null) return { ok: true, value: "" }
  if (typeof value !== "string") return { ok: false, error: errorCode }
  return { ok: true, value: cleanText(value, maxLen) }
}

function validateProgress(value) {
  if (value === undefined || value === null) return { ok: true, value: null }
  if (typeof value !== "number" || !isFinite(value)) return { ok: false, error: "invalid_progress" }
  return { ok: true, value: Math.max(0, Math.min(1, value)) }
}

function validateUrl(value) {
  if (value === undefined || value === null || value === "") return { ok: true, value: "" }
  if (typeof value !== "string") return { ok: false, error: "invalid_url" }
  var safe = Security.safeExternalUrl(value)
  if (!safe) return { ok: false, error: "invalid_url" }
  return { ok: true, value: safe }
}

function validateAppId(value) {
  if (value === undefined || value === null || value === "") return { ok: true, value: "" }
  if (typeof value !== "string" || !APP_ID_RE.test(value)) return { ok: false, error: "invalid_app_id" }
  return { ok: true, value: value }
}

function validateTtl(value, state) {
  if (value === undefined || value === null) return { ok: true, value: defaultTtlForState(state) }
  if (typeof value !== "number" || !isFinite(value)) return { ok: false, error: "invalid_ttl" }
  return { ok: true, value: Math.max(0, Math.min(MAX_TTL_MS, Math.round(value))) }
}

function compareActivities(a, b) {
  var ga = hasOwn(STATE_ORDER, a.state) ? STATE_ORDER[a.state] : 9
  var gb = hasOwn(STATE_ORDER, b.state) ? STATE_ORDER[b.state] : 9
  if (ga !== gb) return ga - gb
  if (a.updatedAt !== b.updatedAt) return b.updatedAt - a.updatedAt
  if (a.id < b.id) return -1
  if (a.id > b.id) return 1
  return 0
}

function prune(list, nowMs) {
  var items = Array.isArray(list) ? list : []
  var now = typeof nowMs === "number" && isFinite(nowMs) ? nowMs : Date.now()
  var out = []
  for (var i = 0; i < items.length; i++) {
    var row = items[i]
    if (!row || (row.expiresAt > 0 && row.expiresAt <= now)) continue
    out.push(row)
  }
  return out
}

function pickEvictionIndex(items) {
  var order = ["done", "running", "error", "attention"]
  for (var s = 0; s < order.length; s++) {
    var targetState = order[s]
    var oldestIdx = -1
    for (var i = 0; i < items.length; i++) {
      if (items[i].state !== targetState) continue
      if (oldestIdx < 0 || items[i].updatedAt < items[oldestIdx].updatedAt) {
        oldestIdx = i
      }
    }
    if (oldestIdx >= 0) return oldestIdx
  }
  return 0
}

function upsert(list, rawJson, nowMs) {
  var now = typeof nowMs === "number" && isFinite(nowMs) ? nowMs : Date.now()
  var parsed = parsePayload(rawJson)
  if (!parsed.ok) return { ok: false, error: parsed.error }
  var data = parsed.data

  if (typeof data.id !== "string" || !ID_RE.test(data.id)) {
    return { ok: false, error: "invalid_id" }
  }
  if (typeof data.title !== "string") return { ok: false, error: "invalid_title" }
  var title = cleanText(data.title, MAX_TITLE)
  if (!title) return { ok: false, error: "invalid_title" }

  var state = data.state === undefined || data.state === null ? "running" : data.state
  if (typeof state !== "string" || !hasOwn(VALID_STATES, state)) {
    return { ok: false, error: "invalid_state" }
  }

  var source = validateOptionalText(data.source, MAX_SOURCE, "invalid_source")
  if (!source.ok) return source
  var subtitle = validateOptionalText(data.subtitle, MAX_SUBTITLE, "invalid_subtitle")
  if (!subtitle.ok) return subtitle
  var icon = validateOptionalText(data.icon, MAX_ICON, "invalid_icon")
  if (!icon.ok) return icon
  var actionLabel = validateOptionalText(data.actionLabel, MAX_ACTION_LABEL, "invalid_action_label")
  if (!actionLabel.ok) return actionLabel
  var progress = validateProgress(data.progress)
  if (!progress.ok) return progress
  var url = validateUrl(data.url)
  if (!url.ok) return url
  var appId = validateAppId(data.appId)
  if (!appId.ok) return appId
  var ttl = validateTtl(data.ttlMs, state)
  if (!ttl.ok) return ttl

  var items = prune(list, now)
  var existingIndex = -1
  for (var i = 0; i < items.length; i++) {
    if (items[i].id === data.id) {
      existingIndex = i
      break
    }
  }
  var prev = existingIndex >= 0 ? items[existingIndex] : null
  if (existingIndex < 0 && items.length >= MAX_ACTIVITIES) {
    while (items.length >= MAX_ACTIVITIES) {
      items.splice(pickEvictionIndex(items), 1)
    }
  }

  var record = {
    id: data.id,
    source: source.value,
    title: title,
    subtitle: subtitle.value,
    icon: icon.value,
    progress: progress.value,
    state: state,
    ttlMs: ttl.value,
    actionLabel: actionLabel.value,
    url: url.value,
    appId: appId.value,
    createdAt: prev ? prev.createdAt : now,
    updatedAt: now,
    expiresAt: ttl.value > 0 ? now + ttl.value : 0
  }

  if (existingIndex >= 0) items[existingIndex] = record
  else items.push(record)
  items.sort(compareActivities)

  var alert = isAlertState(state) && (!prev || prev.state !== state) ? record : null
  return { ok: true, id: record.id, activities: items, activity: record, alert: alert }
}

function update(list, id, rawJson, nowMs) {
  if (typeof id !== "string" || !ID_RE.test(id)) {
    return { ok: false, error: "invalid_id" }
  }
  var now = typeof nowMs === "number" && isFinite(nowMs) ? nowMs : Date.now()
  var items = prune(list, now)
  var existingIndex = -1
  for (var i = 0; i < items.length; i++) {
    if (items[i].id === id) {
      existingIndex = i
      break
    }
  }
  if (existingIndex < 0) return { ok: false, error: "not_found" }
  var prev = items[existingIndex]

  var parsed = parsePayload(rawJson)
  if (!parsed.ok) return { ok: false, error: parsed.error }
  var data = parsed.data
  if (hasOwn(data, "id") && data.id !== undefined && data.id !== id) {
    return { ok: false, error: "id_mismatch" }
  }

  var nextTitle = prev.title
  if (hasOwn(data, "title") && data.title !== undefined) {
    if (typeof data.title !== "string") return { ok: false, error: "invalid_title" }
    nextTitle = cleanText(data.title, MAX_TITLE)
    if (!nextTitle) return { ok: false, error: "invalid_title" }
  }

  var nextState = prev.state
  if (hasOwn(data, "state") && data.state !== undefined) {
    if (typeof data.state !== "string" || !hasOwn(VALID_STATES, data.state)) {
      return { ok: false, error: "invalid_state" }
    }
    nextState = data.state
  }

  var nextSource = prev.source
  if (hasOwn(data, "source") && data.source !== undefined) {
    var source = validateOptionalText(data.source, MAX_SOURCE, "invalid_source")
    if (!source.ok) return source
    nextSource = source.value
  }

  var nextSubtitle = prev.subtitle
  if (hasOwn(data, "subtitle") && data.subtitle !== undefined) {
    var subtitle = validateOptionalText(data.subtitle, MAX_SUBTITLE, "invalid_subtitle")
    if (!subtitle.ok) return subtitle
    nextSubtitle = subtitle.value
  }

  var nextIcon = prev.icon
  if (hasOwn(data, "icon") && data.icon !== undefined) {
    var icon = validateOptionalText(data.icon, MAX_ICON, "invalid_icon")
    if (!icon.ok) return icon
    nextIcon = icon.value
  }

  var nextActionLabel = prev.actionLabel
  if (hasOwn(data, "actionLabel") && data.actionLabel !== undefined) {
    var actionLabel = validateOptionalText(data.actionLabel, MAX_ACTION_LABEL, "invalid_action_label")
    if (!actionLabel.ok) return actionLabel
    nextActionLabel = actionLabel.value
  }

  var nextProgress = prev.progress
  if (hasOwn(data, "progress") && data.progress !== undefined) {
    var progress = validateProgress(data.progress)
    if (!progress.ok) return progress
    nextProgress = progress.value
  }

  var nextUrl = prev.url
  if (hasOwn(data, "url") && data.url !== undefined) {
    var url = validateUrl(data.url)
    if (!url.ok) return url
    nextUrl = url.value
  }

  var nextAppId = prev.appId
  if (hasOwn(data, "appId") && data.appId !== undefined) {
    var appId = validateAppId(data.appId)
    if (!appId.ok) return appId
    nextAppId = appId.value
  }

  var nextTtlMs = prev.ttlMs
  if (hasOwn(data, "ttlMs") && data.ttlMs !== undefined) {
    var ttl = validateTtl(data.ttlMs, nextState)
    if (!ttl.ok) return ttl
    nextTtlMs = ttl.value
  } else if (nextState !== prev.state) {
    nextTtlMs = defaultTtlForState(nextState)
  }

  var record = {
    id: prev.id,
    source: nextSource,
    title: nextTitle,
    subtitle: nextSubtitle,
    icon: nextIcon,
    progress: nextProgress,
    state: nextState,
    ttlMs: nextTtlMs,
    actionLabel: nextActionLabel,
    url: nextUrl,
    appId: nextAppId,
    createdAt: prev.createdAt,
    updatedAt: now,
    expiresAt: nextTtlMs > 0 ? now + nextTtlMs : 0
  }

  items[existingIndex] = record
  items.sort(compareActivities)

  var alert = isAlertState(nextState) && prev.state !== nextState ? record : null
  return { ok: true, id: record.id, activities: items, activity: record, alert: alert }
}

function dismiss(list, id, nowMs) {
  if (typeof id !== "string" || !ID_RE.test(id)) {
    return { ok: false, error: "invalid_id" }
  }
  var now = typeof nowMs === "number" && isFinite(nowMs) ? nowMs : Date.now()
  var items = prune(list, now)
  var out = []
  var removed = false
  for (var i = 0; i < items.length; i++) {
    if (items[i].id === id) removed = true
    else out.push(items[i])
  }
  if (!removed) return { ok: false, error: "not_found", activities: out }
  return { ok: true, id: id, activities: out }
}
