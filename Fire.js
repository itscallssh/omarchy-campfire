// Fire.js: the campfire and the people around it, painted on one Canvas.
//
// Everything here is a pure function of (time, seed, state), so the same
// moment always paints the same picture and tests can check it. The canvas
// coordinates are scene pixels; `s` is the scene's scale (1 at 560 x 300).

.pragma library

// ------------------------------------------------------------------ noise

function hash(n) {
  var x = Math.sin(n * 127.1 + 311.7) * 43758.5453123
  return x - Math.floor(x)
}

function noise1(x) {
  var i = Math.floor(x), f = x - i
  var u = f * f * (3 - 2 * f)
  return hash(i) * (1 - u) + hash(i + 1) * u
}

// smooth wobble in -1..1 built from three octaves
function wobble(x, seed) {
  return (noise1(x + seed * 13.1) * 0.55 + noise1(x * 2.1 + seed * 7.7) * 0.3 + noise1(x * 4.3 + seed * 3.3) * 0.15) * 2 - 1
}

function clamp(v, a, b) { return v < a ? a : v > b ? b : v }
function mix(a, b, t) { return a + (b - a) * t }

function seedOf(text) {
  var h = 2166136261
  var str = String(text || "")
  for (var i = 0; i < str.length; i++) { h ^= str.charCodeAt(i); h = (h * 16777619) >>> 0 }
  return (h % 100000) / 1000
}

// ------------------------------------------------------------------ layout

// Seats around the fire: alternating left and right, the first two nearest.
// Returns {x, y, side, depth, scale} in scene pixels for seat i of n.
// The fire sits on the ground at GROUND (the middle of its stone ring);
// the flames rise from BASE. Both are fractions of the scene height.
var GROUND = 0.84, BASE = 0.815
function flameHeight(h, heat) { return h * (0.30 + heat * 0.26) }
function flameWidth(w, heat) { return w * (0.085 + heat * 0.035) }

function seat(i, n, w, h) {
  var cx = w / 2, base = h * 0.80
  var side = i % 2 === 0 ? -1 : 1
  var row = Math.floor(i / 2)
  var spread = w * (0.25 + row * 0.06)
  var lift = row * h * 0.035
  var depth = 1 - row * 0.09
  return { x: cx + side * spread, y: base - lift, side: side, depth: depth, scale: depth * 1.22 }
}

// where the fire sits and how big its hit area is
function fireRect(w, h) {
  var fw = w * 0.38, fh = h * 0.80
  return { x: (w - fw) / 2, y: h * GROUND + h * 0.06 - fh, width: fw, height: fh }
}

// ------------------------------------------------------------------ painting helpers

function rgba(r, g, b, a) { return "rgba(" + Math.round(r) + "," + Math.round(g) + "," + Math.round(b) + "," + clamp(a, 0, 1).toFixed(3) + ")" }

function glow(ctx, x, y, r, inner, outer) {
  var g = ctx.createRadialGradient(x, y, 0, x, y, r)
  g.addColorStop(0, inner)
  g.addColorStop(1, outer)
  ctx.fillStyle = g
  ctx.beginPath()
  ctx.arc(x, y, r, 0, Math.PI * 2)
  ctx.fill()
}

// ------------------------------------------------------------------ ground, stones, logs

function paintGround(ctx, w, h, heat) {
  var cx = w / 2, gy = h * GROUND
  ctx.save()
  // warm light lying on the ground round the fire, flat like the ground is
  ctx.globalCompositeOperation = "lighter"
  ctx.save()
  ctx.translate(cx, gy)
  ctx.scale(1, 0.21)
  glow(ctx, 0, 0, w * 0.40, rgba(255, 140, 60, 0.30 * heat), rgba(255, 100, 30, 0))
  ctx.restore()
  // and a softer glow in the air above it
  ctx.save()
  ctx.translate(cx, gy - h * 0.22)
  ctx.scale(1, 0.75)
  glow(ctx, 0, 0, w * 0.36, rgba(255, 130, 50, 0.12 * heat), rgba(255, 90, 20, 0))
  ctx.restore()
  ctx.globalCompositeOperation = "source-over"
  // the shadow the ring and the ash bed leave on the ground
  ctx.save()
  ctx.translate(cx, gy + h * 0.012)
  ctx.scale(1, 0.26)
  glow(ctx, 0, 0, w * 0.21, "rgba(12,8,6,0.62)", "rgba(12,8,6,0)")
  ctx.restore()
  ctx.save()
  ctx.translate(cx, gy)
  ctx.scale(1, 0.28)
  glow(ctx, 0, 0, w * 0.13, "rgba(30,22,20,0.85)", "rgba(30,22,20,0)")
  ctx.restore()
  ctx.restore()
}

