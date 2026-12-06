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
  readonly property real heat: Math.min(1, Fire.heatFor(service ? service.presentCount : 1, seated.length) + (service ? service.flare * 0.35 : 0))
  readonly property real calm: service && service.focusRemaining > 0 ? 0.8 : 0

  // speech bubbles that would overlap climb above one another
  property var lifts: ({})
  function relayout() {
    var items = []
    for (var i = 0; i < people.count; i++) {
      var d = people.itemAt(i)
      if (!d || !d.bubble.shown || d.bubble.target === "") continue
      items.push({ i: i, x: d.bubble.x, y: d.bubbleTop, w: d.bubble.width, h: d.bubble.height })
    }
    lifts = Fire.stackBubbles(items, 4 * s)
  }

  // what the window lets the pointer reach: the fire and the people
  property alias hitZone: hitZone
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

    Canvas {
      id: canvas
      anchors.fill: parent
      renderTarget: Canvas.Image
      renderStrategy: Canvas.Cooperative
      property real t: root.service ? root.service.clock : 0
      onPaint: {
        if (width <= 0 || height <= 0) return
        var ctx = getContext("2d")
        var live = Fire.paintScene(ctx, width, height, t, {
          heat: root.heat, calm: root.calm, focus: root.service ? root.service.focusProgress : 0,
          people: root.seated, bursts: root.service ? root.service.bursts : []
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

    Repeater {
      id: people
      model: root.seated

      Item {
        id: person
        required property var modelData
        required property int index
        readonly property var seat: Fire.seat(index, root.seated.length, ground.width, ground.height)
        readonly property var head: Fire.headOf(seat, ground.height, root.service ? root.service.clock : 0, Fire.seedOf(modelData.name), modelData.away)
        readonly property string key: String(modelData.name).toLowerCase()
        readonly property var draft: root.service ? root.service.drafts[key] : undefined
        readonly property var line: root.service ? root.service.said[key] : undefined
        property alias bubble: bubble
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
          opacity: person.modelData.away ? 0.55 : 1

          Rectangle {
            anchors.fill: parent
            anchors.margins: -Math.max(1, Math.round(root.s * 2))
            radius: width / 2
            color: "transparent"
            border.width: Math.max(1, Math.round(root.s * 2))
            border.color: person.modelData.focus ? "#8cb4ff" : person.modelData.you ? Commons.Color.accent : Qt.rgba(1, 0.62, 0.3, 0.55)
          }
          Avatar { anchors.fill: parent; name: person.modelData.name }
          MouseArea {
            id: faceHover
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: if (root.service) root.service.requestPanel()
          }
        }

        // name on the log; a note when something is playing (hover the face to read it)
        Text {
          x: person.seat.x - width / 2 - person.seat.side * 8 * root.s
          y: person.seat.y + 4 * root.s
          opacity: person.modelData.away ? 0.5 : 0.85
          textFormat: Text.PlainText
          text: (person.modelData.you ? root.service.strings.t("scene.you") : person.modelData.name) + (person.modelData.song ? " \u266A" : "")
          color: "#f2e3d0"
          style: Text.Raised
          styleColor: "#000000"
          font.family: Style.font.family
          font.pixelSize: Math.max(9, Math.round(10.5 * root.s))
        }

        // what they are typing, as they type it; then what they said
        Bubble {
          id: bubble
          unit: root.s
          typing: !!person.draft && !person.line
          target: person.draft ? person.draft.text : (person.line ? person.line.text : (faceHover.containsMouse && person.modelData.song ? "\u266A " + person.modelData.song : ""))
          shown: !!person.draft || !!person.line || (faceHover.containsMouse && !!person.modelData.song)
          x: Math.max(4, Math.min(root.width - width - 4, person.head.x - width / 2))
          y: person.head.y - person.head.r * 1.5 - height - person.lift
          tailX: person.head.x - x
          onWidthChanged: Qt.callLater(root.relayout)
          onHeightChanged: Qt.callLater(root.relayout)
          onShownChanged: Qt.callLater(root.relayout)
          onTargetChanged: Qt.callLater(root.relayout)
        }
      }
    }
  }
}
