import assert from 'node:assert/strict'
import R from '@dimforge/rapier3d-compat'
import { chassis } from '../src/chassis.js'
import { models } from '../src/vehicles.js'
import { juniper, wheelFit } from '../src/vehiclePackage.js'
import { roadFeel } from '../src/roadFeel.js'
import { brushPast, glideAlongRail } from '../src/rightOfWay.js'
import { corner } from '../src/handling.js'
import { along } from '../src/drivePath.js'
await R.init()
const flat = [0, 0, 0, 0]
const dt = 1 / 60
const metrics = []
for (const car of models) {
  const mounts = [-1, 1].flatMap((side) =>
    [-1, 1].map((axle) =>
      car.electric
        ? wheelFit(juniper.dimensions, axle, side)
        : { x: side * 0.91, z: (car.axle * axle) / 2, radius: 0.35 },
    ),
  )
  const rig = chassis(R, car, mounts)
  const advance = (n, long = 0, left = 0, patch = flat) => {
    let out
    for (let i = 0; i < n; i++) out = rig.update(dt, long, left, patch)
    return out
  }
  const still = advance(90)
  assert(Math.abs(still.height) < 0.001)
  assert(
    Math.abs(still.loads.reduce((a, b) => a + b) - car.chassis.mass * 9.81) < 5,
  )
  const braking = advance(60, -9)
  const pitch = braking.pitch
  assert(pitch < -0.006 && braking.loads[0] > braking.loads[1])
  assert(advance(60, 5).pitch > 0)
  const roll = advance(60, 0, 9).bank
  assert(roll < -0.01 && still.loads[0] < still.loads[2])
  assert(Math.abs(advance(60, 0, -9).bank + roll) < 0.001)
  advance(65)
  const bump = advance(6, 0, 0, [0.06, 0, 0, 0])
  assert(bump.height > 0.004 && bump.pitch > 0 && bump.bank < 0)
  assert(Math.abs(advance(60).height) < 0.001)
  rig.update(dt, 0, 0, flat, [{ side: 1, end: -1, weight: 1 }])
  assert(advance(2).bank > 0)
  advance(60)
  const wheels = mounts.map((position) => ({ position }))
  const sample = (station, gravel, hz) => {
    const feel = roadFeel(wheels)
    let rms = 0
    for (let j = 0; j < hz * 4; j++) {
      const a = along(station + (j / hz) * 21)
      const patch = feel(a, gravel, 1 / hz, 21)
      const v = rig.update(1 / hz, 0, 0, patch.patches)
      rms += v.height ** 2
    }
    advance(50)
    return Math.sqrt(rms / (hz * 4))
  }
  const malibu = sample(15360, false, 60),
    gravel = sample(15360, true, 60),
    gaviota = sample(187220, false, 60)
  assert(malibu > 0.0003 && gaviota > 0.0003 && gravel > malibu * 2)
  assert(Math.abs(malibu - sample(15360, false, 30)) < 0.0005)
  // Bound changes on the release frame even after the tail reaches full lock.
  for (const v of [14, 34, car.top]) {
    const out = corner(car, 'arcade', 1 / 90, v, 0.38, 0, 0, false, false, 0)
    assert(Math.abs(out.heading) < 0.02 && out.angle > 0.35)
    assert(!corner(car, 'arcade', dt, 0, 0, 0, 1, true, false, 0).slipping)
  }
  const start = performance.now()
  for (let j = 0; j < 1800; j++)
    rig.update(dt, Math.sin(j / 41) * 10, Math.sin(j / 29) * 10, flat)
  const perFrame = (performance.now() - start) / 1800
  const settled = advance(120)
  assert(
    Math.abs(settled.height) +
      Math.abs(settled.bank) +
      Math.abs(settled.pitch) <
      0.001,
  )
  metrics.push({
    name: car.name,
    brakeDeg: (pitch * 180) / Math.PI,
    rollDeg: (roll * 180) / Math.PI,
    malibu,
    gravel,
    gaviota,
    perFrame,
  })
  rig.dispose()
}
console.table(metrics)
for (const yaw of [0, 0.57, -1.82])
  for (const sign of [1, -1]) {
    const cross = (x, z) => x * Math.cos(yaw) - z * Math.sin(yaw)
    const free = (x, z) => cross(x, z) <= 0.001
    let p = { angle: yaw - 0.19 * sign, x: 0, z: 0 }
    const slide = brushPast(p, p.angle, sign * 23, dt, 0, free)
    assert(slide && free(slide.x, slide.z) && Math.abs(slide.speed) > 22)
    assert.equal(
      brushPast(p, yaw - Math.PI * 0.5 * sign, sign * 18, dt, 0, free),
      null,
    )
    assert.equal(
      brushPast(p, p.angle, sign * 18, dt, 0, () => false),
      null,
    )
    const glide = glideAlongRail(p, yaw, p.angle, sign * 23, dt, -1, free)
    assert(glide && free(glide.x, glide.z) && Math.abs(glide.speed) > 22)
  }
console.log(
  'Verified wall and rail contacts in both gears at three orientations',
)

// With constrained angular velocity alone the tyre rays drift off the
// four posts after ~9 minutes of coupled pitch and roll. Keep running
// past that point without resetting the rig or crossing a scene boundary.
{
  const mounts = [-1, 1].flatMap((i) =>
    [-1, 1].map((j) => wheelFit(juniper.dimensions, j, i)),
  )
  const feel = roadFeel(mounts.map((position) => ({ position })))
  const rig = chassis(R, models[3], mounts)
  let peak = 0,
    vertical = 0,
    lowest = Infinity
  const seconds = process.env.ENDURANCE ? 3600 : 720
  for (let i = 0; i < 30 * seconds; i++) {
    const angle = 1.3 * Math.sin(i * 0.003)
    const road = feel({ x: i * 1.2, z: i / 3, angle }, false, 1 / 30, 38)
    const a = rig.update(
      1 / 30,
      3 * Math.sin(i * 0.02),
      6 * Math.cos(i * 0.003),
      road.patches,
    )
    peak = Math.max(peak, Math.abs(a.bank))
    vertical = Math.max(vertical, Math.abs(a.height))
    lowest = Math.min(lowest, ...a.loads)
  }
  rig.dispose()
  console.log('Sustained cruise', { seconds, peak, vertical, lowest })
  assert(peak < 0.03 && vertical < 0.006 && lowest > 1000)
}
