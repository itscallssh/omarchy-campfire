import QtQuick
import qs.Commons
import qs.Commons as Commons

// A question card drawn from the deck, floating over the fire for everyone.
// It tips in like a card dealt onto the table and sways a little in the heat.
Item {
  id: root

  property real unit: 1
  property var card: null           // {n, by, at}
  property var strings: null
  property string me: ""
  property string fontFamily: Style.font.family

  function t(k) { return strings ? strings.t(k) : k }
  readonly property bool live: card !== null
  property var shownCard: null      // keeps the text while it fades out
  onCardChanged: if (card) shownCard = card

  width: 230 * unit
  height: col.implicitHeight + 22 * unit
  opacity: live ? 1 : 0
  visible: opacity > 0.01
  Behavior on opacity { NumberAnimation { duration: Style.duration(320); easing.type: Easing.OutCubic } }
  property real deal: live ? 1 : 0
  Behavior on deal { NumberAnimation { duration: Style.duration(520); easing.type: Easing.OutBack } }
  rotation: (1 - deal) * -14 + (shownCard ? ((shownCard.n % 5) - 2) * 0.8 : 0)
  scale: 0.85 + 0.15 * deal
  transform: Translate { y: (1 - root.deal) * 18 * root.unit }

  // a soft warm shadow cast by the fire
  Rectangle {
    anchors.fill: face
    anchors.margins: -2 * root.unit
    anchors.topMargin: 4 * root.unit
    radius: face.radius + 2 * root.unit
    color: Qt.rgba(0, 0, 0, 0.35)
  }
  Rectangle {
    id: face
    anchors.fill: parent
    radius: 9 * root.unit
    gradient: Gradient {
      GradientStop { position: 0; color: "#fff6e6" }
      GradientStop { position: 1; color: "#f3dfc0" }
    }
    border.width: Math.max(1, root.unit)
    border.color: "#e2b878"
    // a thin inner frame like a printed card
    Rectangle {
      anchors.fill: parent
      anchors.margins: 4 * root.unit
      radius: parent.radius - 3 * root.unit
      color: "transparent"
      border.width: Math.max(1, 0.8 * root.unit)
      border.color: Qt.rgba(0.78, 0.5, 0.2, 0.35)
    }
  }
  Column {
    id: col
    x: 14 * root.unit
    y: 11 * root.unit
    width: root.width - 28 * root.unit
    spacing: 5 * root.unit
    Text {
      width: parent.width
      horizontalAlignment: Text.AlignHCenter
      textFormat: Text.PlainText
      text: "\u{F0EDD}  " + root.t("card.title")
      color: "#b0641e"
      font.family: root.fontFamily
      font.pixelSize: 9.5 * root.unit
      font.bold: true
      font.letterSpacing: 0.4 * root.unit
    }
    Text {
      width: parent.width
      horizontalAlignment: Text.AlignHCenter
      wrapMode: Text.Wrap
      textFormat: Text.PlainText
      text: root.shownCard ? root.t("card." + root.shownCard.n) : ""
      color: "#3b2614"
      font.family: root.fontFamily
      font.pixelSize: 13.5 * root.unit
      lineHeight: 1.08
    }
    Text {
      width: parent.width
      horizontalAlignment: Text.AlignHCenter
      textFormat: Text.PlainText
      text: root.shownCard ? root.t("card.by").split("%1").join(root.shownCard.by === root.me ? root.t("scene.you") : root.shownCard.by) : ""
      color: "#9a7a58"
      font.family: root.fontFamily
      font.pixelSize: 9 * root.unit
    }
  }
}
