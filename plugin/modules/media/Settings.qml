import QtQuick
import QtQuick.Layouts
import qs.Commons
import "../.." as Island

Island.ModuleView {
  id: root
  available: true
  implicitHeight: content.implicitHeight

  readonly property var currentApps: {
    var list = Island.Preferences.get("musicApps")
    return Array.isArray(list) ? list : []
  }
  readonly property string currentText: currentApps.join(", ")

  function commitApps() {
    var parts = appsField.text.split(",").map(function(item) { return item.trim() }).filter(function(item) { return item.length > 0 && item.length <= 64 }).slice(0, 50)
    appsField.text = parts.join(", ")
    root.settingRequested("musicApps", parts)
  }
  onCurrentTextChanged: if (!appsField.activeFocus) appsField.text = currentText

  ColumnLayout {
    id: content
    width: parent.width
    spacing: Island.Design.gap.tight

    Island.PlainText {
      Layout.fillWidth: true
      text: root.presentation.strings.t("settings.musicApps")
      typeRole: "body"
      wrapMode: Text.Wrap
    }
    Island.PlainText {
      Layout.fillWidth: true
      text: root.presentation.strings.t("settings.musicAppsHint")
      typeRole: "caption"
      color: Island.Design.secondaryText
      wrapMode: Text.Wrap
    }
    RowLayout {
      Layout.fillWidth: true
      spacing: Island.Design.gap.small
      Island.DesignTextField {
        id: appsField
        objectName: "setting-musicApps"
        Layout.fillWidth: true
        text: root.currentText
        placeholderText: root.presentation.strings.t("settings.musicAppsPlaceholder")
        Accessible.name: root.presentation.strings.t("settings.musicApps")
        onActiveFocusChanged: if (activeFocus && root.presentation && root.presentation.revealFocus) root.presentation.revealFocus(this)
        onAccepted: root.commitApps()
      }
      Island.FeedbackButton {
        objectName: "setting-musicAppsApply"
        text: root.presentation.strings.t("controls.save")
        Layout.preferredHeight: appsField.implicitHeight
        focusable: true
        enabled: appsField.text.trim() !== root.currentText
        feedback: root.presentation.feedback
        onActiveFocusChanged: if (activeFocus && root.presentation && root.presentation.revealFocus) root.presentation.revealFocus(this)
        onClicked: root.commitApps()
      }
    }
  }
}
