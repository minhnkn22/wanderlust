import assert from 'node:assert/strict'
import {
  nodes,
  edges,
  blockStart,
  blockAt,
  deckLevel,
  blockLevel,
  compileBlocks,
  setback,
} from '../src/blockGraph.js'
import { townParking } from '../src/curbBays.js'
import { lotHit } from '../src/townBlocks.js'

// Verify the deck/contact contract independently of the live tile loader.
// Rotate the turn, move it to a different quadrant, and reverse bake order.
for (const move of [false, true]) {
  const nodes = [
    [-32, 0],
    [0, 0],
    [0, 90],
  ].map(([a, b], id) => ({
    x: move ? 134791 - b : a,
    z: move ? -93572 + a : b,
    id,
    s: 200 + id * 50,
  }))
  const edges = [0, 1].map((id) => ({
    from: id,
    to: id + 1,
    id: 'leg' + id,
    name: 'Pine',
    width: 9,
  }))
  const pack = { version: 1, nodes, edges }
  if (move) {
    nodes.reverse()
    edges.reverse()
  }
  const graph = compileBlocks(pack, [], (v) => v.id * 1.4)
  for (const e of graph.edges) {
    const mid = graph.blockAt((e.from.x + e.to.x) / 2, (e.from.z + e.to.z) / 2)
    assert.equal(mid.edge, e)
    assert(Math.abs(mid.s - e.from.s - 25) < 1e-6)
    const joint = e.from.id === 1 ? e.from : e.to
    const pad = setback(joint, e)
    assert(pad > 0)
    assert.equal(
      deckLevel(e, e.to === joint ? e.length - pad * 0.5 : pad * 0.5),
      1.4,
    )
  }
  assert.throws(
    () => compileBlocks({ ...pack, edges: [...edges, edges[0]] }, []),
    /Invalid street edge/,
  )
  assert.throws(
    () => compileBlocks({ ...pack, nodes: nodes.slice(1) }, []),
    /Invalid street edge/,
  )
  assert.throws(() => compileBlocks({ ...pack, version: 0 }, []), /Unsupported/)
}
const parking = townParking()
let starts = 0,
  worst = 0
for (const edge of edges) {
  const { from, to } = edge
  assert.equal(deckLevel(edge, 0), from.y)
  assert.equal(deckLevel(edge, edge.length), to.y)
  for (const sign of [1, -1]) {
    const key = sign === 1 ? edge.id : to.id + '~' + from.id
    const at = blockStart(key)
    if (edge.length < 25) {
      assert(!at)
      continue
    }
    assert(at && at.name === edge.name)
    const spot = blockAt(at.x, at.z)
    assert(spot.edge === edge && Math.sign(spot.u) === sign)
    assert(Math.abs(Math.cos(at.angle - edge.angle) - sign) < 1e-6)
    for (let r = -1.38; r <= 1.39; r += 1.38) {
      const x = at.x + r * edge.dx,
        z = at.z + r * edge.dz
      assert(!lotHit(x, z, 1.09, at.s), key)
      assert(!parking.parkedBlocked(x, z, 1.09), key)
    }
    starts++
  }
  for (let d = 0; d <= edge.length; d += 0.5)
    for (const u of [1.7, -1.7]) {
      const x = from.x + d * edge.dx - u * edge.dz,
        z = from.z + d * edge.dz + u * edge.dx
      const gap = Math.abs(blockLevel(x, z) - 0.022 - deckLevel(edge, d))
      assert(gap < 0.19, edge.id + ' gap ' + gap)
      worst = Math.max(worst, gap)
    }
}
for (const n of nodes) if (n.gate) assert(n.gate.a.connected)
assert.equal(blockStart('unmapped'), undefined)
console.log({ starts, worstDeckErrorMetres: worst })

// A second four-way intersection, rotated and translated relative to the
// survey. Both approaches have to stop at the crosswalk with no diagonal
// concrete ledge in the carriageway.
import {
  straightCorner,
  cornerRow,
  cornerOffset,
  townNodes,
} from '../src/townNetwork.js'
const bend = townNodes.find((n) => n.bend && n.arms.length === 2)
for (const turn of [0, 0.74]) {
  const n = {
    ...bend,
    x: bend.x + 3 * turn,
    z: bend.z - 46 * turn,
    entries: bend.entries.map((e) => ({ ...e, angle: e.angle + turn })),
  }
  const side = straightCorner(n, 1) ? 1 : -1
  assert(!straightCorner(n, -side))
  for (const ds of [-16, -10, 10, 16]) {
    const transform = cornerRow(n, n.s + ds, (_, h) => [0, h, 0])
    const [x, y, z] = transform(side * 6.87, 0.09)
    assert.equal(y, 0.09)
    assert(Math.abs(cornerOffset(n, x, z) - 6.87) < 1e-5)
  }
}
