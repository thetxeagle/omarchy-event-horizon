import QtQuick
import Quickshell
import Quickshell.Io
import "Settings.js" as Settings

FileView {
  id: root

  readonly property string configHome: Quickshell.env("XDG_CONFIG_HOME") || (Quickshell.env("HOME") + "/.config")
  property var values: Settings.normalize(null)
  property bool ready: false

  path: configHome + "/omarchy/event-horizon.json"
  preload: true
  printErrors: false
  watchChanges: true
  atomicWrites: true
  blockWrites: true

  onLoaded: {
    values = Settings.parse(text())
    ready = true
  }
  onLoadFailed: {
    values = Settings.normalize(null)
    ready = true
  }
  onFileChanged: reload()
  onSaved: values = Settings.parse(text())

  function write(next) {
    setText(JSON.stringify(Settings.normalize(next), null, 2) + "\n")
  }
}
