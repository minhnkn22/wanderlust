import { registerHooks } from 'node:module'
import assert from 'node:assert/strict'
import * as T from 'three'
import pack from '../src/builder/cliffHouses.json' with { type: 'json' }
import { cliff } from '../src/cliffRoute.js'
import { edgePoints } from '../src/townBlocks.js'
const three = JSON.stringify(import.meta.resolve('three'))
const hooks = registerHooks({
  resolve(id, context, next) {
    const stub = (code) => ({
      url:
        'data:text/javascript,' +
        encodeURIComponent('import * as T from ' + three + ';' + code),
      shortCircuit: true,
    })
    if (id === './environment.js')
      return stub(
        'export const buildings=new T.MeshLambertMaterial({side:T.DoubleSide})',
      )
    if (id === './glazing.js')
      return stub(
        'export const furnishBays=()=>{},panes=new T.MeshStandardMaterial({side:T.DoubleSide})',
      )
    if (id === './weather')
      return stub('export const seaWind={value:0},seconds={value:0}')
    if (id === './leafTint') return stub('export const leafTint=()=>27')
    if (id.includes('chaparral.webp'))
      return stub('export default "tree atlas"')
    if (id.startsWith('./') && !id.endsWith('.js') && !id.endsWith('.json'))
      return next(id + '.js', context)
    return next(id, context)
  },
})
const load = T.TextureLoader.prototype.load
T.TextureLoader.prototype.load = () => new T.Texture()
const { cliffHouses, cliffLots } = await import('../src/cliffHouses.js')
hooks.deregister()
T.TextureLoader.prototype.load = load

const { lots } = cliffLots(cliff)
assert.equal(lots.length, new Set(lots.map((q) => q.lot.id)).size)
const minGap = (p) =>
  Math.min(cliff.roadAt(...p).dist, cliff.link.nearest(...p).dist)
let closest = Infinity
for (const { lot } of lots) {
  edgePoints(lot, 1.5, (x, z) => {
    closest = Math.min(closest, minGap([x, z]))
    return false
  })
}
console.log({
  lots: lots.length,
  closest,
  detail: lots.filter((q) => q.gap < 37).length,
})
assert(closest > 9)
assert(lots.some((q) => q.lot.veranda))
assert(lots.some((q) => q.lot.stone))
assert(lots.filter((q) => q.lot.tower).length === 1)
assert(lots.some((q) => q.lot.x < 0 && q.lot.z < 570))
const reverse = cliffLots(cliff, { ...pack, lots: [...pack.lots].reverse() })
assert.deepEqual(reverse.lots.reverse(), lots)

for (const low of [true, false]) {
  const root = new T.Group(),
    tick = cliffHouses(root, cliff, low)
  const visited = new WeakSet()
  let maxCalls = 0,
    maxTriangles = 0,
    maxBytes = 0,
    peak = 0,
    sum = 0,
    n = 0
  for (const path of [cliff.link, cliff]) {
    for (let d = 0; d < path.length; d += 51) {
      const { x, z } = path.at(d)
      const t = performance.now()
      tick(x, z)
      const duration = performance.now() - t
      sum += duration
      n++
      peak = Math.max(peak, duration)
      let calls = 0,
        triangles = 0,
        bytes = 0
      root.traverse((m) => {
        if (!m.isMesh) return
        const g = m.geometry
        calls++
        triangles += (g.index?.count ?? g.attributes.position.count) / 3
        bytes += g.index?.array.byteLength ?? 0
        for (const a of Object.values(g.attributes)) {
          if (!visited.has(g)) assert(a.array.every(Number.isFinite))
          bytes += a.array.byteLength
        }
        visited.add(g)
      })
      maxCalls = Math.max(maxCalls, calls)
      maxTriangles = Math.max(maxTriangles, triangles)
      maxBytes = Math.max(maxBytes, bytes)
    }
  }
  console.log({ low, maxCalls, maxTriangles, maxBytes, peak, avg: sum / n })
  tick(860, 741)
  root.updateMatrixWorld(true)
  for (const { lot, y, plan } of lots.filter(
    (q) => q.lot.tower || q.lot.veranda,
  )) {
    const ray = new T.Raycaster(
      new T.Vector3(lot.x, 55, lot.z),
      new T.Vector3(0, -1, 0),
    )
    const first = ray.intersectObject(root, true)[0]
    assert(first?.point.y >= y + plan.top - 0.02, lot.id + ' roof missing')
  }
  tick(5000, 5000)
  assert.equal(root.children.length, 0)
}