function paintStones(ctx, w, h, heat, front) {
  var cx = w / 2, gy = h * GROUND, rx = w * 0.165, ry = h * 0.068
  var count = 13
  for (var i = 0; i < count; i++) {
    var a = Math.PI * 2 * i / count + 0.12
    var sy = Math.sin(a)
    if (front ? sy < 0 : sy >= 0) continue
    var x = cx + Math.cos(a) * rx, y = gy + sy * ry
    // nearer stones look a little bigger
    var sw = (w * 0.036 + hash(i * 3.1) * w * 0.006) * (0.86 + 0.14 * (sy + 1) / 2)
    var sh = sw * (0.58 + hash(i * 5.3) * 0.12)
    ctx.save()
    ctx.translate(x, y)
    ctx.rotate((hash(i * 7.7) - 0.5) * 0.25)
    var g = ctx.createLinearGradient(0, -sh, 0, sh * 0.6)
    var lit = front ? 0.30 : 0.95
    g.addColorStop(0, rgba(mix(62, 170, heat * lit), mix(58, 104, heat * lit), mix(58, 62, heat * lit), 1))
    g.addColorStop(1, front ? "rgba(22,20,22,1)" : "rgba(40,30,28,1)")
    ctx.fillStyle = g
    ctx.beginPath()
    ctx.moveTo(-sw / 2, sh * 0.3)
    ctx.bezierCurveTo(-sw * 0.55, -sh * 0.5, -sw * 0.1, -sh * 0.75, sw * 0.18, -sh * 0.62)
    ctx.bezierCurveTo(sw * 0.55, -sh * 0.5, sw * 0.6, sh * 0.1, sw * 0.45, sh * 0.35)
    ctx.closePath()
    ctx.fill()
    if (front) {
      // firelight catching the top edge
      ctx.strokeStyle = rgba(255, 150, 70, 0.35 * heat)
      ctx.lineWidth = Math.max(1, sh * 0.10)
      ctx.beginPath()
      ctx.moveTo(-sw * 0.42, -sh * 0.25)
      ctx.bezierCurveTo(-sw * 0.3, -sh * 0.62, sw * 0.1, -sh * 0.72, sw * 0.4, -sh * 0.42)
      ctx.stroke()
    }
    ctx.restore()
  }
}

// mode: undefined both, "body" the wood only, "glow" the embers only
function paintLog(ctx, x1, y1, x2, y2, r, heat, t, seed, mode) {
  var dx = x2 - x1, dy = y2 - y1, len = Math.sqrt(dx * dx + dy * dy)
  ctx.save()
  ctx.translate(x1, y1)
  ctx.rotate(Math.atan2(dy, dx))
  if (mode !== "glow") {
  var g = ctx.createLinearGradient(0, -r, 0, r)
  g.addColorStop(0, "rgb(92,62,40)")
  g.addColorStop(0.55, "rgb(58,38,26)")
  g.addColorStop(1, "rgb(30,20,16)")
  ctx.fillStyle = g
  ctx.beginPath()
  ctx.moveTo(0, -r)
  ctx.lineTo(len, -r * 0.9)
  ctx.quadraticCurveTo(len + r * 0.5, 0, len, r * 0.9)
  ctx.lineTo(0, r)
  ctx.quadraticCurveTo(-r * 0.5, 0, 0, -r)
  ctx.fill()
  // bark grooves
  ctx.strokeStyle = "rgba(20,12,8,0.55)"
  ctx.lineWidth = Math.max(1, r * 0.12)
  for (var k = 0; k < 4; k++) {
    var gy = -r * 0.6 + k * r * 0.4
    ctx.beginPath()
    ctx.moveTo(len * (0.08 + hash(seed + k) * 0.1), gy)
    ctx.lineTo(len * (0.55 + hash(seed + k * 2) * 0.35), gy + r * 0.08)
    ctx.stroke()
  }
  // the cut end: rings
  ctx.fillStyle = "rgb(150,112,74)"
  ctx.beginPath()
  ctx.ellipse(-r * 0.32, -r * 0.95, r * 0.64, r * 1.9)
  ctx.fill()
  ctx.strokeStyle = "rgba(90,60,38,0.8)"
  ctx.lineWidth = Math.max(0.7, r * 0.08)
  ctx.beginPath()
  ctx.ellipse(-r * 0.18, -r * 0.55, r * 0.36, r * 1.1)
  ctx.stroke()
  }
  if (mode === "body") { ctx.restore(); return }
  // embers glowing in the charred middle
  // one strip along the char line whose stops flicker on their own
  // (a single gradient instead of a glow per ember keeps the frame cheap)
  ctx.globalCompositeOperation = "lighter"
  var eg = ctx.createLinearGradient(len * 0.28, 0, len * 0.92, 0)
  eg.addColorStop(0, "rgba(255,90,20,0)")
  for (var e = 0; e < 4; e++) {
    var flick = 0.45 + 0.55 * noise1(t * 2.3 + e * 4.1 + seed)
    eg.addColorStop(0.18 + e * 0.22, rgba(255, 100 + 30 * flick, 30, 0.34 * heat * flick))
  }
  eg.addColorStop(1, "rgba(255,90,20,0)")
  ctx.fillStyle = eg
  ctx.beginPath()
  ctx.ellipse(len * 0.28, -r * 0.55, len * 0.64, r * 1.5)
  ctx.fill()
  ctx.restore()
}

// extra: logs friends threw on (0..3); they lie across the base like the others
function paintLogs(ctx, w, h, heat, t, extra, mode) {
  var cx = w / 2, gy = h * GROUND, r = w * 0.019
  var apx = cx, apy = gy - h * 0.19
  // the tepee: each log runs from the top, where the flames hide its cut end, to the ground
  var feet = [[-0.090, -0.018], [0.092, -0.016], [-0.038, -0.036], [0.042, -0.034]]
  extra = Math.min(3, extra | 0)
  var more = [[-0.112, 0.006], [0.112, 0.008], [0.0, -0.044]]
  for (var e = 0; e < extra; e++) feet.push(more[e])
  for (var i = 0; i < feet.length; i++)
    paintLog(ctx, apx + feet[i][0] * w * 0.12, apy + h * 0.01 * (i % 2), cx + feet[i][0] * w, gy + feet[i][1] * h, r * (0.92 + 0.12 * hash(i * 2.3)), heat, t, i + 1, mode)
  // two lying across the base in front
  paintLog(ctx, cx - w * 0.115, gy + h * 0.030, cx + w * 0.085, gy + h * 0.008, r * 1.08, heat, t, 7, mode)
  paintLog(ctx, cx + w * 0.115, gy + h * 0.034, cx - w * 0.080, gy + h * 0.012, r * 1.02, heat, t, 8, mode)
}

