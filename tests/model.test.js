const assert = require("node:assert")
const fs = require("node:fs")
const path = require("node:path")
const { test } = require("node:test")

const source = fs.readFileSync(path.join(__dirname, "..", "lib/OverviewModel.js"), "utf8").replace(".pragma library", "")
const Model = new Function(source + "; return { settings, dock, dockSpace, minimizedFrom, group, layout, neighbor, cornerScreens, entry, matches, previous, nextGroup, slot, targets }")()

const metrics = { gap: 18, spacing: 56, footer: 52, minTile: 120, minGroup: 160, maxTile: 360 }
const win = (appId, address, workspaceId = 1) => ({ appId, name: appId, icon: "", address, workspaceId, aspect: 1.6 })

test("settings fall back on missing or bad values", () => {
  const defaults = { monitor: "", corner: "top-left", delay: 120, size: 4, fullscreen: false, float: true, reducedMotion: false, action: "focus", cardSize: 0.42, radius: -1, strip: true, belowBar: true, hideWindows: false, blur: true, brightness: 0, dim: 0.35, stripGap: 40, hyprBlur: false }
  assert.deepStrictEqual(Model.settings("not json", "x"), defaults)
  assert.deepStrictEqual(Model.settings('{"plugins":[{"id":"x","corner":"middle","delay":"1"}]}', "x"), defaults)
  assert.strictEqual(Model.settings('{"plugins":[{"id":"x","corner":"bottom-right","delay":99999}]}', "x").delay, 2000)
})

test("a corner can name one display", () => {
  const parse = corner => Model.settings(JSON.stringify({ plugins: [{ id: "x", corner }] }), "x")
  assert.deepStrictEqual([parse("DP-3.bottom-right").monitor, parse("DP-3.bottom-right").corner], ["DP-3", "bottom-right"])
  assert.deepStrictEqual([parse("top-right").monitor, parse("top-right").corner], ["", "top-right"])
  assert.deepStrictEqual([parse("DP-3.middle").monitor, parse("DP-3.middle").corner], ["", "top-left"])
  const screens = [{ name: "A" }, { name: "B" }]
  assert.deepStrictEqual(Model.cornerScreens(screens, "B"), [screens[1]])
  assert.deepStrictEqual(Model.cornerScreens(screens, "gone"), screens)
})

test("saved settings read back the same", () => {
  const config = { monitor: "DP-3", corner: "bottom-left", delay: 300, size: 8, fullscreen: true, float: false, reducedMotion: true, action: "maximize", cardSize: 0.5, radius: 20, strip: false, belowBar: false, hideWindows: true, blur: false, brightness: -0.2, dim: 0.1, stripGap: 90, hyprBlur: true }
  const text = JSON.stringify({ plugins: [{ id: "x", ...Model.entry(config) }] })
  assert.deepStrictEqual(Model.settings(text, "x"), config)
})

test("a saved blur strength reads as on or off", () => {
  const blur = value => Model.settings(JSON.stringify({ plugins: [{ id: "x", blur: value }] }), "x").blur
  assert.deepStrictEqual([blur(0.25), blur(0), blur(false), blur("1")], [true, false, false, true])
})

test("the dock is read from shell.json", () => {
  const read = dock => Model.dock(JSON.stringify({ dock }))
  assert.deepStrictEqual(Model.dock("not json"), { position: "bottom", visibility: "first-app" })
  assert.deepStrictEqual(read({ position: "left", visibility: "Always" }), { position: "left", visibility: "always" })
  assert.deepStrictEqual(read({ position: "middle", visibility: "soon" }), { position: "bottom", visibility: "first-app" })
  assert.strictEqual(read({ autohide: true }).visibility, "hidden")
})

test("the dock takes room only while it is out", () => {
  const space = (visibility, occupied, maximized, position = "bottom") => Model.dockSpace({ position, visibility }, occupied, maximized, 64)
  assert.deepStrictEqual(space("first-app", false, false), [0, 0, 0, 64])
  assert.deepStrictEqual(space("first-app", true, false), [0, 0, 0, 0])
  assert.deepStrictEqual(space("always", true, false), [0, 0, 0, 64])
  assert.deepStrictEqual(space("always", true, true), [0, 0, 0, 0])
  assert.deepStrictEqual([space("hidden", false, false), space("off", false, false)], [[0, 0, 0, 0], [0, 0, 0, 0]])
  assert.deepStrictEqual(space("always", false, false, "left"), [64, 0, 0, 0])
})

test("the strip gap and the blur consent are read and kept", () => {
  const read = entry => Model.settings(JSON.stringify({ plugins: [Object.assign({ id: "x" }, entry)] }), "x")
  assert.deepStrictEqual([read({ stripGap: 500 }).stripGap, read({ stripGap: -3 }).stripGap, read({ stripGap: "9" }).stripGap], [300, 0, 40])
  assert.deepStrictEqual([read({ hyprBlur: true }).hyprBlur, read({ hyprBlur: "yes" }).hyprBlur], [true, false])
  assert.deepStrictEqual([Model.entry(read({ stripGap: 12, hyprBlur: true })).stripGap, Model.entry(read({ hyprBlur: true })).hyprBlur], [12, true])
})

