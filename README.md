# Campfire

A small campfire on your Omarchy desktop with your friends sitting around it.

- **Faces by the fire.** Everyone in your circle sits on a log, their GitHub picture as their face. Friends who stepped away fade back into the dark.
- **Talk, live.** Whatever someone types appears over their head letter by letter as they type it, and settles into a speech bubble when they press Enter. Persian, Arabic and Hebrew read right to left.
- **Stoke it.** Click the fire and a burst of sparks rises for everyone. Hearts, stars and smoke rings from the panel. The more friends sit down, the higher it burns.
- **Roast marshmallows.** Hold one over the flames and pull it out at the right moment: everyone watches it go from white to golden, and a forgotten one catches fire and drops in. A perfect golden one gets a shower of stars.
- **Question cards.** Draw a card from a deck of 48 campfire questions and it floats over the fire for the whole circle, each in their own language. Good for the quiet moments.
- **Feed the fire.** Throw a log on and watch it arc into the flames. Logs pile up and the fire burns bigger for a while, then settles.
- **Shooting stars.** Every few minutes a star crosses the sky, at the same moment for everyone in the circle. Catch it and make a wish.
- **Dice and coins.** Roll a die or flip a coin over your head to settle who's buying.
- **A guitar for the music.** Friends sharing what they listen to sit with a guitar on their lap and notes drifting up.
- **Wave and mention.** Click your own face to wave; click a friend's to start a line with @their-name. You're told when someone mentions you.
- **Focus together.** Start a focus session (5 to 120 minutes) and a ring of light runs round the fire for everyone until it's done. The fire burns calm and blue at the root meanwhile.
- **What's playing.** A note by someone's name means music is on; hover their face to read the song (only if they allow it).
- **Lakeside wallpaper.** Campfire comes with a night picture of a mountain lake, and sets it as your desktop background when it starts, so the fire sits on the clearing by the water (with the fire position set to center). Turn it off in the settings and your previous wallpaper comes back.
- The fire moves only while your desktop is in view (no windows on the workspace). Otherwise it holds still and costs nothing.

## Install

```bash
omarchy plugin add https://github.com/itscallssh/omarchy-campfire
omarchy bar put io.github.itscallssh.campfire --section right
```

Click the flame in the bar and sign in with GitHub. If Paper Planes is signed in on this computer, you can reuse its sign-in with one click. Then light a fire and invite friends by their GitHub name.

| In the bar | |
|---|---|
| Click | open the circle (talk, invite, sparks, focus) |
| Right-click | stoke the fire |
| Middle-click | hide or show the fire on your desktop |

| On the desktop | |
|---|---|
| Click the fire | sparks for everyone (Shift-click: a heart) |
| Right-click the fire | open the circle |
| Click your face / a friend's face | wave / mention them |
| Hover the scene | your tray by your seat: marshmallow, log, die, coin, question card |

In the circle, type `/roll`, `/coin`, `/card`, `/roast`, `/log`, `/wish` or `/wave`.

## Update

```bash
omarchy plugin update io.github.itscallssh.campfire --yes && omarchy restart shell
```

## Settings

Position (left, center, right), size (small, medium, large), monitor, the Lakeside wallpaper (on by default), whether to share what's playing, and whether to be told when a friend sits down.

## Is it safe?

- **Your GitHub name is your identity.** Signing in asks for **gist permission only**: Campfire can read and write your gists and nothing else (no repos, no email, no profile). It keeps one small public gist, `campfire.json`, which lists this computer's public campfire key, signed by that key. That's how friends check it's really you by the fire.
- **The token never leaves this computer** and is never put on a command line, in the environment or in a log. It sits in `~/.local/state/omarchy/campfire/token` (mode 600). Revoke it any time at github.com/settings/applications.
- **Everything you say is sealed before it leaves.** Each circle has a random 256-bit key that only its members hold. Every message, typing update, spark and presence beat is encrypted (ChaCha20, HMAC-SHA256) and signed (BIP-340 Schnorr) on your computer. Invitations are sealed to the invited friend's key alone.
- **Relays carry ciphertext.** Messages travel over public [Nostr](https://nostr.com) relays (`nos.lol`, `relay.primal.net`, `relay.damus.io`) as plain WebSockets, with no account. Relays see encrypted blobs, a random circle tag and when you post; they can't read what you say or who your friends are by name. What you said is kept by relays for 24 hours (so friends who sit down later can catch up), typing and sparks aren't kept at all.
- **No dependencies.** The helper, `ember`, is a single Python file using only the standard library. Read it; it's short. `./ember selftest` checks its cryptography against the published BIP-340 and RFC 8439 test vectors.
- **Hard limits:** 12 circles, 16 people a circle, 280 characters a message, 60 events per sender every 10 seconds. Names are checked against GitHub's rules, all text is shown as plain text, and an event from someone claiming your name with another key is dropped.

## Remove

Turn off the Lakeside wallpaper in the settings first if you want your old wallpaper back, then:

```bash
omarchy plugin remove io.github.itscallssh.campfire
rm -rf ~/.local/state/omarchy/campfire
```

Then delete the `campfire.json` gist on GitHub if you like, and revoke the app at github.com/settings/applications.

## Develop

```bash
./ember selftest                 # cryptography vectors
node test/run.js                 # QML checks and the fire's maths
python3 test/live_relay.py       # two campers on a real relay (needs the network)
bash test/wallpaper.test.sh      # wallpaper on and off with a fake omarchy
omarchy plugin validate .
```

MIT licensed.
