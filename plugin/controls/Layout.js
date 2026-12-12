// Controls owns favorites, tile order, grid spans and free-grid positions; Island settings live in customization.
var COLUMNS = 4
var MAX_ROW = 64
var mainDefaults = ["audio", "bluetooth", "network", "tailscale", "monitors"]
var favoriteDefaults = ["audio", "bluetooth", "network", "dnd", "nightLight"]
var quickDefaults = ["microphone", "dnd", "nightLight", "stayAwake", "recording", "remote"]
var actionDefaults = [
  "clipboard", "emojis", "screenshot", "ocr", "colorPicker",
  "themes", "wallpapers", "speedtest", "diskSpeedtest", "wifiQr", "omarchyMenu"
]
function isBuiltInAction(key) { return actionDefaults.indexOf(key) >= 0 }
function favoriteLimit(size) {return size==="large" ? 10 : size==="minimal" ? 3 : 5}
function favoriteTiles(data,size) {
  var columns=size==="minimal" ? 3 : 5
  var limit=favoriteLimit(size)
  return {columns:columns,keys:normalize(data).favorites.slice(0,limit)}
}
function safeKey(key) {
  return typeof key === "string" && (mainDefaults.concat(quickDefaults).indexOf(key) >= 0
    || isBuiltInAction(key)
    || /^plugin:[A-Za-z0-9][A-Za-z0-9._-]{0,159}$/.test(key))
}
function sectionKey(key) { return typeof key === "string" && /^section:[0-9]{1,6}$/.test(key) }
function normalizePositions(positions, validOrder) {
  var result = {}
  if (!positions || typeof positions !== "object") return result
  Object.keys(positions).slice(0, 256).forEach(function(key) {
    if (!safeKey(key) && !(sectionKey(key) && validOrder.indexOf(key) >= 0)) return
    var value = positions[key]
    if (!value || typeof value !== "object") return
    if (typeof value.column !== "number" || !isFinite(value.column) || typeof value.row !== "number" || !isFinite(value.row)) return
    result[key] = {
      column: sectionKey(key) ? 0 : Math.max(0, Math.min(COLUMNS - 1, Math.round(value.column))),
      row: Math.max(0, Math.min(MAX_ROW, Math.round(value.row)))
    }
  })
  return result
}
function normalize(data) {
  data = data || {}
  function ordered(rows, defaults, external) {
    var result = []
    if (Array.isArray(rows)) rows.slice(0, 256).forEach(function(key) {
      if ((safeKey(key) || external && sectionKey(key)) && (sectionKey(key) || defaults.indexOf(key) >= 0 || external && (key.indexOf("plugin:") === 0 || isBuiltInAction(key))) && result.indexOf(key) < 0) result.push(key)
    })
    defaults.forEach(function(key) {if (result.indexOf(key) < 0) result.push(key)})
    return result
  }
  var favorites = Array.isArray(data.favorites) ? data.favorites.filter(function(key,index,rows){return safeKey(key) && rows.indexOf(key)===index}).slice(0,32) : favoriteDefaults.slice()
  var main = ordered(data.main, mainDefaults, true).filter(function(key){return !sectionKey(key)})
  var quick = ordered(data.quick, quickDefaults, false)
  var order = ordered(data.order || ordered(data.main,mainDefaults,true).concat(quick), mainDefaults.concat(quickDefaults), true)
  return {
    favorites: favorites,
    main: main,
    quick: quick,
    order: order,
    sizes: normalizeSizes(data.sizes),
    positions: normalizePositions(data.positions, order),
    labels: normalizeLabels(data.labels),
    sections: normalizeSections(data.sections),
    hidden: Array.isArray(data.hidden) ? data.hidden.filter(function(key,index,rows) {return safeKey(key) && rows.indexOf(key)===index}).slice(0, 256) : []
  }
}
function fitsAt(occupied, col, row, w, h) {
  if (col < 0 || row < 0 || col + w > COLUMNS) return false
  for (var y = 0; y < h; y++) for (var x = 0; x < w; x++) if (occupied[(row + y) * COLUMNS + col + x]) return false
  return true
}
function markOccupied(occupied, col, row, w, h) {
  for (var y = 0; y < h; y++) for (var x = 0; x < w; x++) occupied[(row + y) * COLUMNS + col + x] = true
}
function overlaps(aCol, aRow, aW, aH, bCol, bRow, bW, bH) {
  return aCol < bCol + bW && aCol + aW > bCol && aRow < bRow + bH && aRow + aH > bRow
}
function findNearestFree(occupied, w, h, prefCol, prefRow, isSection) {
  var maxCol = isSection ? 0 : COLUMNS - w
  var occupiedRows = occupied.length ? Math.ceil(occupied.length / COLUMNS) : 0
  var limitRow = Math.min(MAX_ROW, Math.max(prefRow + 16, occupiedRows + 4))
  var best = null, bestScore = Infinity
  for (var row = 0; row <= limitRow; row++) {
    for (var col = 0; col <= maxCol; col++) {
      if (!fitsAt(occupied, col, row, w, h)) continue
      var score = Math.abs(row - prefRow) * 10 + Math.abs(col - prefCol)
      if (score < bestScore) { bestScore = score; best = { column: col, row: row } }
    }
  }
  if (best) return best
  var at = 0
  while (!fitsAt(occupied, at % COLUMNS, Math.floor(at / COLUMNS), w, h)) at++
  return { column: at % COLUMNS, row: Math.floor(at / COLUMNS) }
}
function syncOrderFromPlacements(next, placed) {
  var visibleOrder = placed.map(function(p) { return p.key })
  var hiddenOrder = next.order.filter(function(k) { return visibleOrder.indexOf(k) < 0 })
  next.order = visibleOrder.concat(hiddenOrder)
  next.main = next.order.filter(function(value) { return mainDefaults.indexOf(value) >= 0 || isBuiltInAction(value) || value.indexOf("plugin:") === 0 })
  next.quick = next.order.filter(function(value) { return quickDefaults.indexOf(value) >= 0 })
}
function move(data, group, key, target) {
  var next = normalize(data)
  if (["main", "quick", "favorites", "order"].indexOf(group)<0) return next
  var rows = next[group]
  if (!rows || rows.indexOf(key) < 0 || rows.indexOf(target) < 0) return next
  if (group === "order" && Object.keys(next.positions).length > 0) {
    var placed = tiles(next)
    var targetItem = placed.filter(function(p) { return p.key === target })[0]
    if (targetItem) return place(next, key, targetItem.column, targetItem.row)
  }
  var index = rows.indexOf(target)
  rows.splice(rows.indexOf(key), 1)
  rows.splice(index, 0, key)
  if(group==="main" || group==="quick") {
    var at=next.order.indexOf(target)
    next.order.splice(next.order.indexOf(key),1)
    next.order.splice(at,0,key)
  } else if(group==="order") {
    next.main=next.order.filter(function(value){return mainDefaults.indexOf(value)>=0 || isBuiltInAction(value) || value.indexOf("plugin:")===0})
    next.quick=next.order.filter(function(value){return quickDefaults.indexOf(value)>=0})
  }
  return next
}
function toggle(data, key) {
  var next = normalize(data)
  if (!safeKey(key)) return next
  var index = next.hidden.indexOf(key)
  if (index >= 0) next.hidden.splice(index, 1)
  else next.hidden.push(key)
  return next
}

