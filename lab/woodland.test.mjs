import assert from 'node:assert/strict'
import { readFileSync } from 'node:fs'
import { inflateSync } from 'node:zlib'
import { align } from '../src/alignment.js'
import { roadGrid } from '../src/roadSurvey.js'
import { canopyClimate } from '../src/cropRows.js'
import { habitatIndex, habitatPlant } from '../src/habitat.js'
import { standShape } from '../src/habitatShape.js'
import { woodland, growStand } from '../src/woodland.js'
import pack from '../src/builder/pacificHabitat.json' with { type: 'json' }
const data = (n) =>
  JSON.parse(
    readFileSync(new URL('../src/data/' + n + '.json', import.meta.url)),
  )
const binary = (n) =>
  new Uint8Array(
    inflateSync(
      readFileSync(new URL('../src/assets/' + n + '.bin', import.meta.url)),
    ),
  )
const points = align(data('road').points, data('refined'))
const meta = data('coastal')
const { cover, ground } = roadGrid(
  meta,
  new Int16Array(binary('coastal').buffer),
  binary('cover'),
)
const climate = canopyClimate(meta, binary('leafClimate'))
const moved = habitatIndex({
  ...pack,
  zones: pack.zones
    .toReversed()
    .map(([id, from, to, ...rest]) => [id, from + 2000, to + 2000, ...rest]),
})
for (const [id, start, end] of pack.zones) {
  assert.equal(woodland(start).id, id)
  assert.equal(woodland(end - 0.01).id, id)
  assert.notEqual(woodland(end)?.id, id)
  assert.equal(moved(start + 2000).id, id)
  for (const code of [4, 5, 6, 7, 8, 9])
    assert(!habitatPlant(woodland(start), 10, 20, 38, code, 7, 10))
  assert(!habitatPlant(woodland(start), 8, 11, 12.9, 1, 7, 10))
}
for (const s of [0, 15400, 17698, 503735, 504900, 708000])
  assert.equal(woodland(s), undefined)
assert.throws(() =>
  habitatIndex({ ...pack, zones: [pack.zones[0], pack.zones[0]] }),
)
assert.throws(() =>
  habitatIndex({
    ...pack,
    zones: [
      ['a', 11, 27, 'oak', 1, 0.4],
      ['b', 15, 75, 'pine', 1, 0.5],
    ],
  }),
)
assert.throws(() =>
  habitatIndex({ ...pack, zones: [['x', 0, 100, 'none', 1, 0.1]] }),
)
assert.throws(() => habitatIndex({ ...pack, wind: [0, 0] }))
assert.throws(() =>
  habitatIndex({ ...pack, zones: [['a', 0, 100, 'pine', 1, null]] }),
)
const marsh = woodland(655200)
const reeds = Array.from({ length: 100 }, (_, i) =>
  habitatPlant(marsh, i * 10, 40, 40, 10, 7),
).filter(Boolean)
assert(reeds.length > 20 && reeds.every((p) => p.form === 'rush'))
function station(s) {
  const i = points.findIndex((p) => p[3] > s)
  const [x, z, , k] = points[i - 1],
    [u, v, , l] = points[i]
  const t = (s - k) / (l - k)
  return [x + (u - x) * t, z + (v - z) * t]
}
// Compare identical 320 m square north-up plots. The road centreline here
// is a tangent for sampling. The game uses its own full road and pad masks.
function plot(s, read = climate) {
  const [x, z] = station(s),
    [u, v] = station(s + 10)
  const box = { positions: [], normals: [], uv: [], color: [], indices: [] }
  const forms = { oak: 0, cypress: 0, pine: 0, sage: 0, grass: 0, rush: 0 }
  const trees = {
    at() {
      forms.pine++
    },
  }
  const canopy = {
    stand(a, b, c, p) {
      assert(b >= 0.25)
      assert(![4, 5, 6, 7, 8, 9].includes(cover(a, c)))
      forms[p.form]++
      standShape(box, a, b, c, p)
    },
  }
  let probes = 0
  for (let i = -160; i < 160; i += 10)
    for (let j = -160; j < 160; j += 10) {
      const a = Math.round(x / 10) * 10 + i,
        b = Math.round(z / 10) * 10 + j
      const d =
        Math.abs((a - x) * (v - z) - (b - z) * (u - x)) /
        Math.hypot(u - x, v - z)
      const h = ground(a, b)
      if (!(h > 0.3)) continue
      const terrain = (i, j) => {
        probes++
        return ground(i, j)
      }
      growStand(
        canopy,
        trees,
        woodland(s),
        a,
        h,
        b,
        d,
        cover(a, b),
        10,
        terrain,
        cover,
        read,
      )
    }
  const n = box.positions.length / 3
  assert.equal(box.normals.length, n * 3)
  assert.equal(box.color.length, n * 3)
  assert.equal(box.uv.length, n * 2)
  assert(box.uv.every((a) => a >= 0 && a <= 1))
  assert(box.indices.every((a) => a >= 0 && a < n))
  assert(Object.values(box).every((cols) => cols.every(Number.isFinite)))
  assert(probes < 1720)
  const tris = box.indices.length / 3 + forms.pine * 6
  assert(tris > 100 && tris < 9000)
  return { s, ...forms, probes, tris }
}
const plots = [
  180000, 185750, 200705, 204000, 350800, 515400, 521000, 531500, 623800,
  655200,
].map((s) => plot(s))
console.table(plots)
assert(plots[0].grass > plots[0].oak * 6)
assert(plots[2].oak > 18 && plots[2].oak > plots[4].oak)
assert(plots[6].cypress > plots[6].oak && plots[6].cypress > 80)
assert(plots[7].pine > plots[7].cypress)
assert(plot(200705, () => 0).oak < plot(200705, () => 7).oak)
assert.deepEqual(plot(521000), plots[6])
