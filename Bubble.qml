import QtQuick
import qs.Commons
import qs.Commons as Commons

// A speech bubble over someone's head. While they type, the letters arrive
// one after another, catching up with what they have typed so far, with a
// caret at the end; when they press Enter it settles into what they said.
Item {
  id: root

  property real unit: 1
  property string target: ""
  property bool typing: false
  property bool shown: false
  property real tailX: width / 2

  // the text on screen trails the target by a few letters at most
  property string visibleText: ""
  onTargetChanged: {
    if (target.indexOf(visibleText) !== 0 || Style.duration(1000) === 0 || !typing) visibleText = target
    else if (!reveal.running) reveal.start()
  }
  Timer {
    id: reveal
    interval: 28
    repeat: true
    onTriggered: {
      if (root.target.indexOf(root.visibleText) !== 0 || root.visibleText.length >= root.target.length) {
        root.visibleText = root.target
        stop()
        return
      }
      var gap = root.target.length - root.visibleText.length
      root.visibleText = root.target.slice(0, root.visibleText.length + (gap > 12 ? 3 : 1))
    }
  }

  readonly property real pad: 7 * unit
  // right-to-left text (Persian, Arabic, Hebrew) puts the caret on the left
  readonly property bool rtl: /^[^A-Za-z\u00C0-\u024F]*[\u0590-\u08FF\uFB1D-\uFDFF\uFE70-\uFEFC]/.test(target)
  readonly property real caretRoom: typing ? caret.width + 2 * unit : 0
  width: Math.min(200 * unit, label.implicitWidth + pad * 2 + caretRoom)
  height: label.height + pad * 2
  opacity: shown && target !== "" ? 1 : 0
  visible: opacity > 0
  Behavior on opacity { NumberAnimation { duration: Style.duration(220); easing.type: Easing.OutCubic } }

  Rectangle {
    id: body
    anchors.fill: parent
    radius: Math.min(10 * root.unit, height / 2)
    color: Qt.rgba(Commons.Color.popups.background.r, Commons.Color.popups.background.g, Commons.Color.popups.background.b, 0.92)
    border.width: Math.max(1, Math.round(root.unit))
    border.color: root.typing ? Qt.rgba(Commons.Color.popups.border.r, Commons.Color.popups.border.g, Commons.Color.popups.border.b, 0.55) : Commons.Color.popups.border
  }
  // the tail points at the speaker's head
  Rectangle {
    width: 9 * root.unit
    height: width
    rotation: 45
    x: Math.max(body.radius, Math.min(root.width - body.radius - width, root.tailX - width / 2))
    y: root.height - height / 2 - Math.max(1, Math.round(root.unit))
    color: body.color
    border.width: body.border.width
    border.color: body.border.color
    z: -1
  }
  Rectangle {
    // hides the tail's top border inside the bubble
    width: 9 * root.unit
    height: 5 * root.unit
    x: Math.max(body.radius, Math.min(root.width - body.radius - width, root.tailX - width / 2))
    y: root.height - height - Math.max(1, Math.round(root.unit))
    color: body.color
  }

  Text {
    id: label
    x: root.pad + (root.rtl ? root.caretRoom : 0)
    y: root.pad
    width: Math.min(implicitWidth, 200 * root.unit - root.pad * 2 - root.caretRoom)
    textFormat: Text.PlainText
    wrapMode: Text.Wrap
    maximumLineCount: 4
    elide: Text.ElideRight
    text: root.visibleText
    color: Commons.Color.popups.text
    opacity: root.typing ? 0.85 : 1
    font.family: Style.font.family
    font.pixelSize: Math.max(9, Math.round(12 * root.unit))
  }
  Rectangle {
    id: caret
    visible: root.typing
    width: Math.max(1, Math.round(1.5 * root.unit))
    height: Math.round(13 * root.unit)
    x: root.rtl ? label.x - width - 2 * root.unit : label.x + label.width + 2 * root.unit
    y: label.y + label.height - height - 1 * root.unit
    color: Commons.Color.accent
    SequentialAnimation on opacity {
      running: root.typing && root.visible && Style.duration(1000) > 0
      loops: Animation.Infinite
      NumberAnimation { to: 0.15; duration: Style.duration(420); easing.type: Easing.OutCubic }
      NumberAnimation { to: 1; duration: Style.duration(420); easing.type: Easing.OutCubic }
    }
  }
}
