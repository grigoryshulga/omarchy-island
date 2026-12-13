// Pure QML-JS/Node helpers for hosting and arranging Omarchy bar widgets
// across all native sections: left, centerBegin, center, centerEnd, right, tray.

var SECTIONS = ["left", "centerBegin", "center", "centerEnd", "right", "tray"]
var DOCK_ZONES = ["left", "centerBegin", "centerEnd", "right", "tray"]
var VISIBLE_ZONES = ["left", "centerBegin", "centerEnd", "right"]

function isPlainObject(value) {
  return !!value && typeof value === "object" && !Array.isArray(value)
}

function entryId(entry) {
  if (typeof entry === "string") return entry.trim()
  if (isPlainObject(entry) && entry.id !== undefined && entry.id !== null)
    return String(entry.id).trim()
  return ""
}

function entrySettings(entry) {
  if (!isPlainObject(entry)) return {}
  var copy = {}
  for (var key in entry) {
    if (Object.prototype.hasOwnProperty.call(entry, key)) copy[key] = entry[key]
  }
  return copy
}

function cloneEntry(entry) {
  if (typeof entry === "string") return entry
  if (!isPlainObject(entry)) return entry
  return JSON.parse(JSON.stringify(entry))
}

function normalizedLayout(rawLayout) {
  var src = isPlainObject(rawLayout) ? rawLayout : {}
  var out = {}
  for (var i = 0; i < SECTIONS.length; i++) {
    var sec = SECTIONS[i]
    var list = Array.isArray(src[sec]) ? src[sec] : []
    var clean = []
    for (var j = 0; j < list.length; j++) {
      if (entryId(list[j])) clean.push(cloneEntry(list[j]))
    }
    out[sec] = clean
  }
  return out
}

function hasId(list, id) {
  for (var i = 0; i < list.length; i++) {
    if (list[i].id === id) return true
  }
  return false
}

// Resolve the 4 visible wings around the centered Island widget from bar.layout
// plus optional quick-enable shortcuts (panelWorkspaces, panelTray, etc.).
// Widgets sitting beside Island inside `center` attach to the inner edges of
// `centerBegin` / `centerEnd` so Island stays centered while nothing is dropped.
function resolveZones(rawLayout, islandId, opts) {
  var o = isPlainObject(opts) ? opts : {}
  var hostWidgets = o.hostBarWidgets === true
  var panelShape = String(o.panelShape || "pill")
  var layout = normalizedLayout(rawLayout)
  var zones = { left: [], centerBegin: [], centerEnd: [], right: [], tray: [] }
  var seen = {}
  seen[islandId] = true

  function pushUnique(targetZone, entry, sourceSection) {
    var id = entryId(entry)
    if (!id || seen[id]) return
    seen[id] = true
    zones[targetZone].push({ id: id, settings: entrySettings(entry), section: sourceSection })
  }

  if (hostWidgets) {
    for (var i = 0; i < layout.left.length; i++) pushUnique("left", layout.left[i], "left")
    for (var j = 0; j < layout.centerBegin.length; j++) pushUnique("centerBegin", layout.centerBegin[j], "centerBegin")

    // Split any sibling widgets in `center` around the Island anchor.
    var islandIndex = -1
    for (var c = 0; c < layout.center.length; c++) {
      if (entryId(layout.center[c]) === islandId) { islandIndex = c; break }
    }
    var afterCenter = []
    for (var k = 0; k < layout.center.length; k++) {
      var cid = entryId(layout.center[k])
      if (!cid || cid === islandId) continue
      if (islandIndex >= 0 && k < islandIndex) pushUnique("centerBegin", layout.center[k], "center")
      else afterCenter.push(layout.center[k])
    }
    for (var m = 0; m < afterCenter.length; m++) pushUnique("centerEnd", afterCenter[m], "center")
    for (var n = 0; n < layout.centerEnd.length; n++) pushUnique("centerEnd", layout.centerEnd[n], "centerEnd")
    for (var r = 0; r < layout.right.length; r++) pushUnique("right", layout.right[r], "right")
    for (var t = 0; t < layout.tray.length; t++) {
      var tid = entryId(layout.tray[t])
      if (!tid || seen[tid]) continue
      zones.tray.push({ id: tid, settings: entrySettings(layout.tray[t]), section: "tray" })
    }
  }

  if (o.panelWorkspaces === true && !seen["omarchy.workspaces"]) {
    seen["omarchy.workspaces"] = true
    zones.left.unshift({ id: "omarchy.workspaces", settings: {}, section: "left" })
  }
  if (o.panelActiveWindow === true && panelShape === "bar" && !seen["omarchy.active-window"]) {
    seen["omarchy.active-window"] = true
    zones.left.push({ id: "omarchy.active-window", settings: {}, section: "left" })
  }
  if (o.panelCamera === true && !seen["omarchy.camera"]) {
    seen["omarchy.camera"] = true
    zones.right.unshift({ id: "omarchy.camera", settings: {}, section: "right" })
  }
  if (o.panelTray === true && !seen["omarchy.tray"]) {
    seen["omarchy.tray"] = true
    zones.right.push({ id: "omarchy.tray", settings: {}, section: "right" })
  }

  // If omarchy.tray is not mounted on the bar, surface tray entries in `right`
  // so configured widgets remain accessible instead of vanishing silently.
  if (hostWidgets && !seen["omarchy.tray"] && zones.tray.length > 0) {
    for (var u = 0; u < zones.tray.length; u++) {
      var trayItem = zones.tray[u]
      if (!seen[trayItem.id]) {
        seen[trayItem.id] = true
        zones.right.push(trayItem)
      }
    }
  }

  return zones
}

