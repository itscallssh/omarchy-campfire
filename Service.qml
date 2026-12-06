import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.Commons
import qs.Commons as Commons
import "Fire.js" as Fire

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
  // the Lakeside wallpaper comes on with the plugin; turning it off puts the old one back
  readonly property bool wallpaper: String(setting("wallpaper", "true")) !== "false"
  property bool wallpaperDone: false
  onWallpaperChanged: if (wallpaperDone) wallTimer.restart()
  Timer { id: wallTimer; interval: 1500; onTriggered: root.syncWallpaper() }
  function syncWallpaper() {
    if (wallProc.running) { wallTimer.restart(); return }
    wallProc.command = [root.helper, "wallpaper", root.wallpaper ? "apply" : "restore"]
    wallProc.running = true
  }
  Process { id: wallProc; onExited: root.wallpaperDone = true }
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
  property bool loginDone: false

  function validName(n) { return /^[A-Za-z0-9]([A-Za-z0-9]|-[A-Za-z0-9]){0,38}$/.test(String(n || "")) }
  function plain(s) { return String(s === undefined || s === null ? "" : s).replace(/[\u0000-\u0008\u000B-\u001F\u007F]/g, "") }

  function check() {
    if (statusProc.running || loginProc.running) return
    statusProc.running = true
  }
  function login(source) {
    if (loginProc.running) return
    loginState = "starting"
    loginDone = false
    loginError = ""
    loginCode = ""
    loginProc.command = [helper, "login", source === "paperplanes" ? "paperplanes" : "device"]
    loginProc.running = true
  }
  function cancelLogin() { loginState = ""; loginDone = false; loginProc.running = false }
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
          // The helper is still running while this line is read, so check()
          // would skip; take the name now and check once it has exited.
          if (root.validName(j.user)) root.user = j.user
          root.via = String(j.via || "device")
          root.loginDone = true
          root.linkState = "checking"
          root.loginState = ""
        } else if (j.event === "error") {
          root.loginState = "error"
          root.loginError = String(j.reason || "failed")
        }
      }
    }
    onExited: function(code) {
      if (root.loginDone) {
        root.loginDone = false
        root.check()
      } else if (root.loginState === "starting" || root.loginState === "code") {
        // the helper stopped without a word (crashed or was killed)
        root.loginState = "error"
        root.loginError = "failed"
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
  property var waves: ({})          // user -> scene second they waved

  // ---------------------------------------------------------------- games round the fire
  readonly property int cardCount: 48
  readonly property real roastBurn: 1.45 // a marshmallow left this long (toast units) falls in
  readonly property real roastSecs: 16   // seconds from raw to charcoal
  property var roasts: ({})         // user -> wall second they put a marshmallow in
  property var tosses: ({})         // user -> scene second they threw a log
  property var logTimes: []         // wall seconds logs went on (the fire grows, then settles)
  property var pops: ({})           // user -> {kind, n, at}: a die, a coin, a verdict over their head
  property var card: null           // {n, by, at}: the question card over the fire
  property var recentCards: []
  function wallNow() { return Date.now() / 1000 }
  function toastOf(name) {
    var st = roasts[String(name).toLowerCase()]
    return st === undefined ? null : Math.max(0, (wallNow() - st) / roastSecs)
  }
  // logs on in the last ten minutes, and how much warmer that makes the fire
  function logsNow(wall) {
    var n = 0
    for (var i = 0; i < logTimes.length; i++) if (wall - logTimes[i] < 600) n++
    return n
  }
  function warmthNow(wall) {
    var w = 0
    for (var i = 0; i < logTimes.length; i++) w += 0.22 * Math.exp(-(wall - logTimes[i]) / 300)
    return Math.min(0.6, w)
  }
  readonly property bool roasting: roasts[user.toLowerCase()] !== undefined
  function roast() {
    if (!active) return
    var me = user.toLowerCase()
    if (roasts[me] !== undefined) return eat()
    var r = Object.assign({}, roasts); r[me] = wallNow(); roasts = r
    send({ op: "play", circle: active, game: "mallow", action: "start" })
  }
  function eat() {
    var me = user.toLowerCase(), k = toastOf(me)
    if (k === null) return
    endRoast(me)
    var n = Math.round(Math.min(k, 1.2) * 100)
    showPop(user, "mallow", n)
    note(user, "mallow", n, true)
    send({ op: "play", circle: active, game: "mallow", action: "eat", n: n })
  }
  function endRoast(key) { var r = Object.assign({}, roasts); delete r[key]; roasts = r }
  Timer {
    // only while your own marshmallow is in the fire: it falls in if you forget it
    interval: 250
    repeat: true
    running: root.roasting
    onTriggered: {
      var k = root.toastOf(root.user)
      if (k !== null && k > root.roastBurn) {
        root.endRoast(root.user.toLowerCase())
        root.showPop(root.user, "drop", 0)
        root.note(root.user, "drop", 0, true)
        root.send({ op: "play", circle: root.active, game: "mallow", action: "drop" })
      }
    }
  }
  function throwLog() {
    if (!active) return
    tossLocal(user)
    send({ op: "play", circle: active, game: "log" })
  }
  function tossLocal(name) {
    var t = Object.assign({}, tosses); t[String(name).toLowerCase()] = clock; tosses = t
    logTimes = logTimes.filter(function(x) { return root.wallNow() - x < 900 }).concat([wallNow()])
    note(name, "log", 0, name === user)
    Qt.callLater(function() { root.kindle(1) })
  }
  function roll() {
    if (!active) return
    var n = 1 + Math.floor(Math.random() * 6)
    showPop(user, "roll", n); note(user, "roll", n, true)
    send({ op: "play", circle: active, game: "roll", n: n })
  }
  function flip() {
    if (!active) return
    var n = Math.random() < 0.5 ? 0 : 1
    showPop(user, "coin", n); note(user, "coin", n, true)
    send({ op: "play", circle: active, game: "coin", n: n })
  }
  function drawCard() {
    if (!active) return
    var n, guard = 0
    do { n = Math.floor(Math.random() * cardCount) } while (recentCards.indexOf(n) >= 0 && guard++ < 40)
    send({ op: "play", circle: active, game: "card", n: n })
  }
  // the shooting star everyone in this circle sees right now, if any
  function starNow() { return active ? Fire.starNear(active, wallNow()) : null }
  property real lastWish: 0
  function wish() {
    var st = starNow()
    if (!st || lastWish >= st.start) return
    lastWish = st.start
    addBurst("star", user)
    note(user, "wish", 0, true)
    send({ op: "play", circle: active, game: "wish" })
  }
  function showPop(name, kind, n) {
    var p = Object.assign({}, pops); p[String(name).toLowerCase()] = { kind: kind, n: n, at: Date.now() }; pops = p
  }
  // a line in the chat log for what happened (rolls, cards, roasts...)
  function note(name, kind, n, mine) {
    var item = { id: "p" + Date.now() + ":" + String(name) + ":" + kind, circle: active, user: String(name), kind: kind, n: n,
                 text: "", ts: Math.floor(wallNow()), mine: !!mine }
    log = log.concat([item]).slice(-300)
  }
  property int unread: 0            // said while the panel was closed
  property int mentions: 0          // of those, the ones that named you

  // who sits around the fire, you first, then everyone else seen in the last
  // ten minutes, then the rest of the circle (dimmed as away)
  readonly property var seated: {
    rev
    var c = activeCircle
    if (!c) return []
    var now = Date.now() / 1000
    var out = [{ name: user, away: myState === "away", focus: focusRemaining > 0, you: true, song: mySong,
                 wave: waves[user.toLowerCase()] === undefined ? -99 : waves[user.toLowerCase()] }]
    var rest = []
    for (var i = 0; i < c.members.length; i++) {
      var m = c.members[i]
      if (m.toLowerCase() === user.toLowerCase()) continue
      var p = people[m.toLowerCase()]
      var here = p && now - p.seen < 75 && p.state !== "away"
      var entry = { name: m, away: !here, focus: !!(p && p.focus), song: p ? p.song : "", verified: !!(p && p.verified), seen: p ? p.seen : 0,
                    wave: waves[m.toLowerCase()] === undefined ? -99 : waves[m.toLowerCase()] }
      if (here) out.push(entry); else rest.push(entry)
    }
    rest.sort(function(a, b) { return b.seen - a.seen })
    return out.concat(rest).slice(0, 8)
  }
  // the names in seat order; changes only when someone sits down, leaves or
  // moves, so the faces on the desktop are not rebuilt on every heartbeat
  property var seatNames: []
  property var seatSince: ({})      // name -> scene second they sat down (they fade in)
  onSeatedChanged: {
    var names = seated.map(function(x) { return x.name })
    if (names.join(",") === seatNames.join(",")) return
    var since = {}
    for (var i = 0; i < names.length; i++) {
      var k = names[i].toLowerCase()
      since[k] = seatSince[k] !== undefined ? seatSince[k] : (seatNames.length ? clock : -99)
    }
    seatSince = since
    seatNames = names
  }
  function seatOf(name) { for (var i = 0; i < seated.length; i++) if (seated[i].name === name) return seated[i]; return null }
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
             || Object.keys(root.pops).length > 0 || root.card !== null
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
    roasts = ({}); tosses = ({}); logTimes = []; pops = ({}); card = null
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
    var cmd = { "/roll": roll, "/dice": roll, "/coin": flip, "/flip": flip, "/card": drawCard, "/q": drawCard,
                "/log": throwLog, "/roast": roast, "/mallow": roast, "/wish": wish, "/wave": wave }[text.toLowerCase()]
    if (cmd) {
      typeTimer.stop(); myDraft = ""
      var d0 = Object.assign({}, drafts); delete d0[user.toLowerCase()]; drafts = d0
      send({ op: "type", circle: active, text: "" })
      cmd()
      return true
    }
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
  // wave at the fire: ripples round your face on everyone's desktop
  function wave() {
    markWave(user)
    send({ op: "spark", circle: active, kind: "wave" })
  }
  function markWave(name) {
    var w = Object.assign({}, waves); w[String(name).toLowerCase()] = clock; waves = w
    rev++
  }
  function mentionsMe(text) {
    return user !== "" && new RegExp("(^|[^A-Za-z0-9-])@" + user.replace(/-/g, "\\-") + "(?![A-Za-z0-9-])", "i").test(String(text))
  }
  onPanelOpenChanged: if (panelOpen) { unread = 0; mentions = 0 }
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
    kindle(1)
  }
  function kindle(amount) {
    flare = Math.max(flare, amount)
    flareFade.restart()
  }
  property real flare: 0            // a stoke makes the fire leap for a moment
  NumberAnimation { id: flareFade; target: root; property: "flare"; to: 0; duration: Style.duration(1400); easing.type: Easing.OutCubic }

  function expire() {
    var now = Date.now(), changed = false
    var d = Object.assign({}, drafts)
    for (var k in d) if (now - d[k].at > 12000) { delete d[k]; changed = true }
    if (changed) drafts = d
    changed = false
    var s = Object.assign({}, said)
    for (var k2 in s) if (now - s[k2].at > 9000) { delete s[k2]; changed = true }
    if (changed) said = s
    changed = false
    var pp = Object.assign({}, pops)
    for (var k3 in pp) if (now - pp[k3].at > 4200) { delete pp[k3]; changed = true }
    if (changed) pops = pp
    if (card && now - card.at > 45000) card = null
    // someone else's marshmallow they never pulled out
    var rr = null
    for (var k4 in roasts) if (k4 !== user.toLowerCase() && wallNow() - roasts[k4] > roastSecs * roastBurn + 2) { rr = rr || Object.assign({}, roasts); delete rr[k4] }
    if (rr) roasts = rr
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
        if (!item.mine) kindle(0.45)
        var named = !item.mine && mentionsMe(item.text)
        if (!item.mine && !panelOpen) { unread++; if (named) mentions++ }
        if (named && !panelOpen) notify(root.strings.t("notify.mention.title").split("%1").join(item.user), item.text, "mention")
        else if (!item.mine && !panelOpen && !sceneShown) notify(item.user, item.text, "say")
      }
      if (!item.mine) touch(item.user, item.verified)
      break
    case "spark":
      if (j.circle !== active || j.mine) break
      if (j.kind === "wave") markWave(j.user)
      else addBurst(j.kind, j.user)
      break
    case "play":
      onPlay(j)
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
  function onPlay(j) {
    if (!validName(j.user)) return
    var key = String(j.user).toLowerCase(), n = j.n | 0
    if (j.game === "card") {
      // cards stay in the history: show it in the log, float it only when fresh
      var id = String(j.id)
      for (var i = log.length - 1; i >= 0 && i >= log.length - 80; i--) if (log[i].id === id) return
      if (n < 0 || n >= cardCount) return
      var item = { id: id, circle: String(j.circle), user: String(j.user), kind: "card", n: n, text: "", ts: j.ts | 0, mine: !!j.mine }
      var l = log.concat([item]); l.sort(function(a, b) { return a.ts - b.ts }); log = l.slice(-300)
      recentCards = recentCards.concat([n]).slice(-12)
      if (j.circle === active && wallNow() - item.ts < 40) {
        card = { n: n, by: String(j.user), at: Date.now() - Math.max(0, wallNow() - item.ts) * 1000 }
        kindle(0.6)
        if (!j.mine && !panelOpen) unread++
      }
      if (!j.mine) touch(j.user, j.verified)
      return
    }
    if (j.circle !== active || j.mine) return
    touch(j.user, j.verified)
    switch (j.game) {
    case "mallow":
      if (j.action === "start") { var r = Object.assign({}, roasts); r[key] = wallNow(); roasts = r }
      else {
        endRoast(key)
        showPop(j.user, j.action === "drop" ? "drop" : "mallow", n)
        note(j.user, j.action === "drop" ? "drop" : "mallow", n, false)
        if (j.action === "eat" && n >= 55 && n < 80) addBurst("star", j.user)
      }
      break
    case "log": tossLocal(j.user); break
    case "roll": if (n >= 1 && n <= 6) { showPop(j.user, "roll", n); note(j.user, "roll", n, false) } break
    case "coin": showPop(j.user, "coin", n ? 1 : 0); note(j.user, "coin", n ? 1 : 0, false); break
    case "wish": addBurst("star", j.user); note(j.user, "wish", 0, false); break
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
             "--urgency=" + (kind === "invite" || kind === "mention" ? "normal" : "low"),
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
  property string mentionRequest: ""  // a face you clicked: the panel starts your line with @name
  function requestPanel(name) {
    mentionRequest = validName(name) ? name : ""
    panelRequests++
  }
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
      // with the Lakeside wallpaper the fire sits on the clearing by the water:
      // where that spot of the picture lands once it covers the screen
      readonly property bool onClearing: root.wallpaper && root.position === "center"
      readonly property real coverScale: Math.max(screenWidth / 2560, screenHeight / 1440)
      readonly property real spotX: 2560 * 0.526 * coverScale - (2560 * coverScale - screenWidth) / 2
      readonly property real spotY: 1440 * 0.815 * coverScale - (1440 * coverScale - screenHeight) / 2

      visible: root.linkState === "linked" && !root.hidden && !root.sessionLocked
      color: "transparent"
      implicitWidth: sceneWidth
      implicitHeight: sceneHeight + scene.headroom
      anchors { bottom: true; left: root.position !== "right"; right: root.position === "right" }
      margins {
        bottom: win.onClearing ? Math.max(0, Math.round(screenHeight - spotY - sceneHeight * 0.16)) : 0
        left: win.onClearing ? Math.max(0, Math.round(spotX - sceneWidth / 2)) : root.position === "center" ? Math.max(0, Math.round((screenWidth - sceneWidth) / 2)) : (root.position === "left" ? Math.round(screenWidth * 0.04) : 0)
        right: root.position === "right" ? Math.round(screenWidth * 0.04) : 0
      }
      exclusionMode: ExclusionMode.Ignore
      WlrLayershell.namespace: "omarchy-campfire"
      WlrLayershell.layer: WlrLayer.Bottom
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

      mask: Region { item: scene.hitZone; Region { item: scene.cardZone } }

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

  Component.onCompleted: { check(); wallTimer.start() }
}
