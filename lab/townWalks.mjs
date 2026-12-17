import assert from 'node:assert/strict'
import { readFileSync } from 'node:fs'
import { gzipSync } from 'node:zlib'
import { along, project } from '../src/drivePath.js'
import { ridge } from '../src/highland.js'
import { crossingAt, branchAt } from '../src/townNetwork.js'
import { Batch } from '../src/geometry.js'
import { roadDistricts } from '../src/builder/roadFronts.js'
import { walkPlan, townWalk } from '../src/townWalks.js'
import source from '../src/data/roadbook.json' with { type: 'json' }
import districts from '../src/builder/roadFronts.json' with { type: 'json' }

const lookup = roadDistricts(source.markers)
const report = {}
let maxTriangles = 0
const seen = new Set()
function sample(s, side, style, origin, angle, slope) {
  const [ox, oy, oz] = origin
  const c = Math.cos(angle),
    v = Math.sin(angle)
  const frame = (d) => (w, h) => [
    ox + w * c - d * v,
    oy + d * slope + h,
    oz - w * v - d * c,
  ]
  const m = new Batch()
  const solid = townWalk(m, frame(0), frame(6), side, s, angle, style)
  const plan = walkPlan(s, side, style)
  assert.equal(m.p.length, m.c.length)
  assert(m.c.every(Number.isFinite))
  if (!plan) {
    assert.equal(m.p.length, 0)
    assert.equal(solid, null)
    return { triangles: 0 }
  }
  const { banner, well, item } = plan
  if (banner) {
    assert.equal(s % 48, side < 0 ? 24 : 0)
    assert(!well)
  }
  if (well) assert.equal(s % 18, 0)
  assert.equal(!!solid, !!item)
  if (solid) {
    seen.add(item)
    const d = side * ((solid.x - ox) * c - (solid.z - oz) * v)
    assert(9.44 - d - solid.radius > 1.3)
    assert(d - solid.radius > 7.09)
  }
  const local = []
  const eps = 1e-5
  for (let i = 0; i < m.p.length; i += 3) {
    const x = m.p[i] - ox,
      y = m.p[i + 1] - oy,
      z = m.p[i + 2] - oz
    const u = side * (x * c - z * v),
      d = -x * v - z * c
    const h = y - d * slope
    local.push(u, h, d)
    assert(Number.isFinite(u + h + d))
    if (h > 4) {
      assert(banner)
      assert(h > 4.8 && u > 6.4 && u < 7.69 && Math.abs(d) < 0.13)
    } else if (u > 9) {
      assert(well)
      assert(
        Math.abs(h - 0.108) < eps &&
          u >= 9.44 &&
          u <= 11.07 &&
          Math.abs(d) < 0.84,
      )
    } else {
      assert(solid)
      assert(
        u > 7.09 && u < 8.12 && h > -0.08 && h < 1.26 && d > 1.8 && d < 4.2,
      )
      assert(
        Math.hypot(solid.x - ox - x, solid.z - oz - z) <= solid.radius + eps,
      )
    }
  }
  maxTriangles = Math.max(maxTriangles, m.p.length / 9)
  return { item, banner, well, triangles: m.p.length / 9, local, colors: m.c }
}

const windows = [
  [75254, 'boulevard'],
  [220813, 'valley'],
  [270693, 'valley'],
  [296362, 'boardwalk'],
  [600435, 'mission'],
  [716245, 'terrace'],
  [724650, 'hotel'],
]
for (const [at, id] of windows) {
  const street = source.spans.findLast((x) => x[0] <= at)[3]
  const style = lookup(at, street, 0.5)
  assert.equal(style, districts.districts[id])
  const strip = (report[street] = {
    fixtures: 0,
    banners: 0,
    wells: 0,
    triangles: 0,
  })
  for (const side of [-1, 1]) {
    let last = -Infinity
    const start = Math.floor(at / 288) * 288
    for (let s = start; s < start + 288; s += 6) {
      const sampleAt = (origin, yaw) =>
        sample(s, side, style, origin, yaw, side * 0.066)
      const a = sampleAt([0, 0, 0], 0)
      const b = sampleAt([-412819, 152, -355670], side * 2.129)
      // Batch.pole chooses its tube facets using the world axes. Rotated
      // poles should have identical extents, budget and finishes.
      const translated = sampleAt([-402989, 100, -357732], 0)
      if (a.local)
        assert(
          a.local.every(
            (value, i) => Math.abs(value - translated.local[i]) < 1e-5,
          ),
        )
      const { local: aVertices, ...aMeta } = a
      const { local: bVertices, ...bMeta } = b
      assert.equal(aVertices?.length, bVertices?.length)
      assert.deepEqual(aMeta, bMeta)
      if (a.item) {
        assert(s - last >= 18)
        last = s
        strip.fixtures++
      }
      if (a.banner) strip.banners++
      if (a.well) strip.wells++
      strip.triangles += a.triangles
    }
  }
  assert(strip.fixtures > 5 && strip.banners > 0 && strip.triangles < 9200)
}
assert.deepEqual([...seen].sort(), ['bin', 'box', 'pot', 'rack'])
assert(maxTriangles <= 300)
const moved = roadDistricts([], {
  streets: { arcade: ['Via del Prado'] },
  centers: {},
  districts: {
    arcade: {
      trade: 0.7,
      walk: {
        sky: 0x567788,
        sun: 0xffca22,
        hill: 0xb9b290,
        base: 0x3d5776,
        items: ['box'],
      },
    },
  },
})
let count = 0
for (let s = 0; s < 600; s += 6) {
  const fixture = sample(
    s,
    1,
    moved(s, 'Via del Prado', 1),
    [121, 55, 12],
    1.22,
    0,
  )
  if (fixture.item) {
    assert.equal(fixture.item, 'box')
    count++
    const row = (x, h) => [x, h, 0]
    assert.equal(
      townWalk(new Batch(), row, row, 1, s, 0, moved(s, 'Via del Prado', 1)),
      null,
    )
  }
  assert.equal(walkPlan(s, 1, undefined), null)
}
assert(count > 8)
console.table(report)
console.log({
  maxTriangles,
  moved: count,
  gzipBytes: gzipSync(
    readFileSync(new URL('../src/townWalks.js', import.meta.url)),
  ).length,
})

