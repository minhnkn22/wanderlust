// Housing checks for the second coastal pack. Run lab/cliffHouses.mjs as
// well for the Santa Cruz control. Keep texture downloads out of Node.
import assert from 'node:assert/strict'
import { registerHooks } from 'node:module'
import * as T from 'three'
import { bay } from '../src/bayRoute.js'
import { bayBlocked } from '../src/bayFootprint.js'
import { edgePoints, inParcel } from '../src/townBlocks.js'
import pack from '../src/builder/bayHouses.json' with { type: 'json' }
import signs from '../src/builder/shopfronts.json' with { type: 'json' }

const material = 'new T.MeshLambertMaterial({side:T.DoubleSide})'
const hooks = registerHooks({
  resolve(id, context, next) {
    const shim = (code) => ({
      url:
        'data:text/javascript,' +
        encodeURIComponent(
          'import * as T from "' + import.meta.resolve('three') + '";' + code,
        ),
      shortCircuit: true,
    })
    if (id === './environment.js')
      return shim('export const buildings=' + material)
    if (id === './glazing.js')
      return shim('export const furnishBays=()=>{},panes=' + material)
    if (id === './weather')
      return shim('export const seconds={value:0},seaWind={value:0}')
    if (id === './leafTint') return shim('export const leafTint=()=>27')
    if (id.includes('chaparral.webp'))
      return shim('export default "tree atlas"')
    if (id.startsWith('./') && !/\.(js|json)$/.test(id))
      return next(id + '.js', context)
    return next(id, context)
  },
})
const loader = T.TextureLoader.prototype.load
T.TextureLoader.prototype.load = () => new T.Texture()
const { cliffLots, cliffHouses } = await import('../src/cliffHouses.js')
hooks.deregister()
T.TextureLoader.prototype.load = loader
const signCount = signs.tenants.length + signs.reserved.length
const { lots } = cliffLots(bay, pack)
const reversed = cliffLots(bay, { ...pack, lots: [...pack.lots].reverse() })
assert.deepEqual(reversed.lots.reverse(), lots)
assert.equal(new Set(lots.map((r) => r.lot.id)).size, lots.length)
const byPurpose = {}
let min = Infinity,
  near = 0,
  retail = 0,
  sidewalk = 0
for (const { lot, style, plan, gap } of lots) {
  byPurpose[lot.profile] = (byPurpose[lot.profile] ?? 0) + 1
  assert.equal(style, pack.profiles[lot.profile])
  assert(lot.ring.every(([x, z]) => Math.hypot(x, z) <= lot.extent))
  if (gap < 37) near++
  if (plan.shops) {
    retail++
    for (const unit of plan.shops.units)
      assert(unit.id >= 0 && unit.id < signCount)
  }
  if (lot.veranda) assert(plan.face.w > 5.7 && gap >= 9 && plan.levels === 2)
  if (style.tenant) assert.equal(plan.shops.units[0].name, style.tenant)
  edgePoints(lot, 0.66, (x, z) => {
    const track = bay.roadAt(x, z)
    min = Math.min(min, track.dist)
    assert(!bayBlocked(bay, x, z), lot.id + ' overlaps landmark')
    if (track.dist < 13) {
      const point = bay.at(track.d, track.u > 0 ? 7.54 : -6.36)
      assert(!inParcel(lot, point.x, point.z, 0.33))
      sidewalk++
    }
    return false
  })
}
console.log({ lots: lots.length, byPurpose, min, near, retail, sidewalk })
assert(min > 9 && sidewalk > 100)
assert(
  byPurpose.green && byPurpose.gable && byPurpose.works && byPurpose.restaurant,
)
assert(retail >= 50)

// The canvas letter atlas is generated in the browser. Suppress only the
// 2D writes and test the real per-cell sign UVs and geometry in Node.
const ctx = new Proxy({}, { get: () => () => {} })
globalThis.document = { createElement: () => ({ getContext: () => ctx }) }
for (const low of [true, false]) {
  const root = new T.Group()
  const update = cliffHouses(root, bay, low, pack)
  const seen = new WeakSet()
  let calls = 0,
    triangles = 0,
    bytes = 0,
    labels = 0
  for (let d = 0; d < bay.length; d += 57) {
    const { x, z } = bay.at(d)
    update(x, z)
    let c = 0,
      t = 0,
      b = 0
    root.traverse((m) => {
      if (!m.isMesh) return
      const g = m.geometry
      c++
      t += (g.index?.count ?? g.attributes.position.count) / 3
      b += g.index?.array.byteLength ?? 0
      for (const attr of Object.values(g.attributes)) {
        if (!seen.has(g)) assert(attr.array.every(Number.isFinite))
        b += attr.array.byteLength
      }
      if (!seen.has(g) && m.material.map?.isCanvasTexture) {
        const uv = g.attributes.uv
        assert.equal(uv.count, g.attributes.position.count)
        assert(uv.array.every((v) => v >= 0 && v <= 1))
        labels += uv.count / 6
      }
      seen.add(g)
    })
    calls = Math.max(c, calls)
    triangles = Math.max(t, triangles)
    bytes = Math.max(b, bytes)
  }
  assert(labels > 40)
  console.log({ low, calls, triangles, bytes, labels })
  for (const { lot, street, y, plan } of lots.filter((q) => q.lot.veranda)) {
    update(street.x, street.z)
    root.updateMatrixWorld()
    const ray = new T.Raycaster(
      new T.Vector3(lot.x, y + 35, lot.z),
      new T.Vector3(0, -1, 0),
    )
    const hit = ray.intersectObject(root, true)[0]
    assert(hit?.point.y >= y + plan.top - 0.02, lot.id + ' missing roof')
  }
  update(8000, 2000)
  assert(!root.children.length)
}
delete globalThis.document
