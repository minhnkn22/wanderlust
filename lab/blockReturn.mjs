import assert from 'node:assert/strict'
import {
  blockAt,
  compileBlocks,
  edges,
  localIndex,
  nodes,
} from '../src/blockGraph.js'
import { neighborhoodPath, neighborhoodReturn } from '../src/blockReturn.js'
import { arc, manoeuvre } from '../src/recovery.js'
import { branchAt, offshoot, townNodes } from '../src/townNetwork.js'
import { approachPlan } from '../src/sideReturn.js'
import { blockLots, curbLots, townParking } from '../src/curbBays.js'
import { parkedVehicles } from '../src/rightOfWay.js'

const yes = () => true,
  no = () => false
const pose = (edge, d, sign, u = 1.4) => ({
  x: edge.from.x + edge.dx * d - edge.dz * sign * u,
  z: edge.from.z + edge.dz * d + edge.dx * sign * u,
  angle: edge.angle + (sign > 0 ? 0 : Math.PI),
})
const replay = (p, plan) =>
  plan.reduce((q, v) => arc(q, v.k, v.gear * v.left), p)
function check(result, p, free = yes, blocked = no) {
  assert(result)
  const {
    gate: { n, a },
    plan,
    points,
  } = result
  assert(plan.length > 0)
  assert(
    plan.every(
      ({ gear, k, left }) =>
        Math.abs(gear) === 1 && Math.abs(k) <= 0.218 && left > 0,
    ),
  )
  assert.deepEqual(points[0], { x: p.x, z: p.z })
  const end = replay(p, plan)
  assert(Math.hypot(end.x - points.at(-1).x, end.z - points.at(-1).z) < 0.00001)
  const [d, u] = offshoot(n, a, end.x, end.z)
  assert(d > 16.45 && d < a.length && Math.abs(u) < a.width / 2)
  assert(Math.abs(Math.cos(end.angle - a.angle)) > 0.89)
  const approach = approachPlan(end, { n, a, d, u }, free, blocked)
  assert(approach)
  const at = replay(end, approach)
  assert(Math.abs(offshoot(n, a, at.x, at.z)[0] - 16.4) < 0.03)
}

// A two-corner loop with two exits. Rotate, translate and reorder the
// fixture to keep route decisions independent of map axes and array order.
for (const yaw of [0, 1.4]) {
  const c = Math.cos(yaw),
    s = Math.sin(yaw)
  const map = (x, z) => ({ x: x * c + z * s + 1407, z: z * c - x * s - 925 })
  const local = (q) => ({
    x: (q.x - 1407) * c - (q.z + 925) * s,
    z: (q.z + 925) * c + (q.x - 1407) * s,
  })
  const ties = [0, 1].map((i) => ({
    ...map(0, -96 * i),
    id: 'gate' + i,
    s: 1000 + 96 * i,
    arms: [
      { length: 52, width: 12.6, angle: yaw - Math.PI / 2, dx: c, dz: -s },
    ],
  }))
  const street = [
    [52, 0],
    [115, 0],
    [115, -96],
    [52, -96],
  ].map(([x, z], i) => ({
    ...map(x, z),
    id: i,
    s: 1000 - z,
    ...(i === 0 || i === 3 ? { crossing: 'gate' + i / 3, arm: 0 } : {}),
  }))
  const lines = [0, 1, 2].map((i) => ({
    id: i,
    from: i,
    to: i + 1,
    width: 8.4,
    name: 'Lane',
  }))
  if (yaw) {
    street.reverse()
    lines.reverse()
  }
  const data = { version: 1, nodes: street, edges: lines }
  const { edges, blockAt } = compileBlocks(data, ties)
  const edge = edges.find((e) => e.id === 1)
  const p = pose(edge, 48, 1)
  const hit = blockAt(p.x, p.z)
  const path = neighborhoodPath(hit, 1, p)
  assert.equal(path.gate.n, ties[1])
  const free = (q) => {
    const { x, z } = local(q)
    return (
      x >= 15 &&
      x <= 119.2 &&
      (x >= 110.8 || Math.min(Math.abs(z), Math.abs(z + 96)) < 5)
    )
  }
  const forward = neighborhoodReturn(p, hit, 1, free, no)
  check(forward, p, free)
  assert.equal(forward.gate.n, ties[1])
  assert(forward.plan.every((v) => v.gear === 1))
  const wall = (q) => local(q).z < -75
  const reverse = neighborhoodReturn(p, hit, 1, free, wall)
  check(reverse, p, free, wall)
  assert.equal(reverse.gate.n, ties[0])
  assert.deepEqual(
    reverse.plan.slice(0, 3).map((v) => v.gear),
    [1, -1, 1],
  )
  assert(reverse.plan.slice(3).every((v) => v.gear === 1))
  assert.equal(neighborhoodReturn(p, hit, 1, free, yes), null)
  const orphan = compileBlocks(
    {
      ...data,
      edges: [{ id: 1, name: 'Lane', width: 8.4, from: 1, to: 2 }],
    },
    ties,
  )
  assert.equal(neighborhoodPath(orphan.blockAt(p.x, p.z), 1, p), null)
}
console.log('Rotated block loops, detours and disconnection verified')

