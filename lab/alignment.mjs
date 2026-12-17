import assert from 'node:assert/strict'
import { readFileSync } from 'node:fs'
import { inflateSync } from 'node:zlib'
import { align, alignDeck } from '../src/alignment.js'
import road from '../src/data/road.json' with { type: 'json' }
import refined from '../src/data/refined.json' with { type: 'json' }
import profile from '../src/data/coastal.json' with { type: 'json' }
import { ridge } from '../src/highland.js'
import { nearestPad } from '../src/lodges.js'
import { roadGrid } from '../src/roadSurvey.js'

const bytes = (name) => inflateSync(readFileSync('src/assets/' + name + '.bin'))
const buf = bytes('coastal')
const grid = roadGrid(
  profile,
  new Int16Array(buf.buffer, buf.byteOffset, buf.length / 2),
  bytes('cover'),
)

// Two independent patches share a vertex and arrive in reverse order.
// Their new physical lengths do not shift or duplicate the anchor.
const route = [
  [-10, 20, 30],
  [0, 20, 30],
  [10, 20, 30],
  [20, 20, 30],
  [30, 20, 30],
]
const sample = align(route)
const north = {
  start: 20,
  end: 30,
  nodes: [sample[2], [15, 19, 29, 25], sample[3]],
}
const south = {
  start: 0,
  end: 20,
  nodes: [sample[0], [-4, 22, 31, 6], sample[2]],
}
const joined = align(route, { alignments: [north, south] })
assert.deepEqual(joined, [...south.nodes, ...north.nodes.slice(1), sample[4]])
joined[1][0] += 5
joined[0][1] += 1
assert.equal(south.nodes[1][0], -4)
assert.equal(route[0][1], 20)
assert.throws(() => align(route, { alignments: [south, south] }))
for (const point of [
  [1, 10, -12, 4],
  [1, 10, 3, 20],
  [-10, 20, 1, 4],
  [NaN, 2, 3, 4],
]) {
  const patch = { ...south, nodes: [sample[0], point, sample[2]] }
  assert.throws(() => align(route, { alignments: [patch] }))
}
const base = { profile: [3, 7, 6, 9], spacing: 10 }
const patch = { ...south, deck: { start: 0, step: 10, heights: [3, 9, 6] } }
assert.deepEqual(alignDeck(base, { alignments: [patch] }).profile, [3, 9, 6, 9])
assert.equal(base.profile[1], 7)
patch.deck.heights[2]++
assert.throws(() => alignDeck(base, { alignments: [patch] }))

const original = align(road.points)
const active = align(road.points, refined)
assert.deepEqual(original.at(-1), active.at(-1))
const outside = ([, , , s]) =>
  !refined.alignments.some(({ start, end }) => s > start && s < end)
assert.deepEqual(original.filter(outside), active.filter(outside))
assert.equal(
  road.points.every((p) => p.length === 3),
  true,
)
for (const { start, end, nodes } of refined.alignments) {
  let maxTurn = 0,
    grade = 0,
    length = 0
  for (let i = 1; i < nodes.length; i++) {
    const [x, z, coast, s] = nodes[i]
    const [u, v, , station] = nodes[i - 1]
    const h = Math.hypot(x - u, z - v)
    length += h
    assert(h / (s - station) > 0.98 && h / (s - station) < 1.025)
    assert(coast > 25)
    for (const w of [-420, 0, 420])
      assert(
        Number.isFinite(
          grid.ground(x + ((z - v) * w) / h, z - ((x - u) * w) / h),
        ),
      )
    if (i >= 2) {
      const [a, b] = nodes[i - 2]
      const c =
        ((x - u) * (u - a) + (z - v) * (v - b)) / (h * Math.hypot(u - a, v - b))
      maxTurn = Math.max(maxTurn, Math.acos(Math.min(1, c)))
    }
  }
  for (let s = start - 60; s < end + 60; s += 2)
    grade = Math.max(grade, Math.abs(ridge.grade(s)))
  assert(grade < 0.07001 && maxTurn < 0.21)
  console.log({ start, end, length, maxTurn, grade })
}

// The dedicated highland survey owns elevation for the second reach.
// A 20 m DEM pixel can sample the downslope instead of the road bench.
const local = refined.alignments.filter(
  ({ start, end }) => ridge.active(start) && ridge.active(end),
)
assert(local.length > 0)
for (const { start, end, nodes, deck } of local) {
  assert.equal(deck, undefined)
  // No service apron or access is moved at the northern tie.
  const pad = nearestPad(end)
  assert(pad - end > 60)
  assert.equal(ridge.grade(pad), 0)
  const bracket = (route) => {
    const i = route.findIndex((p) => p[3] >= pad)
    return route.slice(i - 1, i + 1)
  }
  assert.deepEqual(bracket(active), bracket(original))
  let gap = 0
  for (let i = 1; i < nodes.length; i++) {
    const [x, z, , s] = nodes[i],
      [x0, z0] = nodes[i - 1]
    const len = Math.hypot(x - x0, z - z0)
    assert(ridge.textureFrame(x, z).every(Number.isFinite))
    gap = Math.max(gap, ridge.height(s) - ridge.terrain(x, z))
    for (const side of [-1, 1]) {
      const d = ridge.width(s)
      const h = ridge.surface(
        x + (side * d * (z - z0)) / len,
        z - (side * d * (x - x0)) / len,
        { s, d, side },
        0,
      )
      assert(Math.abs(h - ridge.height(s) + 0.22) < 0.001)
    }
  }
  console.log({ start, end, deepestFill: gap })
}
