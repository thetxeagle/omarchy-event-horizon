import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Basic as Basic
import QtQuick.Layouts
import qs.Commons as Commons
import "Settings.js" as Settings

Basic.Dialog {
  id: root

  required property var strings
  property string imagePath: ""
  property real centerX: 0.5
  property real centerY: 0.5

  signal imageSelected(string path, var crop)

  modal: true
  focus: true
  onOpened: preview.forceActiveFocus()
  anchors.centerIn: parent
  width: Math.min(420, parent.width - 24)
  padding: 18
  palette.windowText: Commons.Color.popups.text
  palette.buttonText: Commons.Color.popups.text
  palette.button: Qt.tint(Commons.Color.popups.background, Qt.alpha(Commons.Color.popups.text, 0.12))
  palette.highlight: Commons.Color.accent
  palette.highlightedText: Commons.Color.background

  function choose(path) {
    imagePath = path
    centerX = 0.5
    centerY = 0.5
    zoom.value = 1
    open()
  }

  function moveCrop(dx, dy) {
    const w = preview.cropWidth
    const h = preview.cropHeight
    centerX = Math.max(w / 2, Math.min(1 - w / 2, preview.cropX + w / 2 + dx * w / preview.width))
    centerY = Math.max(h / 2, Math.min(1 - h / 2, preview.cropY + h / 2 + dy * h / preview.height))
  }

  function select(crop) {
    if (preview.status !== Image.Ready) return
    imageSelected(imagePath, crop)
    close()
  }

  background: Rectangle {
    color: Commons.Color.popups.background
    border.color: Qt.alpha(Commons.Color.accent, 0.55)
    radius: 10
  }

  contentItem: ColumnLayout {
    spacing: 12

    Label {
      Layout.fillWidth: true
      text: root.strings.t("settings.cropTitle")
      color: Commons.Color.popups.text
      font.pixelSize: 19
      font.bold: true
      textFormat: Text.PlainText
    }

    Label {
      Layout.fillWidth: true
      text: root.strings.t("settings.cropHelp")
      color: Commons.Color.popups.text
      wrapMode: Text.WordWrap
      textFormat: Text.PlainText
    }

    ProfileAvatar {
      id: preview
      Layout.alignment: Qt.AlignHCenter
      Layout.preferredWidth: Math.max(72, Math.min(220, root.availableWidth, root.parent.height - 242))
      Layout.preferredHeight: Layout.preferredWidth
      source: root.visible ? Settings.localFileUrl(root.imagePath) : ""
      crop: ({ x: root.centerX, y: root.centerY, zoom: zoom.value })
      activeFocusOnTab: status === Image.Ready
      Accessible.name: root.strings.t("settings.cropTitle")

      Keys.onPressed: function(event) {
        if (event.key === Qt.Key_Left) root.moveCrop(-8, 0)
        else if (event.key === Qt.Key_Right) root.moveCrop(8, 0)
        else if (event.key === Qt.Key_Up) root.moveCrop(0, -8)
        else if (event.key === Qt.Key_Down) root.moveCrop(0, 8)
        else return
        event.accepted = true
      }

      MouseArea {
        anchors.fill: parent
        enabled: preview.status === Image.Ready
        cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
        property point lastPosition

        onPressed: function(mouse) {
          preview.forceActiveFocus()
          lastPosition = Qt.point(mouse.x, mouse.y)
        }
        onPositionChanged: function(mouse) {
          if (pressed) {
            root.moveCrop(lastPosition.x - mouse.x, lastPosition.y - mouse.y)
            lastPosition = Qt.point(mouse.x, mouse.y)
          }
        }
      }

      Label {
        anchors.centerIn: parent
        visible: preview.status === Image.Error
        width: parent.width - 16
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.WordWrap
        textFormat: Text.PlainText
        text: root.strings.t("settings.cropImageError")
        color: Commons.Color.popups.text
      }
    }

    RowLayout {
      Layout.fillWidth: true

      Label {
        text: root.strings.t("settings.cropZoom")
        color: Commons.Color.popups.text
        textFormat: Text.PlainText
      }

      Basic.Slider {
        id: zoom

        Layout.fillWidth: true
        enabled: preview.status === Image.Ready
        from: 1
        to: Settings.maximumAvatarZoom
        stepSize: 0.05
        Accessible.name: root.strings.t("settings.cropZoom")
      }
    }

    Flow {
      Layout.fillWidth: true
      layoutDirection: Qt.RightToLeft
      spacing: 8

      Basic.Button {
        id: useCrop
        text: root.strings.t("settings.useCrop")
        highlighted: enabled
        enabled: preview.status === Image.Ready
        onClicked: root.select(preview.crop)

        contentItem: Label {
          text: useCrop.text
          font: useCrop.font
          textFormat: Text.PlainText
          color: useCrop.enabled ? Commons.Color.background : Commons.Color.popups.text
          horizontalAlignment: Text.AlignHCenter
          verticalAlignment: Text.AlignVCenter
        }
      }

      Basic.Button {
        text: root.strings.t("settings.useOriginal")
        enabled: preview.status === Image.Ready
        onClicked: root.select(null)
      }

      Basic.Button {
        text: root.strings.t("settings.cancelCrop")
        onClicked: root.close()
      }
    }
  }
}
