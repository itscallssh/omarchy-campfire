import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// What was said around the fire today, what friends are typing right now,
// and the line you are typing. Every letter you type shows over your head at
// the fire as you type it; Enter says it, Escape clears it.
Item {
  id: root

  property var service: null
  property color fg: Commons.Color.foreground
  property string fontFamily: Style.font.family
  property alias input: field
  signal closeRequested()

  readonly property var lines: {
    if (!service) return []
    var a = service.active
    return service.log.filter(function(x) { return x.circle === a }).slice(-80)
  }
  // what the others are typing this very moment, in seat order
  readonly property var live: {
    if (!service) return []
    var out = [], me = service.user.toLowerCase(), seated = service.seated
    for (var i = 0; i < seated.length; i++) {
      var k = seated[i].name.toLowerCase()
      if (k !== me && service.drafts[k]) out.push({ name: seated[i].name, text: service.drafts[k].text })
    }
    return out
  }

  function insertMention(name) {
    var t = field.text
    var tag = "@" + name + " "
    if (t.indexOf(tag) >= 0) { field.forceActiveFocus(); return }
    field.text = (t && !/\s$/.test(t) ? t + " " : t) + tag
    field.cursorPosition = field.text.length
    field.forceActiveFocus()
  }

  implicitHeight: list.height + liveCol.height + field.height + Style.space(12)

  function timeOf(ts) {
    return new Date(ts * 1000).toLocaleTimeString(Qt.locale(Commons.I18n.formatLocale), "HH:mm")
  }
  function startsGroup(i) {
    if (i === 0) return true
    var a = lines[i - 1], b = lines[i]
    return !!a.kind || a.user !== b.user || b.ts - a.ts > 300
  }
  // a line for something that happened round the fire
  function playText(x) {
    var t = service.strings, who = x.user, key
    if (x.kind === "roll") return t.t("play.roll").split("%1").join(who).split("%2").join(Commons.I18n.formatNumber(x.n))
    if (x.kind === "coin") key = "play.coin." + (x.n ? 1 : 0)
    else if (x.kind === "mallow") {
      var k = x.n / 100
      key = "play.mallow." + (k < 0.3 ? "warm" : k < 0.55 ? "toasty" : k < 0.8 ? "golden" : k < 1.0 ? "crispy" : "charcoal")
    } else key = "play." + x.kind
    return t.t(key).split("%1").join(who)
  }
  function playIcon(kind) {
    return ({ roll: "\u{F076E}", coin: "\u{F188F}", mallow: "\u{F1970}", drop: "\u{F1970}", log: "\u{F08C8}",
              wish: "\u{F1741}", card: "\u{F1738}" })[kind] || "\u{F0EDD}"
  }

  ListView {
    id: list
    width: parent.width
    height: Style.space(220)
    clip: true
    spacing: Style.space(2)
    model: root.lines
    boundsBehavior: Flickable.StopAtBounds
    onCountChanged: Qt.callLater(positionViewAtEnd)
    onHeightChanged: Qt.callLater(positionViewAtEnd)
    // keep the newest line in view while it settles, unless you scrolled back
    property bool following: true
    onMovementEnded: following = atYEnd
    onContentHeightChanged: if (following) Qt.callLater(positionViewAtEnd)

    delegate: Item {
      id: row
      required property var modelData
      required property int index
      readonly property bool sys: !!modelData.kind
      readonly property bool head: !sys && root.startsGroup(index)
      readonly property bool named: !modelData.kind && !modelData.mine && root.service && root.service.mentionsMe(modelData.text)
      width: ListView.view.width
      height: sys ? sysCol.y + sysCol.height + Style.space(4) : body.y + body.height + Style.space(2)

      // something that happened: a roll, a roast, a log, a question card
      Column {
        id: sysCol
        visible: row.sys
        y: Style.space(5)
        x: Style.space(8)
        width: row.width - Style.space(16)
        spacing: Style.space(4)
        Text {
          width: parent.width
          horizontalAlignment: Text.AlignHCenter
          wrapMode: Text.Wrap
          textFormat: Text.PlainText
          text: row.sys ? root.playIcon(row.modelData.kind) + "  " + root.playText(row.modelData) : ""
          color: row.modelData.kind === "mallow" && row.modelData.n >= 55 && row.modelData.n < 80 ? "#ffcf6b" : Qt.darker(root.fg, 1.35)
          font.family: root.fontFamily
          font.pixelSize: Style.font.caption
        }
        Rectangle {
          visible: row.modelData.kind === "card"
          width: parent.width
          height: visible ? cardText.implicitHeight + Style.space(14) : 0
          radius: Style.space(6)
          color: Qt.rgba(1, 0.86, 0.6, 0.08)
          border.width: 1
          border.color: Qt.rgba(1, 0.72, 0.4, 0.35)
          Text {
            id: cardText
            anchors.centerIn: parent
            width: parent.width - Style.space(16)
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            textFormat: Text.PlainText
            text: row.modelData.kind === "card" && root.service ? root.service.strings.t("card." + row.modelData.n) : ""
            color: "#ffd9a8"
            font.family: root.fontFamily
            font.pixelSize: Style.font.body
          }
        }
      }

      Rectangle {
        anchors.fill: parent
        anchors.topMargin: row.head ? Style.space(6) : 0
        visible: row.named && !row.sys
        radius: Style.space(4)
        color: Qt.rgba(Commons.Color.accent.r, Commons.Color.accent.g, Commons.Color.accent.b, 0.12)
      }

      Avatar {
        visible: row.head
        x: Style.space(2)
        y: Style.space(8)
        width: Style.space(22)
        height: width
        name: row.modelData.user
      }
      Row {
        id: who
        visible: row.head
        x: Style.space(32)
        y: row.head ? Style.space(6) : 0
        height: row.head ? implicitHeight : 0
        spacing: Style.space(6)
        Text {
          id: nameText
          textFormat: Text.PlainText
          text: row.modelData.mine ? root.service.strings.t("scene.you") : row.modelData.user
          color: row.modelData.mine ? Commons.Color.accent : "#ffb36b"
          font.family: root.fontFamily
          font.pixelSize: Style.font.bodySmall
          font.bold: true
          MouseArea {
            anchors.fill: parent
            enabled: !row.modelData.mine
            cursorShape: Qt.PointingHandCursor
            onClicked: root.insertMention(row.modelData.user)
          }
        }
        Text {
          textFormat: Text.PlainText
          text: root.timeOf(row.modelData.ts)
          color: Qt.darker(root.fg, 1.8)
          font.family: root.fontFamily
          font.pixelSize: Style.font.caption
          anchors.baseline: nameText.baseline
        }
      }
      Text {
        id: body
        visible: !row.sys
        x: Style.space(32)
        y: row.head ? who.y + who.height + Style.space(1) : 0
        width: row.width - x - Style.space(4)
        textFormat: Text.PlainText
        wrapMode: Text.Wrap
        text: row.modelData.text
        color: root.fg
        font.family: root.fontFamily
        font.pixelSize: Style.font.body
      }
    }

    Text {
      anchors.centerIn: parent
      width: parent.width * 0.8
      horizontalAlignment: Text.AlignHCenter
      visible: list.count === 0
      textFormat: Text.PlainText
      wrapMode: Text.Wrap
      text: root.service ? root.service.strings.t("chat.empty") : ""
      color: Qt.darker(root.fg, 1.6)
      font.family: root.fontFamily
      font.pixelSize: Style.font.bodySmall
    }
  }

  // friends typing right now, letter by letter, as they appear over their heads
  Column {
    id: liveCol
    anchors.top: list.bottom
    anchors.topMargin: Style.space(4)
    width: parent.width
    spacing: Style.space(2)
    height: Math.max(implicitHeight, Style.font.caption + Style.space(4))
    Repeater {
      model: root.live
      Row {
        required property var modelData
        width: liveCol.width
        spacing: Style.space(6)
        Text {
          textFormat: Text.PlainText
          text: modelData.name
          color: "#ffb36b"
          opacity: 0.8
          font.family: root.fontFamily
          font.pixelSize: Style.font.caption
          font.bold: true
        }
        Text {
          width: parent.width - x
          textFormat: Text.PlainText
          elide: Text.ElideLeft
          text: modelData.text + " \u258F"
          color: Qt.darker(root.fg, 1.35)
          font.family: root.fontFamily
          font.pixelSize: Style.font.caption
          font.italic: true
        }
      }
    }
  }

  TextField {
    id: field
    anchors.top: liveCol.bottom
    anchors.topMargin: Style.space(6)
    width: parent.width
    placeholderText: root.service ? root.service.strings.t("chat.placeholder") : ""
    font.family: root.fontFamily
    maximumLength: 280
    onTextChanged: if (root.service) root.service.type(text)
    onAccepted: if (root.service && root.service.say(text)) text = ""
    Keys.onEscapePressed: {
      if (text !== "") text = ""
      else root.closeRequested()
    }
  }
}
