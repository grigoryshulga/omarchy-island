function validRefresh(value) {
  return typeof value === "number" && isFinite(value) && Math.floor(value) === value && value >= 0 && value <= 120
}
export default {
  indicator:"modules/weather/Indicator.qml",indicatorIcon:"󰖙",indicatorDefault:false,
  groups:[{id:"weather",rows:[
    {key:"weatherEnabled"},
    {key:"weatherTemperatureUnit",type:"choice",dependsOn:"weatherEnabled"},
    {key:"weatherUnit",type:"choice",dependsOn:"weatherEnabled"},
    {key:"weatherRefreshMinutes",type:"minutes",dependsOn:"weatherEnabled"}
  ]}],
  id:"weather",titleKey:"weather.open",state:"modules/weather/State.qml",page:"modules/weather/Page.qml",
  enabledSetting:"weatherEnabled",pageIndex:3,tabObjectName:"weatherOpen",
  defaults:{weatherEnabled:true,weatherTemperatureUnit:"",weatherUnit:"",weatherRefreshMinutes:0},
  choices:{weatherTemperatureUnit:["","celsius","fahrenheit","kelvin"],weatherUnit:["","metric","imperial"]},
  validators:{weatherRefreshMinutes:validRefresh},
  tab:"modules/weather/Tab.qml"
};
