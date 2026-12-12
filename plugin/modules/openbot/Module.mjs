export default {
  id: "openbot",
  title: "OpenBot",
  state: "OpenBotState.qml",
  settingsSection: "agents",
  order: {overview: 22, indicator: 12, settings: 12},
  indicatorIcon: "󰚩",
  overview: "modules/openbot/Overview.qml",
  indicator: "modules/openbot/Indicator.qml",
  defaults: {openbotEnabled: false, openbotShowUnread: true},
  groups: [{
    id: "openbot",
    moduleId: "openbot",
    view: "modules/openbot/Settings.qml",
    rows: [
      {key: "openbotEnabled"},
      {key: "openbotShowUnread", dependsOn: "openbotEnabled"}
    ]
  }]
};
