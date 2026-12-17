import assert from 'node:assert/strict'
import { bay } from '../src/bayRoute.js'
import { chain, compileCliff } from '../src/cliffRoute.js'
import { bayBlocked } from '../src/bayFootprint.js'
import { cliffMix, podPose } from '../src/cliffMotion.js'
import { inlet, paddlePose, bayAudio } from '../src/bayMotion.js'
import { pathWalks, pathPose } from '../src/cliffWalks.js'
import book from '../src/builder/bayLife.json' with { type: 'json' }
import rocks from '../src/builder/bayCoast.json' with { type: 'json' }
import raw from '../src/builder/bayRoad.json' with { type: 'json' }

const recipe = book.sites[bay.id]
const spec = inlet(bay)
const delta = (p, q) => Math.hypot(p.x - q.x, p.z - q.z)
const ledger = bay.rocks.map((r) => chain(r))
const margins = { shore: Infinity, terrain: Infinity, pair: Infinity, speed: 0 }
const stack = rocks.seaStacks.map(([x, z]) => ({ x, z }))
function clear(p, depth) {
  const offshore = -bay.shore(p.x, p.z)
  assert(offshore > depth, JSON.stringify({ p, offshore }))
  const d = Math.min(
    ...ledger.map((r) => r.nearest(p.x, p.z).dist),
    ...stack.map((r) => delta(p, r)),
  )
  margins.terrain = Math.min(d, margins.terrain)
  assert(d > 7, JSON.stringify({ p, d }))
}
for (const p of spec.rocks) clear(p, 21)
for (const p of spec.moorings) clear(p, 45)
for (const p of spec.pods)
  for (let i = 0; i < 3; i++)
    for (let t = 0; t < 97; t += 1.2) clear(podPose(p, i, t), 45)
for (const origin of spec.trails) {
  for (let i = 0; i < 2; i++) {
    let prev
    for (let n = 0; n < 1200; n++) {
      const t = n / 10,
        p = paddlePose(bay, origin, i, t, 0.76)
      for (const v of Object.values(p)) assert(Number.isFinite(v))
      if (prev) margins.speed = Math.max(margins.speed, delta(p, prev) * 10)
      prev = p
      const other = paddlePose(bay, origin, 1 - i, t)
      margins.pair = Math.min(margins.pair, delta(p, other))
      if (n % 9 === 0) {
        clear(p, 30)
        margins.shore = Math.min(margins.shore, -bay.shore(p.x, p.z))
        for (const q of [...spec.moorings, ...spec.rocks])
          assert(delta(p, q) > 16)
        for (const q of rocks.sets)
          assert(Math.hypot(p.x - q.center[0], p.z - q.center[1]) > 70)
      }
    }
  }
}
assert(margins.pair > 4.5 && margins.speed < 2.37)
for (const [group, radius] of [
  [spec.trails, 208],
  [spec.rocks, 206],
  [spec.pods, 241],
])
  for (const a of group)
    for (const b of group) if (a !== b) assert(delta(a, b) > radius * 2)

for (const low of [false, true]) {
  const rows = pathWalks(bay, low, spec.walks)
  let step = 0
  assert.deepEqual(rows, pathWalks(bay, low, spec.walks.toReversed()))
  for (const row of rows) {
    let prior
    for (let i = 0; i < 751; i++) {
      const p = pathPose(bay, row, i * 0.2),
        q = bay.roadAt(p.x, p.z)
      assert(q.u > 5 && q.u < 7.45)
      assert(!bayBlocked(bay, p.x, p.z, 0.38))
      for (const d of bay.tour.seats)
        if (Math.abs(d - p.d) < 1.4) assert(8.3 - p.u > 0.9)
      if (prior) step = Math.max(step, delta(p, prior))
      prior = p
    }
    for (const u of [5.1, 5.85, 6.6, 7.35]) {
      const p = pathPose(bay, row, 4)
      const q = pathPose(bay, row, 4, { d: p.d, u, dist: u })
      assert(Math.abs(q.u - u) > 0.7)
    }
  }
  console.log({ low, actors: rows.length, step })
  assert(step < 1.1)
}

for (let d = 0; d < bay.length; d += 9) {
  const { x, z } = bay.at(d, 6.25)
  const a = bayAudio(bay, x, z, 20, 0.4, 0.56),
    b = bayAudio(bay, x, z, 20, 0.4, 0.56 + Math.PI)
  assert(Math.abs(a.seaPan) <= 1 && Math.abs(a.seaPan + b.seaPan) < 1e-6)
  assert.deepEqual(a.surf, b.surf)
  assert(Object.values(a.surf).every((v) => Number.isFinite(v) && v >= 0))
  const orig = cliffMix(bay, x, z, 20, 0.4, 0.56)
  assert.equal(a.distance, orig.distance)
  if (d < 6400) assert(a.surf.crash <= 0.25 * orig.surf.crash)
  if (d > 9100) assert.equal(a.surf.exposure, 1)
}
const translate = ([x, z]) => [x - 63, z + 274]
const moved = compileCliff(
  {
    ...raw,
    road: raw.road.map(translate),
    coast: raw.coast.map(translate),
    closure: raw.closure.map(translate),
    points: Object.fromEntries(
      Object.entries(raw.points).map(([k, v]) => [k, translate(v)]),
    ),
  },
  { x: bay.anchor.x + 63, z: bay.anchor.z - 274, s: bay.s },
)
const variant = {
  ...recipe,
  rocks: recipe.rocks.toReversed(),
  trails: recipe.trails.toReversed(),
  walks: recipe.walks.toReversed(),
}
for (const p of inlet(moved, variant).trails) {
  const q = spec.trails.find((r) => r.id === p.id)
  const a = paddlePose(moved, p, 1, 47),
    b = paddlePose(bay, q, 1, 47)
  assert(Math.hypot(a.x - b.x + 63, a.z - b.z - 274, a.y - b.y) < 1e-6)
}
for (const bad of [
  { exposure: [4, 2] },
  { trails: [...recipe.trails, recipe.rocks[0]] },
  { rocks: [['x', 'missing', 0, 0, 0, 1]] },
])
  assert.throws(() => inlet(bay, { ...recipe, ...bad }))
console.log('Monterey inlet and shifted layout', margins)
