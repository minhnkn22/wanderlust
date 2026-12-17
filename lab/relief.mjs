// Exercise both installed surveys and the edges where the contact mesh
// crosses between 2.5 m and 5 m intervals, including a moved copy.
import assert from 'node:assert/strict'
import { statSync } from 'node:fs'
import { ridge } from '../src/highland.js'
import { terrainTile } from '../src/terrain.js'
import { reliefGrid } from '../src/reliefGrid.js'
import pack from '../src/data/relief.json' with { type: 'json' }
import road from '../src/data/road.json' with { type: 'json' }
import region from '../src/builder/passage.json' with { type: 'json' }
import { align } from '../src/alignment.js'

const path = align(road.points)
function roadAt(s) {
  const i = path.findIndex((q) => q[3] >= s)
  const a = path[i - 1],
    b = path[i],
    t = (s - a[3]) / (b[3] - a[3])
  return [a[0] + t * (b[0] - a[0]), a[1] + t * (b[1] - a[1])]
}
const grid = ridge.survey
const reorder = reliefGrid(
  { ...pack, sites: pack.sites.toReversed() },
  pack.corridor,
)
const [a, b] = pack.sites
assert.throws(() =>
  reliefGrid(
    { ...pack, sites: [a, { ...b, origin: a.origin }] },
    pack.corridor,
  ),
)
assert.throws(() =>
  reliefGrid({ ...pack, sites: [{ ...a, cells: [0, 2] }] }, pack.corridor),
)
assert.throws(() =>
  reliefGrid({ ...pack, sites: [{ ...a, tone: b.tone }] }, pack.corridor),
)
assert.throws(() => reliefGrid(pack, 'unknown'))
const moved = reliefGrid(
  { ...pack, sites: [{ ...a, id: 'test', origin: [160, -320] }] },
  pack.corridor,
)
for (const [x, z] of [
  [55, 48],
  [52.5, 97.5],
  [365, 228],
  [202.5, 45],
]) {
  assert.equal(
    moved.height(x + 160, z - 320, 0),
    grid.height(a.origin[0] + x, a.origin[1] + z, 0),
  )
}
const cells = new Map()
const mesh = (i, j) => {
  const key = i + ':' + j
  if (cells.has(key)) return cells.get(key)
  const n = grid.detailed(i, j) ? 64 : 32
  const xyz = []
  for (let u = 0; u <= n; u++)
    for (let v = 0; v <= n; v++) {
      const x = i * 160 + (u * 160) / n,
        z = j * 160 + (v * 160) / n
      xyz.push(x, ridge.terrain(x, z), z)
    }
  if (n === 64) grid.stitch(xyz, i, j)
  const tile = terrainTile(i * 160, j * 160, n, xyz, [], [])
  cells.set(key, tile)
  return tile
}
let samples = 0,
  seams = 0,
  fine = 0
for (const {
  id,
  cells: [cols, rows],
  origin: [x, z],
} of pack.sites) {
  const q = region.arches.find((arch) => arch.id === id)
  const [a, b] = roadAt(q.center)
  const tone = []
  assert(grid.material(tone, a, b))
  assert.equal(tone.length, 4)
  assert.equal(tone[0], -1)
  assert(tone.slice(1).every((f) => f >= 0 && f <= 1))
  assert(grid.detailed(Math.floor(a / 160), Math.floor(b / 160)))
  const depth = ridge.height(q.center) - ridge.terrain(a, b)
  const left = ridge.terrain(...roadAt(q.center - q.span * 0.5))
  const right = ridge.terrain(...roadAt(q.center + q.span * 0.5))
  console.log({ id, depth, left, right })
  assert(depth > q.rise + 8)
  assert(Math.min(left, right) > ridge.terrain(a, b) + 12)
  const here = ridge.surface(a, b, { s: q.center, d: 0, side: 1 }, 0)
  assert(Math.abs(here - ridge.terrain(a, b)) < 1e-8)
  const station = q.bridge - 30
  const [X, Z] = roadAt(station)
  assert(
    Math.abs(
      ridge.surface(X, Z, { s: station, d: 0, side: -1 }, 0) -
        ridge.height(station) +
        0.22,
    ) < 0.001,
  )
  for (let u = 0; u <= cols * 64; u++)
    for (let v = 0; v <= rows * 64; v++) {
      const X = x + u * 2.5,
        Z = z + v * 2.5
      const h = grid.height(X, Z, 2)
      assert(Number.isFinite(h) && h >= -4 && h < 400)
      assert.equal(h, reorder.height(X, Z, 2))
      if (!u || !v || u === cols * 64 || v === rows * 64) assert.equal(h, 2)
      samples++
    }
  for (let i = x / 160; i < x / 160 + cols; i++)
    for (let j = z / 160; j < z / 160 + rows; j++) {
      if (!grid.detailed(i, j)) continue
      fine++
      for (const [u, v] of [
        [-1, 0],
        [1, 0],
        [0, -1],
        [0, 1],
      ]) {
        if (grid.detailed(i + u, j + v)) continue
        for (let m = 0; m <= 160; m += 0.5) {
          const X = i * 160 + (u ? Math.max(0, u * 160) : m),
            Z = j * 160 + (v ? Math.max(0, v * 160) : m)
          assert(
            Math.abs(
              mesh(i, j).height(X, Z) - mesh(i + u, j + v).height(X, Z),
            ) < 0.00003,
          )
          seams++
        }
      }
    }
}
assert(seams > 0 && fine >= 2)
assert.equal(grid.material([], -15100, -3110), false)
assert.equal(ridge.terrain(-15100, -3110), ridge.baseTerrain(-15100, -3110))
console.log({
  samples,
  seams,
  fine,
  bytes: statSync('src/data/relief.json').size,
})
