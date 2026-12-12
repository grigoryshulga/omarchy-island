import QtQuick
import QtQuick.Shapes

// Unified notch silhouette attached flush to a screen edge, with outward
// rounded corners and concave shoulders flowing into the monitor bezel.
Item {
  id: root
  property string edge: "top"
  property real radius: 0
  property real shoulderRadius: 0
  property color fillColor: "black"
  property color borderColor: "transparent"
  property real borderWidth: 0

  readonly property bool vertical: edge === "left" || edge === "right"
  readonly property real safeRadius: Math.max(0, Math.min(radius, width / 2, height / 2))
  readonly property real safeShoulder: safeRadius > 0
    ? Math.max(0, Math.min(shoulderRadius, (vertical ? width : height) - safeRadius))
    : 0

  function buildOpenPath(w, h, r, s, side) {
    if (w <= 0 || h <= 0) return ""
    var f = function(v) { return Number(v).toFixed(3) }
    var seg = []
    if (side === "bottom") {
      seg.push("M 0," + f(h))
      if (s > 0) seg.push("A " + f(s) + "," + f(s) + " 0 0 0 " + f(s) + "," + f(h - s))
      seg.push("L " + f(s) + "," + f(r))
      if (r > 0) seg.push("A " + f(r) + "," + f(r) + " 0 0 1 " + f(s + r) + ",0")
      seg.push("L " + f(s + w - r) + ",0")
      if (r > 0) seg.push("A " + f(r) + "," + f(r) + " 0 0 1 " + f(s + w) + "," + f(r))
      seg.push("L " + f(s + w) + "," + f(h - s))
      if (s > 0) seg.push("A " + f(s) + "," + f(s) + " 0 0 0 " + f(w + 2 * s) + "," + f(h))
    } else if (side === "left") {
      seg.push("M 0,0")
      if (s > 0) seg.push("A " + f(s) + "," + f(s) + " 0 0 0 " + f(s) + "," + f(s))
      seg.push("L " + f(w - r) + "," + f(s))
      if (r > 0) seg.push("A " + f(r) + "," + f(r) + " 0 0 1 " + f(w) + "," + f(s + r))
      seg.push("L " + f(w) + "," + f(s + h - r))
      if (r > 0) seg.push("A " + f(r) + "," + f(r) + " 0 0 1 " + f(w - r) + "," + f(s + h))
      seg.push("L " + f(s) + "," + f(s + h))
      if (s > 0) seg.push("A " + f(s) + "," + f(s) + " 0 0 0 0," + f(h + 2 * s))
    } else if (side === "right") {
      seg.push("M " + f(w) + ",0")
      if (s > 0) seg.push("A " + f(s) + "," + f(s) + " 0 0 1 " + f(w - s) + "," + f(s))
      seg.push("L " + f(r) + "," + f(s))
      if (r > 0) seg.push("A " + f(r) + "," + f(r) + " 0 0 0 0," + f(s + r))
      seg.push("L 0," + f(s + h - r))
      if (r > 0) seg.push("A " + f(r) + "," + f(r) + " 0 0 0 " + f(r) + "," + f(s + h))
      seg.push("L " + f(w - s) + "," + f(s + h))
      if (s > 0) seg.push("A " + f(s) + "," + f(s) + " 0 0 1 " + f(w) + "," + f(h + 2 * s))
    } else {
      seg.push("M 0,0")
      if (s > 0) seg.push("A " + f(s) + "," + f(s) + " 0 0 1 " + f(s) + "," + f(s))
      seg.push("L " + f(s) + "," + f(h - r))
      if (r > 0) seg.push("A " + f(r) + "," + f(r) + " 0 0 0 " + f(s + r) + "," + f(h))
      seg.push("L " + f(s + w - r) + "," + f(h))
      if (r > 0) seg.push("A " + f(r) + "," + f(r) + " 0 0 0 " + f(s + w) + "," + f(h - r))
      seg.push("L " + f(s + w) + "," + f(s))
      if (s > 0) seg.push("A " + f(s) + "," + f(s) + " 0 0 1 " + f(w + 2 * s) + ",0")
    }
    return seg.join(" ")
  }

  readonly property string openPath: buildOpenPath(width, height, safeRadius, safeShoulder, edge)

  Shape {
    id: shape
    x: root.vertical ? 0 : -root.safeShoulder
    y: root.vertical ? -root.safeShoulder : 0
    width: root.vertical ? root.width : root.width + 2 * root.safeShoulder
    height: root.vertical ? root.height + 2 * root.safeShoulder : root.height
    preferredRendererType: Shape.CurveRenderer

    ShapePath {
      strokeWidth: 0
      strokeColor: "transparent"
      fillColor: root.fillColor
      PathSvg { path: root.openPath ? root.openPath + " Z" : "" }
    }

    ShapePath {
      strokeWidth: root.borderWidth > 0 && root.borderColor.a > 0 ? root.borderWidth : 0
      strokeColor: root.borderColor
      fillColor: "transparent"
      joinStyle: ShapePath.RoundJoin
      capStyle: ShapePath.FlatCap
      PathSvg { path: root.borderWidth > 0 && root.borderColor.a > 0 ? root.openPath : "" }
    }
  }
}
