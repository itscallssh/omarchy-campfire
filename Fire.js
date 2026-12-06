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
function seat(i, n, w, h) {
  var cx = w / 2, base = h * 0.80
  var side = i % 2 === 0 ? -1 : 1
  var row = Math.floor(i / 2)
  var spread = w * (0.205 + row * 0.065)
  var lift = row * h * 0.035
  var depth = 1 - row * 0.09
  return { x: cx + side * spread, y: base - lift, side: side, depth: depth, scale: depth * 1.22 }
}

// where the fire sits and how big its hit area is
function fireRect(w, h) {
  var fw = w * 0.30, fh = h * 0.78
  return { x: (w - fw) / 2, y: h * 0.84 - fh, width: fw, height: fh }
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
  var cx = w / 2, gy = h * 0.84
  ctx.save()
  // warm light spilling over the wallpaper
  ctx.globalCompositeOperation = "lighter"
  ctx.save()
  ctx.translate(cx, gy - h * 0.12)
  ctx.scale(1, 0.62)
  glow(ctx, 0, 0, w * 0.48, rgba(255, 140, 50, 0.22 * heat), rgba(255, 90, 20, 0))
  ctx.restore()
  ctx.globalCompositeOperation = "source-over"
  // the ash bed
  ctx.save()
  ctx.translate(cx, gy)
  ctx.scale(1, 0.26)
  glow(ctx, 0, 0, w * 0.17, "rgba(20,14,12,0.55)", "rgba(20,14,12,0)")
  ctx.restore()
  ctx.restore()
}

function paintStones(ctx, w, h, heat, front) {
  var cx = w / 2, gy = h * 0.84, rx = w * 0.135, ry = h * 0.055
  var count = 11
  for (var i = 0; i < count; i++) {
    var a = Math.PI * 2 * i / count + 0.2
    var sy = Math.sin(a)
    if (front ? sy < 0 : sy >= 0) continue
    var x = cx + Math.cos(a) * rx, y = gy + sy * ry
    var sw = (w * 0.030 + hash(i * 3.1) * w * 0.012) * (front ? 1 : 0.85)
    var sh = sw * (0.62 + hash(i * 5.3) * 0.2)
    ctx.save()
    ctx.translate(x, y)
    ctx.rotate((hash(i * 7.7) - 0.5) * 0.4)
    var g = ctx.createLinearGradient(0, -sh, 0, sh * 0.6)
    var lit = front ? 0.75 : 0.35
    g.addColorStop(0, rgba(mix(70, 150, heat * lit), mix(66, 96, heat * lit), mix(70, 70, heat * lit), 1))
    g.addColorStop(1, "rgba(28,26,30,1)")
    ctx.fillStyle = g
    ctx.beginPath()
    ctx.moveTo(-sw / 2, sh * 0.3)
    ctx.bezierCurveTo(-sw * 0.55, -sh * 0.5, -sw * 0.1, -sh * 0.75, sw * 0.18, -sh * 0.62)
    ctx.bezierCurveTo(sw * 0.55, -sh * 0.5, sw * 0.6, sh * 0.1, sw * 0.45, sh * 0.35)
    ctx.closePath()
    ctx.fill()
    ctx.restore()
  }
}

function paintLog(ctx, x1, y1, x2, y2, r, heat, t, seed) {
  var dx = x2 - x1, dy = y2 - y1, len = Math.sqrt(dx * dx + dy * dy)
  ctx.save()
  ctx.translate(x1, y1)
  ctx.rotate(Math.atan2(dy, dx))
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
  // embers glowing in the charred middle
  ctx.globalCompositeOperation = "lighter"
  for (var e = 0; e < 5; e++) {
    var ex = len * (0.35 + e * 0.12), flick = 0.5 + 0.5 * noise1(t * 2.3 + e * 4.1 + seed)
    glow(ctx, ex, r * 0.2, r * 1.3, rgba(255, 110, 30, 0.45 * heat * flick), "rgba(255,60,10,0)")
  }
  ctx.restore()
}

function paintLogs(ctx, w, h, heat, t) {
  var cx = w / 2, gy = h * 0.84, r = w * 0.016
  paintLog(ctx, cx - w * 0.10, gy + h * 0.02, cx + w * 0.07, gy - h * 0.035, r, heat, t, 1)
  paintLog(ctx, cx + w * 0.10, gy + h * 0.025, cx - w * 0.06, gy - h * 0.03, r * 1.05, heat, t, 2)
  paintLog(ctx, cx - w * 0.02, gy + h * 0.04, cx + w * 0.015, gy - h * 0.05, r * 0.9, heat, t, 3)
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
  ctx.bezierCurveTo(x - width * 0.7, base - height * 0.38, tipX - width * 0.25 - curl, tipY + height * 0.40, tipX, tipY)
  ctx.bezierCurveTo(tipX + width * 0.1 - curl * 0.5, tipY + height * 0.34, x + width * 0.7, base - height * 0.36, x + width / 2, base)
  ctx.quadraticCurveTo(x, base + width * 0.25, x - width / 2, base)
  ctx.fill()
}

