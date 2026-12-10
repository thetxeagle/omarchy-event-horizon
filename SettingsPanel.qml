import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Basic as Basic
import QtQuick.Dialogs
import QtQuick.Layouts
import Quickshell
import qs.Commons as Commons
import "Settings.js" as Settings

Item {
  id: root

  property var shell: null
  property bool opened: false
  property string selectedAvatar: ""
  property var selectedAvatarCrop: null
  property string message: ""
  property bool failed: false
  readonly property string pluginId: "thetxeagle.frosted-lock"
  readonly property string home: Quickshell.env("HOME")

  function open() {
    if (opened) return
    opened = true
    message = ""
    failed = false
    if (config.ready) loadForm()
    Qt.callLater(displayName.forceActiveFocus)
  }

  function close() {
    cropDialog.close()
    opened = false
  }

  function requestClose() {
    if (!opened) return
    if (shell && typeof shell.hide === "function" && shell.hide(pluginId)) return
    close()
  }

  function loadForm() {
    const values = config.values
    displayName.text = values.displayName
    selectedAvatar = values.avatarPath
    selectedAvatarCrop = values.avatarCrop
    timeout.text = values.blankDelaySeconds === null ? "" : String(values.blankDelaySeconds)
    weatherEnabled.checked = values.weatherEnabled
    weatherLocation.text = values.weatherLocation
  }

  function save() {
    if (!config.ready || (timeout.text !== "" && !timeout.acceptableInput)) return
    failed = false
    message = ""
    config.write({
      displayName: displayName.text,
      avatarPath: selectedAvatar,
      avatarCrop: selectedAvatarCrop,
      blankDelaySeconds: timeout.text === "" ? null : Number(timeout.text),
      weatherEnabled: weatherEnabled.checked,
      weatherLocation: weatherLocation.text
    })
    // FileView writes synchronously and emits no signal for unchanged text.
    if (!failed) message = settingsStrings.t("settings.saved")
  }

  SettingsFile {
    id: config
    onReadyChanged: if (ready && root.opened) root.loadForm()
    onSaveFailed: {
      root.failed = true
      root.message = settingsStrings.t("settings.saveFailed")
    }
  }

  Commons.Translations {
    id: settingsStrings
    directory: Qt.resolvedUrl("i18n")
  }

  FloatingWindow {
    id: window
    title: settingsStrings.t("settings.title")
    visible: root.opened
    color: Commons.Color.popups.background
    implicitWidth: 568
    implicitHeight: 625
    minimumSize: Qt.size(380, 350)

    onClosed: if (root.opened) Qt.callLater(root.requestClose)

    Shortcut {
      sequence: "Escape"
      enabled: window.visible && !imagePicker.visible && !cropDialog.visible
      onActivated: root.requestClose()
    }

    Control {
      id: settingsSurface
      anchors.top: parent.top
      anchors.bottom: parent.bottom
      anchors.horizontalCenter: parent.horizontalCenter
      anchors.margins: 24
      width: Math.max(0, Math.min(parent.width - 48, 570))
      palette.window: Commons.Color.popups.background
      palette.windowText: Commons.Color.popups.text
      palette.text: Commons.Color.popups.text
      palette.buttonText: Commons.Color.popups.text
      palette.button: Qt.tint(Commons.Color.popups.background, Qt.alpha(Commons.Color.popups.text, 0.12))
      palette.base: Qt.tint(Commons.Color.popups.background, Qt.alpha(Commons.Color.popups.text, 0.08))
      palette.placeholderText: Qt.alpha(Commons.Color.popups.text, 0.68)
      palette.highlight: Commons.Color.accent
      palette.highlightedText: Commons.Color.background

      ScrollView {
        id: formScroll
        anchors.fill: parent
        anchors.bottomMargin: footer.height + 16
        contentWidth: availableWidth
        clip: true

        ColumnLayout {
          width: formScroll.availableWidth
          spacing: 10

          SectionTitle { text: settingsStrings.t("settings.profile") }

          FieldLabel { text: settingsStrings.t("settings.displayName") }
          SettingsField {
            id: displayName
            Layout.fillWidth: true
            placeholderText: settingsStrings.t("settings.defaultName")
            maximumLength: 80
            selectByMouse: true
            Accessible.name: settingsStrings.t("settings.displayName")
          }

          FieldLabel { text: settingsStrings.t("settings.profileImage") }
          RowLayout {
            Layout.fillWidth: true
            spacing: 12

            ProfileAvatar {
              Layout.preferredWidth: 46
              Layout.preferredHeight: 46
              source: root.opened ? Settings.localFileUrl(root.selectedAvatar || root.home + "/.face") : ""
              crop: root.selectedAvatarCrop
              visible: status === Image.Ready
            }

            FieldLabel {
              Layout.fillWidth: true
              text: root.selectedAvatar ? root.selectedAvatar.split("/").pop() : settingsStrings.t("settings.defaultImage")
              elide: Text.ElideMiddle
            }

            SettingsButton {
              text: settingsStrings.t("settings.chooseImage")
              onClicked: imagePicker.open()
            }

            SettingsButton {
              text: settingsStrings.t("settings.reset")
              enabled: root.selectedAvatar !== ""
              onClicked: {
                root.selectedAvatar = ""
                root.selectedAvatarCrop = null
              }
            }
          }

          SectionTitle { text: settingsStrings.t("settings.weather") }
          Basic.CheckBox {
            id: weatherEnabled
            text: settingsStrings.t("settings.enableWeather")
          }

          FieldLabel {
            Layout.fillWidth: true
            text: settingsStrings.t("settings.weatherPrivacy")
            wrapMode: Text.WordWrap
          }

          FieldLabel { text: settingsStrings.t("settings.weatherLocation") }
          SettingsField {
            id: weatherLocation
            Layout.fillWidth: true
            enabled: weatherEnabled.checked
            placeholderText: settingsStrings.t("settings.omarchyLocation")
            maximumLength: 256
            selectByMouse: true
            Accessible.name: settingsStrings.t("settings.weatherLocation")
          }

          SectionTitle { text: settingsStrings.t("settings.display") }
          FieldLabel { text: settingsStrings.t("settings.timeout") }
          SettingsField {
            id: timeout
            Layout.fillWidth: true
            placeholderText: settingsStrings.t("settings.defaultTimeout")
            maximumLength: 7
            inputMethodHints: Qt.ImhDigitsOnly
            validator: IntValidator { bottom: 0; top: Settings.maximumTimeout }
            Accessible.name: settingsStrings.t("settings.timeout")
          }

          FieldLabel {
            Layout.fillWidth: true
            text: settingsStrings.t("settings.timeoutHint")
            wrapMode: Text.WordWrap
          }
        }
      }

      RowLayout {
        id: footer
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom

        FieldLabel {
          Layout.fillWidth: true
          text: root.message
          color: root.failed ? Commons.Color.urgent : Commons.Color.popups.text
          wrapMode: Text.WordWrap
        }

        SettingsButton {
          text: settingsStrings.t("settings.close")
          onClicked: root.requestClose()
        }

        SettingsButton {
          text: settingsStrings.t("settings.save")
          highlighted: true
          enabled: config.ready && (timeout.text === "" || timeout.acceptableInput)
          onClicked: root.save()
        }
      }
    }

    AvatarCropDialog {
      id: cropDialog
      parent: settingsSurface.Overlay.overlay || settingsSurface
      strings: settingsStrings
      onImageSelected: function(path, crop) {
        root.selectedAvatar = path
        root.selectedAvatarCrop = crop
      }
    }

    FileDialog {
      id: imagePicker
      title: settingsStrings.t("settings.chooseImage")
      fileMode: FileDialog.OpenFile
      nameFilters: [settingsStrings.t("settings.imageFilter")]
      currentFolder: Settings.localFileUrl(root.home)
      options: FileDialog.DontUseNativeDialog
      onAccepted: {
        const path = Settings.localImagePath(selectedFile)
        if (path) Qt.callLater(cropDialog.choose, path)
      }
    }
  }

  component SettingsField: Basic.TextField {
    implicitHeight: 34
    leftPadding: 10
  }

  component SettingsButton: Basic.Button {
    implicitHeight: 32
    leftPadding: 12
    rightPadding: 12
    contentItem: Label {
      textFormat: Text.PlainText
      text: parent.text
      color: parent.highlighted && parent.enabled ? Commons.Color.background : Commons.Color.popups.text
      horizontalAlignment: Text.AlignHCenter
      verticalAlignment: Text.AlignVCenter
    }
  }

  component FieldLabel: Label {
    color: Commons.Color.popups.text
    textFormat: Text.PlainText
  }

  component SectionTitle: FieldLabel {
    Layout.topMargin: 8
    font.pixelSize: 17
    font.bold: true
  }
}
