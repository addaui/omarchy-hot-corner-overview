import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// A labelled switch, as light as the sliders around it. The whole row clicks.
Item {
  id: root

  property string label: ""
  property bool checked: false

  signal toggled()

  implicitHeight: Math.max(name.implicitHeight, control.implicitHeight)

  Text {
    id: name
    anchors { left: parent.left; right: control.left; rightMargin: Style.space(8); verticalCenter: parent.verticalCenter }
    elide: Text.ElideRight
    textFormat: Text.PlainText
    text: root.label
    color: Commons.Color.popups.text
    font.family: Style.font.family
    font.pixelSize: Style.font.body
  }
  ToggleSwitch {
    id: control
    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
    checked: root.checked
    interactive: false
    foreground: Commons.Color.popups.text
  }
  MouseArea {
    anchors.fill: parent
    cursorShape: Qt.PointingHandCursor
    onClicked: root.toggled()
  }
}
