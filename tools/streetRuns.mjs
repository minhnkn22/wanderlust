// Derive terraced street runs from the mapped footprints beside a street.
// Usage: node tools/streetRuns.mjs <district> <recipe.json> [--write]
// The recipe names the street axis and the block intervals. Output goes to
// stdout, or into the district pack's `streetRuns` with --write.
//
// Measured from the map extract: frontage intervals along the street, the
// facade line, and storeys from the mapped or estimated building height.
// Invented here, from a seed: the front type, wall colour, street trees and
// parked cars. The generator never reads imagery.
import { readFileSync, writeFileSync } from 'node:fs'
const [, , district, recipeFile, flag] = process.argv
const root = new URL('../src/', import.meta.url)
const read = (path) => JSON.parse(readFileSync(new URL(path, root), 'utf8'))
const data = read(`data/${district}.json`)
const recipe = JSON.parse(readFileSync(recipeFile, 'utf8'))
const walls = recipe.walls
const hash = (text, n = 2166136261) =>
  [...text].reduce((h, c) => Math.imul(h ^ c.charCodeAt(0), 16777619) >>> 0, n)
function rand(seed) {
  return () => {
    seed = (seed + 0x6d2b79f5) | 0
    let t = Math.imul(seed ^ (seed >>> 15), 1 | seed)
    t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296
  }
}
const round = (v) => Math.round(v * 10) / 10
const runs = []
for (const street of recipe.streets) {
  const { axis: axisX, sides } = street
  for (const side of sides) {
    const { facing, front, curb, reach = 4 } = side
    // Footprints whose street face lies within `reach` of the facade line.
    const faces = []
    for (const [height, ring] of data.blocks) {
      const xs = ring.filter((_, i) => i % 2 === 0),
        zs = ring.filter((_, i) => i % 2 === 1)
      const face = facing > 0 ? Math.min(...xs) : Math.max(...xs)
      if (Math.abs(face - front) > reach) continue
      faces.push([Math.min(...zs), Math.max(...zs), height])
    }
    faces.sort((a, b) => a[0] - b[0] || b[1] - a[1])
    // Mapped drives at least 4 m wide that reach the building line stay open.
    const band = facing > 0 ? [front - 0.5, front + 11.5] : [front - 11.5, front + 0.5]
    const drives = []
    for (const [width, path] of data.roads) {
      if (width < 4) continue
      for (let j = 2; j < path.length; j += 2) {
        const xs = [path[j - 2], path[j]],
          zs = [path[j - 1], path[j + 1]]
        if (Math.max(...xs) + width / 2 <= band[0] || Math.min(...xs) - width / 2 >= band[1]) continue
        if (Math.max(...zs) - Math.min(...zs) > 12) continue
        drives.push([Math.min(...zs) - width / 2 - 0.3, Math.max(...zs) + width / 2 + 0.3])
      }
    }
    const open = (a, b) => {
      // Keep the longer remainder of a front that a drive interrupts.
      for (const [u, v] of drives) {
        if (v <= a || u >= b) continue
        if (u - a >= b - v) b = u
        else a = v
      }
      return [a, b]
    }
    // Mapped footprints can overlap by a few centimetres. Carry the last
    // party wall along the side so neighbouring runs never share ground.
    let last = -Infinity
    for (const [name, from, to] of side.blocks) {
      const count = Math.round((to - from) / 42),
        span = round((to - from) / count / 2)
      for (let k = 0; k < count; k++) {
        const z = round(from + span * (2 * k + 1)),
          id = `${street.id}-${name}-${facing > 0 ? 'a' : 'b'}${k + 1}`
        const random = rand(hash(id))
        const fronts = []
        for (const [a, b, height] of faces) {
          const centre = (a + b) / 2
          if (centre < z - span || centre >= z + span) continue
          const [left, right] = open(Math.max(a, last, from), Math.min(b, to))
          if (right - left < 4) continue
          last = right
          const gallery = height >= 9 && height <= 12.5 && right - left >= 6.5 && right - left <= 11
          const storeys = Math.min(8, Math.max(2, Math.round((height - 0.6) / 3.12)))
          const colour = walls[Math.floor(random() * walls.length)]
          // The kit's bay windows stretch with the lot. Repeat the module
          // instead across a long mapped footprint.
          const modules = gallery ? 1 : Math.ceil((right - left) / 11.5)
          for (let i = 0; i < modules; i++)
            fronts.push([
              gallery ? 'gallery' : 'apartments',
              round(left + ((right - left) * i) / modules - z),
              round(left + ((right - left) * (i + 1)) / modules - z),
              gallery ? 3 : storeys,
              colour,
            ])
        }
        if (!fronts.length) continue
        const bays = [],
          trees = []
        for (let d = -span + 4.2; d <= span - 4.2; d += 6.4) {
          // Each parked car costs about 14,500 triangles. At most one a run.
          if (!bays.length && random() < 0.3) bays.push(round(d))
          if (d + 3.2 < span - 1 && random() < 0.34) trees.push(round(d + 3.2))
        }
        if (!trees.length) trees.push(round(-span + 7.4))
        runs.push({ id, front: [front, z], facing, axis: round(Math.abs(front - axisX)), curb, span, fronts, trees, bays })
      }
    }
  }
}
const lines = runs.map((r) => '    ' + JSON.stringify(r))
if (flag === '--write') {
  // Splice text so the hand-formatted pack keeps its layout.
  const path = new URL(`builder/districts/${district}.json`, root)
  let pack = readFileSync(path, 'utf8')
  const mine = new Set(recipe.streets.map((s) => s.id))
  const kept = (JSON.parse(pack).streetRuns || [])
    .filter((r) => !mine.has(r.id.split('-').slice(0, -2).join('-')))
    .map((r) => '    ' + JSON.stringify(r))
  pack = pack.replace(/,\n  "streetRuns": \[\n[^]*?\n  \]/, '').trimEnd()
  if (!pack.endsWith('}')) throw Error('Unexpected pack ending')
  pack = pack.slice(0, -1).trimEnd() + ',\n  "streetRuns": [\n' + [...kept, ...lines].join(',\n') + '\n  ]\n}\n'
  JSON.parse(pack)
  writeFileSync(path, pack)
  console.log(`${runs.length} runs written to ${district}`)
} else console.log('[\n' + lines.join(',\n') + '\n]')
