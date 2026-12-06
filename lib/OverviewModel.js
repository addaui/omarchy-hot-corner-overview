.pragma library

var CORNERS = ["top-left", "top-right", "bottom-left", "bottom-right"]
// What picking a window does with it.
var ACTIONS = ["focus", "maximize"]

// Settings come from a file the user edits, so every value is checked.
function settings(text, id) {
  var out = { monitor: "", corner: "top-left", delay: 120, size: 4, fullscreen: false, float: true, reducedMotion: false, action: "focus", cardSize: 0.42, radius: -1, strip: true, belowBar: true, hideWindows: false, blur: true, brightness: 0, dim: 0.35, stripGap: 40, hyprBlur: false }
  var entry = null
  try {
    var list = JSON.parse(text).plugins || []
    for (var i = 0; i < list.length; i++) if (list[i] && list[i].id === id) entry = list[i]
  } catch (e) {
    return out
  }
  if (!entry) return out
  // "top-left" is that corner of every display, "DP-1.top-left" of one only.
  var parts = /^(?:(.+)\.)?([a-z]+-[a-z]+)$/.exec(String(entry.corner || ""))
  if (parts && CORNERS.indexOf(parts[2]) >= 0) {
    out.monitor = parts[1] || ""
    out.corner = parts[2]
  }
  // Once a strength from 0 to 1; Hyprland sets that now.
  if (typeof entry.blur === "boolean" || typeof entry.blur === "number") out.blur = !!entry.blur
  if (typeof entry.cardSize === "number" && isFinite(entry.cardSize)) out.cardSize = Math.max(0.2, Math.min(0.7, entry.cardSize))
  // -1 follows the theme's own corners.
  if (typeof entry.radius === "number" && isFinite(entry.radius)) out.radius = Math.max(-1, Math.min(32, Math.round(entry.radius)))
  if (typeof entry.strip === "boolean") out.strip = entry.strip
  // Space under the workspace strip, above the dock when one is showing.
  if (typeof entry.stripGap === "number" && isFinite(entry.stripGap)) out.stripGap = Math.max(0, Math.min(300, Math.round(entry.stripGap)))
  // Set once the person has agreed to the plugin turning Hyprland's blur on.
  if (typeof entry.hyprBlur === "boolean") out.hyprBlur = entry.hyprBlur
  if (typeof entry.belowBar === "boolean") out.belowBar = entry.belowBar
  if (typeof entry.hideWindows === "boolean") out.hideWindows = entry.hideWindows
  if (typeof entry.brightness === "number" && isFinite(entry.brightness)) out.brightness = Math.max(-0.5, Math.min(0.5, entry.brightness))
  if (typeof entry.dim === "number" && isFinite(entry.dim)) out.dim = Math.max(0, Math.min(1, entry.dim))
  if (typeof entry.delay === "number" && isFinite(entry.delay)) out.delay = Math.max(0, Math.min(2000, entry.delay))
  if (typeof entry.size === "number" && isFinite(entry.size)) out.size = Math.max(1, Math.min(40, Math.round(entry.size)))
  if (typeof entry.fullscreen === "boolean") out.fullscreen = entry.fullscreen
  if (typeof entry.float === "boolean") out.float = entry.float
  if (typeof entry.reducedMotion === "boolean") out.reducedMotion = entry.reducedMotion
  if (ACTIONS.indexOf(entry.action) >= 0) out.action = entry.action
  return out
}

// How Omarchy's dock is set up, from shell.json: where it sits and when it is out.
function dock(text) {
  var out = { position: "bottom", visibility: "first-app" }
  var dock = null
  try { dock = JSON.parse(text).dock } catch (e) { return out }
  if (!dock || typeof dock !== "object") return out
  if (["top", "bottom", "left", "right"].indexOf(dock.position) >= 0) out.position = dock.position
  var visibility = String(dock.visibility || "").trim().toLowerCase()
  if (["always", "first-app", "hidden", "off"].indexOf(visibility) >= 0) out.visibility = visibility
  else if (dock.autohide === true) out.visibility = "hidden"
  return out
}

