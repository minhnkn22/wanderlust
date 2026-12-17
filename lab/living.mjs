import assert from 'node:assert/strict'
import { blocks, frontage, paintIntervals } from '../src/builder/block.js'
import { compile } from '../src/builder/compile.js'
import {
  onShift,
  regularAt,
  openNow,
  stroll,
  greetLocal,
  usual,
  rememberOrder,
} from '../src/localLife.js'
import region from '../src/builder/regions/california.json' with { type: 'json' }
import spec from '../src/builder/districts/sm.json' with { type: 'json' }
import data from '../src/data/sm.json' with { type: 'json' }
const compileHere = (s) => compile(s, region, data, 730000)
const plan = compileHere(spec)
const [beach, store] = plan.venues.filter((v) => v.kind === 'cafe')
assert.equal(openNow(store, 6.499), false)
assert.equal(openNow(store, 7), true)
assert.equal(openNow(store, 17), false)
assert.equal(openNow(beach, 17), true)
const kit = plan.locals[0],
  walk = onShift(kit, 8)
assert.ok(walk.run)
for (let i = 0; i < 500; i++) {
  const hour = 8 + i / 1800
  const a = stroll(walk, hour),
    b = stroll(walk, hour + 1 / 1800)
  assert.ok(Math.hypot(a.x - b.x, a.z - b.z) <= 0.283)
}
assert.equal(regularAt(plan, store.seats[3], 10), kit)
assert.equal(regularAt(plan, store.seats[3], 17), undefined)
assert.equal(regularAt(plan, beach.seats[6], 17), kit)
assert.equal(regularAt(plan, store.seats[1], 10), undefined)
const visits = {}
assert.match(greetLocal(visits, plan, kit, 8), /Kit/)
assert.match(greetLocal(structuredClone(visits), plan, kit, 10), /again/)
const pack = {}
rememberOrder(pack, store, store.menu.slice(0, 2), 15)
assert.deepEqual(
  usual(JSON.parse(JSON.stringify(pack)), store).rows,
  store.menu.slice(0, 2),
)
assert.equal(usual(pack, beach), undefined)
assert.equal(usual(pack, { ...store, menu: [] }), undefined)
const invalid = structuredClone(spec)
invalid.locals[1].schedule[0].seat = 3
assert.throws(() => compileHere(invalid), /seat conflict/)
const different = structuredClone(spec)
different.locals.reverse()
different.lots.reverse()
assert.equal(regularAt(compileHere(different), store.seats[3], 10).id, kit.id)
for (const offset of [0, 3400]) {
  const cfg = { inlandFrom: offset - 5 },
    x = offset
  const roads = [
    [9, [x, 0, x + 100, 0], 0, 0, 'minor'],
    [12, [x + 100, -22, x + 100, 0, x + 100, 30], 0, 0, 'primary'],
  ]
  const lanes = paintIntervals(blocks(roads, cfg))
  assert.ok(lanes[0].runs[0][1] < 94)
  const split = paintIntervals(
    blocks([roads[0], [8, [x + 50, -20, x + 50, 20], 0, 0, 'minor']], cfg),
  )
  assert.equal(split[0].runs.length, 2)
  assert.ok(split[0].runs[0][1] < 46 && split[0].runs[1][0] > 54)
  assert.equal(lanes[0].ends[1].count, 3)
  assert.deepEqual(lanes[1].point(10, 2), { x: x + 98, z: -12 })
  const house = [x, 6, x + 10, 6, x + 10, 20, x, 20, x, 6]
  assert.equal(frontage(house, { x: x + 5, z: 0 }).i, 2)
  assert.equal(frontage(house, { x: x + 50, z: 14 }).i, 4)
}
console.log(
  'Clock, café memory, resident identity, chair conflicts and translated blocks passed',
)
