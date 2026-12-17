import assert from 'node:assert/strict'
import { registerHooks } from 'node:module'
import { createHash } from 'node:crypto'
import * as T from 'three'
import { picnicSize, picnicSeats } from '../src/builder/picnic.js'

// Skip browser image loading and the live simulation clock. Keep the
// original mesh, material and shader assembly code for both quality modes.
const hooks = registerHooks({
  resolve(id, context, next) {
    function source(js) {
      return {
        shortCircuit: true,
        url: 'data:text/javascript,' + encodeURIComponent(js),
      }
    }
    if (id.includes('?inline')) return source("export default ''")
    if (id === './weather.js')
      return source('export const seconds={value:0},seaWind={value:.7}')
    if (id === './environment.js')
      return source('export const nighttime={value:1}')
    return next(id, context)
  },
})
const load = T.TextureLoader.prototype.load
T.TextureLoader.prototype.load = () => new T.Texture()
const { plazaPicnic } = await import('../src/plazaPicnic.js')
T.TextureLoader.prototype.load = load
hooks.deregister()
assert.equal(picnicSeats().length, 4)
assert(Math.max(picnicSize.width, picnicSize.length) <= 2.4)
function inspect(seed, low) {
  const scene = new T.Group()
  plazaPicnic(scene, seed, low)
  assert.equal(scene.children.length, 4)
  const digest = createHash('sha256')
  let triangles = 0,
    bytes = 0
  for (const mesh of scene.children) {
    const attrs = mesh.geometry.attributes,
      pos = attrs.position
    if (mesh.material.isMeshStandardMaterial) {
      const shader = { ...T.ShaderLib.standard, uniforms: {} }
      mesh.material.onBeforeCompile(shader)
      assert.equal(shader.uniforms.evening.value, 1)
      assert(shader.fragmentShader.includes('outgoingLight+='))
      assert(shader.vertexShader.includes('island=position;'))
    }
    for (const attr of Object.values(attrs)) {
      assert(attr.array.every(Number.isFinite))
      assert.equal(attr.count, pos.count)
      digest.update(attr.array)
      bytes += attr.array.byteLength
    }
    triangles += pos.count / 3
    for (let j = 0; j < pos.count; j++) {
      const x = pos.getX(j),
        y = pos.getY(j),
        z = pos.getZ(j)
      assert(y >= 0)
      if (y < 2.12)
        assert(
          Math.abs(x) <= picnicSize.width * 0.5 + 0.0001 &&
            Math.abs(z) <= picnicSize.length * 0.5 + 0.0001,
        )
      assert(Math.hypot(x, z) <= 1.56)
      if (mesh.name === 'Striped café parasol') assert(y >= 2.12)
    }
  }
  for (const seat of picnicSeats()) {
    assert(Math.sign(seat.z) === Math.cos(seat.angle))
    const hit = (x, z) => {
      const ray = new T.Raycaster(
        new T.Vector3(x, 1.8, z),
        new T.Vector3(0, -1, 0),
      )
      return ray.intersectObject(scene)[0]?.point.y
    }
    assert(Math.abs(hit(seat.x, seat.z) - 0.47) < 0.0001)
    for (const dx of [-0.13, 0, 0.13])
      for (const dz of [-0.11, 0, 0.11]) {
        const z = seat.z - Math.cos(seat.angle) * 0.54 + dz
        assert(Math.abs(hit(seat.x + dx, z) - 0.79) < 0.001)
      }
    assert.equal(hit(seat.x, seat.z + Math.cos(seat.angle) * 0.74), undefined)
  }
  return { triangles, bytes, hash: digest.digest('hex') }
}
const primary = inspect(0, false),
  budget = inspect(0, true)
assert.deepEqual(primary, inspect(0, false))
assert(budget.bytes < primary.bytes * 0.64)
assert(primary.triangles < 6000)
for (let i = 1; i <= 3; i++)
  assert.notEqual(inspect(i, false).hash, primary.hash)
console.log('Picnic table', { primary, budget })

// Validate the real deck-level approach, including the seats assigned to
// seated guests. A nearby free spot may be offered in their place.
const { waterfronts } = await import('../src/waterfronts.js')
const { worldAt } = await import('../src/boarding.js')
let places = 0,
  occupied = 0
for (const site of waterfronts)
  for (const q of site.spec.picnics ?? []) {
    const table = {
      ...worldAt(site.deck, q.x, q.z),
      angle: site.deck.angle + (q.angle ?? 0),
    }
    for (const [index, anchor] of picnicSeats().entries()) {
      const goal = worldAt(table, anchor.x, anchor.z)
      const approach = worldAt(
        table,
        anchor.x,
        anchor.z + 0.75 * Math.sign(anchor.z),
      )
      assert(site.at(approach)?.pass(0.34))
      const seat = site.at(approach)?.seat()
      const exact =
        seat && Math.hypot(seat.x - goal.x, seat.z - goal.z) < 0.0001
      if (q.guests?.includes(index)) {
        assert(!exact)
        occupied++
      } else {
        assert(exact && seat.picnic)
        assert(Math.cos(seat.angle - table.angle - anchor.angle) > 0.999)
        places++
      }
    }
  }
assert(places > 0)
console.log(
  'Reachable player places',
  places,
  'and reserved guest places',
  occupied,
)
