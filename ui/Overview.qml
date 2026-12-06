import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "../lib/OverviewModel.js" as Model

// One display's overview.
PanelWindow {
  id: view

  property var service

  readonly property var config: service.config
  readonly property var strings: service.translations
  readonly property string name: screen ? screen.name : ""
  readonly property bool focused: !!Hyprland.focusedMonitor && Hyprland.focusedMonitor.name === name
  readonly property bool hasCorner: Model.cornerScreens(Quickshell.screens, config.monitor).indexOf(screen) >= 0
  readonly property int radius: config.radius < 0 ? Style.cornerRadius : Style.space(config.radius)
  readonly property bool showSettings: service.settingsScreen === name
  readonly property int panelWidth: Style.space(340)

  readonly property bool motion: !config.reducedMotion && Style.duration(1000) > 0
  function ms(duration) { return motion ? Style.duration(duration) : 0 }

  readonly property var all: service.windows.filter(function(w) { return w.monitor === view.name })
  readonly property var mine: service.shown.filter(function(w) { return w.monitor === view.name })
  readonly property string recent: Model.previous(all)
  readonly property bool dense: mine.length > 16
  // The one to return to stands a little taller, unless space is short.
  readonly property var groups: Model.group(mine.map(function(w) {
    return Object.assign({ weight: !view.dense && w.address === view.recent ? 1.12 : 1 }, w)
  }))
  readonly property var arranged: Model.layout(groups, stage.width, stage.height, {
    gap: Style.space(dense ? 14 : 22), spacing: Style.space(dense ? 32 : 64), footer: Style.space(dense ? 64 : 92),
    minTile: Style.space(120), minGroup: Style.space(dense ? 120 : 180), maxTile: height * service.cardSize
  })
  readonly property var tileMap: keyed(arranged.tiles)
  readonly property var groupMap: keyed(arranged.groups)

  property string selected: ""
  // Set once the person has moved the selection, which is then left alone.
  property bool touched: false
  readonly property string dragged: service.dragged ? service.dragged.address : ""
  // Keyboard focus stays put during a drag, so crossing displays cannot upset it.
  property bool holdsKeys: false
  Binding on holdsKeys {
    when: !view.service.dragged && !view.service.carried
    value: view.service.settingsScreen ? view.showSettings : view.focused
    restoreMode: Binding.RestoreNone
  }

  // The space the bar takes, as [left, top, right, bottom]. The overview lies
  // under the bar and keeps its cards clear of it. A fullscreen window sits
  // above that level, so then the overview goes over everything.
  readonly property var monitor: Hyprland.monitorFor(screen)
  readonly property bool covered: {
    var active = monitor && monitor.activeWorkspace ? monitor.activeWorkspace.id : -1
    return all.some(function(w) { return w.fullscreen && w.workspaceId === active })
  }
  readonly property bool beside: config.belowBar && !covered
  readonly property var barSpace: beside && monitor && monitor.lastIpcObject && monitor.lastIpcObject.reserved || [0, 0, 0, 0]
  // The dock, while it is out, is drawn over the overview and keeps nothing
  // clear, so its room is kept here, as the bar's is.
  readonly property int dockThickness: Style.spacing.xs + Math.round(36 * Style.fontScale) + Style.spacing.md * 2
  readonly property var dockRoom: {
    var active = monitor && monitor.activeWorkspace ? monitor.activeWorkspace.id : -1
    var here = all.filter(function(w) { return w.workspaceId === active })
    return covered ? [0, 0, 0, 0] : Model.dockSpace(service.dock, here.length > 0, here.some(function(w) { return w.maximized }), dockThickness)
  }
  readonly property var inset: [0, 1, 2, 3].map(function(i) { return barSpace[i] + dockRoom[i] })

  readonly property real originX: screen ? screen.x : 0
  readonly property real originY: screen ? screen.y : 0
  function holds(point) {
    return point.x >= originX && point.x < originX + width && point.y >= originY && point.y < originY + height
  }
  function targetAt(point) { return strip.targetAt(Qt.point(point.x - originX, point.y - originY)) }
  function current() {
    var id = monitor && monitor.activeWorkspace ? monitor.activeWorkspace.id : -1
    return id >= 1 ? { workspace: id, monitor: name } : null
  }

  // Set once built, so that the fade-in has somewhere to start from.
  property bool ready: false

  // Cards glide only after they first appear, not into place from nowhere.
  property bool settled: false

  // One slow cycle shared by every card; each takes it at its own point.
  property real drift: 0
  NumberAnimation on drift {
    running: view.motion && view.config.float
    loops: Animation.Infinite
    from: 0
    to: 2 * Math.PI
    duration: 6000
  }

  function keyed(list) {
    var map = ({})
    list.forEach(function(item) { map[item.key] = item })
    return map
  }

  // Delegates follow these models, so that a card lives on and moves rather
  // than being made again whenever the layout changes.
  ListModel { id: tileKeys }
  ListModel { id: groupKeys }

  function sync(model, items) {
    var keys = items.map(function(item) { return item.key })
    for (var i = model.count - 1; i >= 0; i--)
      if (keys.indexOf(model.get(i).key) < 0) model.remove(i)
    for (var k = 0; k < keys.length; k++) {
      var at = -1
      for (var j = k; j < model.count; j++) if (model.get(j).key === keys[k]) { at = j; break }
      if (at < 0) model.insert(k, { key: keys[k] })
      else if (at !== k) model.move(at, k, 1)
    }
  }

  function refresh() {
    sync(tileKeys, arranged.tiles)
    sync(groupKeys, arranged.groups)
    // Asked of the layout itself: `tileMap` may not have caught up yet.
    if (!touched && !service.query) selected = focused && has(recent) ? recent : ""
    else if (!has(selected)) selectFirst()
  }
  function has(key) { return arranged.tiles.some(function(tile) { return tile.key === key }) }
  function selectFirst() { selected = service.query && arranged.tiles.length ? arranged.tiles[0].key : "" }
  onArrangedChanged: refresh()
  Component.onCompleted: {
    refresh()
    service.views = service.views.concat([view])
    ready = true
  }
  Component.onDestruction: service.views = service.views.filter(function(v) { return v !== view })

  Connections {
    target: view.service
    // Once the layout for the new words is in place.
    function onQueryChanged() { Qt.callLater(view.selectFirst) }
  }

  function indexOfSelected() {
    for (var i = 0; i < arranged.tiles.length; i++) if (arranged.tiles[i].key === selected) return i
    return -1
  }
  function select(index) {
    if (index < 0 || index >= arranged.tiles.length) return
    touched = true
    selected = arranged.tiles[index].key
  }
  function mirrored(item) { return Commons.I18n.rightToLeft ? stage.width - item.x - item.width : item.x }
  function where(window) {
    var place = window.workspaceName === "special:scratchpad" ? strings.t("scratchpad")
      : window.origin >= 1 ? strings.t("workspace").arg(Commons.I18n.formatNumber(Model.slot(window.origin))) : ""
    return window.minimized ? [strings.t("minimized"), place].filter(String).join(" · ") : place
  }

  color: "transparent"
  anchors { top: true; bottom: true; left: true; right: true }
  exclusionMode: ExclusionMode.Ignore
  WlrLayershell.layer: beside ? WlrLayer.Top : WlrLayer.Overlay
  WlrLayershell.keyboardFocus: holdsKeys ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
  WlrLayershell.namespace: "addaui-overview"

  // The corner is left out of this surface's input, so the pointer there still
  // reaches the hot corner underneath and a second push closes.
  mask: Region {
    width: view.width
    height: view.height
    Region {
      intersection: Intersection.Subtract
      x: view.service.atLeft ? 0 : view.width - view.config.size
      y: view.service.atTop ? 0 : view.height - view.config.size
      width: view.hasCorner ? view.config.size : 0
      height: view.hasCorner ? view.config.size : 0
    }
  }

  Timer {
    interval: 500
    running: view.ready
    onTriggered: view.settled = true
  }

  Item {
    id: content
    anchors.fill: parent
    opacity: view.ready ? 1 : 0
    Behavior on opacity { NumberAnimation { duration: view.ms(180); easing.type: Easing.OutCubic } }

    focus: true
    Keys.onPressed: function(event) {
      var service = view.service
      event.accepted = true
      if (event.key === Qt.Key_Escape) {
        if (service.dragged) service.dragged = null
        else if (service.carried) service.carried = null
        else if (service.settingsScreen) service.settingsScreen = ""
        else if (service.query) service.query = ""
        else service.close()
      } else if (event.key === Qt.Key_Left || event.key === Qt.Key_Right || event.key === Qt.Key_Up || event.key === Qt.Key_Down) {
        view.select(Model.neighbor(view.arranged.tiles, view.indexOfSelected(),
          event.key === Qt.Key_Left ? -1 : event.key === Qt.Key_Right ? 1 : 0,
          event.key === Qt.Key_Up ? -1 : event.key === Qt.Key_Down ? 1 : 0))
      } else if (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab) {
        view.select(Model.nextGroup(view.arranged.tiles, view.indexOfSelected(),
          event.key === Qt.Key_Backtab || (event.modifiers & Qt.ShiftModifier) ? -1 : 1))
      } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
        var tile = view.tileMap[view.selected]
        // With no match here, Enter opens the first one on another display.
        if (tile) service.activate(tile.window)
        else if (service.query && !view.mine.length && service.shown.length) service.activate(service.shown[0])
      } else if (service.settingsScreen) {
        event.accepted = false
      } else if (event.key === Qt.Key_Backspace) {
        service.query = event.modifiers & Qt.ControlModifier ? "" : service.query.slice(0, -1)
      } else if (event.text && event.text.charCodeAt(0) >= 32 && event.text.charCodeAt(0) !== 127
          && !(event.modifiers & (Qt.ControlModifier | Qt.MetaModifier))) {
        if ((service.query || event.text !== " ") && service.query.length < 80) service.query += event.text
      } else event.accepted = false
    }

    // Only a tint: what shows through it is blurred by Hyprland. It never
    // clears entirely, as Hyprland blurs only where something is drawn.
    Rectangle { anchors.fill: parent; color: Util.alpha(Commons.Color.background, Math.max(0.02, view.config.dim)) }
    Rectangle {
      anchors.fill: parent
      color: view.config.brightness > 0 ? Qt.rgba(1, 1, 1, view.config.brightness * 0.5) : Qt.rgba(0, 0, 0, -view.config.brightness)
    }
    // Darker towards the top and bottom, which draws the eye to the middle.
    Rectangle {
      anchors.fill: parent
      gradient: Gradient {
        GradientStop { position: 0; color: Qt.rgba(0, 0, 0, 0.35) }
        GradientStop { position: 0.3; color: "transparent" }
        GradientStop { position: 0.7; color: "transparent" }
        GradientStop { position: 1; color: Qt.rgba(0, 0, 0, 0.45) }
      }
    }

    MouseArea {
      anchors.fill: parent
      onClicked: {
        if (view.service.settingsScreen) view.service.settingsScreen = ""
        else view.service.close()
      }
    }

    Item {
      id: usable
      anchors {
        fill: parent
        leftMargin: view.inset[0]
        topMargin: view.inset[1]
        rightMargin: view.inset[2]
        bottomMargin: view.inset[3]
      }

      // What is typed, or an invitation to type.
      Rectangle {
        anchors { top: parent.top; topMargin: Style.space(44); horizontalCenter: stage.horizontalCenter }
        width: Math.min(stage.width, Style.space(440))
        height: Style.space(46)
        radius: Math.min(height / 2, view.radius * 2)
        color: Util.alpha(Commons.Color.background, view.service.query ? 0.85 : 0.55)
        border.width: view.service.query ? 2 : 1
        border.color: view.service.query ? Commons.Color.accent : Util.alpha(Commons.Color.foreground, 0.2)

        Row {
          anchors.centerIn: parent
          spacing: Style.space(10)
          LayoutMirroring.enabled: Commons.I18n.rightToLeft

          Text {
            textFormat: Text.PlainText
            text: "󰍉"
            color: Util.alpha(Commons.Color.foreground, 0.7)
            font.family: Style.font.family
            font.pixelSize: Style.font.heading
          }
          Text {
            width: Math.min(implicitWidth, Style.space(360))
            elide: Text.ElideLeft
            textFormat: Text.PlainText
            text: view.service.query
              ? view.service.query
              : view.strings.tn("search.hint", view.service.windows.length).arg(Commons.I18n.formatNumber(view.service.windows.length))
            color: Util.alpha(Commons.Color.foreground, view.service.query ? 1 : 0.6)
            font.family: Style.font.family
            font.pixelSize: Style.font.heading
          }
        }
      }

      Item {
        id: stage
        anchors.fill: parent
        anchors.margins: Style.space(72)
        anchors.topMargin: Style.space(130)
        anchors.bottomMargin: strip.shown ? strip.height + Style.space(view.config.stripGap + 32) : Style.space(72)
        // The settings card takes a side of the screen while it is open.
        anchors.rightMargin: Style.space(72) + (view.showSettings && !Commons.I18n.rightToLeft ? view.panelWidth : 0)
        anchors.leftMargin: Style.space(72) + (view.showSettings && Commons.I18n.rightToLeft ? view.panelWidth : 0)
        scale: view.ready ? 1 : 0.97
        Behavior on scale {
          NumberAnimation { duration: view.ms(180); easing.type: Easing.Bezier; easing.bezierCurve: Style.easeOut }
        }

        Text {
          anchors.centerIn: parent
          visible: view.mine.length === 0 && !view.service.dragged
          textFormat: Text.PlainText
          text: {
            if (!view.service.query) return view.strings.t("empty")
            var count = view.service.shown.length
            return count ? view.strings.tn("search.elsewhere", count).arg(Commons.I18n.formatNumber(count)) : view.strings.t("search.none")
          }
          color: Commons.Color.foreground
          font.family: Style.font.family
          font.pixelSize: Style.font.display
        }

        // Each app's name and how many windows it has, under them.
        Repeater {
          model: groupKeys

          Item {
            id: label
            required property string key
            readonly property var current: view.groupMap[key]
            property var info: null
            onCurrentChanged: if (current) info = current
            Component.onCompleted: info = current || null

            visible: !!info
            x: info ? view.mirrored(info) : 0
            y: info ? info.y + info.height - height : 0
            width: info ? info.width : 0
            height: Style.space(36)
            Behavior on x { enabled: view.settled; NumberAnimation { duration: view.ms(220); easing.type: Easing.OutCubic } }
            Behavior on y { enabled: view.settled; NumberAnimation { duration: view.ms(220); easing.type: Easing.OutCubic } }

            Rectangle {
              anchors.centerIn: parent
              width: row.width + Style.space(28)
              height: parent.height
              radius: Math.min(height / 2, view.radius * 1.5)
              color: Util.alpha(Commons.Color.background, 0.7)
              border.width: 1
              border.color: Util.alpha(Commons.Color.foreground, 0.12)
            }
            Row {
              id: row
              anchors.centerIn: parent
              spacing: Style.space(8)
              LayoutMirroring.enabled: Commons.I18n.rightToLeft

              Image {
                anchors.verticalCenter: parent.verticalCenter
                width: Style.space(24)
                height: width
                sourceSize: Qt.size(width * 2, height * 2)
                source: label.info ? label.info.group.icon : ""
                asynchronous: true
              }
              Text {
                anchors.verticalCenter: parent.verticalCenter
                width: Math.max(0, Math.min(implicitWidth, label.width - Style.space(84)))
                elide: Text.ElideRight
                textFormat: Text.PlainText
                text: label.info ? label.info.group.name : ""
                color: Commons.Color.foreground
                font.family: Style.font.family
                font.pixelSize: Style.font.title
                font.bold: true
              }
              Text {
                anchors.verticalCenter: parent.verticalCenter
                visible: !!label.info && label.info.group.windows.length > 1
                textFormat: Text.PlainText
                text: label.info ? Commons.I18n.formatNumber(label.info.group.windows.length) : ""
                color: Commons.Color.accent
                font.family: Style.font.family
                font.pixelSize: Style.font.title
                font.bold: true
              }
            }
          }
        }

        Repeater {
          model: tileKeys

          WindowCard {
            view: view_
          }
        }
      }

      // The title and place of the window being looked at, after a moment.
      Rectangle {
        id: tip
        readonly property var tile: view.touched && !view.service.dragged ? view.tileMap[view.selected] : null
        property bool due: false
        Connections {
          target: view
          function onSelectedChanged() { tip.due = false; pause.restart() }
          function onTouchedChanged() { pause.restart() }
        }
        Timer { id: pause; interval: 450; onTriggered: tip.due = true }

        visible: !!tile && due
        readonly property real centre: tile ? stage.x + view.mirrored(tile) + tile.width / 2 : 0
        x: Math.max(Style.space(12), Math.min(usable.width - width - Style.space(12), centre - width / 2))
        y: tile ? Math.max(Style.space(100), stage.y + tile.y - height - Style.space(26)) : 0
        width: Math.min(Style.space(560), Math.max(title.implicitWidth, place.implicitWidth) + Style.space(32))
        height: lines.implicitHeight + Style.space(20)
        radius: view.radius
        color: Commons.Color.tooltip.background
        border.width: 1
        border.color: Util.alpha(Commons.Color.tooltip.text, 0.25)

        Column {
          id: lines
          anchors.centerIn: parent
          width: parent.width - Style.space(32)
          spacing: Style.space(3)

          Text {
            id: title
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            elide: Text.ElideRight
            textFormat: Text.PlainText
            text: tip.tile && tip.tile.window.toplevel ? String(tip.tile.window.toplevel.title) : ""
            color: Commons.Color.tooltip.text
            font.family: Style.font.family
            font.pixelSize: Style.font.title
          }
          Text {
            id: place
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            textFormat: Text.PlainText
            text: tip.tile ? view.where(tip.tile.window) : ""
            color: Util.alpha(Commons.Color.tooltip.text, 0.65)
            font.family: Style.font.family
            font.pixelSize: Style.font.bodySmall
          }
        }
      }

      // The display's workspaces in miniature: click to go to one, or drop a
      // window on it. It shows during a drag even when otherwise turned off.
      WorkspaceStrip {
        id: strip
        view: view_
        shown: view.config.strip || !!view.service.dragged
        anchors { bottom: parent.bottom; bottomMargin: Style.space(view.config.stripGap); horizontalCenter: stage.horizontalCenter }
      }

      Button {
        visible: !view.showSettings && !view.service.dragged && !view.service.carried
        anchors { bottom: parent.bottom; right: parent.right; margins: Style.space(24) }
        LayoutMirroring.enabled: Commons.I18n.rightToLeft
        iconText: "󰒓"
        iconSize: Style.font.display
        tooltipText: view.strings.t("settings.title")
        bordered: true
        onClicked: view.service.openSettings(view.name)
      }

      Loader {
        active: view.showSettings
        width: view.panelWidth
        height: item ? Math.min(item.implicitHeight, parent.height - Style.space(48)) : 0
        anchors.verticalCenter: parent.verticalCenter
        x: Commons.I18n.rightToLeft ? Style.space(24) : parent.width - width - Style.space(24)
        sourceComponent: SettingsPanel {
          radius: view.radius
          config: view.service.config
          strings: view.strings
          onChanged: function(key, value, save) { view.service.change(key, value, save) }
          onReset: view.service.resetSettings()
          onClosed: view.service.settingsScreen = ""
        }
      }
    }

    // Asked once, where it can be seen: the blur needs Hyprland's own blur on.
    Rectangle {
      id: ask
      visible: view.focused && view.service.askBlur && !view.service.dragged
      anchors.centerIn: parent
      width: Math.min(parent.width - Style.space(48), Style.space(460))
      height: askColumn.implicitHeight + Style.space(40)
      radius: view.radius
      color: Commons.Color.popups.background
      border.width: 2
      border.color: Commons.Color.accent

      MouseArea { anchors.fill: parent }
      Column {
        id: askColumn
        anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; margins: Style.space(20) }
        spacing: Style.space(10)

        Text {
          width: parent.width
          wrapMode: Text.WordWrap
          textFormat: Text.PlainText
          text: view.strings.t("blur.title")
          color: Commons.Color.popups.text
          font.family: Style.font.family
          font.pixelSize: Style.font.heading
          font.bold: true
        }
        Text {
          width: parent.width
          wrapMode: Text.WordWrap
          textFormat: Text.PlainText
          text: view.strings.t("blur.body")
          color: Util.alpha(Commons.Color.popups.text, 0.75)
          font.family: Style.font.family
          font.pixelSize: Style.font.body
        }
        Row {
          spacing: Style.space(10)
          LayoutMirroring.enabled: Commons.I18n.rightToLeft
          Button {
            text: view.strings.t("blur.yes")
            selected: true
            bordered: true
            onClicked: view.service.allowHyprBlur()
          }
          Button {
            text: view.strings.t("blur.no")
            bordered: true
            onClicked: view.service.declineHyprBlur()
          }
        }
      }
    }

    // A carried workspace: its name by the pointer, and a frame around the
    // display that would take it.
    Item {
      id: carrying
      anchors.fill: parent
      readonly property var cell: view.service.carried
      readonly property bool here: !!cell && view.holds(view.service.dragAt)
      readonly property bool target: here && cell.monitor !== view.name
      visible: here

      Rectangle {
        anchors {
          fill: parent
          margins: Style.space(10)
          topMargin: view.barSpace[1] + Style.space(10)
        }
        visible: carrying.target
        radius: view.radius
        color: Util.alpha(Commons.Color.accent, 0.08)
        border.width: 3
        border.color: Commons.Color.accent
      }
      Rectangle {
        x: Math.max(0, Math.min(parent.width - width, view.service.dragAt.x - view.originX - width / 2))
        y: Math.max(0, view.service.dragAt.y - view.originY - height - Style.space(20))
        width: carriedName.implicitWidth + Style.space(32)
        height: carriedName.implicitHeight + Style.space(20)
        radius: view.radius
        color: Commons.Color.background
        border.width: 2
        border.color: Commons.Color.accent

        Text {
          id: carriedName
          anchors.centerIn: parent
          textFormat: Text.PlainText
          text: carrying.cell ? view.strings.t(carrying.target ? "drop.workspace" : "workspace")
            .arg(Commons.I18n.formatNumber(Model.slot(carrying.cell.workspace))) : ""
          color: Commons.Color.foreground
          font.family: Style.font.family
          font.pixelSize: Style.font.title
          font.bold: true
        }
      }
    }

    // The dragged window, drawn by whichever display the pointer is on.
    Item {
      readonly property var window: view.service.dragged
      // Over a workspace it shrinks and rides above the pointer, so the one
      // being aimed at stays in sight.
      readonly property bool aiming: !!window && !!view.targetAt(view.service.dragAt)
      visible: !!window && view.holds(view.service.dragAt)
      width: Style.space(aiming ? 110 : 260)
      height: window ? width / window.aspect : 0
      x: view.service.dragAt.x - view.originX - width / 2
      y: view.service.dragAt.y - view.originY - (aiming ? height + Style.space(24) : height / 2)
      opacity: 0.92
      Behavior on width { NumberAnimation { duration: view.ms(120); easing.type: Easing.OutCubic } }

      RectangularShadow { anchors.fill: parent; radius: view.radius; blur: Style.space(40); color: Qt.rgba(0, 0, 0, 0.6) }
      Rectangle { anchors.fill: parent; radius: view.radius; color: Commons.Color.background }
      ScreencopyView {
        anchors.centerIn: parent
        constraintSize: Qt.size(parent.width - 4, parent.height - 4)
        captureSource: parent.window ? parent.window.toplevel : null
        live: true
      }
      Rectangle {
        anchors.fill: parent
        radius: view.radius
        color: "transparent"
        border.width: 2
        border.color: Commons.Color.accent
      }
      Image {
        anchors { horizontalCenter: parent.horizontalCenter; verticalCenter: parent.bottom }
        width: Style.space(32)
        height: width
        sourceSize: Qt.size(width * 2, height * 2)
        source: parent.window ? parent.window.icon : ""
      }
    }
  }

  // Inside WindowCard, `view` names its own property, so it is handed this.
  readonly property var view_: view
  readonly property Item contentItem_: content
}
