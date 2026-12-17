import assert from 'node:assert/strict'
import { readFileSync } from 'node:fs'
import { inflateSync } from 'node:zlib'
import { ankle } from '../src/gait.js'
import {
  resolveStops,
  discovered,
  lure,
  casting,
  boardPace,
} from '../src/outings.js'
import chapter from '../src/builder/malibu.json' with { type: 'json' }
import district from '../src/builder/districts/creek.json' with { type: 'json' }
import { excursions } from '../src/stops.js'
for (const dir of [-1, 1])
  for (const run of [0, 1])
    for (let j = -180; j <= 0; j++) {
      const a = ankle(j * 0.41, dir, run, 1),
        b = ankle(j * 0.41 + 14 * Math.PI, dir, run, 1)
      assert(a.t >= 0 && a.t < 1)
      assert(Math.abs(a.z - b.z) < 1e-9 && Math.abs(a.lift - b.lift) < 1e-9)
    }
for (const file of ['head4', 'head5', 'portrait']) {
  const n = inflateSync(
    readFileSync('src/assets/' + file + '.bin'),
  ).readUInt32LE()
  assert.equal(
    inflateSync(readFileSync('src/assets/sculpt.bin')).length,
    n * 3 * 2 * 15,
  )
}
const places = [
  { district: true, id: district.id, s: district.station },
  ...[...district.lots, ...district.mall.shops].map((x) => ({
    id: district.id,
    venue: district.id + '/' + x.id,
    s: district.station,
  })),
  ...chapter.stops
    .filter((o) => o.station)
    .map((o) => ({ id: 'route', outing: o.id, s: o.station })),
]
for (const site of resolveStops(chapter, places)) {
  if (site.station) assert(discovered(site, 'route', { s: site.station }))
  if (site.activity === 'beach')
    assert(
      chapter.beaches.some(
        ([a, b]) => site.station >= a + 5 && site.station <= b - 5,
      ),
    )
  if (site.guide)
    assert(excursions.some((e) => e.id === site.id && e.s === site.station))
}
const another = {
  stops: [
    { id: 'store', venue: 'other/art' },
    { id: 'sea', station: 104 },
  ],
}
const test = resolveStops(another, [
  { id: 'route', s: 104, outing: 'sea' },
  { id: 'other', s: 50, venue: 'other/art', x: 12, z: 13 },
])
assert(discovered(test[0], 'other', { x: 14, z: 12 }))
assert(!discovered(test[0], 'other', { x: 107, z: 12 }))
assert(!discovered(test[1], 'other', { s: 104 }))
assert.throws(() => resolveStops(another, []))
assert.throws(() =>
  resolveStops({ stops: [chapter.stops[0], chapter.stops[0]] }, places),
)
const line = casting(7, () => 0.5, ['a', 'b'])
assert.equal(line.fish, 'b')
assert.deepEqual(
  [7, 9, 13, 15].map((t) => lure(t, line)),
  ['casting', 'waiting', 'bite', 'missed'],
)
assert(boardPace(0.5, false) > boardPace(3.64, true))
console.log(
  'Portrait topology, reverse steps, excursions, fishing and swell checks passed',
)
