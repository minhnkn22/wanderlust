// Exercise the production canopy and bladePair without constructing the
// rest of the car (canvas, textures, paint and generated body panels).
import assert from 'node:assert/strict'
import { readFileSync, writeFileSync } from 'node:fs'
import { registerHooks } from 'node:module'
import { runInNewContext } from 'node:vm'
import * as T from 'three'
import { advanceBlades } from '../../src/cabinSystems.js'

const hooks = registerHooks({
  resolve(id, ctx, next) {
    return next(id === './rain' ? './rain.js' : id, ctx)
  },
})
const { bladePair } = await import('../../src/coachMechanisms.js')
hooks.deregister()
const model = readFileSync(
  new URL('../../src/modelY.js', import.meta.url),
  'utf8',
)
const roofAt = runInNewContext(
  model.match(/const canopy = [\s\S]+?(?=coat\.onBeforeCompile)/)[0] +
    model.match(/function roofAt[\s\S]+?(?=const wipe = bladePair)/)[0] +
    'roofAt',
  { T },
)
const shell = new T.Group()
const draw = bladePair(shell, roofAt, new T.MeshBasicMaterial())
const batch = shell.children[0]
assert.equal(batch.count, 24)
const points = batch.geometry.attributes.position
const vertices = Array.from({ length: points.count }, (_, i) =>
  new T.Vector3().fromBufferAttribute(points, i).toArray(),
)
const state = { phase: 0 }
const frames = []
for (const [count, mode, rain] of [
  [2, 0, 0], // dry Auto
  [2, 1, 1], // wet Off
  [100, 2, 1], // full intermittent stroke and dwell
  [32, 4, 0], // override dwell, dry continuous
  [74, 5, 0], // switch speed mid-stroke, wrap
  [80, 1, 1], // finish, park
]) {
  for (let i = 0; i < count; i++) {
    const angle = advanceBlades(state, 1 / 60, mode, rain, 0)
    draw(angle)
    const transforms = Array.from({ length: batch.count }, (_, j) => {
      const m = new T.Matrix4()
      batch.getMatrixAt(j, m)
      return m.toArray()
    })
    frames.push({ mode, rain, angle, transforms })
  }
}
writeFileSync(process.argv[2], JSON.stringify({ vertices, frames }))