function favorite(data,key) {
  var next=normalize(data), index=next.favorites.indexOf(key)
  if(!safeKey(key)) return next
  if(index>=0) next.favorites.splice(index,1)
  else if(next.favorites.length<32) next.favorites.push(key)
  return next
}

// Persist only bounded spans; old layouts retain their panel order and half-width tiles.
function normalizeSizes(sizes) {
  var result = {}
  if (!sizes || typeof sizes !== "object") return result
  Object.keys(sizes).slice(0,256).forEach(function(key) {
    if (!safeKey(key)) return
    var value = sizes[key] || {}
    result[key] = {width:span(value.width,COLUMNS,2), height:span(value.height,4,1)}
  })
  return result
}
function span(value, max, fallback) {
  return typeof value === "number" && isFinite(value) ? Math.max(1,Math.min(max,Math.round(value))) : fallback
}
function resize(data,key,width,height) {
  var next=normalize(data)
  if(!safeKey(key)) return next
  var newW = span(width,COLUMNS,2), newH = span(height,4,1)
  if (Object.keys(next.positions).length === 0) {
    next.sizes[key] = {width:newW, height:newH}
    return next
  }
  var placed = tiles(next)
  placed.forEach(function(p) { next.positions[p.key] = { column: p.column, row: p.row } })
  next.sizes[key] = {width:newW, height:newH}
  var current = placed.filter(function(p) { return p.key === key })[0]
  if (!current) return next
  var targetCol = Math.max(0, Math.min(COLUMNS - newW, current.column))
  var targetRow = current.row
  next.positions[key] = { column: targetCol, row: targetRow }
  var others = placed.filter(function(p) { return p.key !== key })
  var conflicting = [], occupied = []
  markOccupied(occupied, targetCol, targetRow, newW, newH)
  others.forEach(function(p) {
    if (overlaps(targetCol, targetRow, newW, newH, p.column, p.row, p.width, p.height)) conflicting.push(p)
    else markOccupied(occupied, p.column, p.row, p.width, p.height)
  })
  conflicting.forEach(function(p) {
    var slot = findNearestFree(occupied, p.width, p.height, p.column, p.row, !!p.section)
    markOccupied(occupied, slot.column, slot.row, p.width, p.height)
    next.positions[p.key] = { column: slot.column, row: slot.row }
  })
  syncOrderFromPlacements(next, tiles(next))
  return next
}
function place(data, key, column, row) {
  var next = normalize(data)
  if (!(safeKey(key) || sectionKey(key)) || next.order.indexOf(key) < 0 || next.hidden.indexOf(key) >= 0) return next
  var placed = tiles(next)
  placed.forEach(function(p) { next.positions[p.key] = { column: p.column, row: p.row } })
  var current = placed.filter(function(p) { return p.key === key })[0]
  if (!current) return next
  var isSec = !!current.section
  var w = current.width, h = current.height
  var targetCol = isSec ? 0 : Math.max(0, Math.min(COLUMNS - w, Math.round(column)))
  var targetRow = Math.max(0, Math.min(MAX_ROW, Math.round(row)))
  if (targetCol === current.column && targetRow === current.row) return next
  var others = placed.filter(function(p) { return p.key !== key })
  var conflicting = [], occupied = []
  markOccupied(occupied, targetCol, targetRow, w, h)
  others.forEach(function(p) {
    if (overlaps(targetCol, targetRow, w, h, p.column, p.row, p.width, p.height)) conflicting.push(p)
    else markOccupied(occupied, p.column, p.row, p.width, p.height)
  })
  next.positions[key] = { column: targetCol, row: targetRow }
  if (conflicting.length === 1) {
    var other = conflicting[0]
    var swapCol = other.section ? 0 : Math.max(0, Math.min(COLUMNS - other.width, current.column))
    var swapRow = current.row
    if (fitsAt(occupied, swapCol, swapRow, other.width, other.height)) {
      markOccupied(occupied, swapCol, swapRow, other.width, other.height)
      next.positions[other.key] = { column: swapCol, row: swapRow }
      conflicting = []
    }
  }
  conflicting.forEach(function(p) {
    var slot = findNearestFree(occupied, p.width, p.height, p.column, p.row, !!p.section)
    markOccupied(occupied, slot.column, slot.row, p.width, p.height)
    next.positions[p.key] = { column: slot.column, row: slot.row }
  })
  syncOrderFromPlacements(next, tiles(next))
  return next
}
function tiles(data) {
  var next = normalize(data), occupied = [], result = []
  var visible = next.order.filter(function(key) { return next.hidden.indexOf(key) < 0 })
  var hasExplicit = visible.some(function(key) { return !!next.positions[key] })
  if (!hasExplicit) {
    // Legacy sequential packing keeps existing layouts identical without saved coordinates.
    var cursor = 0
    visible.forEach(function(key) {
      if (sectionKey(key)) {
        var bottom = occupied.length ? Math.ceil(occupied.length / COLUMNS) : 0
        var sec = next.sections[key] || { title: "", gap: 0 }
        result.push({ key: key, column: 0, row: bottom + sec.gap, width: COLUMNS, height: 1, section: true })
        cursor = (bottom + sec.gap + 1) * COLUMNS
        for (var cell = 0; cell < cursor; cell++) occupied[cell] = true
        return
      }
      var size = next.sizes[key] || { width: 2, height: 1 }, at = cursor
      while (!fitsAt(occupied, at % COLUMNS, Math.floor(at / COLUMNS), size.width, size.height)) at++
      var col = at % COLUMNS, row = Math.floor(at / COLUMNS)
      markOccupied(occupied, col, row, size.width, size.height)
      result.push({ key: key, column: col, row: row, width: size.width, height: size.height })
      cursor = at + size.width
    })
    return result
  }
  visible.forEach(function(key) {
    if (!next.positions[key]) return
    var isSec = sectionKey(key)
    var size = isSec ? { width: COLUMNS, height: 1 } : (next.sizes[key] || { width: 2, height: 1 })
    var pos = next.positions[key]
    var col = isSec ? 0 : Math.max(0, Math.min(COLUMNS - size.width, pos.column))
    var row = Math.max(0, Math.min(MAX_ROW, pos.row))
    if (!fitsAt(occupied, col, row, size.width, size.height)) {
      var slot = findNearestFree(occupied, size.width, size.height, col, row, isSec)
      col = slot.column; row = slot.row
    }
    markOccupied(occupied, col, row, size.width, size.height)
    var item = { key: key, column: col, row: row, width: size.width, height: size.height }
    if (isSec) item.section = true
    result.push(item)
  })
  visible.forEach(function(key) {
    if (next.positions[key]) return
    var isSec = sectionKey(key)
    var size = isSec ? { width: COLUMNS, height: 1 } : (next.sizes[key] || { width: 2, height: 1 })
    if (isSec) {
      var bottom = occupied.length ? Math.ceil(occupied.length / COLUMNS) : 0
      var secGap = (next.sections[key] || {}).gap || 0
      var slot = findNearestFree(occupied, COLUMNS, 1, 0, bottom + secGap, true)
      markOccupied(occupied, slot.column, slot.row, COLUMNS, 1)
      result.push({ key: key, column: slot.column, row: slot.row, width: COLUMNS, height: 1, section: true })
      return
    }
    var at = 0
    while (!fitsAt(occupied, at % COLUMNS, Math.floor(at / COLUMNS), size.width, size.height)) at++
    var col = at % COLUMNS, row = Math.floor(at / COLUMNS)
    markOccupied(occupied, col, row, size.width, size.height)
    result.push({ key: key, column: col, row: row, width: size.width, height: size.height })
  })
  result.sort(function(a, b) { return a.row - b.row || a.column - b.column })
  return result
}

