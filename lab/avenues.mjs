import assert from 'node:assert/strict'
import { intersection, avenueFlow } from '../src/avenueFlow.js'
import { lanePath, startTown, stepTown, pose } from '../src/townDrive.js'
import { clearanceHit } from '../src/recovery.js'
import spec from '../src/builder/districts/sm.json' with { type: 'json' }
import lines from '../src/builder/lanes/sm.json' with { type: 'json' }

const dist = (a, b) => Math.hypot(a.x - b.x, a.z - b.z)
for (const bearing of [0, 1.24, -2.78]) {
  const node = intersection({
    ...spec.avenues.intersections[0],
    center: [-91, 132],
    bearing,
    offset: 0,
  })
  const path = lanePath([45, -60].map((z) => ({ ...node.world(0, z), w: 13 })))
  const p = { ...pose(path, 0), speed: 8 }
  const town = startTown(path, p)
  node.update(11.5)
  assert(node.approach(p)?.lamp === 'amber')
  assert(!node.approach({ ...p, ...node.world(2.6, 14) }))
  assert(!node.approach({ ...p, ...node.world(2.6, 4) }))
  const start = node.person
  node.update(28, [node.world(1, node.line)])
  assert(!node.crossing)
  node.update(node.cycle)
  assert(dist(node.person, start) < 0.001)
  let waited = 0,
    walked = 0
  for (let i = 0; i < 40 * 45; i++) {
    node.update(node.cycle + 13 + i / 40, [p])
    assert(node.lights.includes('red'))
    if (node.crossing) {
      assert.deepEqual(node.lights, ['red', 'red'])
      assert(dist(p, node.person) > 4)
      walked++
    }
    const state = stepTown(town, p, 0.025, {
      limit: 10,
      clear: () => true,
      busy: () => false,
      intersection: node.approach,
    })
    assert(!town.rescue)
    if (state === 'signal' && p.speed < 0.1) waited++
    if (state === 'arrived') break
  }
  assert(waited > 500 && walked > 395)
  assert(dist(p, path.at(-1)) < 0.17)
}
const sim = avenueFlow(spec.avenues, lines)
assert.equal(sim.paths.length, spec.avenues.routes.length * 2)
assert.equal(sim.nodes.length, spec.avenues.intersections.length)
for (const n of sim.nodes) {
  const focus = { ...n.world(2.3, 13), angle: n.bearing }
  const advance = (density) =>
    sim.update(0.05, focus, focus, density, false, 0.2)
  sim.clear()
  advance(2)
  assert.equal(sim.fleet.filter(Boolean).length, 10)
  const first = sim.fleet.map((v) => ({ ...v }))
  let walked = false
  for (let i = 0; i < 1200; i++) {
    advance(2)
    const cars = sim.fleet.filter(Boolean)
    assert(cars.length <= 10)
    for (const [j, v] of cars.entries()) {
      assert(clearanceHit(focus, v) <= 0)
      for (const w of cars.slice(j + 1)) assert(clearanceHit(v, w) <= 0)
      if (n.crossing) assert(dist(n.person, v) >= 2.99)
    }
    if (n.crossing) walked = true
    if (i === 99) assert(cars.some((v, k) => dist(v, first[k]) > 7))
  }
  assert(walked, n.id)
  advance(1)
  assert(sim.fleet.length <= 4)
  advance(0)
  assert.equal(sim.fleet.length, 0)
}
console.log(
  `Avenues · three rotated fixtures, ${sim.nodes.length} mapped junctions, signal holds, crossings, clearance and density passed`,
)