// Extract dockable widgets grouped by zone for the Settings layout editor.
// Excludes `islandId` so users never accidentally delete Island itself.
function editorZones(rawLayout, islandId) {
  var layout = normalizedLayout(rawLayout)
  var out = { left: [], centerBegin: [], centerEnd: [], right: [], tray: [] }
  var seen = {}
  seen[islandId] = true

  function add(zone, entry, sourceSection) {
    var id = entryId(entry)
    if (!id || seen[id]) return
    seen[id] = true
    out[zone].push({ id: id, section: sourceSection, settings: entrySettings(entry) })
  }

  for (var i = 0; i < layout.left.length; i++) add("left", layout.left[i], "left")
  for (var j = 0; j < layout.centerBegin.length; j++) add("centerBegin", layout.centerBegin[j], "centerBegin")
  var islandIndex = -1
  for (var c = 0; c < layout.center.length; c++) {
    if (entryId(layout.center[c]) === islandId) { islandIndex = c; break }
  }
  for (var k = 0; k < layout.center.length; k++) {
    var cid = entryId(layout.center[k])
    if (!cid || cid === islandId) continue
    add(islandIndex >= 0 && k < islandIndex ? "centerBegin" : "centerEnd", layout.center[k], "center")
  }
  for (var n = 0; n < layout.centerEnd.length; n++) add("centerEnd", layout.centerEnd[n], "centerEnd")
  for (var r = 0; r < layout.right.length; r++) add("right", layout.right[r], "right")
  for (var t = 0; t < layout.tray.length; t++) add("tray", layout.tray[t], "tray")
  return out
}

function findEntry(layout, id) {
  for (var s = 0; s < SECTIONS.length; s++) {
    var sec = SECTIONS[s]
    var list = layout[sec] || []
    for (var i = 0; i < list.length; i++) {
      if (entryId(list[i]) === id) return { section: sec, index: i, entry: list[i] }
    }
  }
  return null
}

// Move an existing widget (preserving all its custom settings) to `targetZone`
// at optional `targetIndex`, or insert it if absent. Never moves `islandId`.
function moveWidget(rawLayout, id, targetZone, targetIndex, islandId) {
  var layout = normalizedLayout(rawLayout)
  if (!id || id === islandId) return layout
  if (DOCK_ZONES.indexOf(targetZone) === -1) return layout
  var existing = findEntry(layout, id)
  var payload = existing ? cloneEntry(existing.entry) : { id: id }
  if (existing) layout[existing.section].splice(existing.index, 1)
  var dest = layout[targetZone]
  var idx = typeof targetIndex === "number" && isFinite(targetIndex)
    ? Math.max(0, Math.min(dest.length, Math.floor(targetIndex)))
    : dest.length
  dest.splice(idx, 0, payload)
  return layout
}

