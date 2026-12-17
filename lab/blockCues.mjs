import assert from 'node:assert/strict'
import { edges } from '../src/blockGraph.js'
import { blockCues } from '../src/blockCues.js'
import { townNodes } from '../src/townNetwork.js'

// A through-road cue should remain untouched when no side road is involved.
const highway = { goal: { s: 100 }, next: { label: 'Continue' } }
blockCues(highway, { s: 0, x: 5, z: 5, angle: 0 }, 1)
assert.deepEqual(highway, { goal: { s: 100 }, next: { label: 'Continue' } })
blockCues(null, { s: 0, x: 5, z: 5, angle: 0 }, 1)

// Approach from the east, with the player partway down a cached route.
// Reorder and move the fixture. The outbound name follows the destination,
// not the approach that is nearest or first in the list.
const entries = [
  { dir: -1, angle: 0, name: 'North road' },
  { dir: 1, angle: Math.PI, name: 'South road' },
]
for (const dir of [1, -1]) {
  const x = dir * 1200,
    z = dir * 1600,
    s = 10000
  const p = { x: x + 55, z, s, angle: Math.PI / 2 }
  const gate = {
    n: { x, z, s, entries: dir < 0 ? entries : entries.toReversed() },
    a: { name: 'Synthetic' },
  }
  const path = {
    points: [
      { x: x + 120, z },
      { x: x + 40, z },
    ],
    gate,
  }
  const nav = {
    goal: { s: s + dir * 500 },
    line: [1, 2, 3, 4],
    then: { label: 'stale' },
  }
  blockCues(nav, p, dir, path)
  assert.equal(nav.next.kind, dir > 0 ? 'right' : 'left')
  assert.equal(nav.next.label, dir > 0 ? 'North road' : 'South road')
  assert(Math.abs(nav.next.d - 55) <= 3)
  assert.equal(nav.total, 555)
  assert.equal(nav.then, null)
  assert.deepEqual(nav.line, [1, 2, 3, 4])
  assert.deepEqual(nav.street.line.slice(0, 4), [x + 55, z, x + 40, z])
  blockCues(nav, { ...p, angle: -Math.PI / 2 }, dir, {
    ...path,
    plan: [{ gear: -1 }],
  })
  assert.equal(nav.next.kind, 'uturn')
  assert.equal(nav.next.label, 'Reverse')
}

// An original street with no block connection still gets a merge cue.
const old = townNodes.find((n) => !n.bend && n.arms.some((a) => a.length > 40))
const a = old.arms.find((a) => a.length > 40)
const nav = { goal: { s: old.s + 400 } }
blockCues(
  nav,
  {
    s: old.s,
    x: old.x + 32 * a.dx,
    z: old.z + 32 * a.dz,
    angle: a.angle + Math.PI,
  },
  1,
)
assert.equal(nav.street.station, old.s)
assert.equal(
  nav.next.label,
  old.entries.find((e) => e.dir === -1).name || 'Highway 1',
)

const counts = {}
let chained = 0
for (const e of edges) {
  const s = (e.from.s + e.to.s) / 2
  for (const dir of [1, -1]) {
    const p = {
      x: (e.from.x + e.to.x) / 2,
      z: (e.from.z + e.to.z) / 2,
      s,
      angle: e.angle + (dir < 0 ? Math.PI : 0),
    }
    const plan = { goal: { s: s + dir * 2000 } }
    blockCues(plan, p, dir)
    assert(plan.next.label?.trim() && plan.next.d >= 0, e.id)
    assert(Number.isFinite(plan.total) && plan.next.d < plan.total)
    counts[plan.next.kind] = (counts[plan.next.kind] || 0) + 1
    if (plan.then) {
      chained++
      assert(
        plan.then.label?.trim() &&
          plan.then.d > plan.next.d &&
          plan.then.d - plan.next.d < 160,
      )
    }
  }
}
assert(counts.left && counts.right && chained)
console.log('Side-road turn guidance', counts, chained, 'follow-up turns')