// The space the dock takes on a display, as [left, top, right, bottom], when it
// is out. It sits above the overview without reserving room, as the dock rules
// go: an empty workspace shows it unless it is set to hide, a maximized window
// tucks it away, and it is only out at the edge when set to hide.
function dockSpace(dock, occupied, maximized, thickness) {
  var out = [0, 0, 0, 0]
  var tucked = dock.visibility === "hidden" || maximized || (dock.visibility === "first-app" && occupied)
  if (dock.visibility === "off" || tucked) return out
  var edge = { left: 0, top: 1, right: 2, bottom: 3 }[dock.position]
  if (edge !== undefined) out[edge] = thickness
  return out
}

// The settings as they are written to shell.json.
function entry(config) {
  var out = { corner: (config.monitor ? config.monitor + "." : "") + config.corner }
  var keys = ["delay", "size", "fullscreen", "float", "reducedMotion", "action", "cardSize", "radius", "strip", "belowBar", "hideWindows", "blur", "brightness", "dim", "stripGap", "hyprBlur"]
  keys.forEach(function(key) {
    out[key] = typeof config[key] === "number" ? Math.round(config[key] * 100) / 100 : config[key]
  })
  return out
}

// The workspace a minimized window left, from the tag Omarchy puts on it.
function minimizedFrom(tags) {
  var list = tags || []
  for (var i = 0; i < list.length; i++) {
    var match = /^omarchy-minimized-from-([0-9]+)\*?$/.exec(String(list[i]))
    if (match) return Number(match[1])
  }
  return -1
}

// Windows of one app sit together. Apps and their windows keep a stable order,
// so a window is found in the same place every time.
function group(windows) {
  var byApp = {}
  var groups = []
  windows.forEach(function(window) {
    var key = "app:" + window.appId
    if (!byApp[key]) {
      byApp[key] = { appId: window.appId, name: window.name, icon: window.icon, windows: [] }
      groups.push(byApp[key])
    }
    byApp[key].windows.push(window)
  })
  groups.sort(function(a, b) { return a.name.localeCompare(b.name) || a.appId.localeCompare(b.appId) })
  groups.forEach(function(g) {
    g.windows.sort(function(a, b) { return a.workspaceId - b.workspaceId || a.address.localeCompare(b.address) })
  })
  return groups
}

// The displays with a hot corner. A named display that is not connected leaves
// the corner on all of them, so there is always a way in.
function cornerScreens(screens, name) {
  var named = screens.filter(function(screen) { return screen.name === name })
  return named.length ? named : screens
}

// Windows flowed into lines no wider than `limit`.
function flow(items, limit, spacing) {
  var lines = []
  items.forEach(function(item) {
    var line = lines[lines.length - 1]
    if (!line || line.width + spacing + item.width > limit) {
      line = { items: [], width: -spacing, height: 0 }
      lines.push(line)
    }
    line.items.push(item)
    line.width += spacing + item.width
    line.height = Math.max(line.height, item.height)
  })
  return lines
}

// As few lines as fit, then as even as that count allows, so one app is not
// left alone on a line while the others crowd together.
function balance(items, width, spacing) {
  var count = flow(items, width, spacing).length
  var low = Math.max.apply(null, items.map(function(item) { return item.width }))
  var high = width
  while (low < high) {
    var middle = Math.floor((low + high) / 2)
    if (flow(items, middle, spacing).length <= count) high = middle
    else low = middle + 1
  }
  return flow(items, high, spacing)
}

// One cluster of windows per app at one base thumbnail height; a window with a
// weight stands that much taller. The app's name goes under its cluster.
function arrange(groups, width, height, m) {
  var clusters = groups.map(function(g) {
    var rows = [{ tiles: [], width: 0, height: 0 }]
    g.windows.forEach(function(window) {
      var h = Math.round(height * (window.weight || 1))
      var w = Math.min(width, Math.max(Math.min(m.minTile, Math.round(h * 1.6)), Math.round(h * window.aspect)))
      var row = rows[rows.length - 1]
      if (row.tiles.length && row.width + m.gap + w > width) {
        row = { tiles: [], width: 0, height: 0 }
        rows.push(row)
      }
      row.width += (row.tiles.length ? m.gap : 0) + w
      row.height = Math.max(row.height, h)
      row.tiles.push({ window: window, width: w, height: h })
    })
    var content = Math.max.apply(null, rows.map(function(r) { return r.width }))
    return {
      group: g,
      rows: rows,
      width: Math.min(width, Math.max(content, m.minGroup)),
      height: rows.reduce(function(sum, r) { return sum + r.height }, 0) + (rows.length - 1) * m.gap + m.footer
    }
  })
  var lines = balance(clusters, width, m.spacing)
  var total = lines.reduce(function(sum, l) { return sum + l.height }, 0) + Math.max(0, lines.length - 1) * m.spacing
  return { lines: lines, height: total }
}

