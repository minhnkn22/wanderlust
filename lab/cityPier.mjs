import assert from 'node:assert/strict'
import { oceanPark } from '../src/builder/oceanPark.js'
import geography from '../src/data/sm.json' with { type: 'json' }
import { pierVisit, wheelPose } from '../src/pierVisit.js'
import { ticket } from '../src/cafe.js'
import { openNow, rememberOrder, usual } from '../src/localLife.js'

function run(spec, map) {
  const site = pierVisit(spec, map)
  const walk = (id) => site.walks.find((q) => q.id === id)
  const free = (x, z) => !site.blocked(x, z, 0.27)
  for (const stop of site.walks) {
    assert.ok(site.near(stop.x, stop.z) && free(stop.x, stop.z), stop.name)
  }
  for (const key of ['custard', 'cakes']) {
    const shop = site.vendor(walk(key))
    assert.equal(shop.id, key)
    assert.equal(openNow(shop, 20.75), true)
    assert.equal(openNow(shop, 22.5), false)
    assert.ok(!free(shop.desk.x, shop.desk.z))
    assert.ok(!site.vendor({ x: shop.desk.x, z: shop.desk.z + 1 }))
  }
  const counter = site.vendor(walk('custard'))
  const rows = [counter.menu.find((r) => r.id === 'trail')]
  const pack = { cash: 1000, water: 0 }
  const order = ticket(rows, 0, pack)
  assert.ok(order.commit() && !order.commit())
  rememberOrder(pack, counter, rows, 0)
  assert.equal(pack.cash, 125)
  assert.equal(usual(structuredClone(pack), counter).rows[0].id, 'trail')
  const q = walk('wheel'),
    ride = site.park.rideAt(q)
  assert.equal(site.park.rideAt(walk('trail')), null)
  assert.equal(ride.duration, 48)
  for (const age of [0, 6, 12, 18, 24, 48]) {
    const pos = wheelPose(site.w, age)
    const { eye, target } = site.park.camera(ride.id, age, 0.7, 0.1)
    assert.deepEqual(eye, [pos.x, pos.y - 0.45, pos.z])
    assert.ok(
      Math.abs(Math.hypot(...target.map((v, i) => v - eye[i])) - 1) < 1e-6,
    )
    assert.ok(
      Math.abs(
        Math.hypot(pos.x - site.w.x, pos.z - site.w.z, pos.y - site.w.hub) -
          site.w.radius,
      ) < 1e-6,
    )
  }
  assert.ok(site.seatAt(walk('sunset')))
  assert.equal(site.castAt(walk('fishing')), Math.PI / 2)
  assert.equal(site.castAt(q), null)
  const path = site.route(walk('cakes'), q, free)
  assert.equal(path.at(-1), q)
  assert.ok(path.length > 1)
}
run(oceanPark, geography)
// The same vendors and wheel in a translated district with a reordered catalogue.
const moved = structuredClone(oceanPark),
  map = structuredClone(geography)
const move = (q, i = 0) => {
  q[i] += 815
  q[i + 1] -= 70
}
for (const loop of map.pier)
  for (let i = 0; i < loop.length; i += 2) move(loop, i)
move(map.wheel)
move(moved.wheel.gate)
move(moved.trail)
move(moved.fishing)
moved.fishing[2] -= 70
moved.frontageLimit += 815
for (const q of [...moved.shops.reverse(), ...moved.seats, ...moved.lanes])
  move(q)
for (const q of moved.walks.reverse()) move(q, 2)
run(moved, map)
moved.walks.push(moved.walks[0])
assert.throws(() => pierVisit(moved, map), /Invalid pier/)
console.log(
  'Mapped and shifted piers passed. Walks, service, order history, wheel pose, fishing and sunset seats.',
)

// Fixed views should stay on the public side of the counters as content changes.
const { default: views } = await import('./benchmarks/views.json', {
  with: { type: 'json' },
})
const pier = pierVisit(oceanPark, geography)
for (const [x, z] of oceanPark.pavilions) pier.block(x, z, 5.6, 4.65)
for (const id of ['smWheel', 'smPark', 'smCustard', 'smDeck']) {
  const [, [x, z, yaw], [u, , v]] = views[id]
  const px = x + u * Math.cos(yaw) + v * Math.sin(yaw)
  const pz = z - u * Math.sin(yaw) + v * Math.cos(yaw)
  assert.ok(!pier.blocked(px, pz, 0.32), id + ' camera obstructed')
}

