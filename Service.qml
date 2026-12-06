import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.Commons
import qs.Commons as Commons

// Campfire. A small fire on your desktop with your friends sitting around it.
// What someone types appears above their head as they type it; a click on the
// fire stokes it and sends a burst of sparks to everyone; a shared focus
// session draws a ring of light round the fire until it ends.
//
// This service keeps who you are, runs the helper that talks to the relays,
// and owns the desktop window. The bar widget owns the panel you type in.
Item {
  id: root

  property var shell: null
  property var manifest: null
  property var settings: ({})

  function configure(nextSettings) { settings = nextSettings || ({}) }
  function setting(name, fallback) {
    var v = settings ? settings[name] : undefined
    return v === undefined || v === null || v === "" ? fallback : v
  }

  Commons.Translations { id: strings; directory: Qt.resolvedUrl("i18n") }
  property alias strings: strings

  readonly property string helper: Qt.resolvedUrl("ember").toString().replace(/^file:\/\//, "")
  readonly property string position: ["left", "center", "right"].indexOf(String(setting("position", "center"))) >= 0 ? String(setting("position", "center")) : "center"
  readonly property real sceneScale: ({ small: 0.8, medium: 1.0, large: 1.3 })[String(setting("size", "medium"))] || 1.0
  readonly property bool shareMusic: String(setting("shareMusic", "true")) !== "false"
  readonly property string monitorName: String(setting("monitor", ""))
  readonly property bool sessionLocked: shell ? !!shell.sessionLocked : false
  property bool hidden: false

  // ---------------------------------------------------------------- who you are

  // checking | signedout | linked | offline | missing
  property string linkState: "checking"
  property string user: ""
  property string via: ""
  property bool ppAvailable: false     // Paper Planes is signed in on this computer
  // "" | starting | code | error
  property string loginState: ""
  property string loginCode: ""
  property string loginUrl: ""
  property string loginError: ""

  function validName(n) { return /^[A-Za-z0-9]([A-Za-z0-9]|-[A-Za-z0-9]){0,38}$/.test(String(n || "")) }
  function plain(s) { return String(s === undefined || s === null ? "" : s).replace(/[\u0000-\u0008\u000B-\u001F\u007F]/g, "") }

  function check() {
    if (statusProc.running || loginProc.running) return
    statusProc.running = true
  }
  function login(source) {
    if (loginProc.running) return
    loginState = "starting"
    loginError = ""
    loginCode = ""
    loginProc.command = [helper, "login", source === "paperplanes" ? "paperplanes" : "device"]
    loginProc.running = true
  }
  function cancelLogin() { loginProc.running = false; loginState = "" }
  function logout() {
    send({ op: "quit" })
    runProc.running = false
    logoutProc.running = true
  }
  function copyCode() {
    if (!loginCode) return
    copyProc.command = ["wl-copy", "--", loginCode]
    copyProc.running = true
  }
  function openUrl(url) {
    if (!/^https:\/\/github\.com\/[A-Za-z0-9\/._?=&-]*$/.test(String(url))) return
    Qt.openUrlExternally(url)
  }

  Process {
    id: statusProc
    command: [root.helper, "status"]
    stdout: SplitParser {
      onRead: function(line) {
        var j
        try { j = JSON.parse(line) } catch (e) { return }
        root.ppAvailable = !!j.pp
        if (j.state === "linked" && root.validName(j.user)) {
          root.user = j.user
          root.via = String(j.via || "")
          root.linkState = "linked"
          root.startCamp()
        } else if (j.state === "offline") {
          if (root.validName(j.user)) root.user = j.user
          root.linkState = "offline"
          retry.restart()
        } else {
          root.linkState = "signedout"
        }
      }
    }
    onExited: function(code) { if (code === 127 || code === 126) root.linkState = "missing" }
  }
  Timer { id: retry; interval: 60000; onTriggered: root.check() }

  Process {
    id: loginProc
    stdout: SplitParser {
      onRead: function(line) {
        var j
        try { j = JSON.parse(line) } catch (e) { return }
        if (j.event === "code") {
          root.loginCode = String(j.code || "").replace(/[^A-Z0-9-]/g, "")
          root.loginUrl = String(j.url || "")
          root.loginState = "code"
          root.copyCode()
          root.openUrl(root.loginUrl)
        } else if (j.event === "done") {
          root.loginState = ""
          root.check()
        } else if (j.event === "error") {
          root.loginState = "error"
          root.loginError = String(j.reason || "failed")
        }
      }
    }
  }
  Process { id: logoutProc; command: [root.helper, "logout"]; onExited: { root.user = ""; root.linkState = "signedout"; root.resetCamp() } }
  Process { id: copyProc }

  // ---------------------------------------------------------------- the circle

  property var circles: []          // [{id, name, members, owner}]
  property string active: ""
  readonly property var activeCircle: { for (var i = 0; i < circles.length; i++) if (circles[i].id === active) return circles[i]; return null }
  property var people: ({})         // user -> {state, song, focus, seen, verified}
  property var drafts: ({})         // user -> {text, at}
  property var said: ({})           // user -> {text, at}
  property var log: []              // [{id, circle, user, text, ts, mine}] newest last
  property var invites: []          // [{circle, from, name, members}]
  property var bursts: []           // [{born, kind, seed, by}] in scene seconds
  property var focusSession: null   // {start, minutes, by}
  property int relaysUp: 0
  property string inviteResult: ""  // "" | sent | nocamp | nouser | offline
  property string inviteName: ""
  property int rev: 0
  property real clock: 0            // scene seconds, advanced by the scene while it runs

  // who sits around the fire, you first, then everyone else seen in the last
  // ten minutes, then the rest of the circle (dimmed as away)
  readonly property var seated: {
    rev
    var c = activeCircle
    if (!c) return []
    var now = Date.now() / 1000
    var out = [{ name: user, away: myState === "away", focus: focusRemaining > 0, you: true }]
    var rest = []
    for (var i = 0; i < c.members.length; i++) {
      var m = c.members[i]
      if (m.toLowerCase() === user.toLowerCase()) continue
      var p = people[m.toLowerCase()]
      var here = p && now - p.seen < 75 && p.state !== "away"
      var entry = { name: m, away: !here, focus: !!(p && p.focus), song: p ? p.song : "", verified: !!(p && p.verified), seen: p ? p.seen : 0 }
      if (here) out.push(entry); else rest.push(entry)
    }
    rest.sort(function(a, b) { return b.seen - a.seen })
    return out.concat(rest).slice(0, 8)
  }
  readonly property int presentCount: { var n = 0; for (var i = 0; i < seated.length; i++) if (!seated[i].away) n++; return n }
  readonly property int othersHere: Math.max(0, presentCount - 1)

  readonly property real focusRemaining: {
    rev
    if (!focusSession) return 0
    var end = focusSession.start + focusSession.minutes * 60
    return Math.max(0, end - nowSec)
  }
  readonly property real focusProgress: focusSession && focusRemaining > 0 ? 1 - focusRemaining / (focusSession.minutes * 60) : 0
  property real nowSec: Date.now() / 1000
  Timer {
    // ticks only while a focus session runs or someone is typing
    interval: 1000
    repeat: true
    running: root.focusSession !== null || Object.keys(root.drafts).length > 0 || Object.keys(root.said).length > 0
    onTriggered: { root.nowSec = Date.now() / 1000; root.expire() }
  }

  property string myState: "here"   // here | away | focus
  property string mySong: ""

  function startCamp() {
    if (runProc.running) return
    runProc.running = true
  }
  function resetCamp() {
    circles = []; active = ""; people = ({}); drafts = ({}); said = ({}); log = []; invites = []; focusSession = null; relaysUp = 0
  }
  function send(obj) {
    if (!runProc.running) return false
    runProc.write(JSON.stringify(obj) + "\n")
    return true
  }

  // what you type is sent as you type it, a few times a second at most
  property string myDraft: ""
  property real lastTypeSent: 0
  function type(text) {
    text = plain(text).slice(0, 140)
    if (text === myDraft) return
    myDraft = text
    var d = Object.assign({}, drafts)
    if (text) d[user.toLowerCase()] = { text: text, at: Date.now() }
    else delete d[user.toLowerCase()]
    drafts = d
    var wait = 220 - (Date.now() - lastTypeSent)
    if (wait <= 0) flushType()
    else { typeTimer.interval = wait; typeTimer.restart() }
  }
  function flushType() {
    lastTypeSent = Date.now()
    send({ op: "type", circle: active, text: myDraft })
  }
  Timer { id: typeTimer; onTriggered: root.flushType() }

  function say(text) {
    text = plain(text).trim().slice(0, 280)
    if (!text) return false
    typeTimer.stop()
    myDraft = ""
    var d = Object.assign({}, drafts); delete d[user.toLowerCase()]; drafts = d
    return send({ op: "say", circle: active, text: text })
  }
  function stoke(kind) {
    kind = ["spark", "heart", "star", "ring"].indexOf(kind) >= 0 ? kind : "spark"
    addBurst(kind, user)
    send({ op: "spark", circle: active, kind: kind })
  }
  function startFocus(minutes) { send({ op: "focus", circle: active, action: "start", minutes: Math.max(5, Math.min(180, minutes | 0)) }) }
  function stopFocus() { send({ op: "focus", circle: active, action: "stop" }) }
  function createCircle(name) { send({ op: "create", name: plain(name).slice(0, 40) }) }
  function invite(name) {
    name = String(name || "").replace(/^@/, "").trim()
    inviteName = name
    if (!validName(name)) { inviteResult = "nouser"; return }
    inviteResult = "checking"
    if (!active) createCircle("")
    Qt.callLater(function() { root.send({ op: "invite", circle: root.active, user: name }) })
  }
  function accept(circleId) { send({ op: "accept", circle: circleId }); invites = invites.filter(function(x) { return x.circle !== circleId }) }
  function decline(circleId) { send({ op: "decline", circle: circleId }); invites = invites.filter(function(x) { return x.circle !== circleId }) }
  function leave(circleId) { send({ op: "leave", circle: circleId || active }) }
  function switchTo(circleId) { send({ op: "switch", circle: circleId }) }

  function addBurst(kind, by) {
    var b = bursts.filter(function(x) { return root.clock - x.born < 3.4 })
    if (b.length >= 6) b = b.slice(b.length - 5)
    bursts = b.concat([{ born: clock, kind: kind, seed: Math.random() * 100, by: by }])
    flare = 1
  }
  property real flare: 0            // a stoke makes the fire leap for a moment
  NumberAnimation on flare { id: flareFade; running: root.flare > 0; to: 0; duration: Style.duration(1400); easing.type: Easing.OutCubic }

  function expire() {
    var now = Date.now(), changed = false
    var d = Object.assign({}, drafts)
    for (var k in d) if (now - d[k].at > 12000) { delete d[k]; changed = true }
    if (changed) drafts = d
    changed = false
    var s = Object.assign({}, said)
    for (var k2 in s) if (now - s[k2].at > 9000) { delete s[k2]; changed = true }
    if (changed) said = s
    if (focusSession && focusRemaining <= 0) {
      notify(strings.t("notify.focusDone.title"), strings.t("notify.focusDone.body"), "focus")
      focusSession = null
    }
  }

  function onEvent(j) {
    var key
    switch (j.ev) {
    case "ready":
      if (validName(j.user)) user = j.user
      pushPresence()
      break
    case "relay":
      relaysUp = Math.max(0, j.count | 0)
      break
    case "circles":
      circles = (j.circles || []).filter(function(c) { return /^[0-9a-f]{32}$/.test(c.id) }).map(function(c) {
        return { id: c.id, name: plain(c.name).slice(0, 40), owner: validName(c.owner) ? c.owner : "",
                 members: (c.members || []).filter(root.validName).slice(0, 16) }
      })
      active = String(j.active || "")
      rev++
      break
    case "presence":
      if (j.circle !== active && !people[String(j.user).toLowerCase()]) break
      key = String(j.user).toLowerCase()
      var p = Object.assign({}, people)
      var wasHere = p[key] && Date.now() / 1000 - p[key].seen < 75 && p[key].state !== "away"
      p[key] = { state: j.state === "away" || j.state === "focus" ? j.state : "here", song: plain(j.song).slice(0, 80),
                 focus: (j.focus | 0) > 0, seen: Date.now() / 1000, verified: !!j.verified }
      people = p
      if (j.state === "away") { var d0 = Object.assign({}, drafts); delete d0[key]; drafts = d0 }
      if (!wasHere && j.state !== "away" && !j.mine && j.circle === active && sceneShown === false && joinNotices)
        notify(strings.t("notify.joined.title").split("%1").join(j.user), strings.t("notify.joined.body"), "joined")
      rev++
      break
    case "typing":
      if (j.circle !== active) break
      key = String(j.user).toLowerCase()
      var d = Object.assign({}, drafts)
      if (j.text) d[key] = { text: plain(j.text).slice(0, 140), at: Date.now() }
      else delete d[key]
      drafts = d
      touch(j.user, j.verified)
      break
    case "say":
      var item = { id: String(j.id), circle: String(j.circle), user: String(j.user), text: plain(j.text).slice(0, 280),
                   ts: j.ts | 0, mine: !!j.mine, verified: !!j.verified }
      for (var i = log.length - 1; i >= 0 && i >= log.length - 50; i--) if (log[i].id === item.id) return
      var l = log.concat([item])
      l.sort(function(a, b) { return a.ts - b.ts })
      log = l.slice(-300)
      if (j.circle === active && Date.now() / 1000 - item.ts < 60) {
        key = item.user.toLowerCase()
        var s = Object.assign({}, said); s[key] = { text: item.text, at: Date.now() }; said = s
        var d2 = Object.assign({}, drafts); delete d2[key]; drafts = d2
        if (!item.mine && !panelOpen && !sceneShown)
          notify(item.user, item.text, "say")
      }
      if (!item.mine) touch(item.user, item.verified)
      break
    case "spark":
      if (j.circle === active && !j.mine) addBurst(j.kind, j.user)
      break
    case "focus":
      if (j.circle !== active) break
      if (j.action === "start" && Date.now() / 1000 - j.start < j.minutes * 60) {
        focusSession = { start: j.start, minutes: j.minutes, by: j.user }
        nowSec = Date.now() / 1000
        if (!j.mine && Date.now() / 1000 - j.start < 60)
          notify(strings.t("notify.focus.title").split("%1").join(j.user), strings.t("notify.focus.body").split("%1").join(Commons.I18n.formatNumber(j.minutes)), "focus")
      } else if (j.action === "stop" && focusSession && j.start >= focusSession.start) {
        focusSession = null
      }
      rev++
      break
    case "invite":
      if (invites.some(function(x) { return x.circle === j.circle })) break
      invites = invites.concat([{ circle: j.circle, from: j.from, name: plain(j.name).slice(0, 40), members: (j.members || []).filter(validName) }])
      notify(strings.t("notify.invite.title").split("%1").join(j.from), strings.t("notify.invite.body"), "invite")
      break
    case "invited":
      inviteResult = ["sent", "nocamp", "nouser", "offline"].indexOf(j.state) >= 0 ? j.state : "offline"
      if (validName(j.user)) inviteName = j.user
      break
    case "verified":
      key = String(j.user).toLowerCase()
      if (people[key]) { var pv = Object.assign({}, people); pv[key] = Object.assign({}, pv[key], { verified: true }); people = pv; rev++ }
      break
    case "error":
      if (j.reason === "signedout") linkState = "signedout"
      break
    }
  }
  function touch(name, verified) {
    var key = String(name).toLowerCase()
    var p = Object.assign({}, people)
    var was = p[key] || { state: "here", song: "", focus: false }
    p[key] = Object.assign({}, was, { seen: Date.now() / 1000, verified: was.verified || !!verified, state: was.state === "away" ? "here" : was.state })
    people = p
    rev++
  }

  Process {
    id: runProc
    command: [root.helper, "run"]
    stdinEnabled: true
    stdout: SplitParser {
      onRead: function(line) {
        var j
        try { j = JSON.parse(line) } catch (e) { return }
        if (j && typeof j === "object") root.onEvent(j)
      }
    }
    onExited: function(code) {
      root.relaysUp = 0
      if (root.linkState === "linked") restartCamp.restart()
    }
  }
  Timer { id: restartCamp; interval: 5000; onTriggered: root.startCamp() }

  // ---------------------------------------------------------------- presence

  // Away after five idle minutes; the song that is playing, when you allow it.
  // Loaded on the side so a shell without these services still runs the fire.
  Loader {
    id: presence
    source: Qt.resolvedUrl("Presence.qml")
    onLoaded: item.service = root
  }
  function setPresence(state, song) {
    state = ["here", "away"].indexOf(state) >= 0 ? state : myState
    song = shareMusic ? plain(song).slice(0, 80) : ""
    if (state === myState && song === mySong) return
    myState = state
    mySong = song
    rev++
    pushPresence()
  }
  function pushPresence() { send({ op: "presence", state: myState, song: mySong, focus: focusRemaining > 0 ? 1 : 0 }) }

  // ---------------------------------------------------------------- notifications

  property bool joinNotices: String(setting("joinNotices", "true")) !== "false"
  property var noteQueue: []
  property real lastSayNote: 0
  function notify(title, body, kind) {
    if (kind === "say") {
      if (Date.now() - lastSayNote < 20000) return
      lastSayNote = Date.now()
    }
    var a = ["notify-send", "--app-name=Campfire", "--icon=" + Qt.resolvedUrl("assets/fire.svg").toString().replace(/^file:\/\//, ""),
             "--urgency=" + (kind === "invite" ? "normal" : "low"),
             "--expire-time=" + (kind === "invite" ? 12000 : 6000),
             "--hint=string:x-canonical-private-synchronous:campfire-" + kind,
             "--", plain(title).slice(0, 80), plain(body).slice(0, 200)]
    noteQueue = noteQueue.concat([a])
    pumpNotes()
  }
  function pumpNotes() {
    if (notifyProc.running || !noteQueue.length) return
    notifyProc.command = noteQueue[0]
    noteQueue = noteQueue.slice(1)
    notifyProc.running = true
  }
  Process { id: notifyProc; onExited: Qt.callLater(root.pumpNotes) }

  // ---------------------------------------------------------------- the panel and the desktop

  property bool panelOpen: false      // set by the bar widget
  property int panelRequests: 0       // the scene asks the bar widget to open the panel
  function requestPanel() { panelRequests++ }
  property bool sceneShown: false     // true while the fire is in view on some screen

  readonly property var targetScreens: {
    var all = Quickshell.screens
    if (!monitorName) return all.length ? [all[0]] : []
    for (var i = 0; i < all.length; i++) if (all[i].name === monitorName) return [all[i]]
    return all.length ? [all[0]] : []
  }

  Variants {
    model: root.targetScreens

    PanelWindow {
      id: win
      required property var modelData
      screen: modelData

      readonly property var hyprMonitor: Hyprland.monitorFor(modelData)
      readonly property var workspace: hyprMonitor ? hyprMonitor.activeWorkspace : null
      // the desktop is in view when its workspace holds no windows
      readonly property bool desktopInView: !workspace || !workspace.toplevels || workspace.toplevels.values.length === 0
      readonly property int screenWidth: modelData ? modelData.width : 1920
      readonly property int screenHeight: modelData ? modelData.height : 1080
      readonly property int sceneHeight: Math.round(Math.min(screenHeight * 0.5, 330 * root.sceneScale * screenHeight / 1080))
      readonly property int sceneWidth: Math.round(sceneHeight * 560 / 300)

      visible: root.linkState === "linked" && !root.hidden && !root.sessionLocked
      color: "transparent"
      implicitWidth: sceneWidth
      implicitHeight: sceneHeight + scene.headroom
      anchors { bottom: true; left: root.position !== "right"; right: root.position === "right" }
      margins {
        bottom: 0
        left: root.position === "center" ? Math.max(0, Math.round((screenWidth - sceneWidth) / 2)) : (root.position === "left" ? Math.round(screenWidth * 0.04) : 0)
        right: root.position === "right" ? Math.round(screenWidth * 0.04) : 0
      }
      exclusionMode: ExclusionMode.Ignore
      WlrLayershell.namespace: "omarchy-campfire"
      WlrLayershell.layer: WlrLayer.Bottom
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

      mask: Region { item: scene.hitZone }

      onDesktopInViewChanged: root.sceneShown = desktopInView && visible
      onVisibleChanged: root.sceneShown = desktopInView && visible

      CampScene {
        id: scene
        anchors.fill: parent
        service: root
        running: win.visible && win.desktopInView
      }
    }
  }

  Component.onCompleted: check()
}
