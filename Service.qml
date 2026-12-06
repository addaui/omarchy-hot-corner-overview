import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import qs.Commons
import qs.Commons as Commons
import "lib/OverviewModel.js" as Model
import "ui"

// A hot corner that opens an overview of every window. Each display shows its
// own windows, minimized ones included, grouped by app.
Item {
  id: root

  property var shell: null
  property var manifest: null

  property bool opened: false
  // A push fires once; the pointer has to leave the corner to fire again.
  property bool armed: true
  property var config: Model.settings("", "")
  // How Omarchy's dock is set up, which decides the room it takes.
  property var dock: Model.dock("")
  // Kept apart from `config` so that changing another setting does not lay the
  // cards out again.
  readonly property real cardSize: config.cardSize
  // The display whose overview shows the settings, if any.
  property string settingsScreen: ""

  function change(key, value, save) {
    var next = Object.assign({}, config)
    next[key] = value
    // Blur turned off hands back the Hyprland blur this plugin turned on.
    if (key === "blur" && !value && next.hyprBlur) {
      next.hyprBlur = false
      Quickshell.execDetached(["hyprctl", "eval", blurRule(false)])
      recheckBlur.restart()
    }
    config = next
    if (save) persist()
  }

  // Omarchy writes shell.json, so the rest of the file is left as it is.
  function persist() {
    if (shell) shell.updateEntryInline("addaui.overview", Model.entry(config))
  }

  function resetSettings() {
    config = Model.settings("", "")
    persist()
  }

  function openSettings(screen) {
    if (!opened) open()
    settingsScreen = screen || (Hyprland.focusedMonitor ? Hyprland.focusedMonitor.name : Quickshell.screens[0].name)
  }

  readonly property alias translations: strings
  Commons.Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  FileView {
    path: Quickshell.env("HOME") + "/.config/omarchy/shell.json"
    watchChanges: true
    printErrors: false
    onFileChanged: reload()
    onLoaded: {
      root.config = Model.settings(text(), "addaui.overview")
      root.dock = Model.dock(text())
      root.applyHyprBlur()
    }
  }

  // Hyprland draws the blur, live, from what is really behind the overview, so
  // nothing is copied. The rule also puts the overview under the bar and stops
  // the compositor fading it. It matches this plugin's layer only and edits no
  // file; Hyprland forgets it on a config reload, so it is set again then. It is
  // named, so setting it again replaces it.
  readonly property string layerRule: 'hl.layer_rule({ name = "addaui-overview", match = { namespace = "^addaui-overview$" }, '
    + 'no_anim = true, animation = "none", order = 1, ignore_alpha = 0.01, '
    // "xray" blurs the wallpaper alone, leaving the windows out.
    + 'blur = ' + (config.blur ? "true" : "false") + ', xray = ' + (config.hideWindows ? "true" : "false") + ' })'
  function applyLayerRule() { Quickshell.execDetached(["hyprctl", "eval", layerRule]) }
  onLayerRuleChanged: applyLayerRule()
  Component.onCompleted: applyLayerRule()
  Connections {
    target: Hyprland
    function onRawEvent(event) {
      if (!event || event.name !== "configreloaded") return
      root.applyLayerRule()
      root.applyHyprBlur()
    }
  }

  // Hyprland draws the blur, and Omarchy ships with it off. The plugin asks
  // before turning it on, and only then keeps it on, setting it again whenever
  // Hyprland reloads its config.
  property bool hyprBlurOn: true
  readonly property bool askBlur: opened && config.blur && !config.hyprBlur && !hyprBlurOn
  function blurRule(on) { return 'hl.config({ decoration = { blur = { enabled = ' + (on ? "true" : "false") + ' } } })' }
  function applyHyprBlur() {
    if (config.hyprBlur) Quickshell.execDetached(["hyprctl", "eval", blurRule(true)])
    recheckBlur.restart()
  }
  function allowHyprBlur() {
    change("hyprBlur", true, true)
    applyHyprBlur()
  }
  function declineHyprBlur() { change("blur", false, true) }
  Timer { id: recheckBlur; interval: 250; onTriggered: blurCheck.running = true }
  Process {
    id: blurCheck
    command: ["hyprctl", "getoption", "decoration:blur:enabled", "-j"]
    stdout: StdioCollector {
      onStreamFinished: {
        try { root.hyprBlurOn = JSON.parse(text).bool !== false } catch (e) {}
      }
    }
  }

  readonly property bool atTop: config.corner.indexOf("top") === 0
  readonly property bool atLeft: config.corner.indexOf("left") >= 0

  // What has been typed to narrow the windows down, shared by every display.
  property string query: ""

  function open() {
    query = ""
    Hyprland.refreshToplevels()
    Hyprland.refreshWorkspaces()
    // For the space the bar takes on each display.
    Hyprland.refreshMonitors()
    blurCheck.running = true
    opened = true
  }
  function close() {
    opened = false
    dragged = null
    carried = null
    settingsScreen = ""
  }
  function toggle() { if (opened) close(); else open() }

  IpcHandler {
    target: "addaui.overview"
    function toggle(): void { root.toggle() }
    function open(): void { root.open() }
    function close(): void { root.close() }
    function settings(): void { root.openSettings("") }
  }

  function describe(handle) {
    var toplevel = handle.wayland
    var appId = String(toplevel.appId)
    var entry = DesktopEntries.heuristicLookup(appId)
    var info = handle.lastIpcObject || ({})
    var workspace = handle.workspace
    var workspaceName = workspace ? String(workspace.name) : ""
    var minimized = workspaceName === "special:minimized"
    var monitor = handle.monitor
    if (minimized) {
      // It belongs to the display it was minimized from.
      var from = Model.minimizedFrom(info.tags)
      var workspaces = Hyprland.workspaces.values
      for (var i = 0; i < workspaces.length; i++)
        if (workspaces[i].id === from && workspaces[i].monitor) monitor = workspaces[i].monitor
    }
    var size = info.size
    return {
      appId: appId,
      name: String(entry && entry.name ? entry.name : appId),
      icon: Quickshell.iconPath(entry && entry.icon ? entry.icon : appId, "application-x-executable"),
      address: String(handle.address || "").replace(/^(0x)?/, "0x"),
      workspaceId: workspace ? workspace.id : 0,
      workspaceName: workspaceName,
      // The one it was minimized from, for its label.
      origin: minimized ? Model.minimizedFrom(info.tags) : (workspace ? workspace.id : 0),
      history: typeof info.focusHistoryID === "number" ? info.focusHistoryID : -1,
      minimized: minimized,
      fullscreen: info.fullscreen === 2,
      maximized: info.fullscreen === 1,
      monitor: monitor ? monitor.name : "",
      at: info.at || [0, 0],
      size: size || [0, 0],
      aspect: size && size[0] > 0 && size[1] > 0 ? Math.max(0.5, Math.min(2.4, size[0] / size[1])) : 1.6,
      toplevel: toplevel
    }
  }

  readonly property var windows: {
    if (!opened) return []
    var out = []
    var handles = Hyprland.toplevels.values
    for (var i = 0; i < handles.length; i++) {
      var toplevel = handles[i].wayland
      if (!toplevel || !toplevel.appId) continue
      var workspace = handles[i].workspace
      // Dialogs stay with their parent unless minimized on their own.
      if (toplevel.parent && !(workspace && workspace.name === "special:minimized")) continue
      out.push(describe(handles[i]))
    }
    return out
  }

  // Titles are read only while searching, so that a changing one does not
  // rebuild anything the rest of the time.
  function found(window) {
    if (!query) return true
    var where = window.minimized ? "minimized " + strings.t("minimized") : ""
    if (window.workspaceName === "special:scratchpad") where += " scratchpad"
    if (window.origin >= 1) where += " workspace " + Model.slot(window.origin)
    return Model.matches([window.name, window.appId, window.toplevel ? window.toplevel.title : "", where].join(" "), query)
  }
  readonly property var shown: windows.filter(found)

  // A window being dragged. The pointer stays with the surface it was pressed
  // on, even over another display, so its place is kept in desktop coordinates
  // for every display to draw.
  property var dragged: null
  property point dragAt
  property var views: []

  function drag(window, x, y) {
    dragAt = Qt.point(x, y)
    dragged = window
  }

  // A workspace being carried to another display, as { workspace, monitor }.
  property var carried: null

  function carry(cell, x, y) {
    dragAt = Qt.point(x, y)
    carried = cell
  }

  function dropWorkspace() {
    var cell = carried
    carried = null
    if (!cell) return
    for (var i = 0; i < views.length; i++) {
      if (!views[i].holds(dragAt)) continue
      if (views[i].name !== cell.monitor) moveWorkspace(cell.workspace, views[i].name)
      return
    }
  }

  // Omarchy gives each display its own block of workspaces, so after the move
  // its own reconciling renumbers the workspace into the new display's block and
  // puts the old display back on one of its own.
  function moveWorkspace(workspace, monitor) {
    if (!(workspace >= 1) || !/^[A-Za-z0-9-]+$/.test(monitor)) return
    Quickshell.execDetached(["hyprctl", "eval",
      'hl.dispatch(hl.dsp.workspace.move({ workspace = "' + Math.floor(workspace) + '", monitor = "' + monitor + '" })) '
      + 'if o and o.workspaces and o.workspaces.reconcile then o.workspaces.reconcile() end'])
    resettle.restart()
  }

  // Onto a workspace in a strip, or onto another display's current one.
  function drop() {
    var window = dragged
    dragged = null
    if (!window) return
    for (var i = 0; i < views.length; i++) {
      var view = views[i]
      if (!view.holds(dragAt)) continue
      var target = view.targetAt(dragAt)
      if (!target && view.name !== window.monitor) target = view.current()
      if (target && (window.minimized || window.workspaceId !== target.workspace))
        send(window, target.workspace, target.monitor)
      return
    }
  }

  function goTo(workspace, monitor) {
    if (!(workspace >= 1)) return
    var existing = Hyprland.workspaces.values.some(function(w) { return w.id === workspace })
    close()
    if (!existing && /^[A-Za-z0-9-]+$/.test(monitor))
      Hyprland.dispatch("hl.dsp.focus({ monitor = \"" + monitor + "\" })")
    Hyprland.dispatch("hl.dsp.focus({ workspace = \"" + Math.floor(workspace) + "\" })")
  }

  // Moves a window to a workspace, which is made on `monitor` if it is new.
  function send(window, workspace, monitor) {
    if (!window || !/^0x[0-9a-f]+$/i.test(window.address) || !(workspace >= 1)) return
    var existing = Hyprland.workspaces.values.some(function(w) { return w.id === workspace })
    Hyprland.dispatch("hl.dsp.window.move({ workspace = \"" + Math.floor(workspace) + "\", follow = false, window = \"address:" + window.address + "\" })")
    if (!existing && /^[A-Za-z0-9-]+$/.test(monitor))
      Hyprland.dispatch("hl.dsp.workspace.move({ workspace = \"" + Math.floor(workspace) + "\", monitor = \"" + monitor + "\" })")
    resettle.restart()
  }

  Timer {
    id: resettle
    interval: 150
    onTriggered: {
      Hyprland.refreshMonitors()
      Hyprland.refreshWorkspaces()
      Hyprland.refreshToplevels()
    }
  }

  // Closing hands keyboard focus back to the window that had it, so the pick is
  // focused only after that has happened.
  property var picked: null

  function activate(window) {
    picked = window
    close()
    focusPicked.restart()
  }

  Timer {
    id: focusPicked
    interval: 60
    onTriggered: root.bringForward(root.picked)
  }

  function bringForward(window) {
    if (!/^0x[0-9a-f]+$/i.test(window.address)) {
      window.toplevel.activate()
      return
    }
    var target = "window = \"address:" + window.address + "\""
    if (window.minimized) {
      // Back to the workspace in front on the display it was picked from.
      var monitors = Hyprland.monitors.values
      for (var i = 0; i < monitors.length; i++) {
        var active = monitors[i].activeWorkspace
        if (monitors[i].name === window.monitor && active && active.id >= 1)
          Hyprland.dispatch("hl.dsp.window.move({ workspace = \"" + active.id + "\", " + target + " })")
      }
    }
    Hyprland.dispatch("hl.dsp.focus({ " + target + " })")
    Hyprland.dispatch("hl.dsp.window.alter_zorder({ mode = \"top\", " + target + " })")
    // Maximized fills the space beside the bar; "set" leaves one that already is.
    if (config.action === "maximize")
      Hyprland.dispatch("hl.dsp.window.fullscreen({ mode = \"maximized\", action = \"set\", " + target + " })")
  }

  // The corner itself: a few transparent pixels, on one display or on each.
  Variants {
    model: Model.cornerScreens(Quickshell.screens, root.config.monitor)

    PanelWindow {
      id: corner
      required property var modelData
      readonly property var monitor: Hyprland.monitorFor(modelData)
      readonly property bool blocked: !root.config.fullscreen && !!monitor && !!monitor.activeWorkspace && monitor.activeWorkspace.hasFullscreen

      screen: modelData
      visible: !blocked
      color: "transparent"
      implicitWidth: root.config.size
      implicitHeight: root.config.size
      anchors { top: root.atTop; bottom: !root.atTop; left: root.atLeft; right: !root.atLeft }
      exclusionMode: ExclusionMode.Ignore
      WlrLayershell.layer: WlrLayer.Overlay
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
      WlrLayershell.namespace: "addaui-overview-corner"

      MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        onEntered: {
          rearm.stop()
          if (root.armed) dwell.restart()
        }
        onExited: rearm.restart()
      }

      Timer {
        id: dwell
        interval: root.config.delay
        onTriggered: {
          root.armed = false
          root.toggle()
        }
      }

      // Opening or closing the overview can make the compositor report a leave
      // and an enter at once, so a leave counts only if no enter comes straight
      // after. Kept far shorter than a hand can go out and back.
      Timer {
        id: rearm
        interval: 30
        onTriggered: {
          dwell.stop()
          root.armed = true
        }
      }
    }
  }

  Variants {
    model: root.opened ? Quickshell.screens : []

    Overview {
      required property var modelData
      screen: modelData
      service: root
    }
  }
}
