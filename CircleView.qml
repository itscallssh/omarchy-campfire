import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// The panel that grows out of the bar icon: sign in, light a fire, invite
// friends, and talk. What you type here shows over your head at the fire as
// you type it; Enter says it.
Item {
  id: root

  property var service: null
  property color fg: Commons.Color.foreground
  property string fontFamily: Style.font.family
  signal closeRequested()

  readonly property var t: service ? service.strings : null
  function tr(k) { return t ? t.t(k) : k }
  function fmt(k, a) { return tr(k).split("%1").join(a) }

  readonly property string page: {
    if (!service) return "checking"
    var st = service.linkState
    if (st === "missing") return "missing"
    if (st === "signedout" || service.loginState !== "") return "signin"
    if (st === "checking") return "checking"
    if (!service.activeCircle) return service.invites.length ? "invited" : "light"
    return "camp"
  }

  readonly property Item focusItem: page === "camp" ? chat.input : (page === "light" || page === "invited") ? lightName : null
  function focusInput() { if (focusItem) focusItem.forceActiveFocus() }
  onPageChanged: Qt.callLater(focusInput)

  implicitWidth: Style.space(380)
  implicitHeight: column.implicitHeight

  readonly property color dim: Qt.darker(fg, 1.45)

  component Label: Text {
    textFormat: Text.PlainText
    color: root.fg
    font.family: root.fontFamily
    font.pixelSize: Style.font.body
    wrapMode: Text.Wrap
  }

  Column {
    id: column
    width: parent.width
    spacing: Style.space(10)

    // ---------------------------------------------------------------- hero
    Row {
      width: parent.width
      spacing: Style.space(10)
      Image {
        source: Qt.resolvedUrl("assets/fire.svg")
        width: Style.font.display * 1.4
        height: width
        sourceSize.width: width * 2
        sourceSize.height: height * 2
        anchors.verticalCenter: parent.verticalCenter
      }
      Column {
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width - Style.font.display * 1.4 - Style.space(10)
        spacing: Style.space(2)
        Label {
          width: parent.width
          text: root.page === "camp" && root.service.activeCircle ? root.service.activeCircle.name : root.tr("title")
          font.pixelSize: Style.font.title
          font.bold: true
          elide: Text.ElideRight
          wrapMode: Text.NoWrap
        }
        Label {
          width: parent.width
          color: root.dim
          font.pixelSize: Style.font.bodySmall
          text: {
            if (!root.service) return ""
            if (root.page !== "camp") return root.tr("tagline")
            var n = root.service.othersHere
            var line = n === 0 ? root.tr("status.alone") : root.t.tn("status.here", n).split("%1").join(Commons.I18n.formatNumber(n))
            if (root.service.relaysUp === 0) line = root.tr("status.connecting")
            if (root.service.focusRemaining > 0) line += " · " + root.fmt("status.focus", Commons.I18n.formatNumber(Math.ceil(root.service.focusRemaining / 60)))
            return line
          }
        }
      }
    }

    PanelSeparator { width: parent.width }

    // ---------------------------------------------------------------- sign in
    Column {
      width: parent.width
      spacing: Style.space(10)
      visible: root.page === "signin"

      Label { width: parent.width; text: root.tr("signin.why"); color: root.dim }

      Column {
        width: parent.width
        spacing: Style.space(6)
        visible: root.service && root.service.loginState === "code"
        Label { width: parent.width; text: root.tr("signin.code") }
        Text {
          anchors.horizontalCenter: parent.horizontalCenter
          textFormat: Text.PlainText
          text: root.service ? root.service.loginCode : ""
          color: Commons.Color.accent
          font.family: root.fontFamily
          font.pixelSize: Style.font.displayLarge
          font.bold: true
          font.letterSpacing: 4
        }
        Label { width: parent.width; color: root.dim; font.pixelSize: Style.font.bodySmall; text: root.tr("signin.copied"); horizontalAlignment: Text.AlignHCenter }
        Row {
          anchors.horizontalCenter: parent.horizontalCenter
          spacing: Style.space(8)
          Button { text: root.tr("signin.open"); bordered: true; onClicked: root.service.openUrl(root.service.loginUrl) }
          Button { text: root.tr("signin.copy"); onClicked: root.service.copyCode() }
          Button { text: root.tr("cancel"); onClicked: root.service.cancelLogin() }
        }
      }

      Label {
        width: parent.width
        visible: root.service && root.service.loginState === "error"
        color: Commons.Color.urgent
        text: root.service ? root.tr("signin.error." + root.service.loginError) : ""
      }

      Column {
        width: parent.width
        spacing: Style.space(6)
        visible: root.service && root.service.loginState !== "code" && root.service.loginState !== "starting"
        Button {
          width: parent.width
          visible: root.service && root.service.ppAvailable
          bordered: true
          iconText: "\u{F048A}"
          text: root.tr("signin.paperplanes")
          onClicked: root.service.login("paperplanes")
        }
        Button {
          width: parent.width
          bordered: !(root.service && root.service.ppAvailable)
          iconText: "\u{F02A4}"
          text: root.tr("signin.github")
          onClicked: root.service.login("device")
        }
      }
      Label {
        width: parent.width
        visible: root.service && root.service.loginState === "starting"
        color: root.dim
        text: root.tr("signin.starting")
      }
      Label { width: parent.width; color: root.dim; font.pixelSize: Style.font.caption; text: root.tr("signin.privacy") }
    }

    // ---------------------------------------------------------------- missing helper / checking
    Label {
      width: parent.width
      visible: root.page === "missing"
      text: root.tr("missing")
    }
    Label {
      width: parent.width
      visible: root.page === "checking"
      color: root.dim
      text: root.service && root.service.linkState === "offline" ? root.tr("offline") : root.tr("checking")
    }

    // ---------------------------------------------------------------- invitations waiting for you
    Repeater {
      model: root.service ? root.service.invites : []
      Rectangle {
        required property var modelData
        width: column.width
        height: inviteCol.implicitHeight + Style.space(16)
        radius: Style.cornerRadius
        color: Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.05)
        border.width: 1
        border.color: Qt.rgba(Commons.Color.accent.r, Commons.Color.accent.g, Commons.Color.accent.b, 0.6)
        Column {
          id: inviteCol
          anchors.fill: parent
          anchors.margins: Style.space(8)
          spacing: Style.space(6)
          Label {
            width: parent.width
            text: root.fmt("invite.from", modelData.from) + (modelData.name ? " · " + modelData.name : "")
            font.bold: true
          }
          Label {
            width: parent.width
            color: root.dim
            font.pixelSize: Style.font.bodySmall
            text: modelData.members.filter(function(m) { return m !== modelData.from }).join(", ")
            visible: text !== ""
          }
          Row {
            spacing: Style.space(8)
            Button { text: root.tr("invite.accept"); bordered: true; onClicked: root.service.accept(modelData.circle) }
            Button { text: root.tr("invite.decline"); onClicked: root.service.decline(modelData.circle) }
          }
        }
      }
    }

    // ---------------------------------------------------------------- light a fire
    Column {
      width: parent.width
      spacing: Style.space(8)
      visible: root.page === "light" || root.page === "invited"
      Label { width: parent.width; text: root.page === "invited" ? root.tr("light.own") : root.tr("light.why") }
      PanelSectionHeader { text: root.tr("light.name") }
      TextField {
        id: lightName
        width: parent.width
        placeholderText: root.fmt("light.placeholder", root.service ? root.service.user : "")
        font.family: root.fontFamily
        maximumLength: 40
        onAccepted: { root.service.createCircle(text); text = "" }
        Keys.onEscapePressed: root.closeRequested()
      }
      Button {
        width: parent.width
        bordered: true
        iconText: "\u{F0EDD}"
        text: root.tr("light.button")
        onClicked: { root.service.createCircle(lightName.text); lightName.text = "" }
      }
    }

    // ---------------------------------------------------------------- the camp
    Column {
      width: parent.width
      spacing: Style.space(10)
      visible: root.page === "camp" && !!root.service.activeCircle

      // circles, when you sit at more than one fire
      Flow {
        width: parent.width
        spacing: Style.space(6)
        visible: root.service && root.service.circles.length > 1
        Repeater {
          model: root.service ? root.service.circles : []
          Button {
            required property var modelData
            text: modelData.name
            selected: root.service && modelData.id === root.service.active
            onClicked: root.service.switchTo(modelData.id)
          }
        }
      }

      // who is in the circle
      Flow {
        width: parent.width
        spacing: Style.space(10)
        Repeater {
          model: root.service ? root.service.seated : []
          Row {
            required property var modelData
            spacing: Style.space(4)
            Rectangle {
              width: Style.space(7); height: width; radius: width / 2
              anchors.verticalCenter: parent.verticalCenter
              color: modelData.focus ? "#8cb4ff" : modelData.away ? Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.25) : "#ff9a3c"
            }
            Label {
              text: modelData.you ? root.tr("scene.you") : modelData.name
              wrapMode: Text.NoWrap
              font.pixelSize: Style.font.bodySmall
              color: modelData.away ? root.dim : root.fg
            }
          }
        }
      }

      ChatLog {
        id: chat
        width: parent.width
        service: root.service
        fg: root.fg
        fontFamily: root.fontFamily
        onCloseRequested: root.closeRequested()
      }

      // sparks and focus
      Row {
        width: parent.width
        spacing: Style.space(6)
        Repeater {
          model: [{ k: "spark", g: "\u{F1545}" }, { k: "heart", g: "\u{F02D1}" }, { k: "star", g: "\u{F04CE}" }, { k: "ring", g: "\u{F0766}" }]
          Button {
            required property var modelData
            iconText: modelData.g
            tooltipText: root.tr("spark." + modelData.k)
            onClicked: root.service.stoke(modelData.k)
          }
        }
        Item { width: Style.space(6); height: 1 }
        Button {
          visible: root.service && root.service.focusRemaining <= 0
          iconText: "\u{F13AB}"
          text: root.fmt("focus.start", Commons.I18n.formatNumber(25))
          tooltipText: root.tr("focus.tip")
          onClicked: root.service.startFocus(25)
        }
        Button {
          visible: root.service && root.service.focusRemaining <= 0
          text: Commons.I18n.formatNumber(50)
          tooltipText: root.tr("focus.tip")
          onClicked: root.service.startFocus(50)
        }
        Button {
          visible: root.service && root.service.focusRemaining > 0
          iconText: "\u{F04DB}"
          text: root.tr("focus.stop")
          onClicked: root.service.stopFocus()
        }
      }

      PanelSeparator { width: parent.width }

      // invite someone by their GitHub name
      PanelSectionHeader { text: root.tr("invite.header") }
      TextField {
        id: inviteField
        width: parent.width
        placeholderText: root.tr("invite.placeholder")
        font.family: root.fontFamily
        maximumLength: 40
        onAccepted: { if (text.trim()) root.service.invite(text); text = "" }
        Keys.onEscapePressed: root.closeRequested()
      }
      Label {
        width: parent.width
        visible: root.service && root.service.inviteResult !== ""
        font.pixelSize: Style.font.bodySmall
        color: root.service && root.service.inviteResult === "sent" ? root.fg : root.dim
        text: root.service ? root.fmt("invite.result." + root.service.inviteResult, root.service.inviteName) : ""
      }
    }

    PanelSeparator { width: parent.width; visible: root.page === "camp" || root.page === "light" || root.page === "invited" }

    // ---------------------------------------------------------------- account
    Item {
      width: parent.width
      height: footer.implicitHeight
      visible: root.page === "camp" || root.page === "light" || root.page === "invited"
      Row {
        id: footer
        width: parent.width
        spacing: Style.space(6)
        Label {
          anchors.verticalCenter: parent.verticalCenter
          width: parent.width - (leaveBtn.visible ? leaveBtn.width + Style.space(6) : 0) - outBtn.width - Style.space(6)
          wrapMode: Text.NoWrap
          elide: Text.ElideRight
          color: root.dim
          font.pixelSize: Style.font.bodySmall
          text: root.service ? "@" + root.service.user + (root.service.relaysUp > 0 ? "  ·  " + root.t.tn("relays", root.service.relaysUp).split("%1").join(Commons.I18n.formatNumber(root.service.relaysUp)) : "") : ""
        }
        Button {
          id: leaveBtn
          property bool armed: false
          visible: root.page === "camp"
          text: armed ? root.tr("leave.sure") : root.tr("leave")
          onClicked: { if (armed) { root.service.leave(""); armed = false } else { armed = true; disarm.restart() } }
          Timer { id: disarm; interval: 4000; onTriggered: leaveBtn.armed = false }
        }
        Button {
          id: outBtn
          property bool armed: false
          text: armed ? root.tr("signout.sure") : root.tr("signout")
          onClicked: { if (armed) { root.service.logout(); armed = false } else { armed = true; disarmOut.restart() } }
          Timer { id: disarmOut; interval: 4000; onTriggered: outBtn.armed = false }
        }
      }
    }
  }
}
