import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// A titled group of settings, set off from the one above by a rule.
Column {
  id: root

  property string title: ""

  spacing: Style.space(12)

  Rectangle {
    width: parent.width
    height: 1
    color: Util.alpha(Commons.Color.popups.text, 0.14)
  }
  PanelSectionHeader {
    text: root.title
    foreground: Commons.Color.popups.text
    fontSize: Style.font.bodySmall
  }
}
