import assert from 'node:assert/strict'
import { townNodes, branchAt, offshoot } from '../src/townNetwork.js'
import { curbLots, townParking } from '../src/curbBays.js'
import {
  townLots,
  inParcel,
  lotHit,
  nearLots,
  replacedBuilding,
} from '../src/townBlocks.js'
import { project } from '../src/drivePath.js'

const b = {
  x: -344089,
  z: 847273,
  extent: 8,
  ring: [
    [-5, -5],
    [5, -5],
    [5, 0],
    [1, 0],
    [1, 5],
    [-5, 5],
  ],
}
assert(inParcel(b, b.x - 2, b.z + 4))
assert(!inParcel(b, b.x + 2, b.z + 2))
assert(inParcel(b, b.x + 2, b.z + 2, 1.01))
assert(!inParcel(b, b.x + 2, b.z + 2, 0.99))
for (const lot of townLots) {
  assert(nearLots(lot.s).includes(lot))
  const [x, z] = lot.ring[0]
  assert(lotHit(lot.x + x, lot.z + z, 0.1, lot.s))
  assert(
    replacedBuilding(
      lot.x,
      lot.z,
      lot.extent * 2 + 0.01,
      lot.extent * 2 + 0.01,
      0,
      lot.s,
    ),
  )
}
const parking = townParking(),
  all = new Set()
let arms = 0
for (const n of townNodes) {
  for (const a of n.arms) {
    arms++
    for (let d = 10; d < a.length - 1; d += 3) {
      const x = n.x + a.dx * d,
        z = n.z + a.dz * d
      const p = project(x, z, n.s, 145)
      assert(branchAt(p.s, x, z, -1.09), n.id)
      assert(!lotHit(x, z, 1.1, p.s), n.id)
    }
  }
  for (const car of parking.nearby(n.s)) {
    all.add(car)
    const { x, z, s } = car
    assert.equal(parking.bayAt(x, z), car)
    assert(parking.parkedBlocked(x, z, 0.25))
    assert(!parking.parkedBlocked(x, z, 0.25, car))
    assert(!lotHit(x, z, 1.35, s))
    const q = branchAt(s, x, z)
    assert(q)
    assert(Math.abs(offshoot(q.n, q.a, x, z)[1]) > 2)
  }
}
const moved = townNodes
  .filter((n) => n.bend)
  .map((n) => ({ ...n, x: n.x + 2034, z: n.z - 1001 }))
assert.deepEqual(
  curbLots(moved, () => true),
  curbLots(moved.reverse(), () => true),
)
assert(all.size > 50)
const car = [...all][0]
const { x, z, angle, s } = car
parking.nearby(s)
assert(
  parking.pushCar({
    x: x + Math.sin(angle) * 4,
    z: z + Math.cos(angle) * 4,
    angle,
    speed: 4,
  }),
)
assert(Math.hypot(car.x - x, car.z - z) > 0)
parking.nearby(0)
parking.nearby(s)
assert.equal(parking.bayAt(car.x, car.z), car)
console.log(
  townNodes.length,
  'junctions,',
  arms,
  'arms,',
  all.size,
  'curbside vehicles and',
  townLots.length,
  'building collisions checked.',
)
import { nearbyPaths, strollAt } from '../src/streetPaths.js'
const walks = new Set()
for (const n of townNodes) for (const path of nearbyPaths(n.s)) walks.add(path)
assert(walks.size > 300)
for (const path of walks) {
  let old = strollAt(path, 0)
  for (let i = 1; i <= 200; i++) {
    const pt = strollAt(path, i * 0.45)
    assert(Math.hypot(pt.x - old.x, pt.z - old.z) < 0.665)
    const [d, u] = offshoot(path.n, path.a, pt.x, pt.z)
    assert(d > 11.99 && d <= path.a.length - 1.99)
    assert(Math.abs(u - path.u) < 0.001)
    assert(!lotHit(pt.x, pt.z, 0.2, path.s))
    old = pt
  }
}
console.log(walks.size, 'clear pedestrian paths')
