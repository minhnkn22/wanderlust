import assert from 'node:assert/strict'
import {
  worldAt,
  localAt,
  landing,
  doorPose,
  approachPath,
  walkIn,
} from './src/boarding.js'
import {
  advanceSmoke,
  consume,
  startSmoke,
  plan,
  gesture,
  smokePose,
  portions,
} from './src/rituals.js'

const t = { food: 0, comfort: 64, water: 5 }
let pack = { water: 2, coffee: 1, meal: 1, food: 1 }
for (let n = 0; n < 4; n++) {
  const action = { kind: 'water', ...plan('water', pack) }
  assert.equal(action.first, n === 0)
  assert.equal(action.events[0][1], n === 0 ? 'seal' : 'twist')
  assert.equal(gesture({ ...action, pct: 0.5 }).loose, 1)
  assert.equal(gesture({ ...action, pct: 0.9 }).twist, 0)
  consume('water', pack, t)
  pack = JSON.parse(JSON.stringify(pack))
  assert.equal(pack.ml, 375 - n * 125)
  assert.equal(pack.water, n === 3 ? 1 : 2)
  assert.equal(portions('water', pack), n === 3 ? '' : pack.ml + ' ml')
}
assert.equal(t.water, 49)
for (let i = 0; i < 3; i++) {
  consume('meal', pack, t)
  consume('coffee', pack, t)
  assert.equal(pack.sips, 2 - i)
  assert.equal(pack.meal, i < 2 ? 1 : 0)
  assert.equal(pack.coffee, i < 2 ? 1 : 0)
}
assert.equal(t.food, 72)
consume('food', pack, t)
assert.equal(t.food, 100)
assert.equal(pack.food, 0)
function burn(dt, wind) {
  let person = {},
    seconds = 0
  const events = []
  startSmoke(person)
  while (person.smoking && seconds < 200) {
    const c = person.cig
    if (seconds < 0.8) assert(!c.burn && !smokePose(c).ember)
    const prev = c.burn
    advanceSmoke(person, dt, wind, (k) => events.push(k))
    assert(c.burn >= prev)
    if (seconds < 3 && seconds + dt >= 3)
      person = JSON.parse(JSON.stringify(person))
    seconds += dt
  }
  assert(!person.smoking && !person.cig)
  assert.deepEqual(events, ['tab', 'spark', 'tab'])
  return seconds
}
const steady = burn(0.01, 0),
  breeze = burn(0.01, 1)
assert(Math.abs(burn(0.0833, 0) - steady) < 0.25 && steady > breeze)
console.log('Burn in seconds', { steady, breeze })
const close = (a, b) => assert(Math.abs(a - b) < 1e-7, a + ' != ' + b)
for (const angle of [0, 0.3, -1.42, Math.PI]) {
  const car = { angle, x: 220.51, z: -8.315 }
  const foot = worldAt(car, 1.72, 0.16)
  const [x, z] = localAt(car, foot)
  close(x, 1.72)
  close(z, 0.16)
  const path = approachPath(car, foot, () => true)
  assert(path.lengthM > 7)
  assert(!approachPath(car, foot, () => false))
  const duration = walkIn(path, 0, Infinity).span
  for (let i = 0; i <= 300; i++) {
    const step = walkIn(path, 0, (duration * i) / 300)
    assert(Math.abs(step.x) >= 1.18 || Math.abs(step.z) >= 2.62)
  }
  const end = walkIn(path, 0, duration)
  close(end.x, landing[0])
  close(end.z, landing[1])
  let last = null
  for (let i = 0; i <= 200; i++) {
    const u = i / 200,
      p = doorPose(u, angle)
    assert(p.x < 0 && p.open >= 0 && p.open <= 1)
    if (last) assert(Math.hypot(p.x - last.x, p.z - last.z) < 0.03)
    last = p
    for (const side of [1, -1]) {
      const foot = p.foot(side)
      if (
        (u > 0.45 && u < 0.59 && side === 1) ||
        (u > 0.61 && u < 0.74 && side === -1)
      ) {
        close(foot.lift, 0)
        close(
          p.x - foot.x * Math.cos(p.yaw) - foot.z * Math.sin(p.yaw),
          side === 1 ? -1.318 : -1.244,
        )
        close(
          p.z + foot.x * Math.sin(p.yaw) - foot.z * Math.cos(p.yaw),
          side === 1 ? 0.175 : -0.143,
        )
      }
    }
  }
  close(last.x, landing[0])
  close(last.z, landing[1])
}
console.log(
  'Inventory, action timelines, approach paths and planted ankle targets passed',
)