// The parts of the scene that only change with the heat or the number of
// logs: painted on their own canvases, so a frame repaints just what moves.
function paintBack(ctx, w, h, heat, logs) {
  ctx.clearRect(0, 0, w, h)
  paintGround(ctx, w, h, 0.6 + 0.4 * heat)
  paintStones(ctx, w, h, heat, false)
  paintLogs(ctx, w, h, heat, 0, logs, "body")
}
function paintFront(ctx, w, h, heat) {
  ctx.clearRect(0, 0, w, h)
  paintStones(ctx, w, h, heat, true)
}

// ------------------------------------------------------------------ flames

// One tongue of flame: a teardrop whose tip sways and curls, lit from the root.
function tongue(ctx, x, base, width, height, sway, curl, c, alpha) {
  var tipX = x + sway, tipY = base - height
  var g = ctx.createLinearGradient(0, base, 0, tipY)
  g.addColorStop(0, rgba(c[0], c[1], c[2], alpha))
  g.addColorStop(0.55, rgba(c[0], c[1] * 0.8, c[2] * 0.6, alpha * 0.75))
  g.addColorStop(1, rgba(c[0], c[1] * 0.45, 0, 0))
  ctx.fillStyle = g
  ctx.beginPath()
  ctx.moveTo(x - width / 2, base)
  ctx.bezierCurveTo(x - width * 0.68, base - height * 0.34, tipX - width * 0.16 - curl, tipY + height * 0.42, tipX, tipY)
  ctx.bezierCurveTo(tipX + width * 0.06 - curl * 0.5, tipY + height * 0.36, x + width * 0.68, base - height * 0.32, x + width / 2, base)
  ctx.quadraticCurveTo(x, base + width * 0.25, x - width / 2, base)
  ctx.fill()
}

// heat 0..1 sets the size; calm 0..1 (a focus session) makes it steadier and bluer at the root.
// The tongues stand in a bell, tallest in the middle, and lean together with
// one breath of wind, so the fire reads as one living shape rather than noise.
function paintFlames(ctx, w, h, t, heat, calm, seed) {
  var cx = w / 2, base = h * BASE
  var H = flameHeight(h, heat)
  var W = flameWidth(w, heat)
  var jitter = 1 - calm * 0.55
  var wind = wobble(t * 0.55, 7) * W * 0.30 * jitter
  var breath = 1 + 0.06 * Math.sin(t * 1.3) * jitter
  ctx.save()
  ctx.globalCompositeOperation = "lighter"
  glow(ctx, cx, base - H * 0.32, H * 0.95, rgba(255, 120, 45, 0.16 + 0.10 * heat), "rgba(255,80,20,0)")
  var layers = [
    { n: 6, wf: 1.00, hf: 0.78, c: [210, 58, 18], a: 0.34 },
    { n: 7, wf: 0.82, hf: 1.00, c: [245, 110, 30], a: 0.50 },
    { n: 5, wf: 0.62, hf: 0.80, c: [255, 160, 54], a: 0.55 },
    { n: 4, wf: 0.44, hf: 0.58, c: [255, 212, 112], a: 0.55 },
    { n: 3, wf: 0.26, hf: 0.34, c: [255, 246, 214], a: 0.58 }
  ]
  for (var L = 0; L < layers.length; L++) {
    var ly = layers[L]
    for (var i = 0; i < ly.n; i++) {
      var f = ly.n === 1 ? 0 : i / (ly.n - 1) - 0.5
      var phase = seed + L * 3.7 + i * 1.91
      var bell = Math.pow(Math.cos(f * Math.PI * 0.92), 1.4)
      var x = cx + f * W * 1.25 * ly.wf + wobble(t * 0.7 + phase, 1) * W * 0.04 * jitter
      var lick = noise1(t * (2.6 - calm * 1.0) + phase)
      var hh = H * ly.hf * breath * (0.25 + 0.75 * bell) * (0.86 + 0.22 * lick * jitter + 0.06 * calm)
      var lean = hh / H
      var sway = wind * lean + wobble(t * 1.6 + phase * 2, 2) * W * 0.16 * jitter * lean
      var curl = wobble(t * 2.0 + phase, 4) * W * 0.14 * jitter
      var ww = W * 0.46 * ly.wf * (0.55 + 0.45 * bell)
      tongue(ctx, x, base, ww, Math.max(4, hh), sway, curl, ly.c, ly.a)
    }
  }
  // a few small flames that break off the top, rise and go out
  for (var k = 0; k < 3; k++) {
    var life = 0.9 + hash(k * 4.1 + seed) * 0.5
    var p = ((t + hash(k * 2.7) * life) % life) / life
    var fx = cx + (hash(k * 6.3 + Math.floor((t + hash(k * 2.7) * life) / life)) - 0.5) * W * 0.8 + wind * 1.1
    var fy = base - H * (0.62 + p * 0.38)
    var fs = W * 0.22 * (1 - p) * jitter
    if (fs > 1) tongue(ctx, fx, fy, fs, fs * 2.6, wind * 0.2, 0, [255, 150, 50], 0.45 * (1 - p))
  }
  // the bright bed of coals at the root
  ctx.save()
  ctx.translate(cx, base + h * 0.012)
  ctx.scale(1, 0.28)
  glow(ctx, 0, 0, W * 0.95, rgba(255, 180, 90, 0.50), "rgba(255,110,40,0)")
  glow(ctx, 0, 0, W * 0.55, rgba(255, 240, 200, 0.40), "rgba(255,180,90,0)")
  if (calm > 0.01) glow(ctx, 0, 0, W * 0.9, rgba(90, 140, 255, 0.55 * calm), "rgba(60,100,255,0)")
  ctx.restore()
  ctx.restore()
}

