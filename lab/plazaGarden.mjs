import assert from 'node:assert/strict'
import { registerHooks } from 'node:module'
import { createHash } from 'node:crypto'
import * as T from 'three'

// Keep the actual mesh, agave, grass and palm generators. Only omit
// browser texture I/O, canvas painting and the wind clock in Node.
const hooks = registerHooks({
  resolve(id, context, next) {
    function source(js) {
      return {
        shortCircuit: true,
        url: 'data:text/javascript,' + encodeURIComponent(js),
      }
    }
    if (id.includes('?inline')) return source("export default ''")
    if (id === './weather') return source('export const seconds=0,seaWind=0')
    if (id === './palmAtlas')
      return source('export function palmAtlas() { return null }')
    if (id === './leafTint')
      return source('export function leafTint() { return 3 }')
    if (id.startsWith('./') && !id.endsWith('.js') && !id.endsWith('.json'))
      return next(id + '.js', context)
    return next(id, context)
  },
})
const load = T.TextureLoader.prototype.load
T.TextureLoader.prototype.load = () => new T.Texture()
const { plazaGarden, plazaGardenSeats } = await import('../src/plazaGarden.js')
T.TextureLoader.prototype.load = load
hooks.deregister()

function test(options) {
  const { width, length } = options
  const scene = new T.Group(),
    signatures = createHash('sha256')
  const anchors = plazaGarden(scene, options)
  assert.deepEqual(anchors, plazaGardenSeats(options))
  assert.equal(anchors.length, length >= 12 ? 6 : 2)
  let triangles = 0,
    bytes = 0
  const point = new T.Vector3(),
    matrix = new T.Matrix4()
  for (const item of scene.children) {
    const geo = item.geometry
    assert(item.isMesh)
    const copies = item.isInstancedMesh ? item.count : 1
    triangles +=
      (copies * (geo.index?.count ?? geo.attributes.position.count)) / 3
    for (const attr of Object.values(geo.attributes)) {
      assert(attr.array.every(Number.isFinite))
      signatures.update(attr.array)
      if (!geo.userData.shared) bytes += attr.array.byteLength
    }
    if (geo.index) bytes += geo.index.array.byteLength
    if (item.isInstancedMesh) {
      bytes += item.instanceMatrix.array.byteLength
      signatures.update(item.instanceMatrix.array)
      assert(geo.userData.shared)
    }
    for (let i = 0; i < copies; i++) {
      if (item.isInstancedMesh) item.getMatrixAt(i, matrix)
      else matrix.identity()
      for (let j = 0; j < geo.attributes.position.count; j++) {
        point
          .fromBufferAttribute(geo.attributes.position, j)
          .applyMatrix4(matrix)
        const { x, y, z } = point
        if (y > 2.35) continue
        assert(
          Math.abs(x) <= width * 0.5 + 0.0001 &&
            Math.abs(z) <= length * 0.5 + 0.0001,
        )
        if (y > 0.47 && y < 1.86)
          for (const seat of anchors) {
            assert(
              Math.abs(x - seat.x) > 0.25 || Math.abs(z - seat.z) > 0.34,
              'plant crosses seat',
            )
          }
      }
    }
  }
  // Verify the returned anchors sit directly above rendered slats,
  // with adequate room to approach and stand again facing outwards.
  const ray = new T.Raycaster()
  const down = new T.Vector3(0, -1, 0)
  for (const { x, y, z, angle } of anchors) {
    assert.equal(-Math.sin(angle), Math.sign(x))
    for (const dz of [-0.22, 0, 0.22]) {
      ray.set(new T.Vector3(x, y + 0.33, z + dz), down)
      const hit = ray.intersectObject(
        scene.getObjectByName('Glazed seat wall'),
      )[0]
      assert(Math.abs(hit.point.y - y) < 0.001)
    }
    ray.set(new T.Vector3(x - Math.sin(angle), 2, z), down)
    assert.equal(ray.intersectObject(scene).length, 0)
  }
  assert.equal(scene.children.length, 6)
  assert(triangles < 18000 && bytes < 1_200_000)
  return { triangles, bytes, digest: signatures.digest('hex') }
}

for (const [width, length] of [
  [3.8, 8],
  [5.5, 11.99],
  [4.45, 12],
  [6, 21],
]) {
  const full = { width, length, seed: 1711 }
  const a = test(full),
    b = test({ ...full, low: true })
  assert(b.triangles < a.triangles * 0.8)
  assert.equal(a.digest, test(full).digest)
  for (const seed of Array.from({ length: 39 }, (_, i) => i * 7831))
    assert.notEqual(a.digest, test({ ...full, seed }).digest)
  console.log(width, length, [a.triangles, b.triangles], [a.bytes, b.bytes])
}
for (const width of [NaN, 3.79, Infinity])
  assert.throws(() => plazaGardenSeats({ width, length: 9 }), RangeError)

// Sum new local buffers for each plaza. Exclude shared meshes and maps.
const { waterfronts } = await import('../src/waterfronts.js')
for (const site of waterfronts) {
  for (const low of [false, true]) {
    let triangles = 0,
      bytes = 0
    for (const garden of site.gardens) {
      const result = test({ ...garden, low })
      triangles += result.triangles
      bytes += result.bytes
    }
    console.log(site.id, { low, triangles, bytes })
  }
}