const local = blockLots(edges)
assert(local.length > 0)
assert.deepEqual(
  [...local].sort((a, b) => a.x - b.x),
  blockLots([...edges].reverse()).sort((a, b) => a.x - b.x),
)
const parking = townParking()
for (const car of local) {
  const { edge, d } = blockAt(car.x, car.z)
  assert.equal(edge.id, car.block)
  assert(edge.width >= 10.4)
  assert(nodes.every((n) => Math.hypot(n.x - car.x, n.z - car.z) > 17.5))
  assert(
    !parking.parkedBlocked(
      edge.from.x + edge.dx * d,
      edge.from.z + edge.dz * d,
      1.02,
    ),
  )
  assert(Math.min(d, edge.length - d) > 17.5)
  assert(
    parking.nearby(car.s, car.x, car.z).includes(parking.bayAt(car.x, car.z)),
  )
  assert(parking.parkedBlocked(car.x, car.z, 1.02))
}
const parkedCar = parking.bayAt(local[0].x, local[0].z)
const { x, z, s, angle } = parkedCar
assert(
  parking.pushCar({
    x: x + Math.sin(angle) * 4,
    z: z + Math.cos(angle) * 4,
    s,
    angle,
    speed: 4,
  }),
)
assert(Math.hypot(parkedCar.x - x, parkedCar.z - z) > 0)
assert.equal(parking.bayAt(parkedCar.x, parkedCar.z), parkedCar)
console.log('Local parked cars', local.length)
const bays = [...curbLots(townNodes, yes), ...local]
const near = localIndex(bays, ({ x, z }) => [x, z, x, z], 6)
const parked = parkedVehicles((x, z, r, visit) =>
  near(x, z).some((bay) => visit({ bay })),
)
const arms = townNodes.flatMap((n) => n.arms.map((a) => ({ n, a })))
const nearArm = localIndex(arms, ({ n }) => [n.x, n.z, n.x, n.z], 105)
function onStreet(x, z) {
  if (blockAt(x, z, -1.02)) return true
  return nearArm(x, z).some(({ n, a }) => {
    const [d, u] = offshoot(n, a, x, z)
    return (
      d > 0 &&
      d < a.length &&
      Math.abs(u) <= a.width / 2 - 1.02 &&
      (!a.median || Math.abs(u) >= 1.65)
    )
  })
}
const clear = (q) =>
  [-1.38, 0, 1.38].every(
    (s) =>
      onStreet(q.x - s * Math.sin(q.angle), q.z - s * Math.cos(q.angle)) &&
      !parked.near(
        q.x - s * Math.sin(q.angle),
        q.z - s * Math.cos(q.angle),
        1.02,
      ),
  )
let seconds = 0,
  total = 0,
  missing = [],
  reverse = 0,
  longest = 0
for (const edge of edges)
  for (const fraction of [0.1, 0.5, 0.9])
    for (const sign of [1, -1]) {
      const d = edge.length * fraction
      const hit = { edge, d }
      const p = pose(edge, d, sign)
      p.angle += (fraction - 0.5) * 0.175
      total++
      const path = neighborhoodPath(hit, sign, p)
      assert(path)
      const route = neighborhoodReturn(p, hit, sign, clear, no)
      if (!route) {
        missing.push([
          edge.id,
          edge.name,
          sign,
          edge.length.toFixed(1),
          path.gate.n.id,
        ])
        continue
      }
      check(route, p, clear)
      if (route.plan.every((v) => v.gear < 0)) reverse++
      const end = replay(p, route.plan),
        { n, a } = route.gate
      assert(branchAt(n.s, end.x, end.z, 1.2)?.a === a)
      const q = { ...p, speed: 0 }
      let elapsed = 0,
        covered = 0
      const length = route.plan.reduce((k, p) => k + p.left, 0)
      const plan = route.plan.map((v) => ({ ...v }))
      while (plan.length) {
        const piece = plan[0],
          left = piece.left,
          x = q.x,
          z = q.z
        manoeuvre(q, plan, 1 / 60, 10.75)
        covered += left - piece.left
        assert(Math.hypot(x - q.x, z - q.z) <= 10.75 / 60 + 0.00001)
        assert(Math.abs(q.speed) <= 10.75)
        elapsed += 1 / 60
        if (plan.length && piece.gear !== plan[0].gear) elapsed += 0.37
        assert(
          elapsed < 130,
          edge.id +
            ' ' +
            edge.name +
            ' ' +
            fraction +
            ' ' +
            sign +
            ' ' +
            length,
        )
      }
      seconds = Math.max(seconds, elapsed)
      assert(Math.abs(covered - length) < 0.001)
      assert(Math.hypot(end.x - q.x, end.z - q.z) < 0.001)
      assert.equal(q.speed, 0)
      longest = Math.max(
        longest,
        route.plan.reduce((k, p) => k + p.left, 0),
      )
    }
assert(total > 0)
assert.deepEqual(missing, [])
console.log({ total, reverse, longest, seconds })