// ------------------------------------------------------------------ embers and sparks

// rising embers: deterministic in time, no state to keep
function paintEmbers(ctx, w, h, t, heat, seed) {
  var cx = w / 2, base = h * (BASE - 0.04)
  var count = Math.round(10 + heat * 18)
  ctx.save()
  ctx.globalCompositeOperation = "lighter"
  for (var i = 0; i < count; i++) {
    var life = 2.2 + hash(i * 9.1 + seed) * 2.0
    var p = ((t + hash(i * 3.3 + seed) * life) % life) / life
    var x = cx + (hash(i * 1.7) - 0.5) * w * 0.12 + wobble(t * 0.8 + i, 3) * w * 0.05 * p + Math.sin(p * 6 + i) * w * 0.012
    var y = base - p * h * (0.55 + hash(i * 2.9) * 0.35)
    var a = (1 - p) * (p < 0.1 ? p * 10 : 1) * (0.6 + 0.4 * noise1(t * 6 + i))
    var r = Math.max(0.8, (1.6 + hash(i * 4.4) * 1.4) * (1 - p * 0.6)) * (w / 560)
    ctx.fillStyle = rgba(255, 170 + 60 * (1 - p), 80 * (1 - p), a)
    ctx.beginPath()
    ctx.arc(x, y, r, 0, Math.PI * 2)
    ctx.fill()
  }
  ctx.restore()
}

// shapes a thrown spark makes: a list of unit offsets
function sparkShape(kind) {
  var pts = [], i, a
  if (kind === "heart") {
    for (i = 0; i < 26; i++) {
      a = i / 26 * Math.PI * 2
      pts.push([16 * Math.pow(Math.sin(a), 3) / 17, -(13 * Math.cos(a) - 5 * Math.cos(2 * a) - 2 * Math.cos(3 * a) - Math.cos(4 * a)) / 17])
    }
  } else if (kind === "star") {
    for (i = 0; i < 20; i++) {
      a = i / 20 * Math.PI * 2 - Math.PI / 2
      var rr = i % 4 < 2 ? 1 : 0.45
      pts.push([Math.cos(a) * rr, Math.sin(a) * rr])
    }
  } else if (kind === "ring") {
    for (i = 0; i < 22; i++) { a = i / 22 * Math.PI * 2; pts.push([Math.cos(a), Math.sin(a)]) }
  } else {
    for (i = 0; i < 24; i++) { a = hash(i * 7.3) * Math.PI * 2; var d = Math.sqrt(hash(i * 3.1)); pts.push([Math.cos(a) * d, Math.sin(a) * d]) }
  }
  return pts
}

// A burst: born at `born` (seconds), rises from the fire, opens into its shape, then falls apart.
function paintBurst(ctx, w, h, t, burst) {
  var age = t - burst.born
  if (age < 0 || age > 3.2) return false
  var cx = w / 2, base = h * 0.62
  var rise = Math.min(1, age / 0.7)
  var ease = 1 - Math.pow(1 - rise, 3)
  var oy = base - ease * h * 0.38
  var open = clamp((age - 0.45) / 0.6, 0, 1)
  var openE = 1 - Math.pow(1 - open, 3)
  var fade = age < 2.2 ? 1 : 1 - (age - 2.2) / 1.0
  var size = h * 0.15
  var pts = sparkShape(burst.kind)
  var col = burst.kind === "heart" ? [255, 96, 120] : burst.kind === "star" ? [255, 220, 110] : burst.kind === "ring" ? [140, 200, 255] : [255, 170, 70]
  ctx.save()
  ctx.globalCompositeOperation = "lighter"
  for (var i = 0; i < pts.length; i++) {
    var j = hash(i * 5.7 + burst.seed)
    var px = cx + pts[i][0] * size * openE + (j - 0.5) * 6 * (1 - openE)
    var py = oy + pts[i][1] * size * openE + Math.max(0, age - 2.0) * Math.max(0, age - 2.0) * h * 0.12 * (0.5 + j)
    var tw = 0.6 + 0.4 * noise1(t * 9 + i)
    var r = (1.4 + j * 1.4) * (w / 560)
    glow(ctx, px, py, r * 4, rgba(col[0], col[1], col[2], 0.28 * fade * tw), rgba(col[0], col[1], col[2], 0))
    ctx.fillStyle = rgba(255, 240, 220, 0.9 * fade * tw)
    ctx.beginPath()
    ctx.arc(px, py, r, 0, Math.PI * 2)
    ctx.fill()
  }
  ctx.restore()
  return true
}

// ------------------------------------------------------------------ people

