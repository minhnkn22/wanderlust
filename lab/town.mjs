import assert from 'node:assert/strict'
import { readFileSync } from 'node:fs'
import { bill, ticket, validMenu } from '../src/cafe.js'
import { junction } from '../src/junction.js'
import { townPath, stepTown, startTown } from '../src/townDrive.js'
const data = (path) => JSON.parse(readFileSync('src/' + path + '.json'))
for (const id of ['creek', 'sm', 'sf']) {
  const district = data('builder/districts/' + id)
  const [x, z] = district.spawn
  const path = townPath(
    data('data/' + id),
    { x, z, angle: 0 },
    { x, z: -55 },
    district.junction,
  )
  assert.ok(path.length > 10)
  for (const dt of [1 / 24, 1 / 60]) {
    const p = { x, z, angle: 0, speed: 0 }
    const state = startTown(path, p)
    const signal = { phase: 'red', z: -19, left: -14, right: 14 }
    const world = { limit: 10, clear: () => true, busy: () => false, signal }
    const run = (seconds) => {
      let result
      for (let t = 0; t < seconds; t += dt)
        result = stepTown(state, p, dt, world)
      return result
    }
    assert.equal(run(8), 'signal')
    assert.ok(p.z > signal.z + 3.6 && p.speed < 0.1)
    signal.phase = 'green'
    assert.equal(run(18), 'arrived')
    assert.equal(state.reroutes, 0)
    const stuck = startTown(path, p)
    const blocked = { ...world, clear: (q) => q.z < -7 }
    for (let i = 0; i < 30 / dt; i++) stepTown(stuck, p, dt, blocked)
    assert.ok(stuck.reroutes > 0 && p.z < -7)
  }
}
for (const angle of [-2.3, 0, 0.3, 2.6]) {
  const l = junction({ junction: { x: 2, z: 130 } }, { x: -385, z: 75, angle })
  const q = { x: 7, z: 120, angle: 1.33 }
  for (const k in q) assert.ok(Math.abs(l.local(l.global(q))[k] - q[k]) < 1e-9)
}
const menu = data('builder/regions/california').cafeMenu
assert.ok(validMenu(menu))
for (const bad of [[null], [menu[0], menu[0]], [{ ...menu[0], price: -1 }]])
  assert.ok(!validMenu(bad))
const rows = menu.filter((r) => ['latte', 'club'].includes(r.id))
assert.deepEqual(bill(rows, 15), { subtotal: 1620, tip: 243, total: 1863 })
assert.throws(() => bill(menu, 15))
assert.throws(() => bill(rows, 42))
const pack = { cash: 1800, coffee: 1, meal: 0 }
assert.equal(ticket(rows, 15, pack), null)
pack.cash = 5000
const order = ticket(rows, 15, pack)
assert.ok(order.commit())
assert.ok(!order.commit())
assert.equal(pack.cash, 3137)
assert.equal(pack.servings.coffee[0], null)
assert.equal(pack.servings.coffee[1].id, 'latte')
assert.equal(pack.servings.meal[0].id, 'club')
console.log(
  'District driving, red lights, recovery, coordinate transforms and checkout passed',
)

import { driveLine, routing, exitPoint } from '../src/townDrive.js'
import { network, distanceTo } from '../src/streets.js'
import { excursions, remember } from '../src/stops.js'
for (const id of ['creek', 'sm', 'sf']) {
  const streets = data('data/' + id),
    { junction: j } = data('builder/districts/' + id)
  const { home, lanes } = routing(streets, j)
  let checked = 0
  for (const [node] of home.via) {
    let q = node,
      n = 0
    while (home.via.has(q)) {
      q = home.via.get(q).to
      assert.ok(++n <= home.via.size, 'cycle in exit policy')
    }
    assert.ok(distanceTo(q, exitPoint(streets, j)) < 8, id + ' wrong exit')
    checked++
  }
  assert.ok(checked > 30)
  console.log(
    id,
    checked,
    'nodes with routes to the highway;',
    lanes.length,
    'directed links',
  )
}
for (const offset of [0, 70]) {
  const roads = [
    [9, [0, -80, 0, 0], 1],
    [9, [0, 0, 0, 70], 1, 1],
    [9, [0, 70, 0, 90], 1],
    [7, [-10, 25, 10, 25]],
    [7, [12, 8, 12, 12]],
    [10, [12, 12, 0, 70], 0, 0, null],
  ]
  const map = {
    entry: [offset, 90],
    roads: roads
      .reverse()
      .map(([w, line, ...flags]) => [
        w,
        line.map((v, i) => v + (i % 2 ? 0 : offset)),
        ...flags,
      ]),
  }
  const route = driveLine(map, { x: offset + 12, z: 10, angle: Math.PI }, null)
  assert.equal(route.at(-1).z, 90)
  assert.ok(route.every((q) => q.x === offset))
  const { nodes } = network(map, true)
  assert.ok(!nodes.some((n) => n.x === offset && n.z === 25))
  assert.equal(nodes.find((n) => n.z === 90).edges.length, 0)
}
const seen = new Set()
for (const [i, v] of excursions.entries()) {
  assert.ok(!seen.has(v.id) && v.offset < 150 && v.gps.every(Number.isFinite))
  assert.ok(v.s > (excursions[i - 1]?.s ?? 0) + 100)
  if (v.surface)
    assert.equal(v.surface.elev.length, (2 * v.surface.radius + 1) ** 2)
  seen.add(v.id)
}
const log = {}
for (const e of ['talk', 'photo', 'photo', 'rest'])
  remember(log, excursions[0].id, e, { hour: 13 })
assert.deepEqual(log.journal[excursions[0].id], {
  seen: 13,
  talked: true,
  rested: true,
  photos: 2,
})

const { maneuver, crawl } = await import('../src/maneuver.js')
for (const sign of [-1, 1]) {
  const p = { x: 0, z: 0, angle: 0, speed: 0 }
  const target = { x: sign * 5, z: -13, angle: 0 }
  const clear = (q) => Math.hypot(q.x, q.z + 5) > 1.55 && Math.abs(q.x) < 9
  const search = maneuver(p, target, clear)
  let result
  do result = search.next()
  while (!result.done)
  assert.ok(result.value?.length)
  for (let i = 0; i < 600; i++) {
    const old = { ...p }
    if (crawl(result.value, p, 1 / 30, clear) === 'joined') break
    assert.ok(clear(p) && Math.hypot(p.x - old.x, p.z - old.z) < 0.09)
  }
  assert.ok(Math.hypot(p.x - target.x, p.z - target.z) < 0.001)
}
