function filter(themes, query) {
  var terms = String(query).trim().toLowerCase().split(/[\s-]+/).filter(Boolean)
  return themes.filter(function(theme) {
    var name = theme.label.toLowerCase() + " " + theme.id.toLowerCase()
    return terms.every(function(term) { return name.indexOf(term) >= 0 })
  })
}

if (typeof module !== "undefined") module.exports = {filter: filter}
