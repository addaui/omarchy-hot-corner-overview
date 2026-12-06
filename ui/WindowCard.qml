import QtQuick
import QtQuick.Effects
import Quickshell.Wayland
import qs.Commons
import qs.Commons as Commons

// One window, floating. The outer item holds its place in the layout, and with
// it the pointer's target; what is drawn drifts, lifts and is dragged within.
Item {
  id: tile

  required property string key
  property var view

  readonly property var found: view.tileMap[key]
  property var info: null
  onFoundChanged: if (found) info = found
  Component.onCompleted: info = found || null

  readonly property var window: info ? info.window : null
  readonly property bool current: view.selected === key
  readonly property bool recent: view.recent === key
  readonly property bool minimized: !!window && window.minimized
  readonly property bool dragging: view.dragged === key
  readonly property bool small: height < Style.space(110)
  property point press
  property bool moved: false

  visible: !!info
  x: info ? view.mirrored(info) : 0
  y: info ? info.y : 0
  width: info ? info.width : 0
  height: info ? info.height : 0
  z: dragging ? 3 : current ? 2 : 1
  Behavior on x { enabled: tile.view.settled; NumberAnimation { duration: tile.view.ms(220); easing.type: Easing.OutCubic } }
  Behavior on y { enabled: tile.view.settled; NumberAnimation { duration: tile.view.ms(220); easing.type: Easing.OutCubic } }
  Behavior on width { enabled: tile.view.settled; NumberAnimation { duration: tile.view.ms(220); easing.type: Easing.OutCubic } }
  Behavior on height { enabled: tile.view.settled; NumberAnimation { duration: tile.view.ms(220); easing.type: Easing.OutCubic } }

  // How far the card is off the floor: minimized ones sit low, the picked one
  // rises.
  property real raise: current ? Style.space(14) : recent ? Style.space(6) : minimized ? -Style.space(4) : 0
  Behavior on raise { NumberAnimation { duration: tile.view.ms(180); easing.type: Easing.OutCubic } }
  // Starts low and settles upwards as the overview opens.
  property real entrance: view.ready || !view.motion ? 0 : -Style.space(28)
  Behavior on entrance { NumberAnimation { duration: tile.view.ms(280); easing.type: Easing.OutCubic } }
  readonly property real lift: raise + entrance
    + (view.motion && view.config.float && !minimized && !dragging ? Math.sin(view.drift + x * 0.011 + y * 0.007) * Style.space(5) : 0)
  readonly property real elevation: minimized ? 0 : Math.max(0, Math.min(1, (lift + Style.space(6)) / Style.space(26)))

  // The shadow left on the floor.
  RectangularShadow {
    visible: !tile.dragging
    width: parent.width * (0.86 - 0.1 * tile.elevation)
    height: Style.space(14)
    anchors.horizontalCenter: parent.horizontalCenter
    y: parent.height + Style.space(6)
    radius: height / 2
    blur: Style.space(22) + Style.space(14) * tile.elevation
    color: Qt.rgba(0, 0, 0, tile.minimized ? 0.4 : 0.85 - 0.3 * tile.elevation)
  }

  Item {
    id: card
    width: parent.width
    height: parent.height
    y: tile.dragging ? 0 : -tile.lift
    scale: tile.current && !tile.dragging ? 1.045 : 1
    // What is left behind while its window is being carried.
    opacity: tile.dragging ? 0.3 : 1
    Behavior on scale { NumberAnimation { duration: tile.view.ms(140); easing.type: Easing.OutCubic } }

    RectangularShadow {
      anchors.fill: parent
      radius: tile.view.radius
      blur: Style.space(tile.minimized ? 20 : 44) + Style.space(30) * tile.elevation
      offset: Qt.vector2d(0, Style.space(tile.minimized ? 6 : 18) + Style.space(14) * tile.elevation)
      color: Qt.rgba(0, 0, 0, 0.6)
    }

    // A halo, so a dark window still stands off a dark background.
    RectangularShadow {
      anchors.fill: parent
      radius: tile.view.radius
      blur: Style.space(tile.current ? 44 : 30)
      color: tile.current ? Util.alpha(Commons.Color.accent, 0.5)
        : Util.alpha(Commons.Color.foreground, tile.minimized ? 0.04 : 0.13)
    }

    Item {
      id: face
      anchors.fill: parent
      layer.enabled: true
      layer.smooth: true
      layer.effect: MultiEffect {
        maskEnabled: true
        maskSource: rounded
        maskThresholdMin: 0.5
        maskSpreadAtMin: 1
      }

      Rectangle {
        anchors.fill: parent
        gradient: Gradient {
          GradientStop { position: 0; color: Qt.tint(Commons.Color.background, Util.alpha(Commons.Color.foreground, 0.12)) }
          GradientStop { position: 1; color: Commons.Color.background }
        }
      }

      // Some windows give no picture; their icon stands in, and says so.
      Column {
        anchors.centerIn: parent
        visible: !preview.hasContent
        spacing: Style.space(10)

        Image {
          anchors.horizontalCenter: parent.horizontalCenter
          width: Math.max(1, Math.min(face.width, face.height) * 0.4)
          height: width
          sourceSize: Qt.size(width, height)
          source: tile.window ? tile.window.icon : ""
        }
        Text {
          anchors.horizontalCenter: parent.horizontalCenter
          visible: !tile.small && retry.tries >= 5
          textFormat: Text.PlainText
          text: "󰈉  " + tile.view.strings.t("preview.none")
          color: Util.alpha(Commons.Color.foreground, 0.55)
          font.family: Style.font.family
          font.pixelSize: Style.font.bodySmall
        }
      }

      ScreencopyView {
        id: preview
        anchors.centerIn: parent
        constraintSize: Qt.size(face.width, face.height)
        captureSource: tile.window ? tile.window.toplevel : null
        live: true
        opacity: tile.minimized ? 0.5 : 1
      }

      // A capture can fail on its first try, so ask a few more times.
      Timer {
        id: retry
        property int tries: 0
        interval: 350
        repeat: true
        running: !preview.hasContent && !!tile.window && tries < 5
        onTriggered: {
          tries++
          preview.captureSource = null
          preview.captureSource = Qt.binding(function() { return tile.window ? tile.window.toplevel : null })
        }
      }
    }

    Rectangle {
      id: rounded
      anchors.fill: parent
      radius: tile.view.radius
      visible: false
      layer.enabled: true
    }

    Rectangle {
      anchors.fill: parent
      radius: tile.view.radius
      color: "transparent"
      border.width: tile.current ? Style.space(3) : tile.recent ? Style.space(2) : 1
      border.color: tile.current ? Commons.Color.accent
        : tile.recent ? Util.alpha(Commons.Color.accent, 0.75) : Util.alpha(Commons.Color.foreground, 0.28)
    }

    // The workspace: a color to scan by and a number to read.
    Rectangle {
      readonly property int slot: tile.window && tile.window.origin >= 1 ? (tile.window.origin - 1) % 10 + 1 : 0
      // A window on a special workspace has no number, so it is named.
      readonly property string special: !tile.window || slot ? ""
        : tile.window.workspaceName === "special:scratchpad" ? tile.view.strings.t("scratchpad")
        : tile.window.workspaceName.replace("special:", "")
      visible: !!tile.window
      anchors { left: parent.left; bottom: parent.bottom; margins: Style.space(8) }
      LayoutMirroring.enabled: Commons.I18n.rightToLeft
      LayoutMirroring.childrenInherit: true
      width: chip.width + Style.space(14)
      height: chip.height + Style.space(8)
      radius: Math.min(height / 2, tile.view.radius)
      color: Util.alpha(Commons.Color.background, 0.85)

      Row {
        id: chip
        anchors.centerIn: parent
        spacing: Style.space(5)

        Rectangle {
          anchors.verticalCenter: parent.verticalCenter
          width: Style.space(8)
          height: width
          radius: width / 2
          color: parent.parent.slot ? Qt.hsla((0.55 + parent.parent.slot * 0.137) % 1, 0.7, 0.62, 1) : Commons.Color.foreground
        }
        Text {
          textFormat: Text.PlainText
          text: {
            var number = parent.parent.slot ? Commons.I18n.formatNumber(parent.parent.slot) : parent.parent.special
            if (!tile.minimized || tile.small) return number
            return [tile.view.strings.t("minimized"), number].filter(String).join(" · ")
          }
          visible: text !== ""
          color: Commons.Color.foreground
          font.family: Style.font.family
          font.pixelSize: Style.font.bodySmall
        }
      }
    }

    Rectangle {
      visible: tile.recent && !tile.small
      anchors { horizontalCenter: parent.horizontalCenter; verticalCenter: parent.top }
      width: recentText.implicitWidth + Style.space(18)
      height: recentText.implicitHeight + Style.space(6)
      radius: Math.min(height / 2, tile.view.radius)
      color: Commons.Color.accent

      Text {
        id: recentText
        anchors.centerIn: parent
        textFormat: Text.PlainText
        text: tile.view.strings.t("recent")
        color: Commons.Color.background
        font.family: Style.font.family
        font.pixelSize: Style.font.bodySmall
        font.bold: true
      }
    }
  }

  MouseArea {
    id: area
    anchors.fill: parent
    hoverEnabled: true
    preventStealing: true
    cursorShape: tile.dragging ? Qt.ClosedHandCursor : Qt.PointingHandCursor
    acceptedButtons: Qt.LeftButton | Qt.MiddleButton
    onPressed: function(mouse) {
      tile.moved = false
      tile.press = mapToItem(tile.view.contentItem_, mouse.x, mouse.y)
    }
    onPositionChanged: function(mouse) {
      var at = mapToItem(tile.view.contentItem_, mouse.x, mouse.y)
      if (pressedButtons & Qt.LeftButton) {
        var dx = at.x - tile.press.x
        var dy = at.y - tile.press.y
        if (!tile.moved && Math.abs(dx) + Math.abs(dy) < Style.space(14)) return
        tile.moved = true
        tile.view.service.drag(tile.window, tile.view.originX + at.x, tile.view.originY + at.y)
      } else {
        // Only a moving pointer selects, not a card sliding under a still one.
        tile.view.touched = true
        tile.view.selected = tile.key
      }
    }
    onReleased: if (tile.dragging) tile.view.service.drop()
    onCanceled: if (tile.dragging) tile.view.service.dragged = null
    onClicked: function(mouse) {
      if (tile.moved || !tile.window) return
      if (mouse.button === Qt.MiddleButton) tile.window.toplevel.close()
      else tile.view.service.activate(tile.window)
    }
  }

  // Appears with the pointer, since middle-click is easy to miss. It sits just
  // inside the card's corner and follows the card as it lifts and grows.
  Rectangle {
    readonly property real inset: Style.space(8)
    readonly property real growX: tile.width * (card.scale - 1) / 2
    readonly property real growY: tile.height * (card.scale - 1) / 2

    // Faded out rather than hidden, so it can tell when the pointer reaches it.
    visible: !tile.view.service.dragged && !tile.small
    opacity: area.containsMouse || closer.containsMouse ? 1 : 0
    width: Style.space(28)
    height: width
    x: Commons.I18n.rightToLeft ? inset - growX : tile.width - width - inset + growX
    y: inset - growY - tile.lift
    radius: Math.min(width / 2, tile.view.radius)
    color: closer.containsMouse ? Commons.Color.urgent : Util.alpha(Commons.Color.background, 0.95)
    border.width: 1
    border.color: Util.alpha(Commons.Color.foreground, 0.35)

    // Drawn rather than typed: an icon glyph sits off-center in its box.
    Repeater {
      model: [45, -45]

      Rectangle {
        required property int modelData
        anchors.centerIn: parent
        width: Math.round(parent.width * 0.46)
        height: Style.space(2)
        radius: height / 2
        rotation: modelData
        antialiasing: true
        color: closer.containsMouse ? Commons.Color.background : Commons.Color.foreground
      }
    }
    MouseArea {
      id: closer
      anchors.fill: parent
      hoverEnabled: true
      cursorShape: Qt.PointingHandCursor
      onClicked: if (tile.window) tile.window.toplevel.close()
    }
  }
}
