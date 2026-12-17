import assert from 'node:assert/strict'
import {
  breakAhead,
  checkIn,
  nextPortion,
  roomRate,
  shopping,
  sleepLength,
  takeKey,
  visitPlan,
} from '../src/roadBreak.js'
import { lodges } from '../src/lodges.js'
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
