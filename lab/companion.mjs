import assert from 'node:assert/strict'
import { background } from '../src/background.js'
import { fatigue, sleep } from '../src/rest.js'
import { walkPath } from '../src/footGuide.js'
import { approachLine, junction } from '../src/junction.js'
const doc = new EventTarget()
let time = 10,
  previous = time,
  task = null,
  steps = 0
const clock = {
  performance: { now: () => time },
  setInterval(fn) {
    assert.equal(task, null)
    task = fn
    return 1
  },
  clearInterval() {
    task = null
  },
}
background(
  () => previous,
  (t, hidden) => {
    assert.ok(
      hidden && t > previous && (t - previous <= 100 || t === time - 1900),
    )
    previous = t
    steps++
  },
  doc,
  clock,
)
function hide(hidden) {
  doc.hidden = hidden
  doc.dispatchEvent(new Event('visibilitychange'))
}
hide(true)
hide(true)
time += 965
task()
assert.equal(steps, 10)
time += 76
hide(false)
assert.ok(previous === time && !task)
hide(true)
time += 60000
task()
assert.equal(steps, 31)
hide(false)
const state = { energy: 100, hour: 23, food: 40, water: 45, comfort: 20 }
fatigue(state, 16 * 180, false, 0)
assert.equal(state.energy, 0)
sleep(state, 1)
assert.equal(state.hour, 0)
assert.equal(state.energy, 12.5)
assert.ok(sleep(state, 8, { hotel: true, breakfast: true }))
assert.deepEqual(state, {
  energy: 100,
  hour: 8,
  food: 100,
  water: 100,
  comfort: 100,
})
const run = { energy: 95 },
  walk = { ...run }
fatigue(run, 100, true, 4)
fatigue(walk, 100, true, 1)
assert.ok(run.energy < walk.energy)
for (const direction of [-1, 1]) {
  const start = { x: 0, z: 0 },
    goal = { x: direction * 11, z: 0 }
  const free = (x, z) =>
    Math.abs(x - direction * 5) > 1.28 || Math.abs(z) > 2.65
  let p = start
  for (const q of walkPath(start, goal, free)) {
    for (let i = 0; i <= 40; i++)
      assert.ok(
        free(p.x + ((q.x - p.x) * i) / 40, p.z + ((q.z - p.z) * i) / 40),
      )
    p = q
  }
  assert.ok(Math.hypot(p.x - goal.x, p.z - goal.z) < 0.35)
  const route = (s) => ({ x: 500, z: -s, angle: 0 })
  const anchor = direction === 1 ? 0 : 1000
  const line = approachLine(
    junction(
      { station: anchor, gateway: { direction, bearing: 0, center: [12, 5] } },
      route(anchor),
    ),
    route,
  )
  assert.equal(line[25].z, 5 - 100 * direction)
}
console.log(
  'Background steps, rest, pedestrian routes and both merge directions passed',
)