test("minimized origin is read from the tag", () => {
  assert.strictEqual(Model.minimizedFrom(["a*", "omarchy-minimized-from-11*"]), 11)
  assert.strictEqual(Model.minimizedFrom(undefined), -1)
})

test("windows are grouped by app in a stable order", () => {
  const groups = Model.group([win("b", "0x2"), win("a", "0x3", 2), win("b", "0x1"), win("a", "0x4")])
  assert.deepStrictEqual(groups.map(g => g.windows.map(w => w.address)), [["0x4", "0x3"], ["0x1", "0x2"]])
})

test("every window fits on screen without overlapping", () => {
  for (const count of [1, 3, 12, 40]) {
    const groups = Model.group(Array.from({ length: count }, (_, i) => win("app" + (i % 5), "0x" + i)))
    const { tiles, groups: placed } = Model.layout(groups, 1800, 960, metrics)
    assert.strictEqual(tiles.length, count)
    for (const list of [tiles, placed]) {
      list.forEach((a, i) => {
        assert.ok(a.x >= 0 && a.y >= 0 && a.x + a.width <= 1800 && a.y + a.height <= 960, `${count} inside`)
        list.slice(i + 1).forEach(b => assert.ok(
          a.x + a.width <= b.x || b.x + b.width <= a.x || a.y + a.height <= b.y || b.y + b.height <= a.y, `${count} apart`))
      })
    }
  }
})

test("arrow keys move to the nearest tile in that direction", () => {
  const tiles = [[0, 0], [200, 0], [0, 200]].map(([x, y]) => ({ x, y, width: 100, height: 100 }))
  assert.strictEqual(Model.neighbor(tiles, 0, 1, 0), 1)
  assert.strictEqual(Model.neighbor(tiles, 0, 0, 1), 2)
  assert.strictEqual(Model.neighbor(tiles, 0, -1, 0), 0)
  assert.strictEqual(Model.neighbor(tiles, -1, 1, 0), 0)
})

test("search needs every word, in any order and case", () => {
  assert.ok(Model.matches("Google Chrome Inbox workspace 3", "inbox CHROME"))
  assert.ok(!Model.matches("Google Chrome Inbox", "chrome music"))
  assert.ok(Model.matches("anything", "  "))
})

test("the previous window is the latest one besides the current", () => {
  assert.strictEqual(Model.previous([{ address: "a", history: 0 }, { address: "b", history: 4 }, { address: "c", history: 2 }]), "c")
  assert.strictEqual(Model.previous([{ address: "a", history: 0 }]), "")
})

test("tab jumps between apps", () => {
  const tiles = ["a", "a", "b", "c", "c"].map(appId => ({ window: { appId } }))
  assert.strictEqual(Model.nextGroup(tiles, 1, 1), 2)
  assert.strictEqual(Model.nextGroup(tiles, 4, 1), 0)
  assert.strictEqual(Model.nextGroup(tiles, 0, -1), 3)
  assert.strictEqual(Model.nextGroup(tiles, -1, 1), 0)
})

test("workspaces are numbered and offered per display block", () => {
  assert.deepStrictEqual([Model.slot(1), Model.slot(11), Model.slot(20)], [1, 1, 10])
  assert.deepStrictEqual(Model.targets([1, 2, 11, 13], 11), { used: [11, 13], fresh: 12 })
})

test("a weighted window stands taller and lines stay even", () => {
  const windows = [win("a", "0x1"), { ...win("b", "0x2"), weight: 1.15 }, win("c", "0x3"), win("d", "0x4")]
  const { tiles } = Model.layout(Model.group(windows), 1200, 900, metrics)
  assert.ok(tiles[1].height > tiles[0].height)
  const rows = new Set(tiles.map(t => Math.round((t.y + t.height / 2) / 50)))
  assert.strictEqual(rows.size, 2)
  assert.strictEqual(tiles.filter(t => t.y < 400).length, 2)
})

// Every language ships every string, with the placeholders and plural forms
// its language needs (Omarchy's CLDR rules for these codes).
test("each translation is complete", () => {
  const dir = path.join(__dirname, "..", "i18n")
  const forms = { "es-MX": ["one", "many", "other"], fr: ["one", "many", "other"], "zh-CN": ["other"], hi: ["one", "other"], ar: ["zero", "one", "two", "few", "many", "other"] }
  const english = JSON.parse(fs.readFileSync(path.join(dir, "en.json"), "utf8"))
  const holes = text => (String(text).match(/%\d/g) || []).sort().join("")
  for (const [code, need] of Object.entries(forms)) {
    const catalog = JSON.parse(fs.readFileSync(path.join(dir, code + ".json"), "utf8"))
    assert.deepStrictEqual(Object.keys(catalog).sort(), Object.keys(english).sort(), code + " keys")
    for (const [key, value] of Object.entries(english)) {
      const mine = catalog[key]
      if (typeof value === "string") {
        assert.strictEqual(typeof mine, "string", code + " " + key)
        assert.strictEqual(holes(mine), holes(value), code + " " + key + " placeholders")
      } else {
        assert.deepStrictEqual(Object.keys(mine).sort(), [...need].sort(), code + " " + key + " forms")
      }
    }
  }
})