function cleanText(value,limit) {
  return typeof value === "string" ? value.replace(/[\x00-\x1f\x7f]/g, "").trim().slice(0,limit) : ""
}
function normalizeLabels(labels) {
  var result={}
  if(labels && typeof labels === "object") Object.keys(labels).slice(0,256).forEach(function(key){
    if(safeKey(key)) result[key]={title:cleanText((labels[key] || {}).title,80),icon:cleanText((labels[key] || {}).icon,16)}
  })
  return result
}
function normalizeSections(sections) {
  var result={}
  if(sections && typeof sections === "object") Object.keys(sections).slice(0,64).forEach(function(key){
    if(sectionKey(key)) result[key]={title:cleanText((sections[key] || {}).title,80),gap:span((sections[key] || {}).gap+1,5,1)-1}
  })
  return result
}
function label(data,key,title,icon) {
  var next=normalize(data)
  if(safeKey(key)) next.labels[key]={title:cleanText(title,80),icon:cleanText(icon,16)}
  return next
}
function addSection(data,before,title) {
  var next=normalize(data),id=1
  if(next.order.filter(sectionKey).length>=64) return next
  while(next.order.indexOf("section:"+id)>=0) id++
  var key="section:"+id
  if (Object.keys(next.positions).length > 0) {
    var placed = tiles(next)
    var beforeItem = placed.filter(function(p) { return p.key === before })[0]
    var bottom = placed.reduce(function(m, p) { return Math.max(m, p.row + p.height) }, 0)
    var targetRow = beforeItem ? beforeItem.row : bottom
    placed.forEach(function(p) {
      next.positions[p.key] = { column: p.column, row: p.row >= targetRow ? Math.min(MAX_ROW, p.row + 1) : p.row }
    })
    next.positions[key] = { column: 0, row: targetRow }
    next.order.push(key)
    next.sections[key] = { title: cleanText(title, 80), gap: 0 }
    syncOrderFromPlacements(next, tiles(next))
    return next
  }
  var index=next.order.indexOf(before)
  next.order.splice(index<0 ? next.order.length : index,0,key)
  next.sections[key]={title:cleanText(title,80),gap:0}
  return next
}
function section(data,key,title,gap) {
  var next=normalize(data)
  if(!sectionKey(key)) return next
  var oldGap = (next.sections[key] || {}).gap || 0
  var newGap = span(gap+1,5,1)-1
  next.sections[key]={title:cleanText(title,80),gap:newGap}
  if (next.positions[key] && newGap !== oldGap) {
    return place(next, key, 0, Math.max(0, next.positions[key].row + (newGap - oldGap)))
  }
  return next
}
function removeSection(data,key) {
  var next=normalize(data)
  if(sectionKey(key)) {next.order=next.order.filter(function(k){return k!==key});delete next.sections[key];delete next.positions[key]}
  return next
}
