import { strict as assert } from 'node:assert'
import * as T from 'three'
import {
  reduced,
  initialized,
  crowdLevel,
  crowdDetail,
} from '../src/crowdDetail.js'

const g = new T.SphereGeometry(1, 64, 64)
g.setAttribute(
  'skinIndex',
  new T.Uint16BufferAttribute(
    new Uint16Array(4 * g.attributes.position.count),
    4,
  ),
)
const mesh = new T.SkinnedMesh(g)
const levels = []
const select = crowdDetail({
  skin: mesh,
  bones: {
    Head: {
      getObjectByName: () => ({ userData: { detail: (n) => levels.push(n) } }),
    },
  },
})
assert.equal(reduced(g, 1), g, 'full geometry while WASM initializes')
assert(await initialized)
for (const d of [1, 6, 7, 6, 19, 16, 14, 4]) select(d, false)
assert.deepEqual(levels, [0, 1, 2, 1, 0])
assert.equal(mesh.geometry, g)
assert.equal(crowdLevel(14, true, 0), 2)
for (const level of [1, 2]) {
  const simplified = reduced(g, level)
  assert.equal(reduced(g, level), simplified)
  assert.equal(simplified.attributes.skinIndex, g.attributes.skinIndex)
  assert.equal(simplified.attributes.uv, g.attributes.uv)
  assert(simplified.index.count < g.index.count * 0.4)
  assert(simplified.index.count > 3)
  assert(simplified.index.array.every((i) => i < g.attributes.position.count))
}
console.log(
  'Crowd mesh reduction, reuse, skin binding and distance thresholds passed',
)
