import QtQuick
import qs.Ui as Ui
import qs.Commons

Ui.TextField {
  id: root
  property bool invalid: false
  property real fontSize: Design.type.body
  foreground: Design.text
  accent: Design.accent
  font.family: Design.fontFamily
  font.pixelSize: fontSize
  font.letterSpacing: password && !revealed && text.length > 0 ? Math.round(fontSize * 0.25) : 0
  implicitHeight: Design.fieldHeight
  horizontalPadding: Design.gap.medium
  verticalPadding: Design.gap.small
  leftPadding: horizontalPadding+Design.gap.micro
  rightPadding: horizontalPadding+Design.gap.micro
  topPadding: verticalPadding+Design.gap.micro
  bottomPadding: verticalPadding+Design.gap.micro
  placeholderTextColor: Design.secondaryText
  selectionColor: Design.selection
  selectedTextColor: Design.selectedText
  background: Rectangle {
    color: Design.raised
    radius: Design.controlRadius
    border.color: root.activeFocus ? Design.focusRing : root.invalid ? Design.danger : Design.fieldBorder
    border.width: root.activeFocus ? 2 : 1
  }
  opacity: enabled ? 1 : Design.disabledOpacity
}