// A seated figure facing the fire, rim-lit on the fire side.
// p: {x, y, side, scale}; person: {away, focus}; heat flickers the rim.
function paintPerson(ctx, w, h, t, p, person, heat, seed) {
  var s = p.scale * (h / 300)
  var away = person && person.away
  var breathe = Math.sin(t * (away ? 0.9 : 1.4) + seed) * 1.2 * s
  var lean = (away ? 0.10 : 0.04) * -p.side
  ctx.save()
  ctx.translate(p.x, p.y)
  ctx.scale(-p.side, 1)          // draw facing +x, flip so everyone faces the fire
  var arrive = person && person.since !== undefined ? clamp((t - person.since) / 0.9, 0, 1) : 1
  ctx.globalAlpha = (away ? 0.55 : 1) * arrive
  var body = "rgb(22,20,28)"
  // the log they sit on
  ctx.fillStyle = "rgb(40,28,22)"
  ctx.beginPath()
  ctx.ellipse(-26 * s, -6 * s, 52 * s, 12 * s)
  ctx.fill()
  ctx.rotate(lean)
  // torso, knees, head as one silhouette
  ctx.fillStyle = body
  ctx.beginPath()
  ctx.moveTo(-14 * s, -4 * s)
  ctx.bezierCurveTo(-22 * s, -30 * s, -16 * s, -56 * s + breathe, -4 * s, -62 * s + breathe)    // back
  ctx.bezierCurveTo(6 * s, -66 * s + breathe, 14 * s, -58 * s + breathe, 14 * s, -48 * s)       // shoulder
  ctx.bezierCurveTo(20 * s, -40 * s, 26 * s, -36 * s, 34 * s, -30 * s)                          // arm to knee
  ctx.bezierCurveTo(40 * s, -26 * s, 40 * s, -16 * s, 34 * s, -12 * s)                          // knee
  ctx.lineTo(38 * s, 2 * s)                                                                     // shin
  ctx.lineTo(28 * s, 3 * s)
  ctx.lineTo(24 * s, -8 * s)
  ctx.bezierCurveTo(12 * s, -8 * s, 0, -2 * s, -14 * s, -4 * s)
  ctx.closePath()
  ctx.fill()
  // neck stub under the avatar
  ctx.beginPath()
  ctx.ellipse(-4 * s, -70 * s + breathe, 16 * s, 12 * s)
  ctx.fill()
  if (person && person.song) paintGuitar(ctx, s, t, seed, heat)
  // warm rim on the fire side
  var flick = 0.65 + 0.35 * noise1(t * 7 + seed)
  ctx.strokeStyle = rgba(255, 150, 70, (away ? 0.35 : 0.85) * heat * flick * arrive)
  ctx.lineWidth = Math.max(1, 1.8 * s)
  ctx.beginPath()
  ctx.moveTo(14 * s, -48 * s)
  ctx.bezierCurveTo(20 * s, -40 * s, 26 * s, -36 * s, 34 * s, -30 * s)
  ctx.bezierCurveTo(40 * s, -26 * s, 40 * s, -16 * s, 34 * s, -12 * s)
  ctx.lineTo(38 * s, 2 * s)
  ctx.stroke()
  ctx.globalAlpha = 1
  ctx.restore()
}

// an acoustic guitar on the lap of someone sharing what they listen to,
// drawn in the person's own (facing +x) coordinates
function paintGuitar(ctx, s, t, seed, heat) {
  var strum = Math.sin(t * 6 + seed) * 0.6 * s
  ctx.save()
  ctx.translate(16 * s, -24 * s)
  ctx.rotate(-0.55)
  // neck and head
  ctx.fillStyle = "rgb(64,40,26)"
  ctx.fillRect(6 * s, -2.2 * s, 30 * s, 4.4 * s)
  ctx.fillStyle = "rgb(44,28,20)"
  ctx.fillRect(35 * s, -3 * s, 7 * s, 6 * s)
  // body: two lobes
  var g = ctx.createLinearGradient(-14 * s, -10 * s, 8 * s, 10 * s)
  g.addColorStop(0, "rgb(214,150,82)")
  g.addColorStop(1, "rgb(150,88,42)")
  ctx.fillStyle = g
  ctx.beginPath()
  ctx.ellipse(-23 * s, -9 * s, 18 * s, 18 * s)
  ctx.ellipse(-8.5 * s, -7 * s, 13 * s, 14 * s)
  ctx.fill()
  // sound hole and strings
  ctx.fillStyle = "rgb(30,20,16)"
  ctx.beginPath()
  ctx.ellipse(-8.2 * s, -3.2 * s, 6.4 * s, 6.4 * s)
  ctx.fill()
  ctx.strokeStyle = "rgba(240,230,210,0.55)"
  ctx.lineWidth = Math.max(0.5, 0.5 * s)
  ctx.beginPath()
  ctx.moveTo(-10 * s, -1 * s + strum * 0.2); ctx.lineTo(40 * s, -1 * s)
  ctx.moveTo(-10 * s, 1 * s - strum * 0.2); ctx.lineTo(40 * s, 1 * s)
  ctx.stroke()
  // firelight on the top edge
  ctx.strokeStyle = rgba(255, 170, 90, 0.5 * heat)
  ctx.lineWidth = Math.max(1, 1.2 * s)
  ctx.beginPath()
  ctx.arc(-14 * s, 0, 9 * s, -2.4, -0.6)
  ctx.stroke()
  ctx.restore()
}

