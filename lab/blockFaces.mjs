import assert from 'node:assert/strict'
import { blockFaces } from '../src/blockFaces.js'
import { planBlockFace } from '../src/builder/blockFaces.js'
import { Lettering } from '../src/shopfront.js'
import { Batch } from '../src/geometry.js'
import { WallBatch } from '../src/wallBatch.js'
import { roadDistricts } from '../src/builder/roadFronts.js'
import { routeContext } from '../src/roadContext.js'
import { align } from '../src/alignment.js'
import book from '../src/data/roadbook.json' with { type: 'json' }
import road from '../src/data/road.json' with { type: 'json' }
import refined from '../src/data/refined.json' with { type: 'json' }
import lots from '../src/data/townLots.json' with { type: 'json' }
import hints from '../src/data/townTenants.json' with { type: 'json' }
import recipes from '../src/builder/blockFaces.json' with { type: 'json' }
import atlas from '../src/builder/shopfronts.json' with { type: 'json' }
const palette = [...atlas.tenants, ...atlas.reserved]
const ids = new Set(lots.lots.map((l) => l.id))
for (const key of Object.keys(recipes.frontages)) assert(ids.has(key), key)
for (const [id, rows] of Object.entries(hints.byId)) {
  assert(ids.has(id), id)
  for (const r of rows) {
    assert(Number.isFinite(r.x) && Number.isFinite(r.z))
    assert(recipes.tenants[r.type], r.type)
  }
}
for (const names of Object.values(recipes.tenants))
  for (const tag of names)
    assert(
      palette.some((row) => row[1] === tag),
      tag,
    )
