// Freely moving lab chassis with the same four suspension units as the game.
// Compare a constant initial velocity on a flat surface, bank, gravel, curb,
// rail and rear-tire breakaway. None of these numbers are manufacturer data.
import assert from 'node:assert/strict'
import R from '@dimforge/rapier3d-compat'
import { models } from '../src/vehicles.js'
import { rackInput, wheelLimit } from '../src/handling.js'
import { juniper, wheelFit } from '../src/vehiclePackage.js'
import { buildRig } from '../src/chassis.js'
import { mph } from '../src/powertrain.js'
await R.init()
const car = models.find((c) => c.electric)
const mounts = [-1, 1].flatMap((side) =>
  [-1, 1].map((axle) => wheelFit(juniper.dimensions, axle, side)),
)
function trial(test, key) {
  const { world, body, rig, tick } = buildRig(R, car, mounts)
  const tires = [0, 1, 2, 3]
  const dt = world.timestep
  const drifting = test === 'drift' || test === 'unassisted'
  const speed = (test === 'curb' ? 25 : drifting ? 45 : 85) * mph
  const bank = test === 'bank' ? 0.035 : 0
  try {
    const slab = (w, h, d, x, y, z) =>
      world.createCollider(
        R.ColliderDesc.cuboid(w, h, d).setTranslation(x, y, z),
      )
    const road = slab(150, 0.2, 150, 0, -0.2, 0)
    road.setRotation({
      x: 0,
      y: 0,
      z: Math.sin(bank / 2),
      w: Math.cos(bank / 2),
    })
    if (test === 'curb') slab(0.45, 0.03, 0.6, -0.82, 0.03, -6)
    if (test === 'scrape') slab(0.2, 0.6, 33, -2.3, 0.6, -36).setFriction(0.28)
    for (let i = 0; i < 180; i++) tick()
    assert(tires.every((i) => rig.wheelIsInContact(i)))
    const start = body.translation()
    const heading = test === 'scrape' ? 0.11 : 0
    body.setLinvel(
      { x: -Math.sin(heading) * speed, y: 0, z: -Math.cos(heading) * speed },
      true,
    )
    if (heading)
      body.setRotation(
        { x: 0, y: Math.sin(heading / 2), z: 0, w: Math.cos(heading / 2) },
        true,
      )
    let rack = 0,
      yaw = 0,
      peakRoll = 0,
      peakLift = 0,
      maxSlip = 0,
      slip = 0,
      maxTravel = 0
    const rest = tires.map((i) => rig.wheelSuspensionLength(i))
    for (let i = 0; i < (drifting ? 330 : 120); i++) {
      const slide = drifting && i < 58
      rack = rackInput(rack, drifting && !slide ? 0 : key, dt, 'arcade')
      const angle = rack * wheelLimit(car, speed, 'arcade')
      mounts.forEach((m, j) => {
        if (m.z < 0) rig.setWheelSteering(j, angle)
        rig.setWheelFrictionSlip(
          j,
          test === 'gravel' ? 0.52 : slide && m.z > 0 ? 0.17 : 1.2,
        )
        rig.setWheelBrake(j, slide && m.z > 0 ? 26 : 0)
      })
      tick()
      yaw += body.angvel().y * dt
      const q = body.rotation(),
        vel = body.linvel()
      const facing = Math.atan2(
        2 * (q.x * q.z + q.w * q.y),
        1 - 2 * (q.y * q.y + q.x * q.x),
      )
      const diff = facing - Math.atan2(-vel.x, -vel.z)
      slip = Math.abs(Math.atan2(Math.sin(diff), Math.cos(diff)))
      if (test === 'drift' && !slide) {
        const moment =
          (car.chassis.mass * (0.9 ** 2 + (0.74 * car.axle) ** 2)) / 3
        const correction = body.angvel().y * 10 + Math.sin(diff) * 24
        body.applyTorqueImpulse(
          {
            x: 0,
            y: -moment * dt * Math.max(-6, Math.min(6, correction)),
            z: 0,
          },
          true,
        )
      }
      maxSlip = Math.max(maxSlip, slip)
      peakRoll = Math.max(peakRoll, Math.abs(2 * Math.asin(q.z)))
      peakLift = Math.max(peakLift, body.translation().y - start.y)
      for (const j of tires)
        maxTravel = Math.max(
          maxTravel,
          Math.abs(rig.wheelSuspensionLength(j) - rest[j]),
        )
    }
    assert(
      tires.every((i) => rig.wheelIsInContact(i)),
      test + ' lost contact',
    )
    return {
      test,
      yaw: (yaw * 180) / Math.PI,
      peakRoll,
      peakLift,
      maxTravel,
      maxSlip,
      slip,
      x: body.translation().x,
      retained: -body.linvel().z / speed,
    }
  } finally {
    world.free()
  }
}
const results = [
  trial('left', 1),
  trial('right', -1),
  trial('bank', 0),
  trial('gravel', 1),
  trial('curb', 0),
  trial('scrape', 0),
  trial('drift', 1),
  trial('unassisted', 1),
]
console.table(
  results.map((r) =>
    Object.fromEntries(
      Object.entries(r).map(([key, x]) => [
        key,
        typeof x === 'number' ? +x.toFixed(4) : x,
      ]),
    ),
  ),
)
const [left, right, bank, gravel, curb, rail, drift] = results
assert(Math.abs(left.yaw + right.yaw) < 0.2)
assert(left.yaw > 1 && left.x < 0 && right.x > 0)
assert(bank.peakRoll > 0.02 && bank.peakRoll < 0.08)
assert(gravel.yaw < left.yaw)
assert(curb.peakLift > 0.005 && curb.maxTravel > 0.025)
assert(rail.x > -1.35 && rail.retained > 0.72)
assert(drift.maxSlip > 0.05 && drift.slip < 0.03)
