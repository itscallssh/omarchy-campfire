import QtQuick
import qs.Commons
import qs.Commons as Commons
import "Fire.js" as Fire

// The fire, the people around it and what they are saying.
// The bottom of the item is the ground; the space above it is headroom for
// speech bubbles. The canvas moves only while `running` (the desktop is in
// view); otherwise it holds its last frame and costs nothing.
Item {
  id: root

  property var service: null
  property bool running: false

  readonly property real sceneH: Math.round(width * 300 / 560)
  readonly property real headroom: Math.round(width * 0.24)
  readonly property real s: width / 560
  readonly property bool still: Style.duration(1000) === 0
  readonly property var seated: service ? service.seated : []
  // the canvas gets each person with the moment they sat down, so they fade in
  readonly property var painted: {
    var since = service ? service.seatSince : ({})
    return seated.map(function(p) { return Object.assign({ since: since[p.name.toLowerCase()] }, p) })
  }
  readonly property real heat: Math.min(1, Fire.heatFor(service ? service.presentCount : 1, seated.length) + (service ? service.flare * 0.35 : 0))
  readonly property real calm: service && service.focusRemaining > 0 ? 0.8 : 0

  // speech bubbles that would overlap climb above one another
  property var lifts: ({})
  function relayout() {
    var items = []
    for (var i = 0; i < people.count; i++) {
      var d = people.itemAt(i)
      if (!d) continue
      // a die or a verdict over someone's head stays put; bubbles climb past it
      if (d.popItem.visible) items.push({ i: -100 + i, x: d.popItem.x, y: d.popItem.y, w: d.popItem.width, h: d.popItem.height })
      if (!d.bubble.shown || d.bubble.target === "") continue
      items.push({ i: i, x: d.bubble.x, y: d.bubbleTop - d.popTarget, w: d.bubble.width, h: d.bubble.height })
    }
    lifts = Fire.stackBubbles(items, 4 * s)
  }

  // what the window lets the pointer reach: the fire and the people
  property alias hitZone: hitZone
  property alias cardZone: cardZone
  // the shooting star in the sky right now (same moment for the whole circle)
  property var star: null
  property bool wishable: false
  Item {
    id: hitZone
    x: 0; width: root.width
    y: root.height - root.sceneH * 0.62
    height: root.sceneH * 0.62
  }

  Item {
    id: ground
    width: root.width
    height: root.sceneH
    anchors.bottom: parent.bottom

    // what changes only with the heat or the logs is painted on its own,
    // below and above the moving canvas, and repainted only when it changes
    property int logsOn: 0
    property real paintedHeat: -1
    function settle(heat, logs) {
      if (Math.abs(heat - paintedHeat) > 0.03 || logs !== logsOn) {
        paintedHeat = heat; logsOn = logs
        back.requestPaint(); front.requestPaint()
      }
    }
    Canvas {
      id: back
      anchors.fill: parent
      renderTarget: Canvas.Image
      onPaint: { if (width > 0 && height > 0) Fire.paintBack(getContext("2d"), width, height, Math.max(0, ground.paintedHeat), ground.logsOn) }
      onWidthChanged: requestPaint()
      onHeightChanged: requestPaint()
    }
    Canvas {
      id: canvas
      anchors.fill: parent
      renderTarget: Canvas.Image
      renderStrategy: Canvas.Cooperative
      property real t: root.service ? root.service.clock : 0
      onPaint: {
        if (width <= 0 || height <= 0) return
        var ctx = getContext("2d")
        var svc = root.service, wall = Date.now() / 1000
        // per frame: how toasted each marshmallow is, who just threw a log
        var people = root.painted
        if (svc) {
          people = people.map(function(p) {
            var k = p.name.toLowerCase()
            var extra = { wave: svc.waves[k], toss: svc.tosses[k] }
            var st = svc.roasts[k]
            if (st !== undefined) extra.toast = Math.max(0, (wall - st) / svc.roastSecs)
            return Object.assign(extra, p)
          })
        }
        var st2 = svc ? Fire.starNear(svc.active, wall) : null
        if (st2 !== root.star && (!st2 || !root.star || st2.start !== root.star.start)) root.star = st2
        root.wishable = !!st2 && wall >= st2.start && wall <= st2.start + st2.dur + 5 && svc.lastWish < st2.start
        var heat = Math.min(1, root.heat + (svc ? svc.warmthNow(wall) * 0.5 : 0))
        var logs = svc ? svc.logsNow(wall) : 0
        ground.settle(heat, logs)
        var live = Fire.paintScene(ctx, width, height, t, {
          heat: heat, calm: root.calm, layered: true,
          focus: svc ? svc.focusProgress : 0, logs: logs, wall: wall, star: st2,
          people: people, bursts: svc ? svc.bursts : []
        })
        if (root.service && live.length !== root.service.bursts.length) root.service.bursts = live
      }
      onWidthChanged: requestPaint()
      onHeightChanged: requestPaint()
      onAvailableChanged: requestPaint()
      onTChanged: if (!frames.running) requestPaint()
      Connections {
        target: root
        function onSeatedChanged() { canvas.requestPaint() }
        function onHeatChanged() { if (!frames.running) canvas.requestPaint() }
      }
    }

    Canvas {
      id: front
      anchors.fill: parent
      renderTarget: Canvas.Image
      onPaint: { if (width > 0 && height > 0) Fire.paintFront(getContext("2d"), width, height, Math.max(0, ground.paintedHeat)) }
      onWidthChanged: requestPaint()
      onHeightChanged: requestPaint()
    }

    // ~30 frames a second while the fire is in view, none otherwise
    FrameAnimation {
      id: frames
      running: root.running && !root.still && !!root.service
      property real acc: 0
      onTriggered: {
        acc += frameTime
        if (acc < 1 / 30) return
        root.service.clock += Math.min(acc, 0.1)
        acc = 0
        canvas.requestPaint()
      }
    }

    // the fire itself: click to stoke it (everyone sees the sparks),
    // right-click to open the circle
    MouseArea {
      readonly property var r: Fire.fireRect(ground.width, ground.height)
      x: r.x; y: r.y + r.height * 0.35; width: r.width; height: r.height * 0.65
      acceptedButtons: Qt.LeftButton | Qt.RightButton
      cursorShape: Qt.PointingHandCursor
      hoverEnabled: true
      onClicked: function(m) {
        if (!root.service) return
        if (m.button === Qt.RightButton) root.service.requestPanel()
        else root.service.stoke(m.modifiers & Qt.ShiftModifier ? "heart" : "spark")
      }
    }

    // your little tray, by your seat: shows when the pointer is over the scene
    HoverHandler { id: sceneHover }
    Row {
      id: tray
      readonly property int me: {
        var s = root.seated
        for (var i = 0; i < s.length; i++) if (s[i].you) return i
        return -1
      }
      readonly property var mySeat: me >= 0 ? Fire.seat(me, root.seated.length, ground.width, ground.height) : null
      visible: opacity > 0.01 && mySeat !== null
      opacity: sceneHover.hovered || root.service && root.service.roasting ? 1 : 0
      Behavior on opacity { NumberAnimation { duration: Style.duration(200); easing.type: Easing.OutCubic } }
      spacing: 5 * root.s
      x: mySeat ? Math.max(4, Math.min(ground.width - width - 4, mySeat.x - width / 2 - mySeat.side * 8 * root.s)) : 0
      y: mySeat ? Math.min(ground.height - height - 3 * root.s, mySeat.y + 20 * root.s) : 0
      Repeater {
        model: [
          { k: "roast", g: "\u{F1970}" }, { k: "log", g: "\u{F08C8}" }, { k: "roll", g: "\u{F076E}" },
          { k: "coin", g: "\u{F188F}" }, { k: "card", g: "\u{F1738}" }
        ]
        Rectangle {
          id: chipBtn
          required property var modelData
          readonly property bool lit: modelData.k === "roast" && root.service && root.service.roasting
          width: 22 * root.s; height: width; radius: width / 2
          color: chipArea.containsMouse || lit ? Qt.rgba(1, 0.62, 0.3, 0.9) : Qt.rgba(0.08, 0.06, 0.07, 0.72)
          border.width: Math.max(1, root.s)
          border.color: Qt.rgba(1, 0.62, 0.3, 0.6)
          Behavior on color { ColorAnimation { duration: Style.duration(120) } }
          Text {
            anchors.centerIn: parent
            textFormat: Text.PlainText
            text: chipBtn.modelData.g
            color: chipArea.containsMouse || chipBtn.lit ? "#1d1410" : "#ffd9b0"
            font.family: Style.font.family
            font.pixelSize: 12 * root.s
          }
          MouseArea {
            id: chipArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: {
              var sv = root.service
              if (!sv) return
              var k = chipBtn.modelData.k
              if (k === "roast") sv.roast()
              else if (k === "log") sv.throwLog()
              else if (k === "roll") sv.roll()
              else if (k === "coin") sv.flip()
              else sv.drawCard()
            }
          }
        }
      }
    }

    // a shooting star went by: anyone can make a wish for a few seconds
    Rectangle {
      id: wishPill
      readonly property var r: Fire.fireRect(ground.width, ground.height)
      x: (ground.width - width) / 2
      y: ground.height - height - 3 * root.s
      width: wishText.implicitWidth + 18 * root.s
      height: wishText.implicitHeight + 9 * root.s
      radius: height / 2
      opacity: root.wishable ? 1 : 0
      visible: opacity > 0.01
      Behavior on opacity { NumberAnimation { duration: Style.duration(260); easing.type: Easing.OutCubic } }
      color: wishArea.containsMouse ? "#fff1c9" : Qt.rgba(0.1, 0.08, 0.12, 0.82)
      border.width: Math.max(1, root.s)
      border.color: "#ffe6a8"
      z: 5
      Text {
        id: wishText
        anchors.centerIn: parent
        textFormat: Text.PlainText
        text: "\u{F1741}  " + (root.service ? root.service.strings.t("star.wish") : "")
        color: wishArea.containsMouse ? "#3a2408" : "#fff1c9"
        font.family: Style.font.family
        font.pixelSize: 11 * root.s
        font.bold: true
      }
      MouseArea {
        id: wishArea
        anchors.fill: parent
        enabled: root.wishable
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: if (root.service) root.service.wish()
      }
    }

    Repeater {
      id: people
      model: root.service ? root.service.seatNames : []

      Item {
        id: person
        required property string modelData
        required property int index
        readonly property var info: (root.seated[index] && root.seated[index].name === modelData) ? root.seated[index] : ({ name: modelData })
        readonly property real since: root.service && root.service.seatSince[modelData.toLowerCase()] !== undefined ? root.service.seatSince[modelData.toLowerCase()] : -99
        readonly property real arrive: Math.max(0, Math.min(1, ((root.service ? root.service.clock : 0) - since) / 0.9))
        readonly property var seat: Fire.seat(index, root.seated.length, ground.width, ground.height)
        readonly property var head: Fire.headOf(seat, ground.height, root.service ? root.service.clock : 0, Fire.seedOf(modelData), !!person.info.away)
        readonly property string key: modelData.toLowerCase()
        readonly property var draft: root.service ? root.service.drafts[key] : undefined
        readonly property var line: root.service ? root.service.said[key] : undefined
        property alias bubble: bubble
        // a pop over the head pushes the speech bubble up out of its way
        property alias popItem: pop
        readonly property real popTarget: pop.visible ? pop.height + 4 * root.s : 0
        property real popRoom: popTarget
        onPopTargetChanged: Qt.callLater(root.relayout)
        Behavior on popRoom { NumberAnimation { duration: Style.duration(200); easing.type: Easing.OutCubic } }
        property real lift: root.lifts[index] || 0
        Behavior on lift { NumberAnimation { duration: Style.duration(180); easing.type: Easing.OutCubic } }
        readonly property real bubbleTop: Fire.headOf(seat, ground.height, 0, 0, false).y - person.head.r * 1.5 - bubble.height

        // the avatar is the head
        Item {
          id: face
          x: person.head.x - width / 2
          y: person.head.y - height / 2
          width: Math.round(person.head.r * 2.3)
          height: width
          opacity: (person.info.away ? 0.55 : 1) * person.arrive

          Rectangle {
            anchors.fill: parent
            anchors.margins: -Math.max(1, Math.round(root.s * 2))
            radius: width / 2
            color: "transparent"
            border.width: Math.max(1, Math.round(root.s * 2))
            border.color: person.info.focus ? "#8cb4ff" : person.info.you ? Commons.Color.accent : Qt.rgba(1, 0.62, 0.3, 0.55)
          }
          Avatar { anchors.fill: parent; name: person.info.name }
          MouseArea {
            id: faceHover
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: if (root.service) {
              if (person.info.you) root.service.wave()
              else root.service.requestPanel(person.info.name)
            }
          }
        }

        // name on the log; a note when something is playing (hover the face to read it)
        Text {
          x: person.seat.x - width / 2 - person.seat.side * 8 * root.s
          y: person.seat.y + 4 * root.s
          opacity: (person.info.away ? 0.5 : 0.85) * person.arrive
          textFormat: Text.PlainText
          text: (person.info.you ? root.service.strings.t("scene.you") : person.info.name) + (person.info.song ? " \u266A" : "")
          color: "#f2e3d0"
          style: Text.Raised
          styleColor: "#000000"
          font.family: Style.font.family
          font.pixelSize: Math.max(9, Math.round(10.5 * root.s))
        }

        // a die, a coin or a roast verdict, beside their face (outside the bubble's way)
        Pop {
          id: pop
          unit: root.s
          strings: root.service ? root.service.strings : null
          pop: root.service ? (root.service.pops[person.key] || null) : null
          x: Math.max(2, Math.min(ground.width - width - 2, person.head.x - width / 2))
          y: person.head.y - person.head.r * 1.35 - height
          z: 3
        }

        // what they are typing, as they type it; then what they said
        Bubble {
          id: bubble
          unit: root.s
          typing: !!person.draft && !person.line
          target: person.draft ? person.draft.text : (person.line ? person.line.text : (faceHover.containsMouse && person.info.song ? "\u266A " + person.info.song : ""))
          shown: !!person.draft || !!person.line || (faceHover.containsMouse && !!person.info.song)
          x: Math.max(4, Math.min(root.width - width - 4, person.head.x - width / 2))
          y: person.head.y - person.head.r * 1.5 - height - person.lift - person.popRoom
          tailX: person.head.x - x
          onWidthChanged: Qt.callLater(root.relayout)
          onHeightChanged: Qt.callLater(root.relayout)
          onShownChanged: Qt.callLater(root.relayout)
          onTargetChanged: Qt.callLater(root.relayout)
        }
      }
    }
  }

  // the question card everyone is answering, floating over the fire
  QuestionCard {
    id: questionCard
    unit: root.s
    strings: root.service ? root.service.strings : null
    me: root.service ? root.service.user : ""
    card: root.service ? root.service.card : null
    x: (root.width - width) / 2
    y: Math.max(2, root.height - root.sceneH * 0.86 - height)
    z: 10
  }
  // the card can be clicked away; the window takes the pointer there only while it shows
  Item {
    id: cardZone
    x: questionCard.x; y: questionCard.y
    width: questionCard.live ? questionCard.width : 0
    height: questionCard.live ? questionCard.height : 0
    MouseArea {
      anchors.fill: parent
      enabled: questionCard.live
      cursorShape: Qt.PointingHandCursor
      onClicked: if (root.service) root.service.card = null
    }
  }
}