for (const [kind, name, tag, bg, ink, font] of atlas.reserved) {
  assert(['retail', 'studio'].includes(kind))
  assert(name && tag && ['heavy', 'script', 'serif'].includes(font))
  for (const c of [bg, ink]) assert.match(c, /^#[a-f0-9]{6}$/)
}
function draw(lot, street, style, detail = true, y = 27.8) {
  const shell = new WallBatch(),
    glass = new Batch(),
    labels = new Lettering()
  const plan = blockFaces({
    lot,
    y,
    street,
    style,
    shell,
    glass,
    labels,
    detail,
  })
  assert.equal(labels.uv.length * 3, labels.p.length * 2)
  assert(labels.uv.every((n) => n >= 0 && n <= 1))
  let triangles = 0
  for (const batch of [shell, glass, labels]) {
    assert(batch.p.every(Number.isFinite), lot.id)
    assert.equal(batch.p.length, batch.c.length)
    assert(
      batch.c.every((v) => v >= 0 && v <= 1),
      lot.id,
    )
    triangles += batch.p.length / 9
  }
  assert.equal(!!labels.p.length, !!(detail && plan.shops))
  // First triangles are the complete triangulated roof. A concavity may
  // not be bridged by a spurious fan. Triangles must face upward too.
  let area = 0,
    ringArea = 0
  for (let i = 0; i < plan.ring.length; i++) {
    const [x, z] = plan.ring[i],
      [u, v] = plan.ring.at(i - 1)
    ringArea += x * v - z * u
  }
  let i = 0
  const p = shell.p
  for (
    ;
    i < p.length &&
    [1, 4, 7].every((k) => Math.abs(p[i + k] - y - plan.top) < 0.0001);
    i += 9
  ) {
    const doubleArea =
      (p[i + 5] - p[i + 2]) * (p[i + 6] - p[i]) -
      (p[i + 3] - p[i]) * (p[i + 8] - p[i + 2])
    assert(doubleArea > 0, lot.id)
    area += doubleArea
  }
  assert(Math.abs(area - ringArea) < 0.00005, lot.id)
  if (plan.roof) {
    assert.equal(plan.ring.length, 4)
    assert(plan.roof.rise > 0 && plan.roof.rise <= 2.61)
    const max = y + plan.top + plan.roof.rise
    for (let k = i; k < i + 54; k += 9) {
      const area =
        (p[k + 5] - p[k + 2]) * (p[k + 6] - p[k]) -
        (p[k + 3] - p[k]) * (p[k + 8] - p[k + 2])
      if (plan.roof.inset || k < i + 36) assert(area > 0, lot.id)
      assert(
        Math.abs(Math.max(p[k + 1], p[k + 4], p[k + 7]) - max) < 1e-6,
        lot.id,
      )
    }
  }
  return { triangles, plan, labels, shell, glass }
}
const ring = [
  [-7, -9],
  [5, -9],
  [5, -2],
  [9, -2],
  [9, 9],
  [-7, 9],
]
const style = {
  families: ['tile'],
  trade: 1,
  studio: 0,
  upper: 1,
  alcove: 'arcade',
}
const moved = { x: 271000, z: -408000, id: 'fixture', ring }
const street = { x: moved.x, z: moved.z + 24 }
const expected = draw(moved, street, style)
assert(expected.plan.shops)
assert(!expected.plan.roof)
const fixture = {
  ...moved,
  ring: [
    [-6, -5],
    [-6, 5],
    [6, 5],
    [6, -5],
  ],
  height: 3.7,
}
for (const family of Object.keys(recipes.roofs)) {
  const site = { families: [family], trade: 0 }
  const near = draw(fixture, street, site)
  const far = draw(fixture, street, site, false)
  const wall = far.shell.ranges.find((r) => r.base === 0)
  assert(wall)
  const { first, n } = wall
  const { c } = far.shell
  assert(c[first * 3] < c[first * 3 + 3]) // base darkens without a new mesh
  assert.equal(near.plan.finish.family, family)
  // Physical sill aligns with the second ground-floor shader aperture.
  const base = family === 'sash' || family === 'court' ? 0.093 : 0.231
  const middle = fixture.x + (1.5 / n - 0.5) * 12
  const y = 27.8 + fixture.height * base - 0.024
  const p = near.shell.p
  const edge = []
  for (let i = 0; i < p.length; i += 3)
    if (
      Math.abs(p[i + 1] - y) < 1e-6 &&
      Math.abs(p[i + 2] - fixture.z - 5 - 0.154) < 1e-6 &&
      Math.abs(p[i] - middle) < 6 / n
    )
      edge.push(p[i])
  assert(edge.length >= 2)
  assert(Math.abs(Math.max(...edge) + Math.min(...edge) - 2 * middle) < 1e-6)
}

for (const reverse of [false, true])
  for (let i = 0; i < ring.length; i++) {
    const shuffled = [...ring.slice(i), ...ring.slice(0, i)]
    if (reverse) shuffled.reverse()
    shuffled.push(shuffled[0])
    const revised = draw({ ...moved, ring: shuffled }, street, style)
    assert.deepEqual(expected.plan, revised.plan)
    assert.deepEqual(expected.shell.p, revised.shell.p)
  }
for (let i = 0; i < 32; i++) {
  const c = Math.cos(i),
    s = Math.sin(i)
  const local = [
    [-5, -6],
    [5, -6],
    [5, 6],
    [-5, 6],
  ]
  const rotate = ([x, z]) => [x * c - z * s, x * s + z * c]
  const lot = { x: 151, z: 280, id: 'rotated', ring: local.map(rotate) }
  const app = draw(lot, { x: lot.x - s * 25, z: lot.z + c * 25 }, style)
  assert(Math.abs(app.plan.face.s - s) < 1e-6)
  assert(Math.abs(app.plan.face.c - c) < 1e-6)
  for (const batch of [app.shell, app.glass, app.labels])
    for (let k = 0; k < batch.p.length; k += 3) {
      const x = batch.p[k] - lot.x,
        z = batch.p[k + 2] - lot.z
      if (batch.p[k + 1] < 27.8 + 2.21) {
        assert(Math.abs(x * c + z * s) < 5.3)
        assert(Math.abs(-x * s + z * c) < 6.3)
      }
    }
}
assert.throws(() =>
  planBlockFace({
    lot: {
      ...moved,
      ring: [
        [1, 1],
        [1, 2],
        [1, 3],
      ],
    },
    street,
  }),
)
const line = align(road.points, refined)
const route = routeContext(book, line.at(-1)[3])
const classify = roadDistricts(book.markers)
const counts = {}
let lowCost = 0,
  hip = 0,
  gable = 0,
  tagged = 0,
  peak = 0
for (const l of lots.lots) {
  const i = line.findIndex((v) => v[3] >= l.s)
  const a = line[i - 1],
    b = line[i],
    t = (l.s - a[3]) / (b[3] - a[3])
  const street = { x: a[0] + t * (b[0] - a[0]), z: a[1] + t * (b[1] - a[1]) }
  const style = classify(l.s, route.road(l.s)[3], 0.5)
  const full = draw(l, street, style),
    cheap = draw(l, street, style, false)
  const c = (counts[l.town] ??= { buildings: 0, shops: 0, max: 0, low: 0 })
  assert.equal(full.plan.top, cheap.plan.top)
  assert.deepEqual(full.plan.roof, cheap.plan.roof)
  if (cheap.plan.roof) {
    if (cheap.plan.roof.inset) hip++
    else gable++
  }
  lowCost += cheap.triangles
  assert(cheap.triangles <= 5 * full.plan.ring.length + 4, l.id)

  assert(full.triangles >= cheap.triangles)
  c.buildings++
  c.low = Math.max(c.low, cheap.triangles)
  c.max = Math.max(c.max, full.triangles)
  peak = Math.max(peak, c.max)
  if (full.plan.shops) c.shops++
  for (const unit of full.plan.shops?.units ?? []) if (unit.category) tagged++
  if (l.id === 'ms-2e47101fae8079') {
    assert.equal(full.plan.motif, 'deco')
    assert(full.plan.face.s < -0.95)
    assert.deepEqual(
      full.plan.shops.units.slice(0, 2).map((t) => t.category),
      ['music', 'cafe'],
    )
  }
  if (l.id === 'ms-39a3098dca0746') {
    assert.equal(full.plan.motif, 'cornice')
    assert(full.plan.face.c > 0.95)
    assert(full.plan.shops.units.some((t) => t.category === 'clothes'))
  }
}
const mean = lowCost / lots.lots.length
assert(mean < 42)
assert(peak < 3500)
assert(hip > 0 && gable > 0)
console.table(counts)
console.log({ tagged, peak, hip, gable, mean })
