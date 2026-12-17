import assert from 'node:assert/strict'
import { profiles, milestoneReached } from '../src/profiles.js'
import {
  parkingSpace,
  parkingPath,
  stepParking,
  parkedIn,
} from '../src/parking.js'
import { placed } from '../src/builder/roomFrame.js'
import { pushAside, slide } from '../src/rightOfWay.js'
import { clearanceHit } from '../src/recovery.js'
import spec from '../src/builder/pacific.json' with { type: 'json' }
const kv = new Map()
const db = () => ({
  getItem: (k) => kv.get(k) ?? null,
  setItem: (k, v) => kv.set(k, v),
  removeItem: (k) => kv.delete(k),
})
const first = profiles(db)
const key = 'wanderlust.progress.v1'
assert.equal(first.key(key), key)
kv.set(key, 'home')
first.manage('create', 'Sam')
const second = profiles(db)
assert.equal(second.player.name, 'Sam')
assert.notEqual(second.key(key), key)
kv.set(second.key(key), 'elsewhere')
assert.throws(() => first.manage('rename', 'Bob'))
second.manage('rename', 'Sasha')
assert.equal(profiles(db).player.name, 'Sasha')
second.manage('switch', 'main')
assert.equal(kv.get(profiles(db).key(key)), 'home')
profiles(db).manage('switch', second.player.id)
profiles(db).manage('remove')
assert.equal(kv.has(second.key(key)), false)
assert.equal(profiles(db).player.name, 'Player 1')
assert.equal(
  profiles(() => {
    throw Error()
  }).player.name,
  'Player 1',
)
const order = { rule: 'order', target: { venue: 'coffee' } }
assert(!milestoneReached(order, 'sm', {}, {}))
assert(milestoneReached(order, 'sm', {}, { cafes: { coffee: { orders: 1 } } }))
assert(
  !milestoneReached({ target: { id: 'route', s: 50 } }, 'sm', { s: 0 }, {}),
)
assert(
  milestoneReached({ target: { id: 'route', s: 50 } }, 'route', { s: 90 }, {}),
)
assert.equal(
  new Set(spec.checkpoints.map((x) => x.id)).size,
  spec.checkpoints.length,
)
for (const yaw of [0, Math.PI, Math.PI / 2]) {
  const v = { x: 111, z: -9, yaw, court: { guestBay: -5.3, depth: 8.3 } }
  const p = { ...placed(v, -17.22, 0.42), speed: 0, angle: yaw }
  const origin = { ...p }
  for (const reverse of [false, true]) {
    const plan = parkingPath(v, p, reverse)
    assert.ok(plan)
    for (let j = 0; j < 490; j++) {
      const prev = { ...p }
      const state = stepParking(plan, p, 0.025, () => true)
      assert(Math.hypot(p.x - prev.x, p.z - prev.z) < 0.07)
      assert(Math.abs(p.speed) <= 2.61)
      if (state === 'done') break
    }
    if (reverse) assert(Math.hypot(p.x - origin.x, p.z - origin.z) < 1)
    else assert(parkedIn(v, p))
  }
  assert.equal(
    stepParking(parkingPath(v, p), p, 4, () => false),
    'blocked',
  )
  for (const dir of [-1, 1])
    for (const angle of [yaw, yaw + Math.PI / 2, yaw + Math.PI]) {
      const driver = { ...parkingSpace(v), speed: dir * 6 }
      const target = {
        x: driver.x - Math.sin(driver.angle) * dir * 3,
        z: driver.z - Math.cos(driver.angle) * dir * 3,
        angle,
      }
      const before = { ...driver }
      assert(clearanceHit(driver, target) > 0)
      const moved = pushAside(driver, target, dir, () => true)
      assert(moved && clearanceHit(driver, moved) < 0)
      for (let k = 0; k < 60; k++) slide(moved, 0.04, () => true)
      assert(Math.abs(moved.vx) < 0.1 && Math.abs(moved.vz) < 0.1)
      assert.deepEqual(driver, before)
    }
}
console.log(
  'Local players, trip stamps, 3 rotated parking courts and 18 vehicle contacts passed',
)

import { parkedVehicles } from '../src/rightOfWay.js'
import { spatialIndex } from '../src/plots.js'
for (const angle of [0, Math.PI / 2]) {
  let updates = 0
  const bay = { x: 47.9, z: 48, angle, update: () => updates++ }
  const fleet = parkedVehicles(
    spatialIndex([{ l: 45, u: 51, top: 45, bottom: 51, bay }]),
  )
  const car = {
    angle,
    speed: 3,
    x: bay.x + Math.sin(angle) * 4.72,
    z: bay.z + Math.cos(angle) * 4.72,
  }
  assert(fleet.near(bay.x, bay.z, 0.3))
  for (let i = 0; i < 22; i++) {
    if (clearanceHit(car, bay) > 0) assert(fleet.push(car, () => true))
    car.x -= Math.sin(angle) * 0.18
    car.z -= Math.cos(angle) * 0.18
  }
  assert(updates > 0)
  assert(fleet.near(bay.x, bay.z, 0.3))
  assert(!fleet.near(47.9, 48, 0.15))
  assert(!fleet.near(bay.x, bay.z, 0.3, bay))
}
console.log(
  'Parked vehicles, collision proxies and spatial cell changes passed',
)
