import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pam
import Quickshell.Wayland
import qs.Commons as Commons
import "Settings.js" as Settings

Item {
  id: root

  property var shell: null
  property string omarchyPath: ""

  readonly property string home: Quickshell.env("HOME")
  readonly property string stateHome: home + "/.local/state"
  readonly property string userName: Quickshell.env("USER") || Quickshell.env("LOGNAME")
  readonly property string currentBackgroundLink: stateHome + "/omarchy/current/background"
  readonly property int defaultBlankDelaySeconds: 120
  readonly property int maximumBlankDelaySeconds: Settings.maximumTimeout

  property bool lockRequested: false
  property bool pendingSessionLock: false
  property bool authenticatingPassword: false
  property bool fingerprintAuthenticating: false
  property string fingerprintFeedback: ""
  readonly property string fingerprintStatus: fingerprintFeedback
    || (fingerprintAuthenticating || immurokSocket.connected ? "waiting" : "available")
  property bool passwordPamConfigured: false
  property bool fingerprintConfigured: false
  property bool immurokAvailable: false
  readonly property string immurokSocketPath: "/run/event-horizon-immurok-auth.sock"
  readonly property bool canTryImmurok: lockRequested && sessionLock.secure && immurokAvailable
  property bool previewVisible: false
  property var weatherSnapshot: null
  readonly property bool needsWeather: config.values.weatherEnabled && (previewVisible || (locked && !displayBlanked))
  readonly property string weatherLocation: config.values.weatherLocation
  readonly property var configuredBlankDelay: config.values.blankDelaySeconds
  property string enteredPassword: ""
  property string pendingPassword: ""
  property string failureMessage: ""
  property int failedAttempts: 0
  property string backgroundPath: ""
  property int backgroundVersion: 0
  property string lastEvent: "init"
  property string lastEventAt: ""
  property bool strandedLock: false
  property bool strandedLockResolved: false
  property bool displayBlanked: false
  property int blankDelaySeconds: defaultBlankDelaySeconds

  readonly property bool locked: lockRequested || sessionLock.locked || sessionLock.secure
  readonly property bool authenticating: authenticatingPassword || fingerprintAuthenticating

  function realScreenCount() {
    var screens = Quickshell.screens || []
    var count = 0

    for (var i = 0; i < screens.length; i++) {
      var screen = screens[i]
      if (screen && screen.name && screen.width > 0 && screen.height > 0) count += 1
    }

    return count
  }

  function hasRealScreen() {
    return realScreenCount() > 0
  }

  function queueSessionLock() {
    pendingSessionLock = true
    if (!sessionLockStabilizeTimer.running) logEvent("lock-pending: screen-stabilizing")
    sessionLockStabilizeTimer.restart()
    if (!pendingSessionLockTimer.running) pendingSessionLockTimer.start()
  }

  function requestSessionLock() {
    if (!lockRequested || sessionLock.locked || sessionLock.secure) return
    if (sessionLockStabilizeTimer.running) return

    if (!hasRealScreen()) {
      if (!pendingSessionLock || lastEvent !== "lock-pending: no-real-screen") logEvent("lock-pending: no-real-screen")
      pendingSessionLock = true
      if (!pendingSessionLockTimer.running) pendingSessionLockTimer.start()
      return
    }

    pendingSessionLock = false
    pendingSessionLockTimer.stop()
    sessionLock.locked = true
  }

  // ext-session-lock outlives its client, and a restart carries no lock over, so
  // a session locked this early is an orphan behind Hyprland's failsafe. Outputs
  // are often still absent here, so ask until the answer means something.
  function checkStrandedLock() {
    if (strandedLockResolved || strandedLockCheckProc.running) return

    // A lock this shell took is nobody's orphan.
    if (locked || lockRequested) {
      strandedLockResolved = true
      return
    }

    strandedLockCheckProc.running = true
  }

  function recoverStrandedLock() {
    if (!strandedLock || locked || !passwordPamConfigured) return

    strandedLock = false
    logEvent("lock-stranded: recovering")
    beginLock()
  }

  SettingsFile { id: config }

  onWeatherLocationChanged: {
    weatherSnapshot = null
    if (needsWeather) {
      weatherReader.running = false
      weatherRefresh.restart()
    }
  }

  onConfiguredBlankDelayChanged: if (lockRequested) refreshBlankDelay()

  onNeedsWeatherChanged: {
    if (!needsWeather) {
      weatherReader.running = false
      weatherSnapshot = null
    }
  }

  Timer {
    id: weatherRefresh
    interval: 15 * 60 * 1000
    repeat: true
    triggeredOnStart: true
    running: root.needsWeather
    onTriggered: weatherReader.running = true
  }

  Process {
    id: weatherReader
    command: ["python3", decodeURIComponent(Qt.resolvedUrl("weather_snapshot.py").toString().replace(/^file:\/\//, ""))]
    stdout: StdioCollector {
      onStreamFinished: {
        if (!root.needsWeather) return
        try {
          root.weatherSnapshot = JSON.parse(text)
        } catch (error) {
          root.weatherSnapshot = null
        }
      }
    }
  }

  function refreshBackground() {
    if (!readlinkProc.running) readlinkProc.running = true
  }

  function refreshFingerprintStatus() {
    if (!fingerprintCheckProc.running) fingerprintCheckProc.running = true
  }

  function logEvent(event) {
    lastEvent = event
    lastEventAt = new Date().toISOString()
    console.log("omarchy lock " + lastEventAt + " " + event)
  }

  function resetAuthenticationState() {
    enteredPassword = ""
    pendingPassword = ""
    failureMessage = ""
    failedAttempts = 0
    authenticatingPassword = false
    fingerprintAuthenticating = false
    fingerprintFeedback = ""
    fingerprintFeedbackTimer.stop()
    fingerprintUnlockTimer.stop()
    fingerprintRetryTimer.stop()
    immurokRetryTimer.stop()
    immurokSocket.connected = false
    if (passwordPam.active) passwordPam.abort()
    if (fingerprintPam.active) fingerprintPam.abort()
  }

  function beginLock() {
    if (!passwordPamConfigured) {
      logEvent("lock-denied: missing-pam")
      return false
    }

    config.reload()
    resetAuthenticationState()
    immurokAvailable = false
    lockRequested = true
    displayBlanked = false
    idleBlankTimer.stop()
    refreshBlankDelay()
    logEvent("lock-requested")
    queueSessionLock()

    Qt.callLater(function() {
      root.refreshBackground()
      root.refreshFingerprintStatus()
      immurokCheckProc.running = true
    })

    return true
  }

  function finishUnlock() {
    if (!root.locked && !lockRequested) return

    lockRequested = false
    pendingSessionLock = false
    sessionLockStabilizeTimer.stop()
    pendingSessionLockTimer.stop()
    resetAuthenticationState()
    idleBlankTimer.stop()
    displayBlanked = false
    sessionLock.locked = false
    logEvent("unlocked")
    runWake()
  }

  function startBlankWindow() {
    idleBlankTimer.stop()
    if (blankDelaySeconds === 0) return

    idleBlankTimer.armedAt = Date.now()
    idleBlankTimer.start()
  }

  function rearmAfterBlank() {
    if (!lockRequested || !displayBlanked || blankDelaySeconds === 0) return

    displayBlanked = false
    startBlankWindow()
    logEvent("display-window-rearmed")
  }

  function refreshBlankDelay() {
    if (configuredBlankDelay !== null) {
      applyBlankDelay(configuredBlankDelay)
    } else if (!lockTimerProcess.running) {
      lockTimerProcess.running = true
    }
  }

  function applyBlankDelay(seconds) {
    blankDelaySeconds = seconds
    if (lockRequested && !displayBlanked) startBlankWindow()
  }

  function runWake() {
    if (!wakeProcess.running) wakeProcess.running = true
    rearmAfterBlank()
  }

  function handleLockedActivity() {
    // Native input wake may be disabled. Activity must wake DPMS, not just
    // update the lockscreen's internal display-window flag.
    if (root.lockRequested && root.displayBlanked) root.runWake()
  }

  function runBlank() {
    if (!lockRequested || displayBlanked || blankProcess.running) return

    displayBlanked = true
    logEvent("display-blanked")
    blankProcess.running = true
  }

  function reassertBlank() {
    if (!lockRequested || !displayBlanked || blankDelaySeconds === 0 || blankProcess.running) return

    // Some compositor/idle wake paths do not produce a fresh IdleMonitor
    // transition. Reissuing standby bounds those missed wakes without turning
    // normal pointer or keyboard activity into a sliding countdown.
    logEvent("display-blank-reasserted")
    blankProcess.running = true
  }

  function submitPassword(value) {
    var password = String(value || "")
    if (!lockRequested || authenticatingPassword || fingerprintUnlockTimer.running || password.length === 0) return

    runWake()
    pendingPassword = password
    failureMessage = ""
    authenticatingPassword = true

    if (!passwordPam.start()) {
      handlePasswordFailure()
      return
    }

    Qt.callLater(respondToPasswordPrompt)
  }

  function respondToPasswordPrompt() {
    if (!authenticatingPassword || !passwordPam.active || !passwordPam.responseRequired) return
    passwordPam.respond(pendingPassword)
  }

  function handlePasswordFailure() {
    if (!lockRequested) return

    authenticatingPassword = false
    enteredPassword = ""
    pendingPassword = ""
    failedAttempts += 1
    failureMessage = "Authentication failed (" + failedAttempts + ")"
    runWake()
  }

  function startFingerprint() {
    if (!lockRequested || !sessionLock.secure || !fingerprintConfigured) return
    if (fingerprintPam.active || fingerprintAuthenticating || fingerprintUnlockTimer.running) return

    fingerprintAuthenticating = true
    if (!fingerprintPam.start()) {
      fingerprintAuthenticating = false
    }
  }

  function showFingerprintRetry() {
    if (!lockRequested || !sessionLock.secure || fingerprintUnlockTimer.running) return
    fingerprintFeedback = "retry"
    fingerprintFeedbackTimer.restart()
  }

  function confirmFingerprint() {
    if (!lockRequested || !sessionLock.secure || fingerprintUnlockTimer.running) return
    fingerprintFeedbackTimer.stop()
    fingerprintFeedback = "accepted"
    fingerprintUnlockTimer.start()
  }

  function handleFingerprintFinished(result) {
    fingerprintAuthenticating = false

    if (!lockRequested) return
    if (result === PamResult.Success) {
      confirmFingerprint()
    } else if (fingerprintConfigured) {
      if (result === PamResult.Failed || result === PamResult.MaxTries) showFingerprintRetry()
      fingerprintRetryTimer.restart()
    }
  }

  Timer {
    id: fingerprintFeedbackTimer
    interval: 1800
    onTriggered: root.fingerprintFeedback = ""
  }

  Timer {
    id: fingerprintUnlockTimer
    interval: 350
    onTriggered: {
      if (root.lockRequested && sessionLock.secure) root.finishUnlock()
    }
  }

  onCanTryImmurokChanged: {
    if (canTryImmurok) {
      immurokSocket.connected = true
    } else {
      immurokRetryTimer.stop()
      immurokSocket.connected = false
    }
  }

  function acceptImmurokResult(line) {
    if (!canTryImmurok || !immurokSocket.connected) return
    if (line === "retry") {
      showFingerprintRetry()
    } else if (line === "authenticated") {
      logEvent("immurok-authenticated")
      confirmFingerprint()
    }
  }

  Socket {
    id: immurokSocket
    path: root.immurokSocketPath
    onConnectionStateChanged: {
      if (!connected && root.canTryImmurok) immurokRetryTimer.restart()
    }
    onError: {
      if (root.canTryImmurok) immurokRetryTimer.restart()
    }
    parser: SplitParser {
      onRead: line => root.acceptImmurokResult(line)
    }
  }

  Timer {
    id: immurokRetryTimer
    interval: 4000
    repeat: false
    onTriggered: {
      if (root.canTryImmurok && !immurokSocket.connected) immurokSocket.connected = true
    }
  }

  Process {
    id: immurokCheckProc
    command: ["/usr/bin/test", "-S", root.immurokSocketPath]
    onExited: (code, status) => { root.immurokAvailable = code === 0 && status === 0 }
  }

  WlSessionLock {
    id: sessionLock

    locked: false

    onSecureStateChanged: {
      root.logEvent("secure=" + secure)
      if (secure) {
        root.pendingSessionLock = false
        sessionLockStabilizeTimer.stop()
        pendingSessionLockTimer.stop()
        root.startFingerprint()
      }
    }

    onLockStateChanged: {
      root.logEvent("session-locked=" + locked)

      if (locked) {
        root.pendingSessionLock = false
        sessionLockStabilizeTimer.stop()
        pendingSessionLockTimer.stop()
      }

      if (!locked && root.lockRequested) {
        root.lockRequested = false
        root.pendingSessionLock = false
        sessionLockStabilizeTimer.stop()
        pendingSessionLockTimer.stop()
        root.resetAuthenticationState()
        root.runWake()
      }
    }

    WlSessionLockSurface {
      id: lockSurface
      color: Commons.Color.background

      LockView {
        id: lockView
        anchors.fill: parent
        backgroundPath: root.backgroundPath
        backgroundVersion: root.backgroundVersion
        weatherSnapshot: root.weatherSnapshot
        configuredDisplayName: config.values.displayName
        avatarPath: config.values.avatarPath
        avatarCrop: config.values.avatarCrop
        fingerprintConfigured: root.fingerprintConfigured || root.immurokAvailable
        fingerprintStatus: root.fingerprintStatus
        authenticatingPassword: root.authenticatingPassword
        failureMessage: root.failureMessage
        inputEnabled: root.lockRequested
        loadBackground: root.locked
        passwordText: root.enteredPassword
        onPasswordTextEdited: function(password) { root.enteredPassword = password }
        onSubmitPassword: function(password) { root.submitPassword(password) }
        onClearFailureRequested: root.failureMessage = ""
        onWakeRequested: root.runWake()
      }

    }
  }

  PanelWindow {
    id: previewWindow
    visible: root.previewVisible
    anchors { top: true; bottom: true; left: true; right: true }
    color: "transparent"
    WlrLayershell.namespace: "omarchy-lock-preview"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    exclusionMode: ExclusionMode.Ignore

    LockView {
      anchors.fill: parent
      backgroundPath: root.backgroundPath
      backgroundVersion: root.backgroundVersion
      weatherSnapshot: root.weatherSnapshot
      configuredDisplayName: config.values.displayName
      avatarPath: config.values.avatarPath
      avatarCrop: config.values.avatarCrop
      fingerprintConfigured: root.fingerprintConfigured || root.immurokAvailable
      authenticatingPassword: false
      failureMessage: ""
      inputEnabled: false
      loadBackground: root.previewVisible
      passwordText: ""
    }

    MouseArea {
      anchors.fill: parent
      acceptedButtons: Qt.LeftButton | Qt.RightButton
      onClicked: root.previewVisible = false
    }
  }

  PamContext {
    id: passwordPam
    config: "omarchy-lock-password"
    user: root.userName

    onResponseRequiredChanged: root.respondToPasswordPrompt()
    onPamMessage: root.respondToPasswordPrompt()

    onCompleted: function(result) {
      root.authenticatingPassword = false
      root.pendingPassword = ""

      if (!root.lockRequested) return
      if (result === PamResult.Success) root.finishUnlock()
      else root.handlePasswordFailure()
    }

    onError: function(error) {
      root.handlePasswordFailure()
    }
  }

  PamContext {
    id: fingerprintPam
    config: "omarchy-lock-fingerprint"
    user: root.userName

    onPamMessage: {
      if (messageIsError) root.showFingerprintRetry()
    }

    onCompleted: function(result) {
      root.handleFingerprintFinished(result)
    }

    onError: function(error) {
      root.fingerprintAuthenticating = false
      if (root.lockRequested && root.fingerprintConfigured) fingerprintRetryTimer.restart()
    }
  }

  Timer {
    id: fingerprintRetryTimer
    interval: 250
    repeat: false
    onTriggered: root.startFingerprint()
  }

  Process {
    id: readlinkProc
    command: ["readlink", "-f", root.currentBackgroundLink]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        var next = String(text || "").trim()
        if (next !== root.backgroundPath) {
          root.backgroundPath = next
          root.backgroundVersion += 1
        }
      }
    }
  }

  Process {
    id: fingerprintCheckProc
    command: ["bash", "-c", "if [[ -f /etc/pam.d/omarchy-lock-fingerprint ]] && command -v fprintd-list >/dev/null 2>&1 && fprintd-list \"$USER\" 2>/dev/null | grep -qi finger; then echo yes; else echo no; fi"]
    stdout: StdioCollector { id: fingerprintCheckStdout; waitForEnd: true }
    onExited: {
      root.fingerprintConfigured = String(fingerprintCheckStdout.text || "").trim() === "yes"
      if (root.lockRequested && root.fingerprintConfigured) root.startFingerprint()
      else if (!root.fingerprintConfigured && fingerprintPam.active) fingerprintPam.abort()
    }
  }

  Process {
    id: lockTimerProcess
    command: [
      "bash",
      "-lc",
      "if [[ -r \"$HOME/.locktimer\" ]]; then head -c 64 \"$HOME/.locktimer\"; else printf '120'; fi"
    ]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        var raw = String(text || "").trim()
        var parsed = /^[0-9]+$/.test(raw) ? Number(raw) : root.defaultBlankDelaySeconds

        if (!Number.isInteger(parsed) || parsed < 0 || parsed > root.maximumBlankDelaySeconds)
          parsed = root.defaultBlankDelaySeconds

        if (root.configuredBlankDelay === null) root.applyBlankDelay(parsed)
      }
    }
  }

  Process {
    id: strandedLockCheckProc
    command: ["bash", "-c", "omarchy-hyprland-session-locked"]
    onExited: function(exitCode) {
      // No output to read the lock off yet.
      if (exitCode === 2) return

      root.strandedLockResolved = true

      // A lock taken while this was in flight is this shell's own.
      root.strandedLock = exitCode === 0 && !root.locked && !root.lockRequested
      root.recoverStrandedLock()
    }
  }

  Process {
    id: wakeProcess
    command: ["bash", "-c", "omarchy-system-wake"]
  }

  Process {
    id: blankProcess
    command: ["bash", "-c", "omarchy-brightness-keyboard off; omarchy-brightness-display off"]
  }

  Timer {
    id: idleBlankTimer
    interval: Math.max(1, root.blankDelaySeconds * 1000)
    repeat: false
    property double armedAt: 0
    onTriggered: {
      // A countdown frozen by suspend fires right after resume, which would
      // blank the freshly woken unlock screen under the user. Wall-clock time
      // exposes the gap: take a fresh run-up instead of blanking.
      if (Date.now() - armedAt > interval + 2000) {
        root.startBlankWindow()
        return
      }
      if (root.lockRequested) root.runBlank()
    }
  }

  // The idle edge above normally starts a fresh display window after wake. If
  // that edge is missed because the monitor was already active, periodically
  // reassert standby so a locked display cannot remain lit indefinitely.
  Timer {
    id: blankWatchdogTimer
    interval: Math.max(1, root.blankDelaySeconds * 1000)
    repeat: true
    running: root.lockRequested && root.displayBlanked && root.blankDelaySeconds > 0
    onTriggered: root.reassertBlank()
  }

  // The global idle service clears its idle-cycle flag when locking, so it
  // does not guarantee a DPMS wake here. Wake explicitly on locked activity;
  // further activity does not postpone the fixed display countdown.
  IdleMonitor {
    id: lockedActivityMonitor
    enabled: root.lockRequested && root.blankDelaySeconds > 0
    timeout: 1
    respectInhibitors: false
    onIsIdleChanged: {
      if (!isIdle) root.handleLockedActivity()
    }
  }

  Timer {
    id: sessionLockStabilizeTimer
    interval: 500
    repeat: false
    onTriggered: root.requestSessionLock()
  }

  Timer {
    id: pendingSessionLockTimer
    interval: 100
    repeat: true
    onTriggered: root.requestSessionLock()
  }

  Timer {
    id: strandedLockRetryTimer
    interval: 500
    repeat: true
    // Covers the compositor settling; screens coming back re-arm it.
    readonly property int budget: 20
    property int remaining: 20
    running: !root.strandedLockResolved && remaining > 0

    function rearm() {
      if (!root.strandedLockResolved) remaining = budget
    }

    onTriggered: {
      remaining -= 1
      root.checkStrandedLock()
    }
  }

  Connections {
    target: Quickshell
    function onScreensChanged() {
      root.requestSessionLock()

      // A monitor still coming up has no workspace, so cannot answer yet.
      strandedLockRetryTimer.rearm()
      root.checkStrandedLock()
    }
  }

  FileView {
    path: "/etc/pam.d/omarchy-lock-password"
    watchChanges: true
    printErrors: false
    onLoaded: root.passwordPamConfigured = true
    onLoadFailed: root.passwordPamConfigured = false
    onFileChanged: reload()
  }

  // No lock before PAM is known good. An answer from before then may be stale --
  // the failsafe can be cleared from a TTY -- so re-ask rather than act on it.
  onPasswordPamConfiguredChanged: {
    if (!passwordPamConfigured) return

    strandedLock = false
    strandedLockResolved = false
    strandedLockRetryTimer.rearm()
    checkStrandedLock()
  }

  Component.onCompleted: {
    refreshBackground()
    refreshFingerprintStatus()
    checkStrandedLock()
  }

  IpcHandler {
    target: "lock"

    function lock(): string {
      if (!root.passwordPamConfigured) return "missing-pam"
      if (!root.locked && !root.beginLock()) return "failed"
      return "ok"
    }

    function isLocked(): string {
      return root.locked ? "true" : "false"
    }

    function status(): string {
      return JSON.stringify({
        locked: root.locked,
        requested: root.lockRequested,
        pending: root.pendingSessionLock,
        sessionLocked: sessionLock.locked,
        secure: sessionLock.secure,
        realScreens: root.realScreenCount(),
        passwordPam: root.passwordPamConfigured,
        fingerprint: root.fingerprintConfigured,
        immurok: root.immurokAvailable,
        authenticating: root.authenticating,
        blankDelaySeconds: root.blankDelaySeconds,
        displayBlanked: root.displayBlanked,
        lastEvent: root.lastEvent,
        lastEventAt: root.lastEventAt
      })
    }

    function preview(): string {
      config.reload()
      root.refreshBackground()
      root.refreshFingerprintStatus()
      immurokCheckProc.running = true
      root.previewVisible = true
      return "ok"
    }

    function hidePreview(): string {
      root.previewVisible = false
      return "ok"
    }
  }
}
