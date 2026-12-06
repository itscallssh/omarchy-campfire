import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// What was said around the fire today, and the line you are typing.
// Every letter you type is shown over your head at the fire as you type it.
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
    return service.log.filter(function(x) { return x.circle === a }).slice(-60)
  }
  readonly property string typingLine: {
    if (!service) return ""
    var names = []
    var me = service.user.toLowerCase()
    for (var k in service.drafts) if (k !== me) names.push(k)
    if (!names.length) return ""
    var shown = []
    var seated = service.seated
    for (var i = 0; i < seated.length; i++) if (names.indexOf(seated[i].name.toLowerCase()) >= 0) shown.push(seated[i].name)
    if (!shown.length) return ""
    return service.strings.tn("typing", shown.length).split("%1").join(shown.join(", "))
  }

  implicitHeight: list.height + typing.height + field.height + Style.space(12)

  function timeOf(ts) {
    var d = new Date(ts * 1000)
    return d.toLocaleTimeString(Qt.locale(Commons.I18n.formatLocale), "HH:mm")
  }

  ListView {
    id: list
    width: parent.width
    height: Style.space(210)
    clip: true
    spacing: Style.space(6)
    model: root.lines
    boundsBehavior: Flickable.StopAtBounds
    verticalLayoutDirection: ListView.TopToBottom
    onCountChanged: Qt.callLater(positionViewAtEnd)
    onHeightChanged: Qt.callLater(positionViewAtEnd)

    delegate: Column {
      required property var modelData
      width: ListView.view.width
      spacing: Style.space(1)
      Row {
        spacing: Style.space(6)
        Text {
          textFormat: Text.PlainText
          text: modelData.mine ? root.service.strings.t("scene.you") : modelData.user
          color: modelData.mine ? Commons.Color.accent : "#ffb36b"
          font.family: root.fontFamily
          font.pixelSize: Style.font.bodySmall
          font.bold: true
        }
        Text {
          textFormat: Text.PlainText
          text: root.timeOf(modelData.ts)
          color: Qt.darker(root.fg, 1.8)
          font.family: root.fontFamily
          font.pixelSize: Style.font.caption
          anchors.baseline: parent.children[0].baseline
        }
      }
      Text {
        width: parent.width
        textFormat: Text.PlainText
        wrapMode: Text.Wrap
        text: modelData.text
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

  Text {
    id: typing
    anchors.top: list.bottom
    anchors.topMargin: Style.space(6)
    width: parent.width
    height: Style.font.caption + Style.space(4)
    textFormat: Text.PlainText
    elide: Text.ElideRight
    text: root.typingLine
    color: Qt.darker(root.fg, 1.5)
    font.family: root.fontFamily
    font.pixelSize: Style.font.caption
    font.italic: true
  }

  TextField {
    id: field
    anchors.top: typing.bottom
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
