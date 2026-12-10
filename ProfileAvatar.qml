import QtQuick
import Qt5Compat.GraphicalEffects
import qs.Commons as Commons

Item {
  id: root

  property url source
  property var crop: null
  property real borderWidth: 1
  readonly property alias status: photo.status
  readonly property real aspectRatio: photo.status === Image.Ready && photo.implicitHeight > 0
    ? photo.implicitWidth / photo.implicitHeight : 1
  readonly property real cropWidth: crop ? Math.min(1, 1 / aspectRatio) / crop.zoom : 1
  readonly property real cropHeight: crop ? Math.min(1, aspectRatio) / crop.zoom : 1
  readonly property real cropX: crop ? Math.min(1 - cropWidth, Math.max(0, crop.x - cropWidth / 2)) : 0
  readonly property real cropY: crop ? Math.min(1 - cropHeight, Math.max(0, crop.y - cropHeight / 2)) : 0

  Rectangle {
    anchors.fill: parent
    radius: width / 2
    color: Commons.Color.background
    border.width: root.borderWidth
    border.color: Qt.alpha(Commons.Color.accent, 0.65)
    antialiasing: true
  }

  Item {
    id: viewport
    anchors.fill: parent
    anchors.margins: root.borderWidth + 2
    clip: true
    visible: false

    Image {
      id: photo

      // Fit the original rectangle inside the circle so all of its corners remain visible.
      readonly property real fitHeight: viewport.height / Math.hypot(root.aspectRatio, 1)

      source: root.source
      x: root.crop ? -root.cropX * width : (viewport.width - width) / 2
      y: root.crop ? -root.cropY * height : (viewport.height - height) / 2
      width: root.crop ? viewport.width / root.cropWidth : fitHeight * root.aspectRatio
      height: root.crop ? viewport.height / root.cropHeight : fitHeight
      sourceSize: Qt.size(1536, 1536)
      fillMode: Image.PreserveAspectFit
      autoTransform: true
      asynchronous: true
    }
  }

  OpacityMask {
    anchors.fill: viewport
    source: viewport
    maskSource: Rectangle {
      width: viewport.width
      height: viewport.height
      radius: width / 2
      antialiasing: true
    }
    visible: photo.status === Image.Ready
  }
}