// Shift a widget by `delta` (-1 or +1) within its current zone.
function reorderWidget(rawLayout, id, delta, islandId) {
  var layout = normalizedLayout(rawLayout)
  if (!id || id === islandId || !delta) return layout
  var existing = findEntry(layout, id)
  if (!existing) return layout
  var list = layout[existing.section]
  var nextIndex = existing.index + (delta < 0 ? -1 : 1)
  if (nextIndex < 0 || nextIndex >= list.length) return layout
  var item = list.splice(existing.index, 1)[0]
  list.splice(nextIndex, 0, item)
  return layout
}

function removeWidget(rawLayout, id, islandId) {
  var layout = normalizedLayout(rawLayout)
  if (!id || id === islandId) return layout
  var existing = findEntry(layout, id)
  if (!existing) return layout
  layout[existing.section].splice(existing.index, 1)
  return layout
}

// Pretty fallback label when registry metadata has no human name.
function displayName(id, metadata) {
  if (metadata && typeof metadata.name === "string" && metadata.name.trim() !== "")
    return metadata.name.trim()
  var raw = String(id || "")
  var dot = raw.lastIndexOf(".")
  var shortName = dot >= 0 ? raw.slice(dot + 1) : raw
  return shortName.replace(/[-_]+/g, " ").replace(/\b\w/g, function(ch) { return ch.toUpperCase() })
}

// Resolve pointer position along the bar axis to { zone, index } across the
// 4 visible dock zones: left | centerBegin | centerEnd | right.
// `slotsByZone` maps zone name -> array of { id, start, end } along the axis.
function resolveBarDrop(axisPos, barLength, pillStart, pillEnd, slotsByZone, draggedId) {
  var pos = Number(axisPos)
  var len = Math.max(1, Number(barLength) || 1)
  var pStart = Math.max(0, Math.min(len, Number(pillStart) || 0))
  var pEnd = Math.max(pStart, Math.min(len, Number(pillEnd) || len))
  var pillMid = (pStart + pEnd) / 2
  var leftSplit = pStart / 2
  var rightSplit = pEnd + (len - pEnd) / 2

  var zone = "right"
  if (pos < leftSplit) zone = "left"
  else if (pos < pillMid) zone = "centerBegin"
  else if (pos < rightSplit) zone = "centerEnd"
  else zone = "right"

  var rawSlots = slotsByZone && Array.isArray(slotsByZone[zone]) ? slotsByZone[zone] : []
  var index = 0
  for (var i = 0; i < rawSlots.length; i++) {
    var slot = rawSlots[i]
    if (!slot || slot.id === draggedId) continue
    var mid = (Number(slot.start) + Number(slot.end)) / 2
    if (pos > mid) index++
  }
  return { zone: zone, index: index }
}

// Resolve pointer Y inside PanelLayoutEditor to { zone, index } across zone cards.
// `zoneRects` is [{ zone, top, bottom, rows: [{ id, top, bottom }] }].
function resolveEditorDrop(y, zoneRects, draggedId) {
  var list = Array.isArray(zoneRects) ? zoneRects : []
  if (list.length === 0) return null
  var pos = Number(y)
  var best = list[0]
  var bestDist = Infinity
  for (var i = 0; i < list.length; i++) {
    var z = list[i]
    var dist = pos < z.top ? (z.top - pos) : pos > z.bottom ? (pos - z.bottom) : 0
    if (dist < bestDist) {
      bestDist = dist
      best = z
    }
  }
  var rows = Array.isArray(best.rows) ? best.rows : []
  var index = 0
  for (var j = 0; j < rows.length; j++) {
    var row = rows[j]
    if (!row || row.id === draggedId) continue
    var mid = (Number(row.top) + Number(row.bottom)) / 2
    if (pos > mid) index++
  }
  return { zone: best.zone, index: index }
}

if (typeof module !== "undefined") {
  module.exports = {
    SECTIONS: SECTIONS,
    DOCK_ZONES: DOCK_ZONES,
    VISIBLE_ZONES: VISIBLE_ZONES,
    entryId: entryId,
    entrySettings: entrySettings,
    normalizedLayout: normalizedLayout,
    resolveZones: resolveZones,
    editorZones: editorZones,
    moveWidget: moveWidget,
    reorderWidget: reorderWidget,
    removeWidget: removeWidget,
    displayName: displayName,
    resolveBarDrop: resolveBarDrop,
    resolveEditorDrop: resolveEditorDrop
  }
}
