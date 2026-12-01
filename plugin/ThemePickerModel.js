function filter(themes, query) {
  var terms = String(query).trim().toLowerCase().split(/[\s-]+/).filter(Boolean)
  return themes.filter(function(theme) {
    var name = theme.label.toLowerCase() + " " + (theme.searchName || theme.id).toLowerCase()
    return terms.every(function(term) { return name.indexOf(term) >= 0 })
  })
}

function insertedText(before, after) {
  var start = 0
  var previousEnd = before.length
  var currentEnd = after.length
  while (start < previousEnd && start < currentEnd && before[start] === after[start]) start++
  while (previousEnd > start && currentEnd > start && before[previousEnd - 1] === after[currentEnd - 1]) {
    previousEnd--
    currentEnd--
  }
  return after.slice(start, currentEnd)
}

function resemblesRepository(text) {
  return /^(?:[a-z][a-z0-9+.-]*:\/\/|git@)/i.test(text.trim())
}

if (typeof module !== "undefined") module.exports = {filter: filter, insertedText: insertedText}
