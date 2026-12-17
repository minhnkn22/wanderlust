import assert from 'node:assert/strict'
import { checkPlantMesh } from './cliffTrees.mjs'
import { bay } from '../src/bayRoute.js'
import { cliffTrunks, planTrunks, planVerge } from '../src/cliffRoots.js'
import { iceplant } from '../src/iceplant.js'
import { inParcel } from '../src/townBlocks.js'
import houses from '../src/builder/bayHouses.json' with { type: 'json' }

assert.equal(bay.houses, houses)
assert.equal(bay.grove.id, bay.id)
assert.equal(bay.seaSide, 1)
const trees = cliffTrunks(bay)
assert(trees.length > 750)
assert.deepEqual(
  planTrunks(bay, { ...bay.grove, roots: bay.grove.roots.toReversed() }),
  trees,
)
const light = bay.tour.stops.find((s) => s.id === 'light')
const { x, z } = bay.at(light.d, 0)
const trail = [[x, z], ...light.via, light.spot]
for (const p of trees) {
  const { d, u } = bay.roadAt(p.x, p.z)
  assert(Math.abs(u) >= 11 && bay.shore(p.x, p.z) >= 3)
  assert.equal(p.oak, d < bay.grove.broadleafUntil)
  assert(!houses.lots.some((h) => inParcel(h, p.x, p.z, 4)))
  for (let i = 1; i < trail.length; i++) {
    const [x, z] = trail[i - 1],
      [a, b] = trail[i]
    const k = Math.ceil(Math.hypot(a - x, b - z))
    for (let j = 0; j <= k; j++)
      assert(
        Math.hypot(p.x - x - ((a - x) * j) / k, p.z - z - ((b - z) * j) / k) >
          2.1 + p.r,
      )
  }
}
const verge = planVerge(bay)
let banks = 0,
  oceanView = 0
for (const p of verge) {
  const { d, u } = bay.roadAt(p.x, p.z)
  assert(u >= 9.7 && bay.shore(p.x, p.z) >= 2.05)
  assert(!houses.lots.some((h) => inParcel(h, p.x, p.z, 2)))
  if (!p.bank) continue
  assert(u - p.bank > 8.61)
  banks++
  if (d >= 8110 && d < 9500) oceanView++
}
assert(oceanView > 700 && oceanView > 0.54 * banks)
const material = iceplant()
assert.equal(material, iceplant())
assert.equal(material.map.image.data.byteLength, 512 * 512 * 4)
console.log('Monterey', {
  trees: trees.length,
  oaks: trees.filter((t) => t.oak).length,
  verge: verge.length,
  banks,
  oceanView,
})
checkPlantMesh(bay, [320000, 83000])