// little notes drifting up from a guitar (scene coordinates)
function paintNotes(ctx, p, h, t, seed) {
  var s = p.scale * (h / 300)
  var ox = p.x - p.side * 24 * s, oy = p.y - 40 * s
  ctx.save()
  for (var i = 0; i < 3; i++) {
    var life = 2.6
    var q = ((t + i * 0.87 + seed) % life) / life
    var x = ox - p.side * q * 18 * s + Math.sin(q * 7 + i) * 4 * s
    var y = oy - q * 46 * s
    var a = Math.sin(q * Math.PI) * 0.8
    ctx.fillStyle = rgba(255, 226, 170, a)
    ctx.strokeStyle = rgba(255, 226, 170, a)
    ctx.lineWidth = Math.max(0.8, 1.1 * s)
    ctx.beginPath()
    ctx.ellipse(x - 2.6 * s, y - 1.8 * s, 5.2 * s, 3.6 * s)
    ctx.fill()
    ctx.beginPath()
    ctx.moveTo(x + 2.2 * s, y)
    ctx.lineTo(x + 2.2 * s, y - 10 * s)
    if (i % 2) ctx.lineTo(x + 6 * s, y - 7 * s)
    ctx.stroke()
  }
  ctx.restore()
}

// ------------------------------------------------------------------ marshmallows

// colour of a marshmallow by how long it has been in the fire (0 raw .. 1 charcoal)
function toastColor(k) {
  var stops = [[0, 248, 242, 232], [0.35, 246, 222, 176], [0.62, 228, 162, 76], [0.82, 160, 92, 42], [1.0, 48, 34, 28]]
  k = clamp(k, 0, 1)
  for (var i = 1; i < stops.length; i++) {
    if (k <= stops[i][0]) {
      var a = stops[i - 1], b = stops[i], f = (k - a[0]) / (b[0] - a[0])
      return [mix(a[1], b[1], f), mix(a[2], b[2], f), mix(a[3], b[3], f)]
    }
  }
  return [48, 34, 28]
}

// how a roast came out, by toast level
function verdict(k) {
  if (k < 0.3) return "warm"
  if (k < 0.55) return "toasty"
  if (k < 0.8) return "golden"
  if (k < 1.0) return "crispy"
  return "charcoal"
}

// where the hands are and where the stick's tip reaches over the fire
function stickOf(p, w, h, heat) {
  var s = p.scale * (h / 300)
  var hx = p.x - p.side * 32 * s, hy = p.y - 30 * s
  var H = flameHeight(h, heat)
  var tx = w / 2 + p.side * w * 0.035, ty = h * BASE - H * 0.42
  return { hx: hx, hy: hy, tx: tx, ty: ty, s: s }
}

// a stick held out over the flames with a marshmallow toasting on the end;
// toast 0..1 colours it, past 1 it has caught fire
function paintStick(ctx, w, h, t, p, toast, heat, seed) {
  var k = stickOf(p, w, h, heat)
  var bob = Math.sin(t * 1.7 + seed) * 2 * k.s
  var tx = k.tx, ty = k.ty + bob
  ctx.save()
  ctx.lineCap = "round"
  ctx.strokeStyle = "rgb(70,46,30)"
  ctx.lineWidth = Math.max(1.2, 2.2 * k.s)
  ctx.beginPath()
  ctx.moveTo(k.hx, k.hy)
  ctx.quadraticCurveTo((k.hx + tx) / 2, Math.min(k.hy, ty) - 8 * k.s, tx, ty)
  ctx.stroke()
  // firelit top edge of the stick
  ctx.strokeStyle = rgba(255, 160, 80, 0.45 * heat)
  ctx.lineWidth = Math.max(0.6, 0.8 * k.s)
  ctx.stroke()
  // the marshmallow: a soft cylinder seen from the side
  var c = toastColor(toast), mw = 11 * k.s, mh = 13 * k.s
  ctx.translate(tx, ty)
  var g = ctx.createLinearGradient(-mw / 2, 0, mw / 2, 0)
  g.addColorStop(0, rgba(c[0] * 0.8, c[1] * 0.8, c[2] * 0.8, 1))
  g.addColorStop(0.45, rgba(c[0], c[1], c[2], 1))
  g.addColorStop(1, rgba(c[0] * 0.7, c[1] * 0.65, c[2] * 0.6, 1))
  ctx.fillStyle = g
  ctx.beginPath()
  ctx.moveTo(-mw / 2, -mh / 2 + 2 * k.s)
  ctx.quadraticCurveTo(-mw / 2, -mh / 2, 0, -mh / 2)
  ctx.quadraticCurveTo(mw / 2, -mh / 2, mw / 2, -mh / 2 + 2 * k.s)
  ctx.lineTo(mw / 2, mh / 2 - 2 * k.s)
  ctx.quadraticCurveTo(mw / 2, mh / 2, 0, mh / 2)
  ctx.quadraticCurveTo(-mw / 2, mh / 2, -mw / 2, mh / 2 - 2 * k.s)
  ctx.closePath()
  ctx.fill()
  // the side facing the flames browns first
  if (toast > 0.15) {
    var crust = toastColor(Math.min(1.1, toast * 1.25))
    var cg = ctx.createLinearGradient(0, -mh / 2, 0, mh / 2)
    cg.addColorStop(0, rgba(crust[0], crust[1], crust[2], 0))
    cg.addColorStop(1, rgba(crust[0], crust[1], crust[2], 0.85))
    ctx.fillStyle = cg
    ctx.fill()
  }
  // a soft highlight on top, a warm glint underneath
  ctx.fillStyle = "rgba(255,255,255,0.22)"
  ctx.fillRect(-mw * 0.28, -mh * 0.42, mw * 0.18, mh * 0.5)
  ctx.globalCompositeOperation = "lighter"
  glow(ctx, 0, mh * 0.5, mw * 0.8, rgba(255, 130, 50, 0.16 * heat), "rgba(255,100,40,0)")
  // caught fire
  if (toast > 1) {
    var fl = clamp((toast - 1) / 0.15, 0, 1)
    for (var i = 0; i < 3; i++) {
      var ph = seed + i * 2.1
      tongue(ctx, (i - 1) * mw * 0.28, -mh * 0.3, mw * 0.55, mh * (0.9 + 0.6 * noise1(t * 4 + ph)) * fl,
             wobble(t * 2 + ph, 2) * mw * 0.4, wobble(t * 3 + ph, 3) * mw * 0.2, [255, 150, 50], 0.8)
    }
  }
  ctx.restore()
}

