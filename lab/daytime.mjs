import assert from 'node:assert/strict'
import { compile } from '../src/builder/compile.js'
import { bill, configure, validMenu } from '../src/cafe.js'
import { advanceMealStop, rememberOrder, usual } from '../src/localLife.js'
import { intersection } from '../src/avenueFlow.js'
import { lanePath, startTown, pose, stepTown } from '../src/townDrive.js'
import region from '../src/builder/regions/california.json' with { type: 'json' }
import spec from '../src/builder/districts/sm.json' with { type: 'json' }
import data from '../src/data/sm.json' with { type: 'json' }
import tour from '../src/builder/pacific.json' with { type: 'json' }
const plan = compile(spec, region, data, 730000)
const v = plan.venues.find((v) => v.uid === tour.firstStop.venue)
const overlap = structuredClone(spec)
const patio = overlap.lots.find((lot) => lot.court).court
patio.stations[1] = patio.stations[0] + 0.5
assert.throws(() => compile(overlap, region, data, 730000), /patio stations/)
assert(validMenu(v.menu))
assert.equal(v.menu.length, 44)
assert.equal(new Set(v.menu.map((r) => r.section)).size, 7)
const row = (id) => v.menu.find((r) => r.id === id)
const basic = tour.firstStop.order.map(row)
assert.equal(basic[0].name, 'Chagaccino')
assert.equal(basic[1].name, 'Little Gordo Sandwich')
assert.deepEqual(bill(basic, 15), { subtotal: 1750, tip: 263, total: 2013 })
const custom = [
  configure(row('burrito'), { Filling: 'Soyrizo', Avocado: 'Add avocado' }),
  configure(row('latte'), { Size: 'Large' }),
]
assert.equal(bill(custom, 0).total, 2400)
assert.equal(configure(row('latte'), { Size: 'invalid' }).price, 450)
const trip = { destination: { venue: v.uid, onward: true }, nav: {} },
  next = { finish: true }
const pack = { sips: 2, meal: 1 }
rememberOrder(pack, { uid: 'other' }, custom, 10)
assert(!advanceMealStop(trip, pack, next))
rememberOrder(pack, v, custom, 10)
const saved = JSON.parse(JSON.stringify(pack))
assert.deepEqual(usual(saved, v).rows, custom)
assert(advanceMealStop(trip, saved, next))
assert.equal(trip.destination, next)
assert.equal(trip.nav, null)
assert.deepEqual(pack, saved)
assert(!advanceMealStop(trip, saved, next))
assert(!advanceMealStop({ destination: { venue: v.uid } }, saved, next))
const outside = v.seats.filter((s) => s.patio)
assert.equal(outside.length, 12)
for (const s of outside) {
  const place = plan.chair(
    s.x + 0.62 * Math.sin(s.angle),
    s.z + 0.62 * Math.cos(s.angle),
  )
  assert.equal(place.table.uid, v.uid)
  assert.equal(place.x, s.x)
  assert.equal(place.z, s.z)
}
const shifted = structuredClone(spec)
const court = shifted.lots.find((v) => v.court)
court.court.stations = [-9.45, -4.7, 4.7, 9.45]
court.court.rows = [2.1]
const alt = compile(shifted, region, data, 730000).venues.find(
  (q) => q.uid === v.uid,
)
assert.equal(alt.seats.filter((s) => s.patio).length, 8)
assert(
  Math.abs(
    Math.hypot(alt.seats[8].x - outside[0].x, alt.seats[8].z - outside[0].z) -
      0.45,
  ) < 1e-6,
)
const invalid = structuredClone(spec)
invalid.lots.find((v) => v.court).court.rows = [2.55, 3]
assert.throws(() => compile(invalid, region, data, 730000), /courtyard seating/)
// Inside turns must progress along both travel axes without a hook.
for (const side of [1, -1]) {
  const path = lanePath(
    [
      { x: 0, z: 50, w: 9 },
      { x: 0, z: 0, w: 9 },
      { x: side * 50, z: 0, w: 14 },
    ],
    side,
  )
  for (let i = 1; i < path.length; i++) {
    assert(side * (path[i].x - path[i - 1].x) >= -1e-7)
    assert(path[i].z <= path[i - 1].z + 1e-7)
  }
}
for (const fps of [24, 60])
  for (const mph of [28, 85]) {
    const node = intersection({
      widths: [13, 9],
      bearing: 0,
      center: [0, 0],
      offset: 14,
      roads: ['main', 'cross'],
    })
    const path = lanePath([310, -100].map((z) => ({ x: 0, z, w: 13 })))
    const p = { ...pose(path, 0), speed: 0 },
      state = startTown(path, p)
    let max = 0
    const drive = () =>
      stepTown(state, p, 1 / fps, {
        limit: mph * 0.44704,
        clear: () => true,
        busy: () => false,
        intersection: node.approach,
      })
    for (let i = 0; i < fps * 33; i++) {
      drive()
      max = Math.max(p.speed, max)
      assert(!state.rescue && p.z > 11.3)
    }
    assert(Math.abs(p.z - 11.4) < 0.1 && p.speed < 0.1)
    assert(Math.abs(max / 0.44704 - Math.min(60, mph)) < 0.001)
    node.update(node.cycle - 14)
    for (let i = 0; i < fps * 15; i++) if (drive() === 'arrived') break
    assert(p.z < -99.8)
  }
console.log(
  'Daytime menu, terrace, paid checkpoint, corner and 60 mph approach checks passed',
)
