import QtQuick
import QtQuick.Effects
import Qt5Compat.GraphicalEffects

Item {
  id: root

  required property Item backdrop
  required property real radius
  required property real unit
  readonly property real blurPadding: 32 * unit

  // Session-lock surfaces own their wallpaper. Sample that layer so the same
  // glass works in the preview and in the compositor's secure lock surface.
  ShaderEffectSource {
    id: sample
    sourceItem: root.backdrop
    sourceRect: Qt.rect(root.x - root.blurPadding, root.y - root.blurPadding,
                        root.width + 2 * root.blurPadding, root.height + 2 * root.blurPadding)
    visible: false
  }

  Item {
    id: glass
    anchors.fill: parent
    clip: true
    layer.enabled: true
    visible: false

    MultiEffect {
      anchors.fill: parent
      anchors.margins: -root.blurPadding
      source: sample
      autoPaddingEnabled: false
      blurEnabled: true
      blur: 0.72
      blurMax: 44
    }
  }

  OpacityMask {
    anchors.fill: parent
    source: glass
    maskSource: Rectangle {
      width: root.width
      height: root.height
      radius: root.radius
      antialiasing: true
    }
  }
}