// a log flying from someone's hands into the fire (age in seconds, 0..0.8)
function paintToss(ctx, w, h, t, p, age, heat) {
  if (age < 0 || age > 0.8) return false
  var s = p.scale * (h / 300)
  var q = age / 0.8
  var x0 = p.x - p.side * 30 * s, y0 = p.y - 34 * s
  var x1 = w / 2, y1 = h * BASE
  var x = mix(x0, x1, q), y = mix(y0, y1, q) - Math.sin(q * Math.PI) * h * 0.22
  var r = w * 0.012
  ctx.save()
  ctx.translate(x, y)
  ctx.rotate(-p.side * q * 5)
  paintLog(ctx, -w * 0.035, 0, w * 0.035, 0, r, heat * q, t, 9)
  ctx.restore()
  return true
}

// ------------------------------------------------------------------ shooting stars

// Everyone in a circle sees the same shooting stars at the same moment:
// they come from the circle id and the wall clock, nothing is sent.
// Returns {start, dur, x0, y0, x1, y1} in unit coordinates, or null.
var STAR_SLOT = 75
function starNear(circle, wall) {
  var k = Math.floor(wall / STAR_SLOT)
  for (var j = k; j >= k - 1; j--) {
    var r = seedOf(circle + ":star:" + j) / 100      // 0..1, exact on every machine
    if (r > 0.45) continue
    var r2 = seedOf(circle + ":at:" + j) / 100, r3 = seedOf(circle + ":dir:" + j) / 100
    var st = { start: j * STAR_SLOT + r2 * (STAR_SLOT - 6), dur: 1.5 }
    var ltr = r3 < 0.5
    st.x0 = ltr ? 0.08 + r3 * 0.5 : 0.92 - (r3 - 0.5) * 0.5
    st.x1 = st.x0 + (ltr ? 0.34 : -0.34)
    st.y0 = 0.04 + r * 0.12
    st.y1 = st.y0 + 0.13
    if (wall >= st.start - 1 && wall <= st.start + st.dur + 5) return st
  }
  return null
}

function paintStar(ctx, w, h, wall, st) {
  if (!st) return
  var q = (wall - st.start) / st.dur
  if (q < 0 || q > 1.15) return
  var e = 1 - Math.pow(1 - Math.min(1, q), 2)
  var hx = mix(st.x0, st.x1, e) * w, hy = mix(st.y0, st.y1, e) * h
  var tail = 0.22 * Math.min(1, q * 3)
  var tx = mix(st.x0, st.x1, Math.max(0, e - tail)) * w, ty = mix(st.y0, st.y1, Math.max(0, e - tail)) * h
  var fade = q > 1 ? 1 - (q - 1) / 0.15 : 1
  ctx.save()
  ctx.globalCompositeOperation = "lighter"
  var g = ctx.createLinearGradient(tx, ty, hx, hy)
  g.addColorStop(0, "rgba(255,255,255,0)")
  g.addColorStop(1, rgba(255, 246, 220, 0.85 * fade))
  ctx.strokeStyle = g
  ctx.lineCap = "round"
  ctx.lineWidth = Math.max(1, w / 400)
  ctx.beginPath()
  ctx.moveTo(tx, ty)
  ctx.lineTo(hx, hy)
  ctx.stroke()
  glow(ctx, hx, hy, w / 90, rgba(255, 250, 230, 0.9 * fade), "rgba(255,250,230,0)")
  ctx.restore()
}

// where a person's head (avatar) goes, for the QML side
function headOf(p, h, t, seed, away) {
  var s = p.scale * (h / 300)
  var breathe = Math.sin(t * (away ? 0.9 : 1.4) + seed) * 1.2 * s
  return { x: p.x - 4 * s * p.side, y: p.y - 73 * s + breathe, r: 13 * s }
}

// ------------------------------------------------------------------ smoke

// a few soft wisps leaving the top of the flames and drifting off
function paintSmoke(ctx, w, h, t, heat) {
  var cx = w / 2, top = h * BASE - flameHeight(h, heat)
  ctx.save()
  for (var i = 0; i < 7; i++) {
    var life = 5 + hash(i * 2.7) * 3
    var p = ((t * 0.9 + hash(i * 5.1) * life) % life) / life
    var x = cx + wobble(t * 0.25 + i * 3.1, 5) * w * 0.05 + p * w * 0.06 * (hash(i) - 0.3)
    var y = top - p * h * 0.42
    var r = (6 + p * 22) * (w / 560)
    var a = 0.07 * Math.sin(p * Math.PI) * (0.5 + heat * 0.5)
    glow(ctx, x, y, r, rgba(150, 140, 150, a), "rgba(150,140,150,0)")
  }
  ctx.restore()
}

// ------------------------------------------------------------------ a wave

