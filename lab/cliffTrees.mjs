import * as T from 'three'
import { registerHooks } from 'node:module'
import assert from 'node:assert/strict'
import { cliff } from '../src/cliffRoute.js'
import { cliffTrunks, planTrunks, planVerge } from '../src/cliffRoots.js'
import data from '../src/builder/cliffTrees.json' with { type: 'json' }
import cap from '../src/builder/cliffCap.json' with { type: 'json' }
import homes from '../src/builder/cliffHouses.json' with { type: 'json' }
const hooks = registerHooks({
  resolve(id, c, next) {
    const stub = (code) => ({
      url: 'data:text/javascript,' + encodeURIComponent(code),
      shortCircuit: true,
    })
    if (id === './weather')
      return stub('export const seaWind={value:0},seconds={value:0}')
    if (id === './leafTint') return stub('export const leafTint=()=>27')
    if (id.includes('chaparral.webp')) return stub('export default "atlas"')
    if (id.startsWith('./') && !id.endsWith('.js') && !id.endsWith('.json'))
      return next(id + '.js', c)
    return next(id, c)
  },
})
const load = T.TextureLoader.prototype.load
T.TextureLoader.prototype.load = () => new T.Texture()
import { capHeight, capPositions, terrainHeight } from '../src/cliffGrade.js'
const { cliffTrees } = await import('../src/cliffTrees.js')
T.TextureLoader.prototype.load = load
hooks.deregister()
const trees = cliffTrunks(cliff),
  plants = planVerge(cliff)
assert.equal(cliffTrunks(cliff), trees)
assert.deepEqual(
  planTrunks(cliff, { ...data, roots: data.roots.toReversed() }),
  trees,
)
assert.throws(() => planTrunks(cliff, { ...data, version: 4 }))
assert.throws(() => planTrunks(cliff, { ...data, roots: [[NaN, 0]] }))
assert(trees.length > 220 && plants.length > 1200)
const exclusions = homes.lots.map((p) => ({
  ...p,
  r: Math.max(...p.ring.map(([u, v]) => Math.hypot(u, v))),
}))
for (const p of trees) {
  assert(cliff.roadAt(p.x, p.z).dist > 9.99 && cliff.shore(p.x, p.z) > 2.9)
  assert(
    !exclusions.some(
      (q) => (p.x - q.x) ** 2 + (p.z - q.z) ** 2 < (q.r + p.r) ** 2,
    ),
    'lot clearance ' + p.x + ',' + p.z,
  )
}
for (const { x, z } of plants) {
  assert(cliff.roadAt(x, z).u <= -9.7 && cliff.shore(x, z) >= 2.05)
}
const fixture = {
  length: 270,
  points: {},
  cuts: [],
  ground: (x, z) => x * 0.045 + z * 0.009,
  at: (d, u) => ({ x: 100 + d, z: 200 + u, angle: -Math.PI / 2 }),
  roadAt: (x, z) => ({ u: z - 200, dist: Math.abs(z - 200) }),
  shore: (x, z) => z - 164,
  grove: {
    ...data,
    wind: [-1, 0],
    roots: [
      [170, 201],
      [175, 180],
      [185, 175],
      [200, 163],
      [260, 220],
    ],
  },
}
assert.equal(cliffTrunks(fixture).length, 3)
const tri = new T.BufferGeometry()
  .setAttribute(
    'position',
    new T.Float32BufferAttribute([5, 1, 11, 5, 2, 14, 8, 6, 11], 3),
  )
  .setIndex([0, 1, 2])
const sample = capHeight(
  tri.attributes.position.array,
  tri.index.array,
  () => -1,
)
assert(Math.abs(sample(6, 12) - 3) < 1e-6)
assert.equal(sample(8, 14), -1)

const pos = capPositions()
for (let i = 0; i < cap.indices.length; i += 3) {
  const a = 3 * cap.indices[i],
    b = 3 * cap.indices[i + 1],
    c = 3 * cap.indices[i + 2]
  const mid = (j) => (pos[a + j] + pos[b + j] + pos[c + j]) / 3
  assert(Math.abs(terrainHeight(mid(0), mid(2)) - mid(1)) < 1e-4)
}
console.log(
  trees.length,
  'trees,',
  plants.length,
  'patches of which',
  plants.filter((p) => p.flower).length,
  'flowering',
)
const otherSide = {
  ...fixture,
  seaSide: 1,
  shore: (x, z) => 236 - z,
  grove: { ...fixture.grove, bands: [[40, 200, 1, 0.8]] },
}
const opposite = planVerge(otherSide)
assert(opposite.length > 80 && opposite.every((p) => p.z > 209))
assert.throws(() =>
  planVerge({
    ...otherSide,
    grove: { ...otherSide.grove, bands: [[0, 45, 1, 2]] },
  }),
)
for (const site of [fixture, cliff]) checkPlantMesh(site)

export function checkPlantMesh(site, maxTris = [295000, 83000]) {
  for (const low of [false, true]) {
    const group = new T.Group()

    const update = cliffTrees(group, site, low)
    let triangles = 0,
      bytes = 0,
      meshes = 0
    group.traverse((o) => {
      if (!o.geometry) return
      meshes++
      const g = o.geometry
      for (const attr of Object.values(g.attributes)) {
        assert(attr.array.every(Number.isFinite))
        bytes += attr.array.byteLength
      }
      if (g.index) {
        assert(g.index.array.every((i) => i < g.attributes.position.count))
        bytes += g.index.array.byteLength
      }
      triangles += (g.index?.count ?? g.attributes.position.count) / 3
    })
    let peak = 0
    for (let d = 0; d < site.length; d += 10) {
      const { x, z } = site.at(d, 0)
      update(x, z)
      let count = 0
      group.traverseVisible((o) => {
        if (o.geometry) count++
      })
      peak = Math.max(count, peak)
    }
    update(4e5, 3e5)
    assert(!group.children.some((c) => c.visible))
    assert(peak > 0 && peak < 64 && triangles < maxTris[low ? 1 : 0])
    console.log({ low, meshes, peak, triangles, bytes })
  }
}
