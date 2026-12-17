import assert from 'node:assert/strict'
import { readFileSync } from 'node:fs'
import pack from '../src/builder/shopfronts.json' with { type: 'json' }
import { corridors, storefront } from '../src/builder/shopfront.js'
import { blocks, paintIntervals } from '../src/builder/block.js'
import { curbPlans } from '../src/builder/verge.js'
import { curb } from '../src/curb.js'
import { gallery, footpath } from '../src/homeFront.js'
import { shopfront, Lettering } from '../src/shopfront.js'
import { elevation } from '../src/facades.js'
import { Batch } from '../src/geometry.js'
import { WallBatch } from '../src/wallBatch.js'

assert.equal(pack.version, 1)
for (const id of Object.keys(pack.corridors)) {
  const { labels } = JSON.parse(
    readFileSync(new URL('../src/data/' + id + '.json', import.meta.url)),
  )
  const names = new Set(labels.map(([s]) => s))
  const rules = corridors(id)
  for (const [name, kind] of rules) {
    assert.ok(names.has(name), name)
    assert.ok(['retail', 'studio', 'residential'].includes(kind))
  }
  assert.equal(rules.size, Object.values(pack.corridors[id]).flat().length)
}
assert.equal(new Set(pack.tenants.map((x) => x[1])).size, pack.tenants.length)
for (const [kind, label, tag, bg, ink, font] of pack.tenants) {
  assert.ok(['studio', 'retail'].includes(kind))
  assert.ok(['heavy', 'script', 'serif'].includes(font))
  assert.ok(label && tag)
  for (const color of [bg, ink]) assert.match(color, /^#[a-f0-9]{6}$/)
}
const moved = {
  ...pack,
  corridors: { future: { retail: ['Main'], studio: ['West'] } },
}
const sizes = []
const faceA = { x: 0, z: 0, c: 1, s: 0, side: 1, setback: 4, w: 30 }
const front = storefront(faceA, 'retail', 134, 8).units
const across = storefront({ ...faceA, side: -1 }, 'retail', 134, 8).units
assert.ok(!front.some((a) => across.some((b) => b.name === a.name)))
for (const [id, name, angle] of [
  ['sm', 'Pico Boulevard', 0],
  ['sm', 'Berkeley Street', 0.36],
  ['sf', 'Union Street', 1],
  ['creek', 'Cross Creek Road', -2],
  ['future', 'West', 2.04],
]) {
  const rule = corridors(id, id === 'future' ? moved : pack).get(name)
  const face = {
    x: 11,
    z: -33,
    c: Math.cos(angle),
    s: Math.sin(angle),
    side: 1,
    w: 30,
    setback: 6,
    i: 2,
  }
  const plan = storefront(face, rule, 1077, 12)
  assert.ok(plan.units.length >= 2)
  assert.equal(storefront({ ...face, setback: 0.4 }, rule, 1077, 12), undefined)
  assert.equal(storefront({ ...face, w: 3.5 }, rule, 1077, 12), undefined)
  assert.equal(storefront(face, 'residential', 1077, 12), undefined)
  assert.deepEqual(storefront({ ...face, x: 101, z: 0 }, rule, 1077, 12), plan)
  const reversed = {
    ...moved,
    corridors: { future: { studio: ['West'], retail: ['Main'] } },
  }
  assert.deepEqual(storefront(face, rule, 1077, 12, reversed), plan)
  for (const side of [-1, 1]) {
    const m = new WallBatch(),
      g = new Batch(),
      letters = new Lettering()
    shopfront(m, g, letters, { ...face, side }, plan, 12, elevation(11, -33))
    assert.ok(letters.p.length > 0 && g.p.length > 0)
    assert.equal(letters.p.length / 3, letters.uv.length / 2)
    assert.ok(letters.uv.every((n) => n >= 0 && n <= 1))
    for (const batch of [m, g, letters]) {
      assert.ok(batch.p.every(Number.isFinite))
      for (let j = 0; j < batch.p.length; j += 3) {
        const x = batch.p[j] - face.x,
          z = batch.p[j + 2] - face.z
        const overhang = (face.s * x - face.c * z) * side
        assert.ok(overhang < 1.26)
        if (batch.p[j + 1] < 2.21) assert.ok(overhang < 0.28)
      }
    }
    const tris = (m.p.length + g.p.length + letters.p.length) / 9
    assert.ok(tris < 1500)
    sizes.push(tris)
  }
}
const roads = [
  [9, [0, 0, 100, 0], 0, 0, 'minor'],
  [12, [50, -51, 50, 62], 0, 0, 'tertiary'],
]
function test(roads) {
  const r = []
  const m = new Batch()
  for (const a of paintIntervals(blocks(roads, { inlandFrom: -50 }))) {
    const rows = curbPlans(a, (p) => !(p.x > 72 && p.z > 0))
    for (const row of rows) {
      assert.ok(a.runs.some(([l, h]) => row.u >= l && row.end <= h))
      if (row.pole) assert.ok(Math.abs(row.pole.offset) >= a.width * 0.5 + 2.6)
      r.push([a.seed, row.side, row.u, row.end, !!row.pole])
      curb(m, row)
    }
  }
  assert.ok(m.p.every(Number.isFinite) && m.p.length > 0)
  assert.ok(r.some((row) => row.at(-1)))
  return r.sort()
}
assert.deepEqual(test(roads), test([...roads].reverse()))
const m = new Batch(),
  point = (u, y, t) => [u, y, t]
gallery(m, point, -3, 3, 3.1, 0xffefd0, 0x987766)
assert.ok(m.p.every((v, i) => i % 3 !== 1 || v > 2.8))
const path = new Batch()
footpath(path, point, 0, 4.8)
assert.equal(path.p.length / 9, 8)
console.log(
  'District storefronts, reordered street fixture, winding and curb clearance passed. Triangles per 30m face',
  Math.min(...sizes),
  Math.max(...sizes),
)