// A second pass uses the curved centreline, actual grades and side arms.
// Treat every matching street as eligible, prior to the service and land masks.
const row = (s) => {
  const a = along(s)
  return (w, h) => [
    a.x + w * Math.cos(a.angle),
    ridge.height(s) + h,
    a.z - w * Math.sin(a.angle),
  ]
}
let candidates = 0,
  minEdge = Infinity,
  maxEdge = 0
const sink = { tri() {}, quad() {}, box() {}, pole() {} }
for (const [at] of windows) {
  let visits = 0
  for (let s = Math.floor((at - 750) / 6) * 6; s < at + 750; s += 6) {
    if (crossingAt(s + 3, 6)) continue
    const span = source.spans.findLast((x) => x[0] <= s)
    const style = lookup(s, span[3], 0.5)
    for (const side of [-1, 1]) {
      const solid = townWalk(
        sink,
        row(s),
        row(s + 6),
        side,
        s,
        along(s).angle,
        style,
      )
      if (!solid) continue
      visits++
      const { x, z, radius } = solid
      assert(!branchAt(s, x, z, radius), 'Furniture in a side street at ' + s)
      const { d } = project(x, z, s)
      minEdge = Math.min(minEdge, d - radius)
      maxEdge = Math.max(maxEdge, d + radius)
    }
  }
  assert(visits > 10)
  candidates += visits
}
assert(minEdge > 7.09 && maxEdge < 8.17)
console.log({ candidates, minEdge, maxEdge })

// Graph walks share the existing pedestrian clock and conversation pool.
import {
  edges,
  deckLevel,
  blockAt,
  localIndex,
  compileBlocks,
} from '../src/blockGraph.js'
import { lotHit } from '../src/townBlocks.js'
import { blockWalks, localWalks, strollAt } from '../src/streetPaths.js'
import { plantStreets } from '../src/blockLandscape.js'
const walks = new Set()
for (const edge of edges) {
  for (const n of [edge.from, edge.to])
    for (const path of localWalks(n.x, n.z)) walks.add(path)
}
const solids = []
plantStreets({
  edges,
  level: () => 0,
  clear: (x, z, r) => !blockAt(x, z, r),
  solids,
  m: sink,
  grove: { at() {} },
})
const obstacles = localIndex(solids, ({ x, z }) => [x, z, x, z], 2)
const roads = new Set()
const ids = new Set()
for (const path of walks) {
  assert(path.a.name && path.main && !ids.has(path.id))
  ids.add(path.id)
  roads.add(path.main)
  assert(path.start >= 14 && path.end <= path.a.length - 14)
  const a = path.a
  for (let d = path.start; d <= path.end; d += 0.25) {
    const x = path.x + d * a.dx,
      z = path.z + d * a.dz
    assert(!lotHit(x, z, 0.7, path.s), path.id)
    assert(!blockAt(x, z, 1.1), path.id)
    for (const obstacle of obstacles(x, z)) {
      assert(
        Math.hypot(obstacle.x - x, obstacle.z - z) > obstacle.radius + 0.44,
        path.id,
      )
    }
  }
  for (const t of [0, 1, 7, 39, 87]) {
    const at = strollAt(path, t)
    const d = (at.x - path.x) * a.dx + (at.z - path.z) * a.dz
    assert(Math.abs(at.y - (deckLevel(a, d) + 0.12)) < 1e-6)
    assert(localWalks(at.x, at.z).includes(path))
  }
}
assert(walks.size > 50 && roads.size >= 2)
function localFixture(angle, x, z) {
  const a = compileBlocks(
    {
      version: 1,
      nodes: [
        { id: 'a', x, z, s: 20 },
        {
          id: 'b',
          x: x + 130 * Math.cos(angle),
          z: z + 130 * Math.sin(angle),
          s: 88,
        },
      ],
      edges: [{ id: 'test', name: 'New street', from: 'a', to: 'b', width: 8 }],
    },
    [],
    (n) => n.s * 0.04,
  ).edges[0]
  const paths = blockWalks(
    a,
    'Coast road',
    (u, v) => Math.abs((u - x) * a.dx + (v - z) * a.dz - 65) > 4.1,
  )
  assert(paths.length === 4)
  assert(paths.every((path) => path.end < 61 || path.start > 69))
  return paths.map((path) => [
    path.seed,
    path.id,
    path.start,
    path.end,
    strollAt(path, 31).y,
  ])
}
const fixed = localFixture(0, 0, 0)
const movedBlock = localFixture(1.28, 210543, -532560)
for (const [i, path] of fixed.entries()) {
  assert.deepEqual(path.slice(0, 4), movedBlock[i].slice(0, 4))
  assert(Math.abs(path[4] - movedBlock[i][4]) < 1e-6)
}
console.log(
  walks.size,
  'connected sidewalk walks with directions to',
  roads.size,
  'main streets',
)
