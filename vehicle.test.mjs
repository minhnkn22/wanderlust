import assert from 'node:assert/strict'
import { accelerate, mph, performanceTop } from './src/powertrain.js'
for (let dt of [1 / 120, 1 / 75]) {
  let t = 0,
    v = 0,
    d = 0,
    r = 0,
    sixty = 0
  while (v < performanceTop && t < 100) {
    t += dt
    v = accelerate(v, 1, false, dt, 0)
    d += v * dt
    if (d >= 0.3048 && !r) r = t
    if (v >= 60 * mph && !sixty) sixty = t
  }
  assert(Math.abs(sixty - r - 3.3) < 0.02)
  assert.equal(v / mph, 155)
  console.log({ sixty, rollout: sixty - r, top: v / mph, t })
}
import { trafficStep, mainLane, resetFlow } from './src/traffic.js'
for (let speed of [10, 23, 38, 69]) {
  const cars = [0, 72, -94, 230, 420, -260].map((s, i) => {
    const c = { player: !i, sign: 1, desired: [speed, 20, 30, 27, 26, 28][i] }
    resetFlow(c, s, i ? c.desired : 0)
    return c
  })
  let player = cars[0]
  let dt = 0.05,
    minimum = 100,
    passes = 0,
    merges = 0,
    last = 0
  for (let i = 0; i < 3600; i++) {
    trafficStep(cars, dt, 0)
    if (!last && player.signal === -1) passes++
    if (!last && player.signal === 1) merges++
    last = player.signal
    player.speed += Math.max(
      -dt * 6,
      Math.min(dt * 4, player.cap - player.speed),
    )
    player.d += player.speed * dt
    for (const a of cars)
      for (const b of cars)
        if (a !== b && Math.abs(a.lane - b.lane) < 2.1)
          minimum = Math.min(minimum, Math.abs(a.d - b.d))
  }
  assert(minimum > 10)
  assert.equal(player.speed, speed)
  if (speed > 22) {
    assert(passes > 0)
    assert.equal(merges, passes)
    assert.equal(player.lane, mainLane)
  }
  console.log({ speed, minimum, passes, merges, top: player.speed })
}
// A faster car approaching a slow manual driver should pass and move away.
for (const sign of [1, -1]) {
  const lead = { manual: true, sign },
    rear = { desired: 31, sign }
  resetFlow(lead, 0, 16)
  resetFlow(rear, -sign * 147, 31)
  const turns = new Set()
  let nearest = Infinity
  for (let i = 0; i < 1000; i++) {
    lead.d += sign * 0.025 * lead.speed
    trafficStep([lead, rear], 0.025, 0)
    turns.add(rear.signal)
    if (Math.abs(lead.lane - rear.lane) < 2.06)
      nearest = Math.min(nearest, Math.abs(lead.d - rear.d))
  }
  assert(turns.has(-1) && turns.has(1))
  assert(nearest > 15)
  assert.equal(rear.lane, mainLane)
  assert.equal(rear.signal, 0)
  assert((rear.d - lead.d) * sign > 80)
  console.log('Rear traffic passes and clears manual driver', { sign, nearest })
}
