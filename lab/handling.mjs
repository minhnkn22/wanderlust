import assert from 'node:assert/strict'
import { models } from '../src/vehicles.js'
import { corner, rackInput, wheelLimit } from '../src/handling.js'
import { mph } from '../src/powertrain.js'

// Constant-speed steering bench. Separate the handling response from motor,
// grade and braking. Times in seconds, steering from keyboard events.
const degrees = (radians) => (radians * 180) / Math.PI
function run(
  car,
  speed,
  script,
  mode = 'arcade',
  hz = 75,
  rain = 0,
  sand = false,
) {
  let rack = 0,
    angle = 0,
    heading = 0,
    x = 0,
    peak = 0
  for (const [seconds, turn, hand = false] of script) {
    const n = Math.round(hz * seconds)
    const dt = seconds / n
    for (let i = 0; i < n; i++) {
      rack = rackInput(rack, turn, dt, mode)
      const motion = corner(
        car,
        mode,
        dt,
        speed,
        angle,
        heading,
        rack,
        hand,
        sand,
        rain,
      )
      ;({ angle, heading } = motion)
      x += Math.sin(heading) * speed * dt
      peak = Math.max(peak, Math.abs(angle - heading))
      assert(Math.abs(motion.speed) <= Math.abs(speed))
    }
  }
  return { angle: degrees(angle), heading: degrees(heading), x, peak, rack }
}
const turn = [[1, 1]]
const tap = [
  [0.12, 1],
  [0.5, 0],
]
const swerve = [
  [0.32, 1],
  [0.32, -1],
  [0.6, 0],
]
for (const car of models) {
  assert.equal(run(car, 0, turn).angle, 0)
  assert.equal(run(car, -5, turn).angle, -run(car, 5, turn).angle)
  assert(Math.abs(wheelLimit(car, 0, 'arcade') - car.turn) < 1e-9)
  for (const speed of [30 * mph, 85 * mph, car.top]) {
    const held = run(car, speed, turn)
    const old = run(car, speed, turn, 'touring')
    const nudge = run(car, speed, tap)
    assert(held.angle > old.angle)
    assert(nudge.angle < held.angle * 0.14)
    assert(nudge.rack < 0.001)
    assert(
      Math.abs(held.angle - run(car, speed, turn, 'arcade', 144).angle) < 0.35,
    )
    assert.equal(held.angle, -run(car, speed, [[1, -1]]).angle)
    assert(run(car, speed, turn, 'arcade', 75, 1).angle < held.angle)
    assert(run(car, speed, turn, 'arcade', 75, 0, true).angle < held.angle)
    const recover = run(car, speed, [
      [1.5, 1, true],
      [1, 0],
    ])
    assert(recover.peak > 0.08 && recover.peak <= 0.381)
    assert(Math.abs(recover.heading - recover.angle) < 0.15)
    const change = run(car, speed, swerve)
    assert(change.x > 0 && Math.abs(change.angle) < 1.5)
    if (speed === 85 * mph)
      console.log(car.name, {
        touring: old.angle,
        arcade: held.angle,
        tap: nudge.angle,
        swerve: change,
      })
  }
}
