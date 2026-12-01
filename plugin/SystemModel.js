// Glyphs and commands follow the stock Omarchy system menu.
var actions = [
  {id: "lock", icon: "", argv: ["omarchy-system-lock"]},
  {id: "screensaver", icon: "󱄄", argv: ["omarchy-launch-screensaver", "force"]},
  {id: "suspend", icon: "󰒲", argv: ["systemctl", "suspend"]},
  {id: "hibernate", icon: "󰤁", argv: ["systemctl", "hibernate"]},
  {id: "logout", icon: "󰍃", argv: ["omarchy-system", "logout"], confirm: true},
  {id: "reboot", icon: "󰜉", argv: ["omarchy-system", "reboot"], confirm: true},
  {id: "shutdown", icon: "󰐥", argv: ["omarchy-system", "shutdown"], confirm: true}
].map(function(action, index) {
  return Object.assign(action, {scene: index, shortcut: String(index + 1)})
})

function visibleActions(capabilities) {
  return actions.filter(function(action) {
    if (action.id === "suspend" || action.id === "hibernate")
      return capabilities[action.id] === true
    return true
  })
}

if (typeof module !== "undefined") module.exports = {visibleActions: visibleActions}
