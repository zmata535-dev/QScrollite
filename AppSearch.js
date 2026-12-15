.pragma library

function entryName(entry) {
  return String((entry && entry.name) || (entry && entry.id) || "")
}

function entrySubtext(entry) {
  return String((entry && entry.genericName) || "")
}

function entryId(entry) {
  var id = String((entry && entry.id) || "")
  return id && !id.endsWith(".desktop") ? id + ".desktop" : id
}

function keywordText(entry) {
  try {
    if (entry && entry.keywords && typeof entry.keywords.join === "function") return entry.keywords.join(" ")
  } catch (e) {}
  return ""
}

function entrySearchText(entry) {
  if (!entry) return ""
  return [entry.name, entry.genericName, entry.comment, keywordText(entry), entry.id].join(" ").toLowerCase()
}

function entryAcronym(entry) {
  var text = [entry && entry.name, entry && entry.genericName, keywordText(entry), entry && entry.id]
    .join(" ")
    .replace(/([a-z0-9])([A-Z])/g, "$1 $2")
    .toLowerCase()
  var matches = text.match(/(?:^|[^a-z0-9])[a-z0-9]/g)
  if (!matches) return ""
  var result = ""
  for (var i = 0; i < matches.length; i++) {
    var m = matches[i]
    result += m.charAt(m.length - 1)
  }
  return result
}

function indexMap(list) {
  var map = {}
  if (!list) return map
  for (var i = 0; i < list.length; i++) {
    var id = list[i]
    if (id && map[id] === undefined) map[id] = i
  }
  return map
}

function scoreEntry(entry, nameLower, qLower, terms) {
  if (!qLower) return 0
  var idLower = String((entry && entry.id) || "").toLowerCase()
  var haystack = null
  var acronym = null

  for (var i = 0; i < terms.length; i++) {
    var term = terms[i]
    if (!term) continue
    if (nameLower.indexOf(term) >= 0 || idLower.indexOf(term) >= 0) continue
    if (haystack === null) haystack = entrySearchText(entry)
    if (haystack.indexOf(term) >= 0) continue
    if (term.length <= 5) {
      if (acronym === null) acronym = entryAcronym(entry)
      if (acronym.indexOf(term) >= 0) continue
    }
    return -1
  }

  var directName = nameLower.indexOf(qLower)
  if (directName === 0) return 10000 - nameLower.length
  var directId = idLower.indexOf(qLower)
  if (directId === 0) return 9500 - idLower.length
  if (directName > 0) return 8000 - directName * 10 - nameLower.length
  if (directId > 0) return 7600 - directId * 10 - idLower.length
  if (haystack === null) haystack = entrySearchText(entry)
  var hayIndex = haystack.indexOf(qLower)
  if (hayIndex >= 0) return 6000 - hayIndex
  if (acronym === null) acronym = entryAcronym(entry)
  var acronymIndex = acronym.indexOf(qLower)
  if (acronymIndex === 0) return 5000 - acronym.length
  if (acronymIndex > 0) return 4600 - acronymIndex * 10 - acronym.length
  return 4000 - nameLower.length
}

function sortedEntries(values, query, hiddenCallback, recentIds, pinnedIds, includeAll) {
  var qLower = String(query || "").trim().toLowerCase()
  var terms = qLower ? qLower.split(/\s+/) : []
  var pinnedMap = indexMap(pinnedIds)
  var recentMap = indexMap(recentIds)
  var rows = []
  for (var i = 0; i < values.length; i++) {
    var entry = values[i]
    if (!entry || entry.noDisplay || (hiddenCallback && hiddenCallback(entry))) continue
    var name = entryName(entry)
    if (!name) continue
    var id = entryId(entry)
    var pinnedIdx = pinnedMap[id]
    var recentIdx = recentMap[id]
    if (!qLower && !includeAll && pinnedIdx === undefined && recentIdx === undefined) continue
    var nameLower = name.toLowerCase()
    var score = scoreEntry(entry, nameLower, qLower, terms)
    if (score < 0) continue
    rows.push({
      entry: entry,
      score: score,
      key: nameLower,
      pinnedRank: pinnedIdx === undefined ? 2147483647 : pinnedIdx,
      recentRank: recentIdx === undefined ? 2147483647 : recentIdx
    })
  }
  rows.sort(function(a, b) {
    if (qLower && a.score !== b.score) return b.score - a.score
    if (a.pinnedRank !== b.pinnedRank) return a.pinnedRank - b.pinnedRank
    if (a.recentRank !== b.recentRank) return a.recentRank - b.recentRank
    if (a.key < b.key) return -1
    if (a.key > b.key) return 1
    return 0
  })
  return rows
}
