import assert from 'node:assert/strict'
import { models } from '../src/vehicles.js'
import { tireForces, slideInput } from '../src/tireForces.js'
import { corner } from '../src/handling.js'
import { impactResponse } from '../src/rightOfWay.js'
import { crestMotion } from '../src/crest.js'
import { ridge } from '../src/highland.js'
for (const car of models) {
  const free = tireForces(car, 0, 22, 0, false, false, false)
  for (const [rain, sand, gravel] of [
    [0, false, false],
    [1, false, false],
    [0, true, false],
    [0, false, true],
  ]) {
    for (const demand of [-15, 7, 15]) {
      const f = tireForces(car, demand, 22, rain, sand, gravel, false)
      for (const a of [f.front, f.rear])
        assert(Math.hypot(a.drive, a.side) <= a.limit + 1e-6)
      assert(
        f.lateral < free.lateral &&
          Math.sign(f.acceleration) === Math.sign(demand),
      )
      assert(
        f.capacity <= free.capacity &&
          Math.abs(f.acceleration) <= Math.abs(demand),
      )
    }
  }
  for (const dir of [-1, 1]) {
    let s = 0,
      angle = 0,
      heading = 0
    for (let i = 0; i < 120; i++) {
      const rack = i < 70 ? dir : -dir,
        hand = i < 14
      s = slideInput(s, 1 / 75, 20, rack, hand, 1)
      const turn = corner(
        car,
        'arcade',
        1 / 75,
        20,
        angle,
        heading,
        rack,
        hand,
        false,
        0,
        false,
        { acceleration: 2, slide: s },
      )
      angle = turn.angle
      heading = turn.heading
      if (i === 69) assert(turn.slipping && dir * (angle - heading) > 0.17)
      if (i === 119) assert(!turn.slipping && s === 0)
    }
  }
}
assert.equal(slideInput(0, 0.2, 30, 1, false, 1), 0)
const hit = (x, z, v, other = 0, m = 1350) =>
  impactResponse(
    { x: 0, z: 0, angle: 0, speed: v },
    { x, z, angle: 0, speed: other },
    1980,
    m,
  )
assert.equal(hit(0, -5, 20), null)
assert.equal(hit(0, -4.6, 0, -30).speed, 0)
assert.equal(hit(0, -4.6, 10, 20).speed, 10)
assert.equal(hit(2, 0, 30).speed, 30)
assert(hit(0, -4.6, 20).speed > hit(0, -4.6, 20, 0, 2280).speed)
assert(hit(0, -4.6, 20, -45).speed >= 14.8)
assert(hit(0, 4.6, -10).speed < 0)
assert.equal(hit(0.5, -4.6, 20).spin, -hit(-0.5, -4.6, 20).spin)
function jump(s, speed, hz) {
  const f = crestMotion(ridge.grade)
  let max = 0,
    hits = 0,
    compression = 0
  for (let i = 0; i < 4 * hz; i++) {
    const hit = f.advance(s + (i / hz - 1.1) * speed, speed, 1, 1 / hz)
    if (hit > 0.65) hits++
    max = Math.max(max, f.state.lift)
    compression = Math.min(compression, f.state.compression)
  }
  assert(!f.state.airborne)
  f.advance(s + 6000, 65, 1, 1 / hz)
  assert.equal(f.state.lift + f.state.compression, 0)
  return { max, hits, compression }
}
for (const s of [39367, 171412, 479752, 693547]) {
  const result = jump(s, 55, 75)
  assert(
    result.max > 0.2 && result.hits === 1 && result.compression < -0.01,
    JSON.stringify(result),
  )
  assert(Math.abs(result.max - jump(s, 55, 120).max) < 0.04)
  assert.equal(jump(s, 31, 75).hits, 0)
}
assert.equal(jump(1000, 64, 75).max, 0)
console.log(
  'Axle loads, powered slide, countersteer, contact impulses and 4 surveyed crests passed',
)
