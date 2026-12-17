import { channel } from '../src/channelRoad.js'
import assert from 'node:assert/strict'
import { compileBands, coastBand, planting } from '../src/coastBands.js'
import data from '../src/builder/sunCoast.json' with { type: 'json' }
import chapter from '../src/builder/malibu.json' with { type: 'json' }
import { length, stops } from '../src/drivePath.js'
import { rand } from '../src/geometry.js'
import { vergeBanks, pouredRail } from '../src/coastDetail.js'
const shift = 7100
const other = compileBands({
  ...data,
  reaches: data.reaches
    .toReversed()
    .map(([id, a, b, k]) => [id, a + shift, b + shift, k]),
})
const sample = (p, s, side) => {
  const result = []
  planting(p, s, side, rand(316), (...q) => result.push(q))
  return result
}
let total = 0
for (const [id, a, b] of data.reaches) {
  assert.equal(coastBand(a).id, id)
  assert.ok(b < length)
  assert.notEqual(coastBand(b)?.id, id)
  for (let s = a; s < b; s += 6) {
    const p = coastBand(s)
    assert.deepEqual(sample(p, s, 1), sample(other(s + shift), s + shift, 1))
    const row = (t) => (w, y) => [w, y + 20, t]
    const batch = {
      at(x, y, z, h, tint, type) {
        assert.ok(
          x >= 7.12 &&
            x <= 18 &&
            z >= 0 &&
            z <= 6 &&
            y === 19.85 &&
            h > 0 &&
            h < 3.6 &&
            tint > 0 &&
            [4, 5].includes(type),
        )
        total++
      },
    }
    vergeBanks(p, s, row(0), row(6), batch, (side) => side === 1)
    if (p.concrete)
      pouredRail(
        {
          box(x, y, z) {
            assert.ok(x < -6.38 && y < 21 && z === 0)
          },
          quad(...q) {
            for (const [w, y, t] of q.slice(0, 4))
              assert.ok(
                w < -6.38 && w >= -7.02 && y <= 20.77 && t >= 0 && t <= 6,
              )
          },
        },
        row(0),
        row(6),
        s,
        0,
      )
  }
}
assert.equal(coastBand(16730), undefined)
assert.ok(total > 10000)
for (const r of [
  ['a', 4, 8, 'missing'],
  ['b', -2, 12, 'cut'],
  ['c', 13, 10, 'cut'],
  ['d', 8, 15, 'cut'],
  ['first', 17, 22, 'cut'],
]) {
  assert.throws(() =>
    compileBands({ ...data, reaches: [['first', 7, 9, 'strand'], r] }),
  )
}
assert.equal(
  new Set(chapter.passages.map((p) => p.id)).size,
  chapter.passages.length,
)
for (const p of chapter.passages) {
  assert.ok(p.start > 0 && p.start < length && p.hour >= 0 && p.hour < 24)
  const target = p.marker
    ? channel.places.find((q) => q.name === p.marker)?.s
    : p.endpoint === 'origin'
      ? stops[0][1]
      : chapter.stops.find((q) => q.id === p.stop)?.station
  assert.ok(Math.abs(p.start - target) > 55000)
}
console.log(
  'Coastal banks, opposite shoulder clearance, rail limits and repeatability',
  total,
)
import { supportsLot } from '../src/builder/roadFronts.js'
import { parks, reserveBed, parkDatum } from '../src/reserves.js'
for (const { station: s } of parks) {
  for (let t = s - 1400; t < s + 1400; t += 7) {
    assert.ok(reserveBed(t, -4, -1) < -parkDatum(t) - 3)
    assert.ok(reserveBed(t, -4, -1) < -parkDatum(t + 475) - 3)
    assert.equal(reserveBed(t, 12, 1), 12 - parkDatum(t))
  }
}
for (const a of [0, Math.PI / 4, 1.7]) {
  assert.ok(supportsLot(10, 21, 12, 18, a, 15, 300, () => 15.5))
  assert.ok(!supportsLot(10, 21, 12, 18, a, 15, 300, (x) => 15 + 2 * (x - 10)))
}
