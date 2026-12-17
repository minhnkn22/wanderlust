// Portable data checks, independent of WebGL visibility or a town camera.
import assert from 'node:assert/strict'
import { createHash } from 'node:crypto'
import { readFileSync } from 'node:fs'
import { gzipSync } from 'node:zlib'
import { align } from '../src/alignment.js'
import { highwayProjection } from '../src/routePosition.js'
import road from '../src/data/road.json' with { type: 'json' }
import cfg from '../src/builder/bigSur.json' with { type: 'json' }
import adjusted from '../src/data/refined.json' with { type: 'json' }
import corrections from '../src/data/registration.json' with { type: 'json' }
import data from '../src/data/townLots.json' with { type: 'json' }
import catalogue from '../src/builder/blockFaces.json' with { type: 'json' }
import hints from '../src/data/townTenants.json' with { type: 'json' }
import source from '../geodata/townLots.json' with { type: 'json' }

const types = new Set(Object.keys(catalogue.tenants))
const curve = align(road.points, adjusted)
const locate = highwayProjection(curve, cfg.tie, corrections.offsets)
const towns = new Map(source.regions.map((r) => [r.id, r.station]))
const credit = readFileSync(new URL('./townLots.license.txt', import.meta.url))
assert.equal(
  createHash('sha256').update(credit).digest('hex'),
  '4531a67d443284d93ffed0803df5b10634aff21c3d77e381f2d48af01d875868',
)
assert(data.version === 1 && source.version === 1 && hints.version === 1)
assert.equal(towns.size, source.regions.length)

const metrics = (row) => {
  let area = 0,
    cx = 0,
    cz = 0
  for (const [i, [a, b]] of row.ring.entries()) {
    const [c, d] = row.ring[(i + 1) % row.ring.length]
    assert([a, b].every(Number.isFinite))
    assert(Math.hypot(c - a, d - b) >= 1, row.id + ' sub-metre edge')
    const w = a * d - b * c
    area += w
    cx += (a + c) * w
    cz += (b + d) * w
  }
  assert(area >= 69, row.id + ' winding or area')
  assert(
    Math.hypot(cx, cz) / (3 * area) < 0.025,
    row.id + ' off-centre polygon',
  )
  return area / 2
}

function distance(row, point) {
  const x = point.x - row.x,
    z = point.z - row.z
  let hit = false,
    d = Infinity
  for (const [i, [a, b]] of row.ring.entries()) {
    const [c, e] = row.ring[(i + 1) % row.ring.length]
    if (b > z !== e > z && x < a + ((c - a) * (z - b)) / (e - b)) hit = !hit
    const dx = c - a,
      dz = e - b
    const t = Math.min(
      1,
      Math.max(0, ((x - a) * dx + (z - b) * dz) / (dx * dx + dz * dz)),
    )
    d = Math.min(d, Math.hypot(x - a - dx * t, z - b - dz * t))
  }
  return hit ? 0 : d
}

let k = 1,
  maxDist = 0,
  maxOffset = 0
const index = new Map()
const table = {}
for (const row of data.lots) {
  const { id, x, z, s, ring, town, height } = row
  assert([x, z, s].every(Number.isFinite))
  assert.match(id, /^ms-[0-9a-f]{14}$/)
  assert(!index.has(id))
  assert(
    ring.length >= 3 &&
      (height === null || (Number.isFinite(height) && height > 0)),
  )
  assert(Math.abs(s - towns.get(town)) <= source.halfLength + 0.01)
  metrics(row)
  index.set(id, row)
  while (curve[k][3] < s) k++
  const a = curve[k - 1],
    b = curve[k],
    t = (s - a[3]) / (b[3] - a[3])
  assert(t >= 0 && t <= 1)
  const lateral = Math.hypot(
    x - a[0] - t * (b[0] - a[0]),
    z - a[1] - t * (b[1] - a[1]),
  )
  assert(lateral < source.radius + 0.1, id + ' distance ' + lateral)
  maxOffset = Math.max(maxOffset, lateral)
  const record = (table[town] ??= {
    lots: 0,
    estimatedHeights: 0,
    tenants: 0,
    farBlock: 0,
    extent: 0,
  })
  if (lateral >= 300) record.farBlock++
  record.extent = Math.max(record.extent, Math.floor(lateral))
  record.lots++
  if (height != null) record.estimatedHeights++
}
assert.equal(Object.keys(table).length, towns.size)
// Additional regions can have sparse or no development near the edge.
for (const town of ['oxnard', 'lompoc', 'guadalupe', 'pismo', 'cruz']) {
  assert(table[town].farBlock > 0, town + ' lost outlying blocks')
  assert(table[town].extent >= 370, town + ' short of surveyed extent')
}
for (const id of Object.keys(catalogue.frontages))
  assert(index.has(id), id + ' lost frontage')
for (const [key, items] of Object.entries(hints.byId)) {
  const row = index.get(key)
  assert(row)
  for (const item of items) {
    assert(types.has(item.type))
    const d = distance(row, item)
    assert(d <= 3.02)
    maxDist = Math.max(d, maxDist)
    table[row.town].tenants++
  }
}

// Independently recomputed centroids in WGS84 from pinned Microsoft files,
// before simplification. Tests conversion precision only.
const probes = [
  ['ms-ccb7dd4bc190fa', 34.21118741069819, -119.17636097442067],
  ['ms-e1a17894840e00', 36.9713052296482, -122.03651725843602],
  ['ms-bc737406db8608', 35.14389477864534, -120.64355644008587],
  ['ms-0b2d6b4e041d20', 34.971198959632005, -120.5717937371619],
  ['ms-2e47101fae8079', 34.638696728507384, -120.45862818094356],
  // One more in each expanded window over 355 m from the highway.
  ['ms-f1b8490be83134', 34.212005268919448, -119.173233125279666],
  ['ms-f2c995e1abd8ab', 36.970561926332039, -122.041262170549032],
  ['ms-d0e16e530460ce', 35.145563142900727, -120.640715426424165],
  ['ms-bb0a67982d6b91', 34.972988465557592, -120.567189452941648],
  ['ms-e37dbbd3c11d6f', 34.636475549963635, -120.460269705276076],
]
let maxLoss = 0
for (const [id, lat, lon] of probes) {
  const geo = locate(index.get(id))
  const loss = Math.hypot(
    (lat - geo.lat) * 110980,
    (lon - geo.lon) * 111320 * Math.cos((lat * Math.PI) / 180),
  )
  assert(loss < 0.1, id + ' projection mismatch')
  maxLoss = Math.max(maxLoss, loss)
}
const sw = 'ms-2e47101fae8079'
assert.deepEqual(hints.byId[sw].map((item) => item.type).sort(), [
  'cafe',
  'music',
])
const moved = { ...index.get(sw), x: 237, z: 0 }
assert.equal(metrics(moved), metrics(index.get(sw)))
for (const item of hints.byId[sw].toReversed()) {
  const { x, z } = index.get(sw)
  assert(
    Math.abs(
      distance(moved, { x: item.x - x + moved.x, z: item.z - z + moved.z }) -
        distance(index.get(sw), item),
    ) < 0.0001,
  )
}
const compressed = gzipSync(JSON.stringify([data, hints])).length
console.table(table)
console.log({
  lots: data.lots.length,
  linked: Object.keys(hints.byId).length,
  maxDist,
  maxOffset,
  maxLoss,
  compressed,
})
