// Screen-local popup placement. Clamp the destination rectangle before
// animating it so the card's cross-axis center does not drift near edges.
var positions = ["top", "bottom", "left", "right"]
function vertical(position) { return position === "left" || position === "right" }
function parseOpacity(raw, fallback) {
  try {
    var value = JSON.parse(raw).float
    return typeof value === "number" && Number.isFinite(value) && value >= 0 && value <= 1 ? value : fallback
  } catch (error) {
    return fallback
  }
}
function available(position, sw, sh, thickness, margin) {
  return {width: Math.max(1, sw - 2 * margin - (vertical(position) ? thickness : 0)),
    height: Math.max(1, sh - 2 * margin - (vertical(position) ? 0 : thickness))}
}
function origin(position, sw, sh, thickness, margin, width, height, anchorX, anchorY) {
  var x = anchorX - width / 2, y = anchorY - height / 2
  if (position === "left") x = thickness + margin
  else if (position === "right") x = sw - thickness - margin - width
  else if (position === "bottom") y = sh - thickness - margin - height
  else y = thickness + margin
  return {x: Math.max(margin, Math.min(x, sw - width - margin)),
    y: Math.max(margin, Math.min(y, sh - height - margin))}
}
// Dynamic Island (126x37 pt, 11 pt top inset, full stadium radius) and
// MacBook Pro notch (~4.5:1 ratio, deep bottom corners + concave shoulders)
// proportions scaled to Omarchy's base bar thickness while honoring cornerRadius == 0.
function islandMetrics(shape, baseBarSize, isVertical, cornerRadius, basePadding, smallPadding) {
  var base = Math.max(16, Math.round(Number(baseBarSize) || 26))
  var pad = Math.max(0, Number(basePadding) || 10)
  var wingPad = Math.max(0, Number(smallPadding) || 6)
  var rounded = Number(cornerRadius) > 0
  if (shape === "pill") {
    var pillThickness = Math.max(base, Math.round(base * (isVertical ? 1.13 : 1.31)))
    var pillInset = Math.round(pillThickness * 0.29)
    var pillRadius = rounded ? pillThickness / 2 : 0
    return {
      thickness: pillThickness,
      edgeInset: pillInset,
      radius: pillRadius,
      shoulderRadius: 0,
      minCoreLength: Math.round(pillThickness * 2.3),
      minVerticalLength: Math.round(pillThickness * 3.0),
      endPadding: rounded ? Math.round(pillThickness * 0.56) : pad,
      wingPadding: rounded ? Math.round(pillThickness * 0.35) : wingPad,
      wingRadius: pillRadius
    }
  }
  if (shape === "notch") {
    var notchThickness = Math.max(base, Math.round(base * (isVertical ? 1.13 : 1.31)))
    var notchRadius = rounded ? Math.round(notchThickness * 0.44) : 0
    return {
      thickness: notchThickness,
      edgeInset: 0,
      radius: notchRadius,
      shoulderRadius: rounded ? Math.round(notchThickness * 0.29) : 0,
      minCoreLength: Math.round(notchThickness * 3.35),
      minVerticalLength: Math.round(notchThickness * 3.6),
      endPadding: rounded ? Math.round(notchThickness * 0.59) : pad,
      wingPadding: rounded ? Math.round(notchThickness * 0.32) : wingPad,
      wingRadius: rounded ? Math.round(notchThickness * 0.38) : 0
    }
  }
  return {
    thickness: base,
    edgeInset: 0,
    radius: 0,
    shoulderRadius: 0,
    minCoreLength: 0,
    minVerticalLength: 0,
    endPadding: pad,
    wingPadding: 0,
    wingRadius: 0
  }
}
if (typeof module !== "undefined") module.exports = {vertical: vertical, available: available, origin: origin, parseOpacity: parseOpacity, islandMetrics: islandMetrics}
