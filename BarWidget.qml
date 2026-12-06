import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// A small flame in the bar with the number of friends at the fire.
// Click to open the circle; right-click to stoke the fire (everyone sees the
// sparks); middle-click to hide or show the fire on your desktop.
// `omarchy-shell shell toggle io.github.itscallssh.campfire` opens the circle
// from a key binding.
BarWidget {
  id: root
  moduleName: "io.github.itscallssh.campfire"
  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  readonly property var service: bar && bar.shell && typeof bar.shell.serviceFor === "function" ? bar.shell.serviceFor(moduleName) : null
  onSettingsChanged: if (service && service.configure) service.configure(settings)
  onServiceChanged: if (service && service.configure) service.configure(settings)

  property bool panelOpen: false
  readonly property bool opened: panelOpen
  function open() { panelOpen = true }
  function close() { panelOpen = false }
  function toggle() { panelOpen = !panelOpen }
  onPanelOpenChanged: if (service) service.panelOpen = panelOpen

  Connections {
    target: root.service
    function onPanelRequestsChanged() { root.panelOpen = true }
  }

  readonly property int here: service ? service.othersHere : 0
  readonly property bool inviting: !!service && service.invites.length > 0
  readonly property int unread: service ? service.unread : 0
  readonly property bool called: !!service && service.mentions > 0
  readonly property string tip: {
    if (!service) return "Campfire"
    var t = service.strings
    if (service.linkState === "signedout") return t.t("tooltip.signedout")
    if (inviting) return t.t("tooltip.invite").split("%1").join(service.invites[0].from)
    if (unread > 0) return t.tn("tooltip.unread", unread).split("%1").join(Commons.I18n.formatNumber(unread))
    if (!service.activeCircle) return t.t("tooltip.nofire")
    if (here === 0) return t.t("tooltip.alone")
    return t.tn("tooltip.here", here).split("%1").join(Commons.I18n.formatNumber(here))
  }

  WidgetButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    // the flame, then friends here; a dot when something was said while you were away
    text: "\u{F0EDD}" + (root.here > 0 && !root.vertical ? " " + Commons.I18n.formatNumber(root.here) : "") + (root.unread > 0 && !root.vertical ? " \u2022" : "")
    active: root.inviting || root.called
    tooltipText: root.tip
    onPressed: function(b) {
      if (!root.service) return
      if (b === Qt.RightButton) root.service.stoke("spark")
      else if (b === Qt.MiddleButton) root.service.hidden = !root.service.hidden
      else root.toggle()
    }
  }

  KeyboardPanel {
    id: panel
    anchorItem: button
    owner: root
    bar: root.bar
    open: root.panelOpen
    centerOnBar: false
    focusTarget: view.focusItem
    contentWidth: panel.fittedContentWidth(Style.space(380))
    contentHeight: panel.fittedContentHeight(view.implicitHeight)

    CircleView {
      id: view
      width: parent ? parent.width : implicitWidth
      service: root.service
      fg: root.bar ? root.bar.foreground : Commons.Color.foreground
      fontFamily: root.bar ? root.bar.fontFamily : Style.font.family
      onCloseRequested: root.panelOpen = false
    }
  }
}
