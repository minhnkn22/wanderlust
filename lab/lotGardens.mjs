import assert from 'node:assert/strict'
import { registerHooks } from 'node:module'
import { Batch } from '../src/geometry.js'
import { townLots, lotHit } from '../src/townBlocks.js'
import { blockAt } from '../src/blockGraph.js'
import { branchAt } from '../src/townNetwork.js'
import {
  gardenIndex,
  gardenPoint,
  gardenFront,
} from '../src/builder/lotGardens.js'
import tenants from '../src/data/townTenants.json' with { type: 'json' }

// Leave the browser's texture loader dormant, count the common grove calls
// and exercise the same geometry generator with a Three.js Batch.
const hooks = registerHooks({
  resolve(specifier, ctx, next) {
    if (
      specifier === './chaparral.js' &&
      ctx.parentURL.endsWith('/lotGardens.js')
    )
      return {
        url: 'data:text/javascript,export const grove=null',
        shortCircuit: true,
      }
    return next(specifier, ctx)
  },
})
const { dressGarden } = await import('../src/lotGardens.js')
hooks.deregister()
const forbidden = new Set(
  Object.keys(tenants.byId).filter((id) =>
    tenants.byId[id].some((t) => t.type === 'cafe'),
  ),
)
const index = gardenIndex(townLots, forbidden),
  backwards = gardenIndex(townLots.toReversed(), forbidden)
const signature = (f) => [
  f.edge.id,
  f.id,
  f.side,
  f.left,
  f.right,
  f.seed,
  f.beds,
  f.walks,
]
const frames = townLots.flatMap(index)
assert.deepEqual(
  frames.map(signature),
  townLots.flatMap(backwards).map(signature),
)
const tally = new Map()
let worst = 0,
  high = 0,
  low = 0,
  plants = 0,
  beds = 0,
  trees = 0,
  walks = 0
for (const f of frames) {
  const id = f.edge.id,
    town = id.split('-')[0]
  assert(!forbidden.has(f.id))
  if (!tally.has(town)) tally.set(town, [0, 0, 0])
  const info = tally.get(town)
  beds += f.beds.length
  walks += f.walks.length
  info[0] += f.beds.length
  info[1] += f.walks.length
  for (const bed of f.beds) {
    if (bed.tree) {
      trees++
      info[2]++
    }
    assert(bed.start >= 3.5 && bed.back <= 12)
    for (const u of f.walks) assert(u < bed.l - 1.33 || u > bed.r + 1.33)
    for (let u = bed.l; u < bed.r; u += 0.5)
      for (let v = bed.start; v < bed.back; v += 0.5) {
        const [x, y, z] = gardenPoint(f, u, v)
        assert(Number.isFinite(y))
        assert(!lotHit(x, z, 0.15), f.id)
        const hit = blockAt(x, z, 15)
        assert(hit.distance - hit.edge.width * 0.5 >= 3.49, f.id)
        assert(!branchAt(hit.s, x, z, 2.62))
      }
  }
  for (const budget of [false, true]) {
    const mesh = new Batch()
    dressGarden(
      mesh,
      {
        at: (...args) => {
          assert(args.every(Number.isFinite))
          if (!budget) plants++
        },
      },
      f,
      budget,
    )
    assert(mesh.p.every(Number.isFinite))
    assert.equal(mesh.p.length, mesh.c.length)
    const tris = mesh.p.length / 9
    if (!budget) {
      high += tris
      worst = Math.max(worst, tris)
    } else low += tris
  }
}
for (const row of tally.values()) assert(row.every((v) => v > 0))
assert(tally.size >= 5 && beds > 550 && walks > 300 && trees > 270)
assert(high / frames.length < 260 && low / high < 0.4)
console.log({ tally, beds, trees, walks, plants, high, low, worst })

// Translate and rotate an unrelated corner, reverse ring winding, and
// prohibit all gardens on the facade without changing any architecture.
for (const angle of [0, 0.84]) {
  const dx = Math.cos(angle),
    dz = Math.sin(angle)
  const from = { x: 45120, z: -159450, y: 14, edges: [] },
    to = { x: from.x + dx * 72, z: from.z + dz * 72, y: 17, edges: [] }
  const edge = { dx, dz, from, to, width: 9, length: 72 }
  const pt = (d, u) => [from.x + d * dx - u * dz, from.z + d * dz + u * dx]
  const [x, z] = pt(34, 18),
    [sx, sz] = pt(34, 0)
  const lot = {
    id: 'test-105',
    x,
    z,
    s: 270659,
    gap: 15.9,
    street: { x: sx, z: sz },
    ring: [
      [-7, -5],
      [7, -5],
      [7, 5],
      [-7, 5],
    ].map(([u, v]) => [u * dx - v * dz, u * dz + v * dx]),
  }
  const settings = { families: ['sash'], trade: 0, alcove: 'bay' }
  const frame = gardenFront(lot, edge, settings, () => true)
  assert(frame?.beds.length && frame.walks.length)
  assert.equal(
    gardenFront(lot, edge, settings, () => false),
    undefined,
  )
  lot.ring.reverse()
  const again = gardenFront(lot, edge, settings, () => true)
  assert.deepEqual(signature(frame), signature(again))
}
