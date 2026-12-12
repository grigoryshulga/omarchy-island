export default {
  id: "timers", titleKey: "timers.title",
  state: "modules/timers/State.qml", detail: "modules/timers/Detail.qml",
  settingsSection: "modules", order: { settings: 40 },
  groups: [{ id: "timers", moduleId: "timers", view: "modules/timers/Settings.qml", rows: [] }]
};
