function validApps(value) {
  try { value = JSON.parse(JSON.stringify(value)) } catch (e) { return false }
  return Array.isArray(value) && value.length <= 50 && value.every(function(item) {
    return typeof item === "string" && item.trim().length > 0 && item.length <= 64
  })
}
export default {
  id:"media",titleKey:"media.title",state:"MediaState.qml",order:{overview:-20,settings:0},
  defaults:{trackAlerts:true,musicVisualization:"visible",musicVisualizationStyle:"default",musicVisualizationBackground:"artwork",musicApps:[]},
  choices:{musicVisualization:["off","open","visible"],musicVisualizationStyle:["default","ripple","flow","embers","constellations","echo","bayer","printTones","asciiInk","engraving"],musicVisualizationBackground:["artwork","aurora","tide","plasma"]},
  validators:{musicApps:validApps},
  groups:[{id:"music",moduleId:"media",view:"modules/media/Settings.qml",rows:[{key:"trackAlerts"},{key:"musicVisualization",type:"choice"},{key:"musicVisualizationStyle",type:"choice"},{key:"musicVisualizationBackground",type:"choice"}]}],
  overviewSizes:["minimal", "compact", "large"],
  overview:"modules/media/Overview.qml"
};
