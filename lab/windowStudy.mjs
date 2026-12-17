import assert from 'node:assert/strict'
import { registerHooks } from 'node:module'
import { Batch } from '../src/geometry.js'
import { WallBatch } from '../src/wallBatch.js'
import * as T from 'three'

// Exercise the real material hooks without a DOM, asset server or GPU.
const hooks = registerHooks({
  resolve(specifier, context, next) {
    if (context.parentURL?.endsWith('/src/glazing.js')) {
      const virtual =
        specifier === './environment'
          ? 'export const nighttime={value:0}, shoreSun={x:0,y:1,z:0}'
          : specifier.endsWith('?inline')
            ? 'export default ' + JSON.stringify(specifier)
            : null
      if (virtual)
        return {
          url: 'data:text/javascript,' + encodeURIComponent(virtual),
          shortCircuit: true,
        }
    }
    return next(specifier, context)
  },
})
const load = T.TextureLoader.prototype.load
T.TextureLoader.prototype.load = () => new T.Texture()
const { panes, furnishBays, tint } = await import('../src/glazing.js')
T.TextureLoader.prototype.load = load
hooks.deregister()
const shader = (key, hook) => {
  const { vertexShader, fragmentShader } = T.ShaderLib[key]
  const program = { vertexShader, fragmentShader, uniforms: {} }
  hook(program)
  return program
}
const solid = shader('standard', panes.onBeforeCompile)
const transparent = shader('standard', tint)
assert.ok(!transparent.fragmentShader.includes('streetWindow'))
assert.ok(!transparent.uniforms.roomA)
assert.match(solid.vertexShader, /gl_VertexID%6/)
const material = new T.MeshLambertMaterial()
for (const detailed of [true, false]) {
  const wall = new WallBatch(detailed ? furnishBays : undefined)
  wall.wall(
    [0, 0, 0],
    [0, 7, 0],
    [12, 7, 0],
    [12, 0, 0],
    { family: 'court', wall: 0xffffff, seed: 31 },
    4,
    2,
    0,
  )
  const mesh = wall.mesh(new T.Group(), material)
  const bay = shader('lambert', mesh.material.onBeforeCompile)
  assert.equal(mesh.geometry.attributes.position.count, 6)
  assert.equal(bay.fragmentShader.includes('#define BAY_ROOMS'), detailed)
  if (detailed) {
    for (const key of ['roomA', 'roomB', 'surroundings', 'windowSun'])
      assert.equal(bay.uniforms[key].value, solid.uniforms[key].value)
    for (const program of [solid, bay]) {
      assert.equal(program.fragmentShader.match(/streetWindow\(/g)?.length, 2)
      assert.equal(
        program.fragmentShader.match(/<opaque_fragment>/g)?.length,
        1,
      )
    }
  } else assert.deepEqual(bay.uniforms, {})
}

// Compare the two-triangle convention with the actual projected frame.
// Face the pane from either side. Both winds must keep the head above the sill.
const P = (x, y, z) => new T.Vector3(x, y, z)
let frames = 0
for (const angle of [0.31, 0, -1.2]) {
  const pts = [P(-2, -1, 0), P(-2, 1, 0), P(2, 1, 0), P(2, -1, 0)].map((p) =>
    p.applyAxisAngle(P(0, 1, 0), angle).add(P(32, 4, -57)),
  )
  const center = P(32, 4, -57)
  for (const winding of [pts, [...pts].reverse()]) {
    for (let i = 0; i < 4; i++) {
      const corners = winding.slice(i).concat(winding.slice(0, i))
      const glass = new Batch()
      glass.quad(...corners.map((p) => p.toArray()), 0xffffff)
      const [a, b, , d] = corners
      const U = d.clone().sub(a),
        W = b.clone().sub(a)
      const swap = Math.abs(U.y) > Math.abs(W.y)
      const sy = Math.sign(swap ? U.y : W.y)
      for (const front of [false, true]) {
        const N = W.clone()
          .cross(U)
          .normalize()
          .multiplyScalar(front ? 1 : -1)
        const right = P(0, 1, 0).cross(N)
        const sx = (front ? -1 : 1) * (swap ? -1 : 1) * sy
        for (let j = 0; j < 6; j++) {
          const p = new T.Vector3().fromArray(glass.p, j * 3).sub(center)
          const u = j === 2 || j >= 4 ? 0.5 : -0.5,
            v = j === 1 || j === 2 || j === 4 ? 0.5 : -0.5
          assert.ok(Math.abs((swap ? v : u) * sx - p.dot(right) / 4) < 1e-6)
          assert.ok(Math.abs((swap ? u : v) * sy - p.y / 2) < 1e-6)
        }
        frames++
      }
    }
  }
}
console.log(
  frames,
  'oriented frames, shared room textures, simple walls and transparent glass passed',
)
