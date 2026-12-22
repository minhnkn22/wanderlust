import assert from 'node:assert/strict'
import * as THREE from 'three'
import { townNodes } from '../src/townNetwork.js'
import {
  controlFrame,
  isControlled,
  roadControls,
  phase,
  barDistance,
  controlIndex,
} from '../src/junctionCycle.js'
import { project } from '../src/drivePath.js'
import {
  passingLane,
  resetFlow,
  stallClock,
  stallTimeout,
  trafficStep,
} from '../src/traffic.js'
import { mountSignals } from '../src/cornerSignals.js'
import pack from '../src/builder/cornerSignals.json' with { type: 'json' }

const signals = roadControls(townNodes)
const active = townNodes.filter(isControlled)
assert.equal(active.length, pack.sites.length)
assert.throws(() =>
  controlIndex({ ...pack, sites: [...pack.sites, pack.sites[0]] }),
)
for (let t = -100; t < 100; t += 0.1) {
  const a = phase(t, 0, 4),
    b = phase(t, 1, 4)
  assert(a === 0 || b === 0)
}
for (const node of active) {
  const { approaches, offset } = controlFrame(node)
  for (const a of approaches) {
    assert(a.label && Number.isFinite(a.u) && a.u > 5 && a.depth > 2)
    assert(project(...a.base, node.s).d > 7, node.id)
    for (const arm of node.arms) {
      const dx = a.base[0] - node.x,
        dz = a.base[1] - node.z
      if (dx * arm.dx + dz * arm.dz > 0)
        assert(
          Math.abs(dz * arm.dx - dx * arm.dz) > arm.width * 0.5 + 0.48,
          node.id,
        )
    }
    if (!a.dir) continue
    for (let t = 0; t < 34; t += 0.25) {
      const actor = { d: node.s - 30 * a.dir, sign: a.dir, speed: 4 }
      const hit = signals(actor, t)
      assert.equal(hit.lamp, phase(t, a.axis, offset))
      assert.equal(hit.label, a.label)
    }
  }
}
// Relocate and reverse the input order of a controlled crossing.
const first = active[0]
const moved = {
  ...first,
  x: 333,
  z: 887,
  s: 300,
  id: 'moved',
  arms: first.arms.toReversed(),
  entries: first.entries.toReversed(),
}
const fixture = controlIndex({
  version: 1,
  sites: [{ id: moved.id, offset: 0, evidence: 'fixture' }],
})
assert.equal(
  roadControls([moved], fixture)({ d: 248, sign: 1, speed: 5 }, 20).lamp,
  0,
)
const turn = active.find((n) => n.id === 'cross-220813')
assert(turn)
const site = controlFrame(turn)
// A stopped main-lane queue can extend beyond the 115 m signal hold.
// Match the late exit approach in both directions, then let traffic move.
for (const sign of [1, -1]) {
  const driver = { sign, player: true, desired: 38, exit: true }
  const lead = { sign, manual: true }
  resetFlow(driver, turn.s - 155 * sign)
  resetFlow(lead, driver.d + 8 * sign)
  driver.lane = driver.target = passingLane
  const stall = stallClock()
  for (let tick = 0; tick < 800; tick++) {
    driver.junction = signals(driver, tick * 0.025)
    trafficStep([driver, lead], 0.025, 0)
    assert(driver.junction.distance > 115 && driver.cap === 0)
    assert(!stall.step(driver, 0.025), 'early exit queue recovery')
  }
  assert(stallTimeout(driver) <= 34, 'blocked exit must still time out')
  lead.d += sign * 40
  trafficStep([driver, lead], 0.025, 0)
  assert(driver.cap > 0 && stallTimeout(driver) === 3.2)
  // The car is still at rest here. It gets the whole pull-away allowance,
  // and still recovers if something other than traffic is holding it.
  for (let tick = 0; tick < 120; tick++)
    assert(!stall.step(driver, 0.025), 'recovery while pulling away')
  for (let tick = 0; tick < 10; tick++) stall.step(driver, 0.025)
  assert(stall.step(driver, 0.025), 'blocked pull-away must time out')
  // A cap flickering between both states cannot postpone recovery forever.
  stall.reset()
  let held = 0
  while (!stall.step({ ...driver, cap: held % 2 ? 0 : 1 }, 0.025)) held++
  assert(held * 0.025 < 2 * 34)
}
assert.deepEqual(
  site.inbound.map((e) => e.axis),
  [0, 1],
)
for (const sign of [1, -1])
  assert.equal(signals({ sign, d: turn.s - 25 * sign, speed: 5 }, 1).turn, sign)
let count = 0
for (const n of active)
  for (const sign of [1, -1]) {
    const { offset, inbound } = controlFrame(n)
    const axis = inbound.find((a) => a.dir === sign).axis
    const base = 17 + axis * 17 - offset
    const leader = { sign, desired: 22 },
      rear = { sign, desired: 28 }
    resetFlow(leader, n.s - sign * 51, 10)
    resetFlow(rear, n.s - sign * 83, 11)
    const vehicles = [leader, rear]
    for (let i = 0; i < 1280; i++) {
      for (const a of vehicles) a.junction = signals(a, base + i * 0.025, 0.4)
      trafficStep(vehicles, 0.025, 0.4)
      assert((leader.d - rear.d) * sign >= 7.29)
      if (i < 677) assert((n.s - leader.d) * sign > barDistance)
      if (i === 600) assert(leader.speed < 0.1)
    }
    assert((rear.d - n.s) * sign > 0, n.id)
    count++
  }

// Node has no canvas. Only stub text painting to inspect real three.js
// transforms, geometry, animated light contacts, and resource ownership.
const prior = globalThis.document
globalThis.document = {
  createElement: () => ({
    getContext: () => ({ fillRect() {}, strokeRect() {}, fillText() {} }),
  }),
}
try {
  const group = new THREE.Group()
  const mounted = mountSignals(group, turn, () => 5)
  const objects = group.children[0].children
  const lamps = objects.find((a) => a.isInstancedMesh)
  const tris = objects.reduce(
    (n, o) =>
      n +
      ((o.geometry.index?.count ?? o.geometry.attributes.position.count) / 3) *
        (o.count || 1),
    0,
  )
  assert.equal(objects.length, 3)
  assert(tris < 5000)
  mounted.update(0)
  const color = lamps.instanceColor.array.slice()
  mounted.update(17)
  assert.notDeepEqual(color, lamps.instanceColor.array)
  mounted.dispose()
  assert.equal(group.children.length, 0)
  console.log({ controlled: active.length, queues: count, triangles: tris })
} finally {
  if (prior) globalThis.document = prior
  else delete globalThis.document
}
