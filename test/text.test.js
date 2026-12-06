// Every Text shows plain text (no rich text from the network), every animation
// goes through Style.duration, and both languages carry the same keys.
const fs = require("fs"), path = require("path")
const dir = path.join(__dirname, "..")
let bad = 0
for (const f of fs.readdirSync(dir).filter(f => f.endsWith(".qml"))) {
  const lines = fs.readFileSync(path.join(dir, f), "utf8").split("\n")
  lines.forEach((line, i) => {
    if (/^\s*Text\s*\{/.test(line) || /component \w+: Text \{/.test(line)) {
      let depth = 0, found = false
      for (let j = i; j < lines.length; j++) {
        depth += (lines[j].match(/\{/g) || []).length - (lines[j].match(/\}/g) || []).length
        if (/textFormat:\s*Text\.PlainText/.test(lines[j])) found = true
        if (depth <= 0 && j > i) break
        if (depth <= 0) break
      }
      if (!found) { console.log(`FAIL ${f}:${i + 1} Text without textFormat: Text.PlainText`); bad++ }
    }
    if (/duration:\s*\d/.test(line)) { console.log(`FAIL ${f}:${i + 1} bare duration (use Style.duration)`); bad++ }
    if (/Easing\.In(Quad|Cubic|Quart|Quint|Sine|Expo|Circ|Back|Elastic|Bounce)\b/.test(line)) { console.log(`FAIL ${f}:${i + 1} ease-in curve`); bad++ }
  })
}
const en = JSON.parse(fs.readFileSync(path.join(dir, "i18n/en.json"))), fa = JSON.parse(fs.readFileSync(path.join(dir, "i18n/fa.json")))
const miss = Object.keys(en).filter(k => !(k in fa)).concat(Object.keys(fa).filter(k => !(k in en)))
if (miss.length) { console.log("FAIL i18n keys differ: " + miss.join(", ")); bad++ }
// every key the QML asks for exists
const used = new Set()
for (const f of fs.readdirSync(dir).filter(f => f.endsWith(".qml"))) {
  const s = fs.readFileSync(path.join(dir, f), "utf8")
  for (const m of s.matchAll(/\b(?:tr|t|tn|fmt)\("([a-z][\w.]+)"/g)) if (!m[1].endsWith(".")) used.add(m[1])
}
const absent = [...used].filter(k => !(k in en))
if (absent.length) { console.log("FAIL keys used but missing: " + absent.join(", ")); bad++ }
if (bad) process.exit(1)
console.log("text: plain text, Style.duration, i18n in sync (" + used.size + " keys used)")