// rings opening round someone's face when they wave at the fire
function paintWave(ctx, head, age) {
  if (age < 0 || age > 1.8) return
  ctx.save()
  ctx.globalCompositeOperation = "lighter"
  for (var k = 0; k < 3; k++) {
    var a = age - k * 0.25
    if (a < 0 || a > 1.2) continue
    var p = a / 1.2
    ctx.strokeStyle = rgba(255, 200, 120, 0.6 * (1 - p))
    ctx.lineWidth = Math.max(1, head.r * 0.16 * (1 - p))
    ctx.beginPath()
    ctx.arc(head.x, head.y, head.r * (1.25 + p * 1.6), 0, Math.PI * 2)
    ctx.stroke()
  }
  ctx.restore()
}

// ------------------------------------------------------------------ focus ring

// a thin ring of light on the ground that fills as the shared session runs
function paintFocus(ctx, w, h, progress, t) {
  if (progress <= 0) return
  var cx = w / 2, gy = h * GROUND
  ctx.save()
  ctx.translate(cx, gy)
  ctx.scale(1, 0.30)
  ctx.globalCompositeOperation = "lighter"
  ctx.lineCap = "round"
  ctx.strokeStyle = "rgba(140,180,255,0.18)"
  ctx.lineWidth = 3
  ctx.beginPath()
  ctx.arc(0, 0, w * 0.235, 0, Math.PI * 2)
  ctx.stroke()
  ctx.strokeStyle = rgba(160, 200, 255, 0.75 + 0.2 * Math.sin(t * 2))
  ctx.lineWidth = 4
  ctx.beginPath()
  ctx.arc(0, 0, w * 0.235, Math.PI / 2, Math.PI / 2 + Math.PI * 2 * clamp(progress, 0, 1))
  ctx.stroke()
  ctx.restore()
}

// ------------------------------------------------------------------ the whole scene

// state: {heat, calm, focus (0..1 progress), logs (extra logs), wall (seconds), star,
//         people: [{away, focus, song, toast, toss, wave}], bursts: [{born, kind, seed}]}
function paintScene(ctx, w, h, t, state) {
  ctx.clearRect(0, 0, w, h)
  var heat = clamp(state.heat === undefined ? 0.6 : state.heat, 0, 1)
  var calm = clamp(state.calm || 0, 0, 1)
  var people = state.people || []
  // layered: the ground, back stones and log bodies live on a canvas below
  // this one, the front stones on one above (see paintBack / paintFront)
  var layered = !!state.layered
  if (!layered) paintGround(ctx, w, h, 0.6 + 0.4 * heat)
  paintFocus(ctx, w, h, state.focus || 0, t)
  // people behind the fire's row (further seats) first
  var order = []
  for (var i = 0; i < people.length; i++) order.push(i)
  order.sort(function (a, b) { return b - a })
  for (var k = 0; k < order.length; k++) {
    var idx = order[k]
    paintPerson(ctx, w, h, t, seat(idx, people.length, w, h), people[idx], 0.6 + 0.4 * heat, seedOf(people[idx].name))
  }
  paintStar(ctx, w, h, state.wall || 0, state.star || null)
  if (!layered) paintStones(ctx, w, h, heat, false)
  paintLogs(ctx, w, h, heat, t, state.logs || 0, layered ? "glow" : undefined)
  paintFlames(ctx, w, h, t, heat, calm, 4.2)
  if (!layered) paintStones(ctx, w, h, heat, true)
  paintEmbers(ctx, w, h, t, heat, 2.1)
  paintSmoke(ctx, w, h, t, heat)
  for (var m = 0; m < people.length; m++) {
    var pm = people[m], sm = seat(m, people.length, w, h)
    if (pm.toast !== undefined && pm.toast !== null) paintStick(ctx, w, h, t, sm, pm.toast, heat, seedOf(pm.name))
    if (pm.song && !pm.away) paintNotes(ctx, sm, h, t, seedOf(pm.name))
    if (pm.toss !== undefined) paintToss(ctx, w, h, t, sm, t - pm.toss, heat)
  }
  for (var q = 0; q < people.length; q++) {
    if (people[q].wave === undefined || t - people[q].wave > 1.8) continue
    paintWave(ctx, headOf(seat(q, people.length, w, h), h, t, seedOf(people[q].name), people[q].away), t - people[q].wave)
  }
  var live = []
  var bursts = state.bursts || []
  for (var b = 0; b < bursts.length; b++) if (paintBurst(ctx, w, h, t, bursts[b])) live.push(bursts[b])
  return live
}

// how big the fire burns: one person keeps it small, a full circle roars
function heatFor(present, total) {
  if (total <= 0) return 0.35
  return clamp(0.35 + 0.65 * (present / Math.max(4, total)), 0.35, 1)
}

// Bubbles that would overlap climb above each other, nearest seat first.
// items: [{i, x, y, w, h}] with y the bubble's natural top; returns {i: lift}.
function stackBubbles(items, gap) {
  var placed = [], lifts = {}
  items = items.slice().sort(function (a, b) { return a.i - b.i })
  for (var k = 0; k < items.length; k++) {
    var b = items[k], y = b.y, moved = true, guard = 0
    while (moved && guard++ < 20) {
      moved = false
      for (var j = 0; j < placed.length; j++) {
        var p = placed[j]
        if (b.x < p.x + p.w + gap && b.x + b.w + gap > p.x && y < p.y + p.h + gap && y + b.h + gap > p.y) {
          y = p.y - b.h - gap
          moved = true
        }
      }
    }
    placed.push({ x: b.x, y: y, w: b.w, h: b.h })
    lifts[b.i] = b.y - y
  }
  return lifts
}
