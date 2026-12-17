// Build compact centreline chains offline with the exact same one-way graph
// used by the player's navigator. Keep the vehicle pose sampler in the runtime.
import { readFileSync, readdirSync, writeFileSync } from 'node:fs'
import { driveLine, routing } from '../src/townDrive.js'
const src = new URL('../src/', import.meta.url)
function read(path) {
  return JSON.parse(readFileSync(new URL(path, src), 'utf8'))
}
// A destination pair defines where traffic is wanted. Carry moving vehicles
// on through the last junction instead of parking on the final sample.
const gap = (a, b) => Math.hypot(a.x - b.x, a.z - b.z)
function continueBeyond(raw, lanes) {
  const extra = [],
    seen = new Set()
  let here = raw.at(-1),
    prev = raw.findLast((p) => gap(p, here) > 1),
    travel = 0
  // A driver can follow one vehicle for two minutes between signals.
  // Keep terminal samples beyond the visible stretch of through streets.
  while (prev && travel < 1600) {
    let best,
      nextScore = Infinity
    for (const e of lanes) {
      if (seen.has(e.b) || gap(here, e.b) < 0.01) continue
      if (gap(e.a, here) + gap(here, e.b) > gap(e.a, e.b) + 0.001) continue
      const dot =
        ((here.x - prev.x) * (e.b.x - here.x) +
          (here.z - prev.z) * (e.b.z - here.z)) /
        (gap(prev, here) * gap(here, e.b))
      if (dot < -0.27) continue
      const score = 1 - dot + Math.max(0, 8 - e.w) * 0.27
      if (score < nextScore) {
        nextScore = score
        best = e
      }
    }
    if (!best) break
    seen.add(best.b)
    travel += gap(here, best.b)
    prev = here
    here = { x: best.b.x, z: best.b.z, w: best.w }
    extra.push(here)
  }
  return { travel, extra }
}
for (const file of readdirSync(new URL('builder/districts/', src))) {
  if (!file.endsWith('.json')) continue
  const spec = read('builder/districts/' + file)
  if (!spec.avenues) continue
  const data = read('data/' + file),
    lines = []
  for (const [x, z, u, v] of spec.avenues.routes)
    for (const [a, b, c, d] of [
      [x, z, u, v],
      [u, v, x, z],
    ]) {
      const raw = driveLine(
        data,
        { x: a, z: b, angle: Math.atan2(a - c, b - d) },
        { x: c, z: d },
        spec.junction,
      )
      if (raw.length < 2) throw Error('No path ' + [a, b, c, d])
      const { travel, extra } = continueBeyond(
        raw,
        routing(data, spec.junction).lanes,
      )
      const chain = raw
        .concat(extra)
        .map((p) => [Math.round(p.x * 100), Math.round(p.z * 100), p.w])
      lines.push({ chain, runout: Math.round(travel) })
    }
  const dest = new URL('builder/lanes/' + file, src)
  const text = JSON.stringify(lines) + '\n'
  if (process.argv.includes('--check')) {
    if (readFileSync(dest, 'utf8') !== text)
      throw Error('Stale traffic lanes for ' + file)
  } else writeFileSync(dest, text)
  console.log(spec.id, lines.length, 'directed routes', text.length, 'bytes')
}
