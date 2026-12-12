function validDuration(value) {
  return typeof value === "number" && isFinite(value) && Math.floor(value) === value && value >= 1000 && value <= 15000
}
export default {
  id:"notifications",titleKey:"notifications.active",state:"NotificationState.qml",order:{overview:40},
  defaults:{notificationStyle:"card",notificationDuration:5000},
  choices:{notificationStyle:["card","bar"]},
  validators:{notificationDuration:validDuration},
  settingsSection:"alerts",
  groups:[{id:"notifications",moduleId:"notifications",view:"modules/notifications/Settings.qml",
    rows:[{key:"notificationStyle",type:"choice",stockOnly:true},{key:"notificationDuration",type:"duration"}]}],
  overviewSizes:["minimal", "compact", "large"],
  overview:"modules/notifications/Overview.qml",usesHost:true
};
