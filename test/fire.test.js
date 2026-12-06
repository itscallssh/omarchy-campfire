// The fire's maths: seats, bubbles that must not overlap, heat bounds.
const fs = require("fs"), path = require("path"), vm = require("vm")
const src = fs.readFileSync(path.join(__dirname, "..", "Fire.js"), "utf8").replace(".pragma library", "")
const F = {}; vm.runInNewContext(src + "\nObject.assign(F, {seat, fireRect, headOf, stackBubbles, heatFor, seedOf, wobble, sparkShape})", { F, Math })
let bad = 0
const ok = (n, v) => { console.log((v ? "PASS " : "FAIL ") + n); if (!v) bad++ }
const W = 560, H = 300
// seats alternate sides, stay inside the scene, and never sit in the fire
const fr = F.fireRect(W, H)
let inside = true, clear = true, sides = true
for (let n = 1; n <= 8; n++) for (let i = 0; i < n; i++) {
  const s = F.seat(i, n, W, H)
  if (s.x < 30 || s.x > W - 30 || s.y > H) inside = false
  if (s.x > fr.x + 10 && s.x < fr.x + fr.width - 10) clear = false
  if ((i % 2 === 0) !== (s.side < 0)) sides = false
}
ok("seats inside the scene", inside); ok("seats clear of the fire", clear); ok("seats alternate sides", sides)
// stacked bubbles never overlap
let overlap = false
for (let trial = 0; trial < 200; trial++) {
  const items = []
  for (let i = 0; i < 8; i++) if (Math.random() < 0.7) items.push({ i, x: Math.random() * 400, y: 100 + Math.random() * 20, w: 40 + Math.random() * 160, h: 20 + Math.random() * 40 })
  const lifts = F.stackBubbles(items, 4)
  const placed = items.map(b => ({ x: b.x, y: b.y - lifts[b.i], w: b.w, h: b.h }))
  for (let a = 0; a < placed.length; a++) for (let b = a + 1; b < placed.length; b++) {
    const p = placed[a], q = placed[b]
    if (p.x < q.x + q.w && p.x + p.w > q.x && p.y < q.y + q.h && p.y + p.h > q.y) overlap = true
  }
}
ok("bubbles never overlap", !overlap)
ok("heat bounded", F.heatFor(0, 0) >= 0.35 && F.heatFor(8, 8) <= 1 && F.heatFor(1, 8) < F.heatFor(5, 8))
ok("seed stable", F.seedOf("itscallssh") === F.seedOf("itscallssh") && F.seedOf("a") !== F.seedOf("b"))
let wob = true
for (let x = 0; x < 50; x += 0.37) { const v = F.wobble(x, 1); if (v < -1.0001 || v > 1.0001) wob = false }
ok("wobble in range", wob)
ok("spark shapes", ["heart", "star", "ring", "spark"].every(k => F.sparkShape(k).length >= 20))
const h = F.headOf(F.seat(0, 2, W, H), H, 0, 0, false)
ok("head above the seat", h.y < F.seat(0, 2, W, H).y && h.r > 0)
if (bad) process.exit(1)
