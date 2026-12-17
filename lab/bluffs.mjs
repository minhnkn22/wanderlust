import assert from 'node:assert/strict'
import { readFileSync } from 'node:fs'
import { inflateSync } from 'node:zlib'
import { align } from '../src/alignment.js'
import { roadGrid } from '../src/roadSurvey.js'
import { ridge } from '../src/highland.js'
import { terrainTile } from '../src/terrain.js'
import { reliefGrid } from '../src/reliefGrid.js'
import route from '../src/data/road.json' with { type: 'json' }
import meta from '../src/data/coastal.json' with { type: 'json' }
import scan from '../src/data/bluffs.json' with { type: 'json' }

const buf = (name) => inflateSync(readFileSync('src/assets/' + name + '.bin'))
const heights = buf('coastal')
const map = roadGrid(
  meta,
  new Int16Array(heights.buffer, heights.byteOffset, heights.length / 2),
  buf('cover'),
)
const line = align(route.points)
const source = ridge.survey
const reversed = reliefGrid(
  { ...scan, sites: scan.sites.toReversed() },
  scan.corridor,
)
let seams = 0,
  fine = 0,
  samples = 0
for (const {
  id,
  station,
  origin: [x0, z0],
  cells: [cols, rows],
} of scan.sites) {
  const k = line.findIndex((p) => p[3] > station),
    a = line[k - 1],
    b = line[k]
  const p = (station - a[3]) / (b[3] - a[3])
  const x = a[0] + p * (b[0] - a[0]),
    z = a[1] + p * (b[1] - a[1])
  assert.equal(source.blend(x, z), 1)
  assert.equal(source.interior(x, z), 1)
  assert(source.detailed(Math.floor(x / 160), Math.floor(z / 160)))
  const ground = source.height(x, z, 0)
  assert(Math.abs(ground - ridge.height(station)) < 10, id)
  const standard = ridge.active(station, 950) ? 32 : 16
  const elevation = (x, z) => source.height(x, z, map.shoreGround(x, z) ?? 0)
  let land = 0,
    sea = 0
  for (let i = 0; i <= cols * 64; i++)
    for (let j = 0; j <= rows * 64; j++) {
      const X = x0 + i * 2.5,
        Z = z0 + j * 2.5
      const h = source.height(X, Z, 0)
      assert.equal(h, reversed.height(X, Z, 0))
      assert(Number.isFinite(h) && h >= -4 && h < 500)
      if (h === -4) sea++
      if (h > 5) land++
      if (i * j === 0 || i === cols * 64 || j === rows * 64) assert.equal(h, 0)
      samples++
    }
  assert(sea > 10 && land > 10)
  for (let i = x0 / 160; i < x0 / 160 + cols; i++)
    for (let j = z0 / 160; j < z0 / 160 + rows; j++) {
      if (!source.detailed(i, j)) continue
      fine++
      const pts = []
      for (let u = 0; u <= 64; u++)
        for (let v = 0; v <= 64; v++) {
          const X = i * 160 + u * 2.5,
            Z = j * 160 + v * 2.5
          pts.push(X, elevation(X, Z), Z)
        }
      source.stitch(pts, i, j, standard)
      const tile = terrainTile(i * 160, j * 160, 64, pts, [], [])
      for (const [u, v] of [
        [1, 0],
        [0, 1],
        [-1, 0],
        [0, -1],
      ]) {
        if (source.detailed(i + u, j + v)) continue
        const step = 160 / standard
        const X = (t) => i * 160 + (u ? Math.max(0, u * 160) : t)
        const Z = (t) => j * 160 + (v ? Math.max(0, v * 160) : t)
        for (let t = 0; t < 160; t += 0.5) {
          assert.equal(source.interior(X(t), Z(t)), 0)
          const s = Math.floor(t / step) * step
          const h = elevation(X(s), Z(s)),
            h2 = elevation(X(s + step), Z(s + step))
          const expected = h + ((h2 - h) * (t - s)) / step
          assert(Math.abs(tile.height(X(t), Z(t)) - expected) < 0.00004)
          seams++
        }
      }
    }
  console.log(id, { land, sea, ground })
}
// Check the source grid across the entire route, including cell boundaries.
let bounded = 0,
  masked = 0
for (const [i, j] of meta.cells)
  for (let u = 0; u < meta.n; u++)
    for (let v = 0; v < meta.n; v++) {
      const x = i * meta.size + (u * meta.size) / meta.n,
        z = j * meta.size + (v * meta.size) / meta.n
      const raw = map.ground(x, z)
      if (raw == null) continue
      const adjusted = map.shoreGround(x, z)
      assert.equal(adjusted, map.cover(x, z) === 8 ? -4 : Math.max(-4, raw))
      if (raw < -4) bounded++
      if (raw > 0 && adjusted < 0) masked++
    }
assert(bounded > 0 && masked > 0)
console.log({ samples, fine, seams, bounded, masked })

// A one-cell synthetic coast with extreme bathymetry on its eastern side.
// The centre must see half rock at +16m and half water at the -4m shelf.
const tiny = roadGrid(
  { version: 1, cells: [[0, 0]], size: 64, n: 2, columns: 1 },
  new Int16Array([16, -12016, 16, 27]),
  new Uint8Array([0, 0, 0, 8]),
)
assert.equal(tiny.shoreGround(16, 16), 6)
assert(tiny.ground(16, 16) < -2500)
