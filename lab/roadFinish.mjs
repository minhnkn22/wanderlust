import assert from 'node:assert/strict'
import { BufferAttribute, BufferGeometry } from 'three'
import { Batch } from '../src/geometry.js'
import { districts } from '../src/roadSurvey.js'
import { routeContext } from '../src/roadContext.js'
import { ridge } from '../src/highland.js'
import { chainage } from '../src/highway.js'
import { repairAt, bendBoard, wornStrip, finishAt } from '../src/roadFinish.js'
import { chevron, stud, delineator } from '../src/roadEdges.js'
import profile from '../src/data/coastal.json' with { type: 'json' }
import pack from '../src/data/highland.json' with { type: 'json' }
import book from '../src/data/roadbook.json' with { type: 'json' }
import region from '../src/builder/passage.json' with { type: 'json' }
import mix from '../src/builder/roadFinish.json' with { type: 'json' }
const district = districts(region.chapters, profile.length)
const roadbook = routeContext(book, profile.length, pack.bridges)
const clear = (s) => !ridge.bridge(s)
const make = (s, allow = clear) => {
  const geo = new BufferGeometry()
  geo.setAttribute(
    'position',
    new BufferAttribute(new Float32Array(288 * 3), 3),
  )
  chainage(geo, s, ridge, roadbook, district, allow)
  return geo.attributes
}
let previous,
  tiles = 0,
  bridges = 0,
  freeways = 0,
  patches = 0,
  lids = 0
for (let s = 0; s < profile.length; s += 288) {
  const { paveMetric: m, paveFinish: f, paveRepair: p } = make(s)
  for (const a of [m, f, p]) assert.ok(a.array.every(Number.isFinite))
  if (previous) {
    const [endFin, endWidth, endS] = previous
    assert.deepEqual(endFin, f.array.slice(0, 4))
    assert.equal(endWidth, m.getZ(0))
    assert.equal(endS % 2304, m.getY(0))
  }
  previous = [f.array.slice(286 * 4, 287 * 4), m.getZ(286), m.getY(286)]
  for (let j = 0; j < 288; j += 6) {
    const at = s + j
    assert.equal(m.getX(j), -m.getZ(j))
    assert.equal(m.getX(j + 2), m.getZ(j + 1))
    assert.equal(m.getZ(j), Math.fround(ridge.width(at)))
    assert.equal(m.getY(j + 1) - m.getY(j), 6)
    assert.equal(f.getX(j), +(roadbook.road(at)[1] === 'motorway'))
    assert.equal(f.getW(j), +!!ridge.bridge(at))
    bridges += f.getW(j)
    freeways += f.getX(j)
    if (j % 72 === 0) {
      const descriptor = p.array.slice(j * 4, j * 4 + 4)
      assert.deepEqual(descriptor, p.array.slice((j + 71) * 4, (j + 72) * 4))
      if (descriptor[3]) {
        assert.ok(clear(at + descriptor[1]))
        assert.ok(Math.abs(descriptor[0]) + descriptor[2] < m.getZ(j))
        if (descriptor[3] < 0) lids++
        else patches++
      }
    }
  }
  tiles++
}
assert.ok(bridges && freeways && patches && lids)
const sample = make(2016, () => false)
assert.ok(sample.paveRepair.array.every((x) => !x))
assert.deepEqual(sample.paveMetric.array, make(2016).paveMetric.array)
assert.deepEqual(repairAt(mix, 4, 'urban', false, 6.38, false), [0, 0, 0, 0])
assert.equal(wornStrip(440, 'wood', false, true).reflector, 12)
for (const side of [-1, 1]) {
  const along = (s) => ({ angle: s < 0 ? side * 2.8 : -side * 2.8 })
  assert.equal(bendBoard(0, along, true), side)
  assert.equal(bendBoard(0, along, false), 0)
  const m = new Batch(),
    row = (x, y) => [x, y, 0]
  chevron(m, row, 0, side)
  delineator(m, row, 0, side, true)
  assert.ok(
    m.p.every((n, i) => Number.isFinite(n) && (i % 3 || n * side > 6.38)),
  )
  stud(m, row, 0, 0, true)
  assert.equal(m.p.length, m.c.length)
}
for (const s of [15353, 111000, 200705, 477681, 503725, 563054, 720000])
  console.log(s, district(s)[1], roadbook.road(s)[1], ridge.width(s))
console.log({ tiles, bridges, freeways, patches, lids })

// A moved district boundary and its own finish settings need no geometry code.
const altered = structuredClone(mix)
altered.districts.garden = { wear: 0.3, grit: 0.42, utility: 0.1 }
for (const at of [360, 900]) {
  const moved = districts(
    [
      [0, 'First', 'shore'],
      [at, 'Second', 'garden'],
    ],
    1152,
  )
  const grain = (s) => finishAt(altered, s, moved(s)[2], false, false, 0)[2]
  assert.equal(grain(at - 6), mix.districts.shore.grit)
  assert.equal(grain(at), 0.42)
}
assert.throws(() => finishAt(mix, 1, 'garden', false, false, 0))

// At route-scale coordinates the black and yellow triangles must share
// exactly the same edge and each side must cover the entire rectangle once.
for (const side of [-1, 1]) {
  const m = new Batch()
  chevron(m, (x, y) => [x + 390000, y, -450000], 0, side)
  const face = Float32Array.from(m.p.slice(-24 * 9))
  const area = [0, 0]
  for (let i = 0; i < face.length; i += 9) {
    const [a, b, z, c, d, Z, e, f, w] = face.subarray(i, i + 9)
    assert(z === Z && z === w)
    const cross = (c - a) * (f - b) - (d - b) * (e - a)
    const sign = Math.sign(z + 450000)
    assert.equal(Math.sign(cross), sign)
    area[Number(sign > 0)] += Math.abs(cross) * 0.5
  }
  for (const x of area) assert(Math.abs(x - 0.7 * 0.92) < 0.025)
}
