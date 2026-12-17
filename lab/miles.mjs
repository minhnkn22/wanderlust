import assert from 'node:assert/strict'
import { readFileSync } from 'node:fs'
import { inflateSync } from 'node:zlib'
import { roadGrid, roadBed, districts } from '../src/roadSurvey.js'
import { ridge } from '../src/highland.js'
import { arches, arcAt } from '../src/spans.js'
import { edgeType } from '../src/roadEdges.js'
import { nearestStop } from '../src/serviceLayout.js'
import route from '../src/data/road.json' with { type: 'json' }
import profile from '../src/data/coastal.json' with { type: 'json' }
import region from '../src/builder/passage.json' with { type: 'json' }
import pack from '../src/data/highland.json' with { type: 'json' }
import photos from '../src/builder/pacificPhotos.json' with { type: 'json' }
import keys from '../src/data/sectorKeys.json' with { type: 'json' }
const district = districts(region.chapters, profile.length)
const bytes = (name) => inflateSync(readFileSync('src/assets/' + name + '.bin'))
const buf = bytes('coastal')
const delta = new Int16Array(buf.buffer, buf.byteOffset, buf.length / 2),
  labels = bytes('cover')
const grid = roadGrid(profile, delta, labels)
assert.equal(bytes('distance').length, 4 * profile.angles * profile.rows)
assert.equal(profile.rows, Math.ceil(profile.length / profile.stride) + 1)
assert.ok(profile.rows <= 4096)
for (const [s, name, , image] of region.chapters) {
  assert.equal(district(s)[1], name)
  assert.ok(photos[image]?.file && photos[image].license)
  readFileSync('src/assets/journey/' + image + '.webp')
}
const log = readFileSync('lab/mileposts.csv', 'utf8')
  .trim()
  .split('\n')
  .slice(1)
assert.equal(log.length, Math.ceil(profile.length / 1609.344))
for (const [i, line] of log.entries()) {
  const [mile, s, lat, lon, elev, peak] = line.split(',').map(Number)
  assert.ok(
    mile === i &&
      s === Math.round(i * 1609.344) &&
      lat >= 34 &&
      lat < 38 &&
      lon < -118 &&
      lon > -123 &&
      elev >= 0 &&
      peak >= 0,
  )
}
let total = 0,
  stations = 0,
  highest = 0
for (let k = 1; k < route.points.length; k++) {
  const [x, z] = route.points[k - 1],
    [u, v] = route.points[k]
  const d = Math.hypot(u - x, v - z)
  for (let t = 0; t < d; t += 20) {
    const s = total + t
    const X = x + ((u - x) * t) / d,
      Z = z + ((v - z) * t) / d
    assert.ok(
      Number.isFinite(grid.ground(X, Z)) &&
        grid.frame(X, Z).every(Number.isFinite),
    )
    for (const w of [-420, 420])
      assert.ok(
        Number.isFinite(
          grid.ground(X + ((v - z) * w) / d, Z + ((x - u) * w) / d),
        ),
      )
    stations++
  }
  total += d
}
assert.equal(Math.round(total), profile.length)
for (let s = 0; s < total; s += 2) {
  const h = ridge.height(s),
    g = Math.abs(ridge.grade(s))
  assert.ok(h >= 0 && g < 0.07001)
  highest = Math.max(h, highest)
  if (Math.abs(s - nearestStop(s)) < 15) assert.ok(g < 0.001)
}
let buildings = 0
assert.equal(new Set(keys).size, keys.length)
for (const k of keys) {
  const rows = JSON.parse(readFileSync('public/geo/' + k + '.json'))
  for (const row of rows) {
    const [x, z, w, d, angle, h, s] = row
    assert.ok(
      [x, z, w, d, angle, h, s].every(Number.isFinite) &&
        w > 0 &&
        d > 0 &&
        Math.abs(k * 600 - s) < 601,
    )
    buildings++
  }
}
for (const b of arches(region.arches, pack.bridges)) {
  assert.ok(arcAt(b, 0) > arcAt(b, b.span * 0.5))
  assert.equal(arcAt(b, -9), arcAt(b, 9))
}
const fixture = arches(
  [{ ...region.arches[0], bridge: 30, center: 120 }],
  [[30, 220]],
)
assert.equal(fixture[0].end, 220)
assert.throws(() => arches(region.arches, []))
const moved = roadGrid(
  {
    n: 2,
    size: 4,
    columns: 2,
    cells: [
      [0, 2],
      [-1, 2],
    ],
    version: 1,
  },
  new Int16Array([5, 1, 7, 1, 3, 1, 5, 1]),
  new Uint8Array(8),
)
assert.equal(moved.ground(-1, 9), 5.5)
assert.equal(moved.ground(-100, 9), undefined)
assert.throws(() =>
  districts(
    [
      [0, 'a', 'farm'],
      [0, 'b', 'farm'],
    ],
    200,
  ),
)
assert.equal(
  roadBed(
    { profile: [40, 40, 40], spacing: 40, length: 80 },
    [],
    () => false,
  )(27),
  20,
)
assert.equal(edgeType(4, 'farm'), 'field')
assert.equal(edgeType(5, 'urban'), 'street')
assert.equal(edgeType(8, 'urban'), null)
console.log({
  stations,
  highest,
  sections: region.chapters.length,
  buildings,
  tiles: profile.cells.length,
  mileposts: log.length,
})

