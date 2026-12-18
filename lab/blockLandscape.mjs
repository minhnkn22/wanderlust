import assert from 'node:assert/strict'
import { Batch } from '../src/geometry.js'
import { edges, blockAt, deckLevel, compileBlocks } from '../src/blockGraph.js'
import { streetPlanting, plantStreets } from '../src/blockLandscape.js'
import { treeSize } from '../src/builder/trees.js'

// Preserve the survey's full station scale. The sites pass excludes other
// roads, but deliberately has no lots so this estimates a worst case.
const clear = (x, z, r) => !blockAt(x, z, r)
const level = (x, z) => {
  const { edge, d } = blockAt(x, z, 6)
  return deckLevel(edge, d)
}
const sites = streetPlanting(edges, clear)
const meters = edges.reduce((sum, e) => sum + e.length, 0)
const m = new Batch(),
  solids = [],
  plants = []
plantStreets({
  edges,
  m,
  level,
  clear,
  solids,
  grove: { at: (...args) => plants.push(args) },
})
const count = (kind) => sites.filter((s) => s.kind === kind).length
for (const kind of ['tree', 'palm', 'bed', 'garden', 'hydrant', 'light'])
  assert(count(kind) > 0, kind)
assert.equal(plants.length, count('tree') + 2 * count('garden'))
assert.equal(solids.length, sites.length - count('garden') + count('bed'))
assert(m.p.every(Number.isFinite) && m.c.every(Number.isFinite))
assert(plants.every((args) => args.every(Number.isFinite)))
assert(m.p.length / 9 < meters * 5)
assert(plants.length < meters * 0.068)
const groups = Object.groupBy(sites, (s) => s.e.id.split('-')[0])
assert(Object.keys(groups).length >= 2)
for (const [id, sites] of Object.entries(groups)) {
  const palettes = new Set(sites.map((s) => s.palette.palm))
  console.log(id, sites.length, 'sites, palm weights', ...palettes)
}
for (const { x, z, radius } of solids) {
  const { edge, distance } = blockAt(x, z, 2)
  const u = distance - edge.width * 0.5
  assert(u - radius > 0.12 && u + radius < 1, edge.id)
}
for (const { e, x, z } of sites) {
  for (const n of [e.from, e.to]) {
    if (n.gate || n.edges.length !== 2)
      assert(Math.hypot(x - n.x, z - n.z) >= 13, e.id)
  }
}
console.log(
  'Upper estimate for',
  Math.round(meters),
  'm with no lot exclusions,',
  m.p.length / 9,
  'triangles,',
  plants.length,
  'grove instances and',
  solids.length,
  'solids.',
)

// Added district with its own palette and a steep grade, a 4-way junction,
// a straight split into 9 m sections, and an obstruction on one sidewalk.
function fixture(angle, x, z, reverse, tree = 2, palm = 1) {
  const c = Math.cos(angle),
    s = Math.sin(angle)
  const nodes = [],
    edges = []
  function point(id, u, v) {
    nodes.push({ id, x: x + u * c - v * s, z: z + u * s + v * c, s: 120 })
  }
  function road(from, to, width) {
    edges.push({ id: from + '~' + to, from, to, width, name: 'Market' })
  }
  for (let i = 0; i <= 12; i++) {
    point(i, i * 9, 0)
    if (i) road(i - 1, i, 8)
  }
  point('west', -210, 0)
  road('west', 0, 8)
  point('north', 0, 164)
  road(0, 'north', 13)
  point('south', 0, -178)
  road('south', 0, 13)
  if (reverse) edges.reverse()
  const graph = compileBlocks({ version: 1, nodes, edges }, [])
  const frame = (a, b) => [(a - x) * c + (b - z) * s, (b - z) * c - (a - x) * s]
  const clear = (a, b, r) => {
    const [u, v] = frame(a, b)
    return !(u < -110 && v > 0) && !graph.blockAt(a, b, r)
  }
  // `palm` is a chance per tree well. With a species id as the tree, the
  // same data-only profile plants baked trees instead of an atlas plate.
  const profile = () => ({ palm, mast: 0x123456, tree, flower: 0xed9137 })
  const plan = streetPlanting(graph.edges, clear, profile)
  const m = new Batch(),
    solids = [],
    planted = []
  plantStreets({
    edges: graph.edges,
    m,
    grove: { at: (...args) => planted.push(args) },
    level: (a, b) => 12 + 0.07 * frame(a, b)[0],
    clear,
    solids,
    profile,
  })
  if (typeof tree === 'string') {
    const wells = plan.filter((p) => p.kind === 'tree')
    assert(wells.length > 3)
    for (const well of wells) {
      assert.equal(well.type, tree)
      const stem = treeSize(tree, well.h).stem
      assert(stem > 0.2 && stem < 0.6)
      // Collision comes from the species record, not the nominal post.
      assert(solids.some((q) => q.x === well.x && q.z === well.z && q.radius === stem))
    }
    assert.equal(planted.filter((a) => a[5] === tree).length, wells.length)
    return wells.map(({ x, z, h, key }) => {
      const [u, v] = frame(x, z)
      return [Math.round(u * 1000), Math.round(v * 1000), Math.round(h * 1000), key]
    })
  }
  assert(m.p.every(Number.isFinite))
  assert(m.c.every(Number.isFinite))
  const rows = plan.map(({ x, z, kind, key }) => {
    const [u, v] = frame(x, z)
    assert(!(u < -110 && v > 0))
    assert(Math.hypot(u, v) > 13)
    if (u > 12) assert(u >= 14 && u <= 94)
    return [Math.round(u * 1000), Math.round(v * 1000), kind, key]
  })
  assert(rows.some((row) => row[0] > 15000))
  assert(rows.some((row) => row[2] === 'palm'))
  return rows
}
assert.deepEqual(fixture(0, 0, 0, false), fixture(0.732, -557031, 704244, true))
// A baked species through the same data-only profile, moved, turned and
// reordered: the same wells, heights and stems.
assert.deepEqual(
  fixture(0, 0, 0, false, 'jacaranda', 0.3),
  fixture(0.732, -557031, 704244, true, 'jacaranda', 0.3),
)
assert.equal(streetPlanting(edges, () => false).length, 0)
