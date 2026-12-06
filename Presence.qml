import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.Mpris

// Tells the circle whether you are at your desk and what is playing.
// Away after five idle minutes. The song is shared only while the shareMusic
// setting is on, and only its title and artist.
Item {
  id: root
  property var service: null

  IdleMonitor {
    id: idle
    timeout: 300
    respectInhibitors: true
    onIsIdleChanged: root.push()
  }

  readonly property var playing: {
    var ps = Mpris.players ? Mpris.players.values : []
    for (var i = 0; i < ps.length; i++) if (ps[i] && ps[i].isPlaying) return ps[i]
    return null
  }
  readonly property string song: {
    var p = playing
    if (!p) return ""
    var t = String(p.trackTitle || ""), a = String(p.trackArtist || "")
    return t ? (a ? t + " — " + a : t) : ""
  }
  onSongChanged: push()
  onServiceChanged: push()

  function push() {
    if (service) service.setPresence(idle.isIdle ? "away" : "here", song)
  }
}