assert.throws(() =>
  roadBed({ profile: [0, NaN], spacing: 40, length: 40 }, [], () => false),
)

// Matched-road classes, creek approaches, and repeatable reference crops.
import { routeContext } from '../src/roadContext.js'
import book from '../src/data/roadbook.json' with { type: 'json' }
import { references } from './roadReview.mjs'
import { verge } from '../src/roadEdges.js'
const refs = references(profile.length)
const context = routeContext(book, profile.length, pack.bridges)
assert.equal(context.road(83000)[1], 'motorway')
assert.equal(context.road(136500)[2], '101')
assert.equal(context.road(353000)[3], 'Cabrillo Highway')
assert.equal(context.riparian(503805), 1)
assert.equal(context.riparian(503907), 0)
assert.ok(context.signs.size > 500)
assert.equal(context.signs.get(503664)[0].label, 'Bixby Creek')
for (const [s, marks] of context.signs) {
  assert.equal(s % 6, 0)
  assert.equal(new Set(marks.map((m) => m.dir)).size, marks.length)
}
const another = {
  version: 1,
  spans: [
    [0, 'primary', '17', 'Beach'],
    [180, 'motorway', '19', 'Headland'],
  ],
  markers: [
    [160, 'water', 'Brook'],
    [600, 'place', 'Hill'],
  ],
}
const example = routeContext(another, 800)
assert.equal(example.road(179)[3], 'Beach')
assert.equal(example.road(180)[3], 'Headland')
assert.equal(example.riparian(200), 0.5)
assert.equal(example.signs.get(468)[0].dir, 1)
assert.equal(example.signs.get(732)[0].dir, -1)
assert.throws(() =>
  routeContext({ ...another, markers: [[900, 'water', 'A']] }, 800),
)
assert.throws(() =>
  routeContext({ ...another, spans: [...another.spans].reverse() }, 800),
)
const vertices = []
const batch = {
  quad: (...args) => vertices.push(...args.slice(0, 4)),
  box: (...args) => vertices.push(args.slice(0, 3)),
}
const plants = { at: (...args) => vertices.push(args.slice(0, 3)) }
for (const [side, profile, cover, kind, s, wet, fast] of [
  [1, 'street', 5, 'urban', 36, 0, false],
  [-1, null, 1, 'wood', 48, 1, false],
  [1, null, 2, 'farm', 72, 0, true],
]) {
  vertices.length = 0
  verge(
    batch,
    (x, y) => [x, y, 0],
    (x, y) => [x, y, 6],
    side,
    profile,
    cover,
    kind,
    s,
    plants,
    () => 0.25,
    wet,
    fast,
  )
  assert.ok(
    vertices.length &&
      vertices.every(
        ([x, y, z]) => side * x > 6 && [x, y, z].every(Number.isFinite),
      ),
  )
}
let matched = 0
for (const row of log) {
  const station = Number(row.split(',')[1])
  const ref = refs(station)
  if (ref.kind) matched++
  assert.ok(
    ref.track.includes('56.0,56.0') && ref.heading >= 0 && ref.heading < 360,
  )
}
const webp = (file, w, h) => {
  const image = readFileSync(file)
  assert.equal(image.toString('ascii', 12, 16), 'VP8 ')
  assert.equal(image.readUInt16LE(26), w)
  assert.equal(image.readUInt16LE(28), h)
}
webp(
  'src/assets/coastal.webp',
  profile.columns * (profile.colourSamples + 1),
  Math.ceil(profile.cells.length / profile.columns) *
    (profile.colourSamples + 1),
)
webp('lab/miles/aerial.webp', 20 * 112, Math.ceil(log.length / 20) * 112)
console.log({
  matched,
  spans: book.spans.length,
  markers: book.markers.length,
  metresPerPixel: profile.size / profile.colourSamples,
})

import { endBays } from '../src/endBays.js'
for (const [w, d, h, shed] of [
  [16, 58, 6, true],
  [10, 21, 9.8, false],
]) {
  const parts = []
  endBays((...p) => parts.push(p), w, d, h, shed, true)
  assert.ok(parts.length > 8 && parts.length <= 50)
  assert.ok(
    parts.every(
      (row) =>
        row.every(Number.isFinite) && row.slice(3, 6).every((v) => v > 0),
    ),
  )
}
