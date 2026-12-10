import QtQuick
import QtQuick.Effects
import Qt5Compat.GraphicalEffects
import Quickshell
import Quickshell.Io
import qs.Commons as Commons

Item {
  id: root

  property string backgroundPath: ""
  property int backgroundVersion: 0
  property bool fingerprintConfigured: false
  property bool authenticatingPassword: false
  property string failureMessage: ""
  property bool inputEnabled: true
  property bool loadBackground: true
  property string passwordText: ""
  property string displayName: ""
  property string configuredDisplayName: ""
  property string avatarPath: ""
  property string tagline: ""
  property var weatherSnapshot: null
  property bool passwordVisible: false

  readonly property string homeDirectory: Quickshell.env("HOME")
  readonly property string username: Quickshell.env("USER") || Quickshell.env("LOGNAME") || ""
  readonly property real shortEdge: Math.min(width, height)
  readonly property bool splitLayout: width >= 1.25 * height
  readonly property real unit: Math.min(2, Math.max(0.68, shortEdge / 1080), width / 370,
                                       height / (splitLayout ? 450 : 560))
  readonly property bool errorState: failureMessage.length > 0
  readonly property color errorColor: "#ff4057"
  readonly property color accent: Commons.Color.accent
  readonly property color outline: errorState ? errorColor : accent
  readonly property real cardRadius: 24 * unit
  readonly property real screenInset: 28 * unit
  readonly property var formatLocale: Qt.locale(Commons.I18n.formatLocale)

  signal submitPassword(string password)
  signal passwordTextEdited(string password)
  signal clearFailureRequested()
  signal wakeRequested()

  function fileUrl(path) {
    if (!path) return ""
    return "file://" + String(path).split("/").map(encodeURIComponent).join("/")
  }

  function forcePasswordFocus() {
    if (inputEnabled && !authenticatingPassword)
      passwordInput.forceActiveFocus()
  }

  onPasswordTextChanged: {
    if (passwordInput.text !== passwordText)
      passwordInput.text = passwordText
  }

  onInputEnabledChanged: {
    if (inputEnabled) {
      taglineProcess.running = true
      Qt.callLater(forcePasswordFocus)
    } else {
      passwordVisible = false
    }
  }

  Component.onCompleted: {
    passwordInput.text = passwordText
    taglineProcess.running = true
    displayNameProcess.running = true
    Qt.callLater(forcePasswordFocus)
  }

  Commons.Translations {
    id: strings
    directory: Qt.resolvedUrl("i18n")
  }

  FontLoader {
    id: passwordMarkFont
    source: Qt.resolvedUrl("assets/omarchy-password-mark.ttf")
  }

  SystemClock {
    id: clock
    precision: SystemClock.Minutes
  }

  Process {
    id: taglineProcess
    command: [
      "bash", "-c",
      "candidates=$(grep -Fvx -- \"$2\" \"$1\" || true); if [[ -n \"$candidates\" ]]; then printf '%s\\n' \"$candidates\" | shuf -n 1; else shuf -n 1 \"$1\"; fi",
      "tagline-picker",
      Qt.resolvedUrl("assets/taglines.txt").toString().replace(/^file:\/\//, ""),
      root.tagline
    ]
    stdout: StdioCollector {
      onStreamFinished: root.tagline = text.trim()
    }
  }

  Process {
    id: displayNameProcess
    command: ["bash", "-c", "if [[ -s \"$HOME/.displayName\" ]]; then cat \"$HOME/.displayName\"; fi"]
    stdout: StdioCollector {
      onStreamFinished: root.displayName = text.trim()
    }
  }

  // The compositor can move keyboard focus when a display returns from standby.
  Timer {
    interval: 250
    repeat: true
    running: root.inputEnabled && root.visible && !root.authenticatingPassword
    onTriggered: {
      if (!passwordInput.activeFocus)
        root.forcePasswordFocus()
    }
  }

  component Label: Text {
    textFormat: Text.PlainText
    font.family: Commons.Style.font.family
    color: Commons.Color.lock.text
  }

  Rectangle {
    id: backdrop
    anchors.fill: parent
    color: Commons.Color.background

    Image {
      id: wallpaper
      anchors.fill: parent
      source: root.loadBackground && root.backgroundPath
        ? root.fileUrl(root.backgroundPath) + "?v=" + root.backgroundVersion
        : ""
      fillMode: Image.PreserveAspectCrop
      asynchronous: true
      cache: false
      sourceSize.width: width
      sourceSize.height: height
    }

    MultiEffect {
      anchors.fill: wallpaper
      source: wallpaper
      autoPaddingEnabled: false
      blurEnabled: root.loadBackground && wallpaper.status === Image.Ready
      blur: 0.18
      blurMax: 32
      contrast: -0.02
    }

    Rectangle {
      anchors.fill: parent
      gradient: Gradient {
        GradientStop { position: 0.0; color: root.splitLayout ? "#140b1120" : "#b80b1120" }
        GradientStop {
          position: root.splitLayout ? 0.56 : 0.46
          color: root.splitLayout ? "#260b1120" : "#b80b1120"
        }
        GradientStop {
          position: root.splitLayout ? 0.82 : 0.68
          color: root.splitLayout ? "#b80b1120" : "#260b1120"
        }
        GradientStop { position: 1.0; color: root.splitLayout ? "#bd0b1120" : "#330b1120" }
      }
    }
  }

  Column {
    id: clockArea
    x: root.splitLayout ? 2 * root.screenInset : loginCard.x + 6 * root.unit
    y: root.splitLayout ? root.height - height - 2 * root.screenInset
      : Math.max(root.screenInset, (loginCard.y - height) / 2)
    width: root.splitLayout ? Math.min(loginCard.x - x - root.screenInset, 570 * root.unit)
      : loginCard.width - 12 * root.unit
    spacing: 5 * root.unit

    Label {
      id: clockTime
      width: weather.visible
        ? Math.min(parent.width, Math.max(1, weather.x - clockArea.x - 14 * root.unit))
        : parent.width
      text: clock.date.toLocaleTimeString(root.formatLocale, "h:mm AP")
      color: "#f8f9ff"
      font.pixelSize: (root.splitLayout ? 118 : 86) * root.unit
      font.weight: Font.DemiBold
      font.letterSpacing: -3 * root.unit
      fontSizeMode: Text.HorizontalFit
      minimumPixelSize: 28 * root.unit
    }

    Label {
      width: parent.width
      text: clock.date.toLocaleDateString(root.formatLocale, "dddd, dd MMMM")
      color: "#f8f9ff"
      font.pixelSize: 24 * root.unit
      wrapMode: Text.WordWrap
    }

    Label {
      width: parent.width
      topPadding: 12 * root.unit
      visible: root.tagline.length > 0
      text: root.tagline
      color: "#e5e8f3"
      font.pixelSize: 17 * root.unit
      wrapMode: Text.WordWrap
    }
  }

  Column {
    id: weather

    readonly property real age: root.weatherSnapshot
      ? clock.date.getTime() / 1000 - root.weatherSnapshot.savedAt : Infinity
    readonly property bool useFahrenheit: root.formatLocale.measurementSystem === Locale.ImperialUSSystem
    readonly property var icons: ({
      clear: "", partlyCloudy: "", overcast: "", fog: "",
      drizzle: "", rain: "", snow: "", thunderstorms: ""
    })
    readonly property string condition: root.weatherSnapshot ? root.weatherSnapshot.condition : ""

    visible: !!root.weatherSnapshot && age <= 45 * 60
    width: Math.min(195 * root.unit, clockArea.width * 0.40)
    x: root.splitLayout ? loginCard.x - width - 1.35 * root.screenInset
      : clockArea.x + clockArea.width - width
    y: clockArea.y + (clockTime.height - height) / 2
    spacing: 3 * root.unit

    Label {
      width: parent.width
      horizontalAlignment: Text.AlignRight
      text: {
        if (!root.weatherSnapshot) return ""
        const celsius = root.weatherSnapshot.temperatureC
        const temperature = Math.round(weather.useFahrenheit ? celsius * 9 / 5 + 32 : celsius)
        const icon = root.weatherSnapshot.night && weather.condition === "clear" ? ""
          : root.weatherSnapshot.night && weather.condition === "partlyCloudy" ? ""
          : (weather.icons[weather.condition] || "")
        const unit = weather.useFahrenheit ? "°F" : "°C"
        return icon + "  " + root.formatLocale.toString(temperature, "f", 0) + unit
      }
      color: "#f8f9ff"
      font.pixelSize: (root.splitLayout ? 30 : 23) * root.unit
      font.weight: Font.DemiBold
      fontSizeMode: Text.HorizontalFit
      minimumPixelSize: 12 * root.unit
    }

    Label {
      width: parent.width
      horizontalAlignment: Text.AlignRight
      text: weather.condition ? strings.t("weather." + weather.condition) : ""
      color: "#e5e8f3"
      font.pixelSize: (root.splitLayout ? 17 : 15) * root.unit
      elide: Text.ElideRight
    }
  }

  MouseArea {
    anchors.fill: parent
    enabled: root.inputEnabled
    hoverEnabled: true
    onPositionChanged: root.wakeRequested()
    onClicked: {
      root.wakeRequested()
      root.forcePasswordFocus()
    }
  }

  FrostedGlass {
    anchors.fill: loginCard
    backdrop: backdrop
    radius: root.cardRadius
    unit: root.unit
  }

  Rectangle {
    id: loginCard
    x: root.splitLayout ? root.width - width - root.screenInset : (root.width - width) / 2
    y: root.splitLayout ? root.screenInset : root.height - height - root.screenInset
    width: root.splitLayout ? Math.min(root.width * 0.37, 565 * root.unit)
      : Math.min(root.width - 2 * root.screenInset, 565 * root.unit)
    height: root.splitLayout ? root.height - 2 * root.screenInset : cardContent.implicitHeight + 62 * root.unit
    radius: root.cardRadius
    color: Qt.alpha(Commons.Color.lock.background, 0.80)
    border.width: Math.max(1, Math.round(root.unit))
    border.color: root.errorState ? root.errorColor : Qt.alpha(root.accent, 0.52)

    Column {
      id: cardContent
      anchors.horizontalCenter: parent.horizontalCenter
      anchors.verticalCenter: parent.verticalCenter
      width: parent.width - 62 * root.unit
      spacing: 28 * root.unit

      Item {
        id: logo
        anchors.horizontalCenter: parent.horizontalCenter
        width: 96 * root.unit
        height: width

        Image {
          id: logoMask
          anchors.fill: parent
          source: Qt.resolvedUrl("assets/omarchy-logo.svg")
          sourceSize: Qt.size(Math.ceil(logo.width * Screen.devicePixelRatio),
                              Math.ceil(logo.height * Screen.devicePixelRatio))
          visible: false
        }

        Rectangle {
          id: logoTint
          anchors.fill: parent
          color: root.accent
          visible: false
        }

        OpacityMask {
          anchors.fill: parent
          source: logoTint
          maskSource: logoMask
        }
      }

      Row {
        width: parent.width
        spacing: 16 * root.unit

        Rectangle {
          id: avatarFrame
          anchors.verticalCenter: parent.verticalCenter
          width: Math.min(92 * root.unit, parent.width * 0.26)
          height: width
          color: Commons.Color.background
          border.width: Math.max(1, Math.round(root.unit))
          border.color: Qt.alpha(root.accent, 0.65)

          Image {
            id: avatar
            objectName: "lockAvatar"
            anchors.fill: parent
            anchors.margins: 3 * root.unit
            source: root.fileUrl(root.avatarPath || (root.homeDirectory ? root.homeDirectory + "/.face" : ""))
            fillMode: Image.PreserveAspectCrop
            sourceSize.width: 256
            sourceSize.height: 256
            asynchronous: true
            clip: true
            visible: status === Image.Ready
          }

          Label {
            anchors.centerIn: parent
            visible: avatar.status !== Image.Ready
            text: "󰀄"
            font.pixelSize: 26 * root.unit
          }
        }

        Column {
          width: parent.width - avatarFrame.width - parent.spacing
          spacing: 8 * root.unit

          Label {
            width: parent.width
            height: 34 * root.unit
            verticalAlignment: Text.AlignVCenter
            text: root.configuredDisplayName || root.displayName || root.username
            font.pixelSize: 29 * root.unit
            fontSizeMode: Text.HorizontalFit
            minimumPixelSize: Math.max(1, Math.round(13 * root.unit))
            font.weight: Font.DemiBold
            elide: Text.ElideRight
          }

          Rectangle {
            id: field
            width: parent.width
            height: 50 * root.unit
            radius: 9 * root.unit
            color: Qt.tint(Commons.Color.background, Qt.alpha(root.accent, 0.14))
            border.width: Math.max(1, Math.round(root.unit))
            border.color: root.outline

            RectangularGlow {
              anchors.fill: parent
              z: -1
              glowRadius: 16 * root.unit
              spread: 0.18
              cornerRadius: field.radius + glowRadius
              color: root.errorColor
              opacity: root.errorState ? 0.65 : 0
              visible: opacity > 0

              Behavior on opacity {
                NumberAnimation { duration: Commons.Style.duration(160); easing.type: Easing.OutCubic }
              }
            }

            TextInput {
              id: passwordInput
              anchors.fill: parent
              anchors.leftMargin: 12 * root.unit
              anchors.rightMargin: 38 * root.unit
              clip: true
              enabled: root.inputEnabled && !root.authenticatingPassword
              echoMode: root.passwordVisible ? TextInput.Normal : TextInput.Password
              passwordCharacter: passwordMarkFont.status === FontLoader.Ready ? "\uE000" : "\u25CF"
              passwordMaskDelay: 0
              inputMethodHints: Qt.ImhSensitiveData | Qt.ImhNoPredictiveText
              color: Commons.Color.lock.text
              selectionColor: Commons.Color.lock.selection
              selectedTextColor: Commons.Color.lock.text
              font.family: !root.passwordVisible && passwordMarkFont.status === FontLoader.Ready
                ? passwordMarkFont.name
                : Commons.Style.font.family
              font.pixelSize: 15 * root.unit
              verticalAlignment: TextInput.AlignVCenter
              Accessible.name: strings.t("enterPassword")

              onTextEdited: {
                root.passwordTextEdited(text)
                if (root.errorState && text.length > 0)
                  root.clearFailureRequested()
              }

              onAccepted: {
                const submitted = text
                if (submitted.length > 0) {
                  root.passwordTextEdited("")
                  root.submitPassword(submitted)
                }
              }

              Keys.onPressed: function(event) {
                root.wakeRequested()
                if (event.key === Qt.Key_Escape ||
                    (event.key === Qt.Key_U && (event.modifiers & Qt.ControlModifier))) {
                  root.passwordTextEdited("")
                  event.accepted = true
                }
              }
            }

            Label {
              anchors.fill: passwordInput
              verticalAlignment: Text.AlignVCenter
              visible: passwordInput.text.length === 0
              text: root.authenticatingPassword ? strings.t("checking")
                : root.errorState ? root.failureMessage : strings.t("enterPassword")
              color: root.errorState ? Commons.Color.lock.text : Commons.Color.lock.placeholder
              font.pixelSize: 15 * root.unit
              elide: Text.ElideRight
            }

            Label {
              anchors.right: parent.right
              anchors.verticalCenter: parent.verticalCenter
              width: 38 * root.unit
              height: parent.height
              horizontalAlignment: Text.AlignHCenter
              verticalAlignment: Text.AlignVCenter
              text: root.passwordVisible ? "󰈈" : "󰈉"
              color: Commons.Color.lock.placeholder
              font.pixelSize: 17 * root.unit
              Accessible.role: Accessible.Button
              Accessible.name: root.passwordVisible ? strings.t("hidePassword") : strings.t("showPassword")
              Accessible.onPressAction: reveal.toggle()

              MouseArea {
                id: reveal
                anchors.fill: parent
                enabled: passwordInput.enabled
                cursorShape: Qt.PointingHandCursor
                onClicked: toggle()

                function toggle() {
                  if (!enabled) return
                  root.passwordVisible = !root.passwordVisible
                  root.wakeRequested()
                  root.forcePasswordFocus()
                }
              }
            }
          }
        }
      }

      Column {
        width: parent.width
        spacing: 10 * root.unit

        Label {
          width: parent.width
          horizontalAlignment: Text.AlignHCenter
          text: strings.t("keyboardHint")
          color: Commons.Color.lock.placeholder
          font.pixelSize: 13 * root.unit
          wrapMode: Text.Wrap
        }

        Label {
          width: parent.width
          visible: root.fingerprintConfigured
          horizontalAlignment: Text.AlignHCenter
          text: "󰈷  " + strings.t("fingerprintAvailable")
          font.pixelSize: 14 * root.unit
          wrapMode: Text.Wrap
        }
      }
    }
  }
}
