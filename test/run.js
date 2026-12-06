const { execFileSync } = require("child_process"), path = require("path")
let bad = 0
for (const t of ["qml.test.js", "text.test.js", "fire.test.js"]) {
  try { process.stdout.write(execFileSync("node", [path.join(__dirname, t)]).toString()) }
  catch (e) { process.stdout.write((e.stdout || "").toString()); bad++ }
}
try { process.stdout.write(execFileSync(path.join(__dirname, "..", "ember"), ["selftest"]).toString()) }
catch (e) { process.stdout.write((e.stdout || "").toString()); bad++ }
if (bad) { console.log(bad + " test file(s) failed"); process.exit(1) }
console.log("all tests passed")
