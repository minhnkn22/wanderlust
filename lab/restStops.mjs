import assert from 'node:assert/strict'
import {
  breakAhead,
  checkIn,
  lastShop,
  nextPortion,
  roomRate,
  shopping,
  sleepLength,
  takeKey,
  visitPlan,
} from '../src/roadBreak.js'
import { lodges } from '../src/lodges.js'
import { nextStop, spacing } from '../src/serviceLayout.js'
import { goods } from '../src/goods.js'
import { consume } from '../src/rituals.js'
import { caffeine, fatigue, sleep } from '../src/rest.js'

const start = {
  water: 95,
  food: 90,
  comfort: 75,
  tanks: [80, 80, 80, 89],
  energy: 25,
  dir: 1,
  hour: 12,
  limit: 85,
}
for (const dir of [-1, 1]) {
  const t = { ...start, dir }
  const site = lodges[dir > 0 ? 0 : lodges.length - 1]
  const s = site.s - dir * 10000
  assert.equal(breakAhead(t, s, 3, s + dir * 20000), site.s)
  assert.equal(breakAhead(t, s, 3, s + dir * 2000), null)
  const service = breakAhead({ ...t, food: 6 }, s, 3, s + dir * 20000)
  assert.ok((service - site.s) * dir < 0 && (service - s) * dir > 300)
  const bag = { cash: roomRate(8) }
  const h = dir > 0 ? 2 : 8
  t.hour = dir > 0 ? 12 : 23
  assert.equal(sleepLength(t), h)
  const before = t.energy
  assert.ok(checkIn(bag, site, h))
  assert.ok(!checkIn(bag, site, 2))
  assert.equal(bag.cash, 5400 - roomRate(h))
  const restored = structuredClone(bag)
  assert.equal(takeKey(restored, lodges[2]), undefined)
  assert.equal(t.energy, before)
  sleep(t, takeKey(restored, site), { hotel: true })
  assert.equal(takeKey(restored, site), undefined)
  assert.equal(t.energy, h === 2 ? 55 : 100)
  assert.equal(t.hour, h === 2 ? 14 : 7)
}
assert.ok(!checkIn({ cash: 2 }, lodges[0], 8))
const empty = { cash: 5000, food: 0, meal: 0, coffee: 0, water: 0 }
for (const dir of [-1, 1]) {
  const site = lodges[dir > 0 ? 10 : 12]
  const pump = nextStop(site.s, -dir)
  const s = pump - dir * 1000
  const end = site.s + dir * 10000
  const t = { ...start, dir, destination: { id: 'route', s: end } }
  // A distant room was selected while needs were high. Reconsider while
  // the earlier pump is reachable, including when sleep alone would drain us.
  t.breakAt = breakAhead(t, s - dir * spacing * 3, 3, end)
  assert.equal(t.breakAt, site.s)
  const earlier = s - dir * spacing * 2
  assert.equal(breakAhead(t, earlier, 3, end), site.s)
  assert.equal(
    breakAhead({ ...t, water: 27 }, earlier, 3, end),
    pump - dir * spacing * 2,
  )
  for (const low of [{ comfort: 26 }, { water: 39 }, { food: 31 }]) {
    assert.equal(breakAhead({ ...t, ...low }, s, 3, end), pump)
  }
  assert.equal(breakAhead(t, s, 3, end), site.s)
  assert.equal(breakAhead(t, s, 3, s + dir * 200), null)
  assert.equal(
    breakAhead({ ...t, breakAt: pump }, pump - dir * 50, 3, end),
    pump,
  )
  assert.equal(
    breakAhead({ ...t, water: 19 }, site.s - dir * 30, 3, end),
    site.s,
  )

  const goal = { id: 'district', s: pump + dir * 2200 }
  const approach = { ...start, dir, destination: goal, energy: 64, water: 68 }
  assert.equal(lastShop(approach, pump - dir * spacing), false)
  assert.equal(lastShop(approach, pump), true)
  assert.equal(breakAhead(approach, s, 0, goal.s), pump)
  assert.equal(
    breakAhead(
      { ...approach, destination: { ...goal, id: 'route' } },
      s,
      0,
      goal.s,
    ),
    null,
  )
  assert.equal(
    breakAhead({ ...approach, water: 98, comfort: 92 }, s, 0, goal.s),
    null,
  )
  const steps = visitPlan(approach, empty, 0, null, false, false, true)
  assert.ok(steps.some((q) => q.task === 'wc'))
  assert.ok(steps.some((q) => q.task === 'water'))
  assert.equal(approach.destination, goal)
}

const hungry = { ...start, water: 12, food: 16, comfort: 45, energy: 70 }
const broke = visitPlan(hungry, { ...empty, cash: 0 }, 3, null)
assert.ok(broke.some((q) => q.task === 'wc'))
assert.ok(!broke.some((q) => q.task?.order))
for (const [cash, expected] of [
  [0, []],
  [174, []],
  [175, ['water']],
  [350, ['water', 'water']],
  [400, ['water', 'food']],
  [1400, ['water', 'water', 'water', 'meal']],
]) {
  const bag = { ...empty, cash }
  const list = shopping(hungry, bag, false, true)
  assert.deepEqual(list, expected)
  assert.ok(list.reduce((sum, k) => sum + goods[k][1], 0) <= cash)
  assert.deepEqual(bag, { ...empty, cash })
  assert.equal(nextPortion(hungry, bag), undefined)
}
const open = { ...empty, water: 2, ml: 125, meal: 1, bites: 1 }
assert.deepEqual(
  shopping({ ...hungry, water: 55, food: 47 }, open, false, true),
  [],
)
assert.deepEqual(
  shopping({ ...hungry, water: 54, food: 45 }, open, false, true),
  ['water', 'meal'],
)
for (const model of [0, 3]) {
  const t = {
    ...start,
    food: 8,
    water: 7,
    energy: 15,
    comfort: 8,
    tanks: [5, 5, 5, 5],
  }
  const bag = { ...empty }
  const flow = visitPlan(t, bag, model, null).map((q) => q.task)
  assert.ok(
    flow[0] === 'fuel' &&
      flow.includes('wc') &&
      flow.includes('eat') &&
      !flow.includes('sleep'),
  )
  assert.equal(flow.includes('unplug'), model === 3)
  for (const k of shopping(t, bag)) bag[k]++
  for (let i = 0; i < 18 && nextPortion(t, bag); i++) {
    const k = nextPortion(t, bag)
    consume(k, bag, t)
    if (k === 'coffee') caffeine(t)
  }
  assert.ok(t.food >= 72 && t.water >= 80 && t.energy > 15)
  assert.deepEqual(shopping(t, { ...empty, cash: 0 }), [])
}
const tired = { ...start }
for (let i = 0; i < 6; i++) caffeine(tired)
assert.equal(tired.energy, 43)
fatigue(tired, 432, false, 0)
assert.equal(tired.energy, 10)
assert.equal(tired.caffeine, 0)
console.log(
  'Passed stop selection, arrival budgets, room keys, time, portions, and caffeine decay',
)
await import('./overnight.mjs')