// heat 0..1 sets the size; calm 0..1 (a focus session) makes it steadier and bluer at the root
function paintFlames(ctx, w, h, t, heat, calm, seed) {
  var cx = w / 2, base = h * 0.80
  var H = h * (0.24 + heat * 0.22)
  var W = w * (0.070 + heat * 0.030)
  var jitter = 1 - calm * 0.55
  ctx.save()
  ctx.globalCompositeOperation = "lighter"
  glow(ctx, cx, base - H * 0.30, H * 1.05, rgba(255, 110, 40, 0.26 + 0.12 * heat), "rgba(255,70,20,0)")
  var layers = [
    { n: 9, wf: 1.10, hf: 1.00, c: [235, 70, 22], a: 0.55 },
    { n: 8, wf: 0.85, hf: 0.86, c: [255, 128, 36], a: 0.55 },
    { n: 6, wf: 0.60, hf: 0.66, c: [255, 186, 70], a: 0.55 },
    { n: 4, wf: 0.38, hf: 0.44, c: [255, 232, 160], a: 0.55 }
  ]
  for (var L = 0; L < layers.length; L++) {
    var ly = layers[L]
    for (var i = 0; i < ly.n; i++) {
      var f = i / (ly.n - 1) - 0.5
      var phase = seed + L * 3.7 + i * 1.91
      var x = cx + f * W * 1.5 * ly.wf + wobble(t * 0.9 + phase, 1) * W * 0.10 * jitter
      var lick = noise1(t * (3.1 - calm * 1.2) + phase)
      var hh = H * ly.hf * (1 - Math.abs(f) * 1.15) * (0.62 + 0.55 * lick * jitter + 0.18 * calm) * (0.8 + 0.4 * hash(phase * 1.3))
      var sway = wobble(t * 1.9 + phase * 2, 2) * W * 0.55 * jitter + Math.sin(t * 0.7 + phase) * W * 0.10
      var curl = wobble(t * 2.4 + phase, 4) * W * 0.35 * jitter
      var ww = W * 0.55 * ly.wf * (0.8 + 0.35 * hash(phase))
      tongue(ctx, x, base, ww, Math.max(4, hh), sway, curl, ly.c, ly.a)
    }
  }
  // the bright bed of coals at the root
  ctx.save()
  ctx.translate(cx, base + h * 0.005)
  ctx.scale(1, 0.30)
  glow(ctx, 0, 0, W * 1.0, rgba(255, 210, 120, 0.55), "rgba(255,120,40,0)")
  if (calm > 0.01) glow(ctx, 0, 0, W * 0.9, rgba(90, 140, 255, 0.55 * calm), "rgba(60,100,255,0)")
  ctx.restore()
  ctx.restore()
}

// ------------------------------------------------------------------ embers and sparks

// rising embers: deterministic in time, no state to keep
function paintEmbers(ctx, w, h, t, heat, seed) {
  var cx = w / 2, base = h * 0.78
  var count = Math.round(10 + heat * 18)
  ctx.save()
  ctx.globalCompositeOperation = "lighter"
  for (var i = 0; i < count; i++) {
    var life = 2.2 + hash(i * 9.1 + seed) * 2.0
    var p = ((t + hash(i * 3.3 + seed) * life) % life) / life
    var x = cx + (hash(i * 1.7) - 0.5) * w * 0.10 + wobble(t * 0.8 + i, 3) * w * 0.05 * p + Math.sin(p * 6 + i) * w * 0.012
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
  ctx.globalAlpha = away ? 0.55 : 1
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
  // warm rim on the fire side
  var flick = 0.65 + 0.35 * noise1(t * 7 + seed)
  ctx.strokeStyle = rgba(255, 150, 70, (away ? 0.35 : 0.85) * heat * flick)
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

// where a person's head (avatar) goes, for the QML side
function headOf(p, h, t, seed, away) {
  var s = p.scale * (h / 300)
  var breathe = Math.sin(t * (away ? 0.9 : 1.4) + seed) * 1.2 * s
  return { x: p.x - 4 * s * p.side, y: p.y - 73 * s + breathe, r: 13 * s }
}

// ------------------------------------------------------------------ focus ring

// a thin ring of light on the ground that fills as the shared session runs
function paintFocus(ctx, w, h, progress, t) {
  if (progress <= 0) return
  var cx = w / 2, gy = h * 0.84
  ctx.save()
  ctx.translate(cx, gy)
  ctx.scale(1, 0.30)
  ctx.globalCompositeOperation = "lighter"
  ctx.lineCap = "round"
  ctx.strokeStyle = "rgba(140,180,255,0.18)"
  ctx.lineWidth = 3
  ctx.beginPath()
  ctx.arc(0, 0, w * 0.21, 0, Math.PI * 2)
  ctx.stroke()
  ctx.strokeStyle = rgba(160, 200, 255, 0.75 + 0.2 * Math.sin(t * 2))
  ctx.lineWidth = 4
  ctx.beginPath()
  ctx.arc(0, 0, w * 0.21, Math.PI / 2, Math.PI / 2 + Math.PI * 2 * clamp(progress, 0, 1))
  ctx.stroke()
  ctx.restore()
}

// ------------------------------------------------------------------ the whole scene

// state: {heat, calm, focus (0..1 progress), people: [{away, focus}], bursts: [{born, kind, seed}]}
function paintScene(ctx, w, h, t, state) {
  ctx.clearRect(0, 0, w, h)
  var heat = clamp(state.heat === undefined ? 0.6 : state.heat, 0, 1)
  var calm = clamp(state.calm || 0, 0, 1)
  var people = state.people || []
  paintGround(ctx, w, h, 0.6 + 0.4 * heat)
  paintFocus(ctx, w, h, state.focus || 0, t)
  // people behind the fire's row (further seats) first
  var order = []
  for (var i = 0; i < people.length; i++) order.push(i)
  order.sort(function (a, b) { return b - a })
  for (var k = 0; k < order.length; k++) {
    var idx = order[k]
    paintPerson(ctx, w, h, t, seat(idx, people.length, w, h), people[idx], 0.6 + 0.4 * heat, seedOf(people[idx].name))
  }
  paintStones(ctx, w, h, heat, false)
  paintLogs(ctx, w, h, heat, t)
  paintFlames(ctx, w, h, t, heat, calm, 4.2)
  paintStones(ctx, w, h, heat, true)
  paintEmbers(ctx, w, h, t, heat, 2.1)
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
