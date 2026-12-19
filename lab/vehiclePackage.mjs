import assert from 'node:assert/strict'
import {
  doorTravel,
  chargingPose,
  wheelFit,
  juniper,
} from '../src/vehiclePackage.js'
import { doorPose } from '../src/boarding.js'
const near = (a, b) => assert(Math.abs(a - b) < 0.00001, `${a} != ${b}`)
const spec = juniper.dimensions
assert.equal(juniper.version, 1)
near(spec.frontOverhang + spec.rearOverhang + spec.wheelbase, 4.796)
near(spec.wheelbase, juniper.optics.parking.wheelbase)
near(wheelFit(spec, -1, -1).radius, 0.35595)
near(wheelFit(spec, 1, 1).radius, 0.36295)
const variant = {
  ...spec,
  wheelbase: 2.76,
  front: [1.55, 215, 45, 18],
  rear: [1.61, 235, 40, 18],
}
for (const dimensions of [spec, variant])
  for (const axle of [-1, 1]) {
    const a = wheelFit(dimensions, axle, -1),
      b = wheelFit(dimensions, axle, 1)
    near(b.x - a.x, (axle === 1 ? dimensions.rear : dimensions.front)[0])
    near(2 * b.z, axle * dimensions.wheelbase)
    near(a.width, b.width)
  }
assert.equal(new Set(juniper.doors.map((d) => d.id)).size, 2)
for (const d of juniper.doors) {
  assert(Number.isFinite([...d.pivot, ...d.pull, d.edge].reduce((a, b) => a + b)))
  for (const phase of [0, 1, 0.035, 0.971, 0.35, 0.678]) {
    const pose = doorPose(phase, 0)
    const travel = doorTravel(d, pose.open, phase)
    near(travel.yaw, d.angle * pose.open)
    if (phase === 0 || phase === 1) near(travel.drop, 0)
    if (phase === 0.035 || phase === 0.971)
      assert(travel.drop > 0 && travel.yaw === 0)
    if (phase === 0.35) {
      near(travel.drop, d.drop)
      near(doorTravel(d, pose.open, phase, 1).drop, -d.drop)
      near(travel.yaw, d.angle)
    }
  }
}
for (const part of [juniper.chargePort, { duration: 0.24, angle: 1.39 }]) {
  let phase = 0,
    half = chargingPose(part, phase, true, part.duration * 0.5)
  assert(!half.coupled)
  const full = chargingPose(part, half.phase, true, part.duration)
  assert(full.coupled)
  near(full.insertion, 1)
  near(full.hinge, part.angle)
  const disconnected = chargingPose(part, full.phase, false, 0.01)
  assert(!disconnected.coupled)
  near(chargingPose(part, disconnected.phase, false, part.duration).hinge, 0)
}
console.log(
  'Two axle sets, both frameless doors and two charging hinge calibrations passed',
)