// The largest thumbnails that still show every window without scrolling.
function layout(groups, width, height, m) {
  var out = { groups: [], tiles: [] }
  if (!groups.length || width <= 0 || height <= 0) return out
  var low = 1
  var high = Math.max(1, Math.floor(m.maxTile))
  while (low < high) {
    var middle = Math.ceil((low + high) / 2)
    if (arrange(groups, width, middle, m).height <= height) low = middle
    else high = middle - 1
  }
  var fit = arrange(groups, width, low, m)
  var y = Math.max(0, Math.floor((height - fit.height) / 2))
  fit.lines.forEach(function(line) {
    var x = Math.floor((width - line.width) / 2)
    line.items.forEach(function(cluster) {
      var top = y + Math.floor((line.height - cluster.height) / 2)
      out.groups.push({ key: cluster.group.appId, x: x, y: top, width: cluster.width, height: cluster.height, group: cluster.group })
      var tileY = top
      cluster.rows.forEach(function(row) {
        var tileX = x + Math.floor((cluster.width - row.width) / 2)
        row.tiles.forEach(function(tile) {
          out.tiles.push({ key: tile.window.address, x: tileX, y: tileY + Math.floor((row.height - tile.height) / 2),
            width: tile.width, height: tile.height, window: tile.window })
          tileX += tile.width + m.gap
        })
        tileY += row.height + m.gap
      })
      x += cluster.width + m.spacing
    })
    y += line.height + m.spacing
  })
  return out
}

// Every word typed has to appear somewhere in what is known about a window.
function matches(text, query) {
  var haystack = String(text).toLocaleLowerCase()
  return String(query).toLocaleLowerCase().split(/\s+/).every(function(word) { return haystack.indexOf(word) >= 0 })
}

// The window to go back to: the most recently focused one besides the current.
function previous(windows) {
  var best = null
  windows.forEach(function(window) {
    if (window.history > 0 && (!best || window.history < best.history)) best = window
  })
  return best ? best.address : ""
}

// The first window of the next app, or of the one before.
function nextGroup(tiles, index, step) {
  if (!tiles.length) return -1
  var starts = []
  tiles.forEach(function(tile, i) {
    if (i === 0 || tile.window.appId !== tiles[i - 1].window.appId) starts.push(i)
  })
  var current = -1
  starts.forEach(function(start, i) { if (index >= start) current = i })
  if (current < 0) return starts[step > 0 ? 0 : starts.length - 1]
  return starts[(current + step + starts.length) % starts.length]
}

// Omarchy gives each display its own block of ten workspaces.
function slot(id) { return (id - 1) % 10 + 1 }

// The workspaces of a display's block that are in use, and the first free one.
function targets(ids, active) {
  var first = Math.floor((Math.max(1, active) - 1) / 10) * 10 + 1
  var used = []
  var fresh = 0
  for (var id = first; id < first + 10; id++) {
    if (ids.indexOf(id) >= 0 || id === active) used.push(id)
    else if (!fresh) fresh = id
  }
  return { used: used, fresh: fresh }
}

// The tile an arrow key moves to: the nearest one in that direction, favouring
// those in line with the current one.
function neighbor(tiles, index, dx, dy) {
  if (!tiles.length) return -1
  if (index < 0 || index >= tiles.length) return 0
  var from = tiles[index]
  var best = index
  var score = Infinity
  tiles.forEach(function(tile, i) {
    var x = tile.x + tile.width / 2 - (from.x + from.width / 2)
    var y = tile.y + tile.height / 2 - (from.y + from.height / 2)
    var along = x * dx + y * dy
    if (i === index || along <= 1) return
    var value = along + 3 * Math.abs(x * dy - y * dx)
    if (value < score) { score = value; best = i }
  })
  return best
}
