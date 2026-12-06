import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.Commons
import qs.Commons as Commons
import "../lib/OverviewModel.js" as Model

// Each workspace of a display as it looks: its windows, live, where they are, so one is known by sight rather than by number.
Row {
  id: strip

  property var view
  property bool shown: true
  readonly property int cellWidth: Style.space(view.service.dragged ? 220 : 176)
  readonly property real ratio: view.screen && view.screen.width > 0 ? cellWidth / view.screen.width : 0
  readonly property int cellHeight: view.screen ? Math.round(view.screen.height * ratio) : 0

  readonly property var cells: {
    var monitor = Hyprland.monitorFor(view.screen)
    var active = monitor && monitor.activeWorkspace ? monitor.activeWorkspace.id : -1
    var ids = Hyprland.workspaces.values
      .filter(function(w) { return w.id >= 1 && w.monitor && w.monitor.name === strip.view.name })
      .map(function(w) { return w.id })
    var found = Model.targets(ids, active)
    var out = found.used.map(function(id) { return { workspace: id, active: id === active, fresh: false } })
    if (found.fresh) out.push({ workspace: found.fresh, active: false, fresh: true })
    return out
  }

  // `point` is on the display's surface.
  function targetAt(point) {
    if (!visible) return null
    for (var i = 0; i < repeater.count; i++) {
      var cell = repeater.itemAt(i)
      if (cell && cell.contains(cell.mapFromItem(strip.view.contentItem_, point.x, point.y)))
        return { workspace: cell.modelData.workspace, monitor: view.name }
    }
    return null
  }

  visible: shown
  spacing: Style.space(14)
  LayoutMirroring.enabled: Commons.I18n.rightToLeft

  Repeater {
    id: repeater
    model: strip.cells

    Item {
      id: cell
      required property var modelData
      readonly property bool hot: {
        var service = strip.view.service
        if (!service.dragged || !strip.view.holds(service.dragAt)) return false
        return contains(mapFromItem(strip.view.contentItem_, service.dragAt.x - strip.view.originX, service.dragAt.y - strip.view.originY))
      }
      readonly property var windows: strip.view.all.filter(function(w) { return !w.minimized && w.workspaceId === cell.modelData.workspace })

      width: strip.cellWidth
      height: strip.cellHeight + name.height + Style.space(6)

      Rectangle {
        id: screenArea
        width: parent.width
        height: strip.cellHeight
        radius: Math.min(strip.view.radius, Style.space(12))
        color: Commons.Color.background
        clip: true

        Repeater {
          model: cell.windows

          Rectangle {
            id: mini
            required property var modelData
            x: (modelData.at[0] - strip.view.screen.x) * strip.ratio
            y: (modelData.at[1] - strip.view.screen.y) * strip.ratio
            width: Math.max(8, modelData.size[0] * strip.ratio)
            height: Math.max(8, modelData.size[1] * strip.ratio)
            color: Commons.Color.background
            border.width: 1
            border.color: Util.alpha(Commons.Color.foreground, 0.35)

            // One still is enough at this size.
            ScreencopyView {
              id: shot
              anchors.fill: parent
              anchors.margins: 1
              captureSource: mini.modelData.toplevel
              live: true
            }
            Image {
              anchors.centerIn: parent
              width: Math.min(Style.space(22), parent.height * 0.7)
              height: width
              sourceSize: Qt.size(48, 48)
              source: mini.modelData.icon
            }
          }
        }

        Text {
          anchors.centerIn: parent
          visible: cell.modelData.fresh
          textFormat: Text.PlainText
          text: "󰐕"
          color: Util.alpha(Commons.Color.foreground, 0.7)
          font.family: Style.font.family
          font.pixelSize: Style.font.displayLarge
        }
      }

      Rectangle {
        anchors.fill: screenArea
        radius: screenArea.radius
        color: cell.hot ? Util.alpha(Commons.Color.accent, 0.3) : "transparent"
        border.width: cell.hot ? 3 : cell.modelData.active ? 2 : 1
        border.color: cell.hot || cell.modelData.active ? Commons.Color.accent
          : Util.alpha(Commons.Color.foreground, pointer.containsMouse ? 0.6 : 0.25)
      }

      Text {
        id: name
        anchors { top: screenArea.bottom; topMargin: Style.space(6); horizontalCenter: parent.horizontalCenter }
        textFormat: Text.PlainText
        text: cell.modelData.fresh ? strip.view.strings.t("drop.new")
          : strip.view.strings.t("workspace").arg(Commons.I18n.formatNumber(Model.slot(cell.modelData.workspace)))
        color: cell.modelData.active ? Commons.Color.accent : Util.alpha(Commons.Color.foreground, 0.8)
        font.family: Style.font.family
        font.pixelSize: Style.font.bodySmall
        font.bold: cell.modelData.active
      }

      // Click to go there, or drag it to another display.
      MouseArea {
        id: pointer
        property point press
        property bool moved: false
        readonly property bool movable: cell.windows.length > 0 && Quickshell.screens.length > 1
        anchors.fill: parent
        hoverEnabled: true
        preventStealing: true
        cursorShape: strip.view.service.carried ? Qt.ClosedHandCursor : Qt.PointingHandCursor
        onPressed: function(mouse) {
          moved = false
          press = mapToItem(strip.view.contentItem_, mouse.x, mouse.y)
        }
        onPositionChanged: function(mouse) {
          if (!pressed || !movable) return
          var at = mapToItem(strip.view.contentItem_, mouse.x, mouse.y)
          if (!moved && Math.abs(at.x - press.x) + Math.abs(at.y - press.y) < Style.space(14)) return
          moved = true
          strip.view.service.carry({ workspace: cell.modelData.workspace, monitor: strip.view.name },
            strip.view.originX + at.x, strip.view.originY + at.y)
        }
        onReleased: if (moved) strip.view.service.dropWorkspace()
        onCanceled: strip.view.service.carried = null
        onClicked: if (!moved) strip.view.service.goTo(cell.modelData.workspace, strip.view.name)
      }
    }
  }
}
