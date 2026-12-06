import QtQuick
import qs.Commons
import qs.Commons as Commons

// What just happened over someone's head: a die tumbling to its number, a
// coin flipping to heads or tails, or how their marshmallow came out.
// It springs in, holds, and floats away; nothing runs once it is gone.
Item {
  id: root

  property real unit: 1
  property var pop: null            // {kind: roll|coin|mallow|drop, n, at}
  property var strings: null
  property string fontFamily: Style.font.family

  readonly property string kind: pop ? pop.kind : ""
  readonly property bool token: kind === "roll" || kind === "coin"
  readonly property string verdictKey: kind === "drop" ? "drop" : kind === "mallow" ? verdictOf(pop.n / 100) : ""
  function verdictOf(k) { return k < 0.3 ? "warm" : k < 0.55 ? "toasty" : k < 0.8 ? "golden" : k < 1.0 ? "crispy" : "charcoal" }
  function t(k) { return strings ? strings.t(k) : k }

  width: token ? 26 * unit : pill.width
  height: token ? 26 * unit : pill.height

  // every new pop restarts the little show
  property real life: 0             // 0 in, 1 hold, 2 gone
  property real spin: 0
  onPopChanged: {
    show.stop()
    if (!pop) { life = 2; return }
    var age = Date.now() - pop.at
    if (age > 3800 || Style.duration(1000) === 0) { life = age > 3800 ? 2 : 1; spin = 1; return }
    life = 0; spin = 0
    show.start()
  }
  SequentialAnimation {
    id: show
    ParallelAnimation {
      NumberAnimation { target: root; property: "life"; from: 0; to: 1; duration: Style.duration(260); easing.type: Easing.OutBack }
      NumberAnimation { target: root; property: "spin"; from: 0; to: 1; duration: Style.duration(700); easing.type: Easing.OutCubic }
    }
    PauseAnimation { duration: Style.duration(2600) }
    NumberAnimation { target: root; property: "life"; to: 2; duration: Style.duration(420); easing.type: Easing.OutCubic }
  }

  opacity: life <= 1 ? Math.min(1, life * 1.4) : Math.max(0, 2 - life)
  visible: opacity > 0.01
  transform: Translate { y: (root.life > 1 ? -(root.life - 1) * 14 : (1 - Math.min(1, root.life)) * 6) * root.unit }
  scale: life <= 1 ? 0.6 + 0.4 * life : 1

  // ---------------------------------------------------------------- die
  Rectangle {
    id: die
    visible: root.kind === "roll"
    anchors.fill: parent
    radius: 6 * root.unit
    rotation: (1 - root.spin) * 540
    gradient: Gradient {
      GradientStop { position: 0; color: "#fffaf0" }
      GradientStop { position: 1; color: "#e7dccb" }
    }
    border.width: Math.max(1, root.unit)
    border.color: "#b9a88f"
    // while it tumbles the face changes; it lands on the real number
    readonly property int face: root.spin < 0.85 ? 1 + Math.floor(root.spin * 23) % 6 : (root.pop ? root.pop.n : 1)
    readonly property var pips: [[], [[1, 1]], [[0, 0], [2, 2]], [[0, 0], [1, 1], [2, 2]],
      [[0, 0], [2, 0], [0, 2], [2, 2]], [[0, 0], [2, 0], [1, 1], [0, 2], [2, 2]], [[0, 0], [2, 0], [0, 1], [2, 1], [0, 2], [2, 2]]][face] || []
    Repeater {
      model: die.pips
      Rectangle {
        required property var modelData
        width: 4.6 * root.unit; height: width; radius: width / 2
        color: die.face === 1 ? "#d2463c" : "#2b2321"
        x: die.width * (0.23 + modelData[0] * 0.27) - width / 2
        y: die.height * (0.23 + modelData[1] * 0.27) - height / 2
      }
    }
  }

  // ---------------------------------------------------------------- coin
  Item {
    id: coin
    visible: root.kind === "coin"
    anchors.fill: parent
    // a flip is the coin squashing edge-on a few times
    readonly property real turn: root.spin * 6 * Math.PI
    transform: Scale { origin.x: coin.width / 2; xScale: Math.max(0.08, Math.abs(Math.cos(coin.turn))) }
    Rectangle {
      anchors.fill: parent
      radius: width / 2
      gradient: Gradient {
        GradientStop { position: 0; color: "#ffe39a" }
        GradientStop { position: 1; color: "#c8902e" }
      }
      border.width: Math.max(1, 1.5 * root.unit)
      border.color: "#a8741f"
      Text {
        anchors.centerIn: parent
        textFormat: Text.PlainText
        // heads is a sun, tails a crescent; the word is in the log
        text: root.spin < 0.85 ? "" : (root.pop && root.pop.n ? "\u263E" : "\u2600")
        color: "#7a4f12"
        font.pixelSize: 15 * root.unit
        font.bold: true
      }
    }
  }

  // ---------------------------------------------------------------- verdict
  Rectangle {
    id: pill
    visible: !root.token && root.kind !== ""
    width: label.implicitWidth + 14 * root.unit
    height: label.implicitHeight + 7 * root.unit
    radius: height / 2
    readonly property bool best: root.verdictKey === "golden"
    color: best ? "#ffcf6b" : root.verdictKey === "charcoal" || root.verdictKey === "drop" ? "#2a2220" : Qt.rgba(Commons.Color.popups.background.r, Commons.Color.popups.background.g, Commons.Color.popups.background.b, 0.92)
    border.width: Math.max(1, root.unit)
    border.color: best ? "#fff1c9" : Commons.Color.popups.border
    Text {
      id: label
      anchors.centerIn: parent
      textFormat: Text.PlainText
      text: root.verdictKey ? root.t("pop." + root.verdictKey) : ""
      color: pill.best ? "#3a2408" : root.verdictKey === "charcoal" || root.verdictKey === "drop" ? "#ffb07a" : Commons.Color.foreground
      font.family: root.fontFamily
      font.pixelSize: 11 * root.unit
      font.bold: true
    }
  }
}
