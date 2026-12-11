import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Basic as Basic
import qs.Commons as Commons

Basic.Button {
  id: root

  readonly property color buttonFill: enabled && highlighted
    ? Commons.Color.accent
    : Qt.tint(Commons.Color.popups.background, Qt.alpha(Commons.Color.popups.text, 0.12))

  implicitHeight: 34
  leftPadding: 12
  rightPadding: 12
  hoverEnabled: true

  background: Rectangle {
    implicitWidth: 100
    radius: 6
    color: root.down
      ? Qt.tint(root.buttonFill, Qt.alpha(Commons.Color.popups.background, 0.24))
      : root.hovered ? Qt.tint(root.buttonFill, Qt.alpha(Commons.Color.popups.text, 0.1)) : root.buttonFill
    border.color: root.visualFocus ? Commons.Color.popups.text : Qt.alpha(Commons.Color.popups.text, 0.2)
    opacity: root.enabled ? 1 : 0.45
  }

  contentItem: Label {
    text: root.text
    font: root.font
    textFormat: Text.PlainText
    color: root.enabled && root.highlighted ? Commons.Color.background : Commons.Color.popups.text
    opacity: root.enabled ? 1 : 0.45
    horizontalAlignment: Text.AlignHCenter
    verticalAlignment: Text.AlignVCenter
  }
}
