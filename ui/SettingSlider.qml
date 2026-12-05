import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// A labelled slider with its value beside the label. `previewed` follows the
// drag and `committed` fires once it ends.
Column {
  id: root

  property string label: ""
  property string display: ""
  property alias value: slider.value
  property alias liveValue: slider.liveValue
  property alias minimum: slider.minimum
  property alias maximum: slider.maximum
  property alias step: slider.step
  property alias integer: slider.integer

  signal previewed(real value)
  signal committed(real value)

  spacing: Style.space(2)

  Item {
    width: parent.width
    height: name.implicitHeight

    Text {
      id: name
      anchors.left: parent.left
      textFormat: Text.PlainText
      text: root.label
      color: Commons.Color.popups.text
      font.family: Style.font.family
      font.pixelSize: Style.font.body
    }
    Text {
      anchors.right: parent.right
      textFormat: Text.PlainText
      text: root.display
      color: Util.alpha(Commons.Color.popups.text, 0.6)
      font.family: Style.font.family
      font.pixelSize: Style.font.body
    }
  }

  PanelSlider {
    id: slider
    width: parent.width
    trackColor: Util.alpha(Commons.Color.popups.text, 0.18)
    fillColor: Commons.Color.accent
    knobColor: Commons.Color.popups.text
    onMoved: function(next) { root.previewed(next) }
    onReleased: function(next) { root.committed(next) }
  }
}
