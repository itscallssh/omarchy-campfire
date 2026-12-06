import QtQuick
import qs.Commons

// A round GitHub face. Painted on a Canvas with a circular clip, so it needs
// no shader effects and looks the same on every renderer. Until the picture
// arrives (or when there is no network) it shows the first letter instead.
Item {
  id: root
  property string name: ""
  readonly property string url: /^[A-Za-z0-9-]{1,39}$/.test(name) ? "https://avatars.githubusercontent.com/" + name + "?s=96" : ""
  readonly property bool ready: canvas.loaded

  Canvas {
    id: canvas
    anchors.fill: parent
    property bool loaded: false
    property string current: ""
    renderTarget: Canvas.Image
    function fetch() {
      if (!root.url || current === root.url) return
      if (current) unloadImage(current)
      current = root.url
      loaded = isImageLoaded(current)
      if (!loaded) loadImage(current)
      requestPaint()
    }
    onImageLoaded: { loaded = isImageLoaded(current); requestPaint() }
    onPaint: {
      var ctx = getContext("2d")
      ctx.clearRect(0, 0, width, height)
      if (!loaded) return
      ctx.save()
      ctx.beginPath()
      ctx.arc(width / 2, height / 2, Math.min(width, height) / 2, 0, Math.PI * 2)
      ctx.closePath()
      ctx.clip()
      ctx.drawImage(current, 0, 0, width, height)
      ctx.restore()
    }
    onWidthChanged: requestPaint()
    onAvailableChanged: if (available) fetch()
    Component.onCompleted: if (available) fetch()
    Connections { target: root; function onUrlChanged() { canvas.fetch() } }
  }

  Rectangle {
    anchors.fill: parent
    radius: width / 2
    visible: !canvas.loaded
    color: "#2a2433"
    Text {
      anchors.centerIn: parent
      textFormat: Text.PlainText
      text: root.name.charAt(0).toUpperCase()
      color: "#ffcf9a"
      font.family: Style.font.family
      font.pixelSize: parent.height * 0.5
      font.bold: true
    }
  }
}