import { cityPiers } from '../src/builder/cityPiers.js'
import { carouselPose } from '../src/pierVisit.js'
import sfMap from '../src/data/sf.json' with { type: 'json' }
const northern = cityPiers.find((q) => q.district === 'sf')
for (const dx of [0, 1357]) {
  const spec = structuredClone(northern)
  if (dx) {
    spec.shops.reverse()
    spec.walks.reverse()
    const shore = spec.extra
    shore.shops.reverse()
    shore.walks.reverse()
    for (const rect of [shore.bounds, ...shore.clear, ...shore.scenic]) {
      rect[0] += dx
      rect[2] += dx
    }
    for (const point of [
      shore.sign,
      shore.fountain,
      shore.parking,
      shore.turn.center,
      shore.turn.gate,
      ...shore.path,
      ...shore.seats,
      ...shore.shops,
      ...shore.buildings,
      ...shore.fleet.wind,
      ...shore.fleet.offshore,
      shore.fleet.quay,
      shore.fleet.meadow,
    ])
      point[0] += dx
    for (const q of shore.walks) q[2] += dx
    for (const q of shore.strolls) {
      q[0] += dx
      q[1] += dx
    }
    shore.fleet.min += dx
    shore.fleet.max += dx
    spec.bounds[0] += dx
    spec.bounds[2] += dx
    for (const q of [
      spec.carousel.center,
      spec.carousel.gate,
      spec.colony.lookout,
      spec.colony.center,
      ...spec.seats,
      ...spec.lanes,
      ...spec.shops,
    ])
      q[0] += dx
    for (const q of spec.walks) q[2] += dx
  }
  const site = pierVisit(spec, sfMap)
  const at = (id) => site.walks.find((w) => w.id === id)
  for (const p of site.walks)
    assert.ok(site.near(p.x, p.z) && !site.blocked(p.x, p.z, 0.32), p.name)
  for (const id of ['bread', 'donuts']) {
    const q = site.vendor(at(id))
    assert.equal(q.side, -1)
    assert.equal(site.vendor({ ...q.desk, z: q.desk.z - 1 }), undefined)
    assert.ok(site.blocked(q.desk.x, q.desk.z - 0.5, 0.21))
  }
  const shore = spec.extra
  const free = (x, z) => !site.blocked(x, z, 0.27)
  for (const [stop, id] of [
    ['market', shore.marketId],
    ['sundae', shore.parlorId],
  ]) {
    const shop = site.vendor(at(stop))
    assert.equal(shop.id, id)
    assert.equal(shop.side, -1)
    assert.ok(!free(shop.desk.x, shop.desk.z - 1))
    assert.ok(openNow(shop, 12))
  }
  for (const [from, to] of [
    ['arrival', 'garden'],
    ['garden', 'arrival'],
  ]) {
    const path = site.route(at(from), at(to), free)
    assert.equal(path.at(-1), at(to))
    assert.ok(path.length > 19)
    for (const q of path) assert.ok(free(q.x, q.z), JSON.stringify(q))
  }
  assert.ok(site.seatAt(at('garden')))
  assert.ok(!free(...shore.fountain) && !free(...shore.turn.center))
  const cable = site.park.rideAt(at('hyde'))
  assert.equal(cable.id, shore.turn.id)
  function gaze(t) {
    const { eye, target } = site.park.camera(
      cable.id,
      t,
      cable.yaw,
      cable.pitch,
    )
    return [target[0] - eye[0], target[2] - eye[2]]
  }
  const [x, z] = gaze(0)
  assert.ok(Math.abs(gaze(cable.duration / 2)[0]) < 1e-7)
  const end = gaze(cable.duration)
  assert.ok(Math.hypot(end[0] + x, end[1] + z) < 1e-7)
  site.park.finish(cable.id, cable.duration)
  assert.deepEqual(gaze(0), end)
  site.park.finish(cable.id, 1)
  assert.deepEqual(gaze(0), end)
  site.park.finish(cable.id, cable.duration)
  assert.deepEqual(gaze(0), [x, z])
  const a = site.park.rideAt(at('carousel'))
  for (const t of [0, 4.75, 10, 19, 38]) {
    const view = site.park.camera(a.id, t, a.yaw, a.pitch)
    const q = carouselPose(site.w, t)
    assert.deepEqual(view.eye, [q.x, q.y, q.z])
    assert.ok(
      Math.abs(Math.hypot(q.x - site.w.x, q.z - site.w.z) - 5.33) < 1e-6,
    )
  }
  const watch = site.park.rideAt(at('lions'))
  const view = site.park.camera(watch.id, 7, watch.yaw, watch.pitch)
  assert.ok(view.speed === 0 && view.target[2] > view.eye[2])
  assert.equal(site.park.rideAt(at('bench')), null)
  assert.ok(site.seatAt(at('bench')))
}
console.log('San Francisco and translated promenade passed')

for (const corrupt of [
  (q) => (q.turn.duration = 0),
  (q) => (q.path = []),
  (q) => (q.scenic[0][4] = -1),
  (q) => (q.marketId = 'missing'),
  (q) => q.walks.push(q.walks[0]),
]) {
  const spec = structuredClone(northern)
  corrupt(spec.extra)
  assert.throws(() => pierVisit(spec, sfMap), /Invalid/)
}
