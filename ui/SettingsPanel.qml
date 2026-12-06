import QtQuick
import Quickshell
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "../lib/OverviewModel.js" as Model

// The settings card shown over the overview, so a change is seen as it is made.
Rectangle {
  id: root

  property var config
  property var strings
  // Which tab is open: the everyday settings or the finer ones.
  property bool advanced: false

  // A change to show at once; `save` also writes it to shell.json.
  signal changed(string key, var value, bool save)
  signal reset()
  signal closed()

  implicitHeight: column.implicitHeight + Style.space(40)
  LayoutMirroring.enabled: Commons.I18n.rightToLeft
  LayoutMirroring.childrenInherit: true
  color: Commons.Color.popups.background
  border.width: 1
  border.color: Util.alpha(Commons.Color.popups.text, 0.14)

  function percent(value) { return Commons.I18n.formatNumber(Math.round(value * 100)) + "%" }

  readonly property var displays: {
    var names = Quickshell.screens.map(function(screen) { return screen.name })
    // A display that is unplugged stays selectable while it is the choice.
    if (config.monitor && names.indexOf(config.monitor) < 0) names.push(config.monitor)
    return [{ value: "", label: strings.t("settings.allDisplays") }].concat(
      names.map(function(name) { return { value: name, label: name } }))
  }

  MouseArea { anchors.fill: parent }

  Flickable {
    anchors.fill: parent
    anchors.margins: Style.space(20)
    contentHeight: column.implicitHeight
    boundsBehavior: Flickable.StopAtBounds
    clip: true

    Column {
      id: column
      width: parent.width
      spacing: Style.space(12)

      Item {
        width: parent.width
        height: close.implicitHeight

        Text {
          anchors.verticalCenter: parent.verticalCenter
          textFormat: Text.PlainText
          text: root.strings.t("settings.title")
          color: Commons.Color.popups.text
          font.family: Style.font.family
          font.pixelSize: Style.font.heading
          font.bold: true
        }
        Button {
          id: close
          anchors.right: parent.right
          iconText: "󰅖"
          onClicked: root.closed()
        }
      }

      ButtonGroup {
        options: [{ value: "basic", label: root.strings.t("settings.basic") },
          { value: "advanced", label: root.strings.t("settings.advanced") }]
        value: root.advanced ? "advanced" : "basic"
        foreground: Commons.Color.popups.text
        focusable: false
        onChanged: function(value) { root.advanced = value === "advanced" }
      }

      SettingSection {
        width: parent.width
        visible: !root.advanced
        title: root.strings.t("section.corner")

        // A dropdown assigns its own value when picked from, so the setting is
        // pushed into it with Binding, which survives that.
        Dropdown {
          id: display
          width: parent.width
          label: root.strings.t("settings.display")
          options: root.displays
          onChanged: function(value) { root.changed("monitor", value, true) }
          Binding { target: display; property: "value"; value: root.config.monitor }
        }

        Dropdown {
          id: corner
          width: parent.width
          label: root.strings.t("settings.corner")
          options: Model.CORNERS.map(function(name) { return { value: name, label: root.strings.t("corner." + name) } })
          onChanged: function(value) { root.changed("corner", value, true) }
          Binding { target: corner; property: "value"; value: root.config.corner }
        }
      }

      SettingSection {
        width: parent.width
        visible: !root.advanced
        title: root.strings.t("section.windows")

        Dropdown {
          id: action
          width: parent.width
          label: root.strings.t("settings.action")
          options: Model.ACTIONS.map(function(name) { return { value: name, label: root.strings.t("action." + name) } })
          onChanged: function(value) { root.changed("action", value, true) }
          Binding { target: action; property: "value"; value: root.config.action }
        }

        // Cards are laid out again for each size, so this one applies on release.
        SettingSlider {
          width: parent.width
          label: root.strings.t("settings.cardSize")
          display: root.percent(liveValue)
          minimum: 0.2; maximum: 0.7; step: 0.02
          value: root.config.cardSize
          onCommitted: function(value) { root.changed("cardSize", value, true) }
        }

        SettingSwitch {
          width: parent.width
          label: root.strings.t("settings.belowBar")
          checked: root.config.belowBar
          onToggled: root.changed("belowBar", !root.config.belowBar, true)
        }

        SettingSwitch {
          width: parent.width
          label: root.strings.t("settings.strip")
          checked: root.config.strip
          onToggled: root.changed("strip", !root.config.strip, true)
        }
      }

      SettingSection {
        width: parent.width
        visible: !root.advanced
        title: root.strings.t("section.background")

        SettingSwitch {
          width: parent.width
          label: root.strings.t("settings.blur")
          checked: root.config.blur
          onToggled: root.changed("blur", !root.config.blur, true)
        }

        SettingSwitch {
          width: parent.width
          visible: root.config.blur
          label: root.strings.t("settings.hideWindows")
          checked: root.config.hideWindows
          onToggled: root.changed("hideWindows", !root.config.hideWindows, true)
        }

        SettingSlider {
          width: parent.width
          label: root.strings.t("settings.dim")
          display: root.percent(liveValue)
          minimum: 0; maximum: 1; step: 0.05
          value: root.config.dim
          onPreviewed: function(value) { root.changed("dim", value, false) }
          onCommitted: function(value) { root.changed("dim", value, true) }
        }
      }

      SettingSection {
        width: parent.width
        visible: !root.advanced
        title: root.strings.t("section.motion")

        SettingSwitch {
          width: parent.width
          label: root.strings.t("settings.reducedMotion")
          checked: root.config.reducedMotion
          onToggled: root.changed("reducedMotion", !root.config.reducedMotion, true)
        }
      }

      SettingSection {
        width: parent.width
        visible: root.advanced
        title: root.strings.t("section.corner")

        SettingSlider {
          width: parent.width
          label: root.strings.t("settings.delay")
          display: root.strings.t("settings.ms").arg(Commons.I18n.formatNumber(Math.round(liveValue)))
          minimum: 0; maximum: 2000; step: 20; integer: true
          value: root.config.delay
          onCommitted: function(value) { root.changed("delay", Math.round(value), true) }
        }

        SettingSlider {
          width: parent.width
          label: root.strings.t("settings.size")
          display: root.strings.t("settings.px").arg(Commons.I18n.formatNumber(Math.round(liveValue)))
          minimum: 1; maximum: 40; step: 1; integer: true
          value: root.config.size
          onCommitted: function(value) { root.changed("size", Math.round(value), true) }
        }

        SettingSwitch {
          width: parent.width
          label: root.strings.t("settings.fullscreen")
          checked: root.config.fullscreen
          onToggled: root.changed("fullscreen", !root.config.fullscreen, true)
        }
      }

      SettingSection {
        width: parent.width
        visible: root.advanced
        title: root.strings.t("section.look")

        SettingSlider {
          width: parent.width
          label: root.strings.t("settings.stripGap")
          display: root.strings.t("settings.px").arg(Commons.I18n.formatNumber(Math.round(liveValue)))
          minimum: 0; maximum: 300; step: 5; integer: true
          value: root.config.stripGap
          onCommitted: function(value) { root.changed("stripGap", Math.round(value), true) }
        }

        SettingSwitch {
          width: parent.width
          label: root.strings.t("settings.themeCorners")
          checked: root.config.radius < 0
          onToggled: root.changed("radius", root.config.radius < 0 ? 12 : -1, true)
        }

        SettingSlider {
          visible: root.config.radius >= 0
          width: parent.width
          label: root.strings.t("settings.radius")
          display: root.strings.t("settings.px").arg(Commons.I18n.formatNumber(Math.round(liveValue)))
          minimum: 0; maximum: 32; step: 1; integer: true
          value: Math.max(0, root.config.radius)
          onPreviewed: function(value) { root.changed("radius", Math.round(value), false) }
          onCommitted: function(value) { root.changed("radius", Math.round(value), true) }
        }

        SettingSlider {
          width: parent.width
          label: root.strings.t("settings.brightness")
          display: (liveValue > 0.005 ? "+" : "") + root.percent(liveValue)
          minimum: -0.5; maximum: 0.5; step: 0.05
          value: root.config.brightness
          onPreviewed: function(value) { root.changed("brightness", value, false) }
          onCommitted: function(value) { root.changed("brightness", value, true) }
        }
      }

      SettingSection {
        width: parent.width
        visible: root.advanced && !root.config.reducedMotion
        title: root.strings.t("section.motion")

        SettingSwitch {
          width: parent.width
          label: root.strings.t("settings.float")
          checked: root.config.float
          onToggled: root.changed("float", !root.config.float, true)
        }
      }

      Button {
        width: parent.width
        text: root.strings.t("settings.reset")
        bordered: true
        onClicked: root.reset()
      }
    }
  }
}
