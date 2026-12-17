import assert from 'node:assert/strict'
import { townNodes } from '../src/townNetwork.js'
import { edges } from '../src/blockGraph.js'
import { along } from '../src/drivePath.js'
import { townLots } from '../src/townBlocks.js'
import {
  streetGuide,
  onBranch,
  blocksInView,
  chartBuildings,
  townIndex,
  paintTown,
} from '../src/townChart.js'

const tile = townNodes.find((x) => x.id === 'cross-220813')
const view = {
  x: tile.x,
  z: tile.z,
  cx: 175,
  cy: 240,
  w: 350,
  h: 415,
  angle: Math.PI * 0.5,
  day: true,
  scale: 1.5,
  reach: 220,
}
const local = blocksInView(view)
assert(local.nodes.includes(tile))
assert(local.lots.length)
for (const lot of local.lots) assert(townLots.includes(lot))
assert.deepEqual(blocksInView({ ...view, scale: 0.002 }), {
  edges: [],
  nodes: [],
  lots: [],
})
assert.equal(blocksInView({ ...view, scale: 0.12 }).lots.length, 0)
assert(blocksInView({ ...view, scale: 0.12 }).nodes.length)
assert(!onBranch(tile))
const move = (t) => ({ ...t, x: t.x + 570000, z: t.z + 540123 })
const a = tile.arms[1]
const locate = (n, d) => ({ ...n, x: n.x + d * a.dx, z: n.z + d * a.dz })
assert.equal(onBranch(locate(tile, 46)).a.name, a.name)
assert(!onBranch(locate(tile, a.length + 11)))
const moved = townIndex(
  townNodes.toReversed().map(move),
  townLots.toReversed().map(move),
  edges.toReversed().map((e) => ({ ...e, from: move(e.from), to: move(e.to) })),
)
const ids = (items) => items.map((t) => t.id).sort()
for (const key of ['nodes', 'lots', 'edges'])
  assert.deepEqual(ids(local[key]), ids(moved(move(view))[key]))
assert.deepEqual(moved(view), { nodes: [], lots: [], edges: [] })
assert.equal(
  blocksInView({ ...view, ...locate(tile, 76), reach: 8 }).nodes.includes(tile),
  true,
)
const [b] = local.lots
const source = [
  [b.x, b.z, 14, 14, 0, 0, b.s],
  [1, 1, 2, 2, 0, 0, 1],
]
assert.deepEqual(chartBuildings(source), [source[1]])
assert.equal(chartBuildings(source), chartBuildings(source))
const calls = {}
const probe = new Proxy(
  {},
  {
    get:
      (_, key) =>
      (...args) => {
        for (const n of args)
          if (typeof n === 'number') assert.ok(Number.isFinite(n))
        calls[key] = (calls[key] || 0) + 1
      },
  },
)
paintTown(probe, view, streetGuide(locate(tile, 46)))
assert.equal(calls.fill, local.lots.length)
assert(calls.fillText > 0 && calls.setLineDash === 2)
assert.equal(calls.save, calls.restore)
const quiet = {}
paintTown(quiet, { ...view, scale: 0.001 })
assert.deepEqual(quiet, {})
console.log('Mapped streets and parcel overlays', calls)

// Inspect the canvas orientation after the follow map has turned.
// A street name must remain parallel to its road and readable.
for (const angle of [0, 0.48, Math.PI / 2, 2.95, -1.3, -2.9]) {
  const rotations = []
  const c = new Proxy(probe, {
    get: (obj, k) => (k === 'rotate' ? (r) => rotations.push(r) : obj[k]),
  })
  paintTown(c, { ...view, angle })
  assert(rotations.length)
  for (const r of rotations) {
    assert(Math.cos(r + angle) >= -1e-8)
    assert(
      [...local.edges, ...local.nodes.flatMap((n) => n.arms)].some(
        (a) => Math.abs(Math.sin(r - Math.atan2(a.dz, a.dx))) < 1e-8,
      ),
    )
  }
}

// Both ends may lie outside even a large viewport. The spatial index must
// still pick the street, independent of edge direction and the stream origin.
const crossing = {
  id: 'test',
  length: 720,
  width: 9,
  from: { x: 360, z: 0 },
  to: { x: -360, z: 0 },
}
const synthetic = townIndex([], [], [crossing])
for (const scale of [0.12, 1.5]) {
  const base = { x: 0, z: 0, reach: 50, scale }
  assert.deepEqual(synthetic(base).edges, [crossing])
  assert.deepEqual(synthetic(move(base)).edges, [])
}

// A cached return path may already be several turns behind us. Preserve
// the next bend and drop the origin without mutating the steering plan.
const points = [
  { x: 100, z: 0 },
  { x: 100, z: 40 },
  { x: 200, z: 40 },
  { x: 200, z: 55 },
]
const gate = { n: { x: 200, z: 70, s: tile.s }, a }
const middle = { x: 175, z: 40, s: tile.s }
const trace = streetGuide(middle, null, 1, { gate, points })
assert.deepEqual(trace.line.slice(0, 10), [
  175,
  40,
  200,
  40,
  200,
  55,
  200,
  70,
  along(tile.s).x,
  along(tile.s).z,
])
assert.equal(points.length, 4)

// Probe every street in both directions. The paint trace must end at the
// selected entrance, even when the nearest highway station is a block away.
assert(local.edges.length)
let shifted = 0
for (const edge of edges) {
  const x = (edge.from.x + edge.to.x) / 2,
    z = (edge.from.z + edge.to.z) / 2
  const s = (edge.from.s + edge.to.s) / 2
  for (const dir of [1, -1]) {
    const p = { x, z, s, angle: edge.angle + (dir < 0 ? Math.PI : 0) }
    const guide = streetGuide(p, { s: s + dir * 1000 })
    assert.equal(guide.name, edge.name || 'Local street', edge.id)
    assert.deepEqual(guide.line.slice(0, 2), [x, z])
    const entrance = along(guide.station)
    assert.deepEqual(guide.line.slice(-2), [entrance.x, entrance.z])
    if (Math.abs(s - guide.station) > 30) shifted++
    const scale = dir > 0 ? 1.5 : 0.12
    const townView = { ...view, x, z, scale, day: dir > 0, reach: 300 / scale }
    assert(blocksInView(townView).edges.includes(edge))
    const trace = []
    let drawn
    const mock = new Proxy(probe, {
      get: (obj, k) => {
        if (k === 'beginPath')
          return () => {
            trace.length = 0
          }
        if (k === 'lineTo') return (x, z) => trace.push(x, z)
        if (k === 'setLineDash')
          return (d) => {
            if (d.length) drawn = trace.slice()
          }
        return obj[k]
      },
    })
    paintTown(mock, townView, guide)
    assert.deepEqual(drawn, guide.line)
  }
}
assert(shifted > 0)
console.log(
  'Street names and highway return lines',
  edges.length,
  'streets,',
  shifted,
  'routes to an alternate station',
)
