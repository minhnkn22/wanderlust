import assert from 'node:assert/strict'
import { registerHooks } from 'node:module'
import * as T from 'three'
import waterfronts from '../src/builder/waterfronts.json' with { type: 'json' }
import { wharfWidth, wharfSections } from '../src/builder/wharf.js'

// Exercise the actual builders, batches and material hooks without DOM loading.
const three = JSON.stringify(import.meta.resolve('three'))
const hooks = registerHooks({
  resolve(id, context, next) {
    const stub = (code) => ({
      url: 'data:text/javascript,' + encodeURIComponent(code),
      shortCircuit: true,
    })
    if (id === './coastProps.js')
      return stub(
        'import * as T from ' +
          three +
          '; export const surface=()=>new T.MeshStandardMaterial({map:new T.Texture(),vertexColors:true})',
      )
    if (id === './environment' || id === './environment.js')
      return stub(
        'import * as T from ' +
          three +
          '; export const nighttime={value:0},buildings=new T.MeshLambertMaterial({side:T.DoubleSide})',
      )
    if (id === './weather') return stub('export const seaWind={value:0}')
    if (id.startsWith('./') && !id.endsWith('.js') && !id.endsWith('.json'))
      return next(id + '.js', context)
    return next(id, context)
  },
})
const { publicWharf } = await import('../src/publicWharf.js')
const { plazaLamps } = await import('../src/plazaLamps.js')
hooks.deregister()

function check(spec, low) {
  const edges = wharfSections(spec),
    group = new T.Group()
  const width = (z) => wharfWidth(spec, z)
  assert.equal(width(-0.01), 0)
  assert.equal(width(spec.length + 0.01), 0)
  assert.deepEqual(
    edges,
    wharfSections({ ...spec, diamonds: [...spec.diamonds].reverse() }),
  )
  for (let j = 1; j < edges.length; j++) {
    const a = edges[j - 1],
      b = edges[j]
    for (let i = 0; i <= 100; i++) {
      const z = (a.z * (100 - i) + b.z * i) / 100
      const w = (a.width * (100 - i) + b.width * i) / 100
      assert(Math.abs(w - width(z)) < 1e-5)
    }
  }
  publicWharf(group, spec, low)
  assert.equal(group.children.length, 3)
  let triangles = 0
  for (const mesh of group.children) {
    const { position, ...attributes } = mesh.geometry.attributes
    triangles += position.count / 3
    assert(position.array.every(Number.isFinite))
    for (const attribute of Object.values(attributes)) {
      assert.equal(attribute.count, position.count)
      assert(attribute.array.every(Number.isFinite))
    }
  }
  const deck = group.getObjectByName('Wharf boards'),
    pts = deck.geometry.attributes.position
  for (let i = 0; i < pts.count; i++) {
    assert.equal(pts.getY(i), 0)
    assert(Math.abs(Math.abs(pts.getX(i)) * 2 - width(pts.getZ(i))) < 0.0001)
  }
  const shader = { ...T.ShaderLib.standard, uniforms: {} }
  deck.material.onBeforeCompile(shader)
  assert(shader.uniforms.tideNight)
  assert(shader.vertexShader.includes('wharfInfo'))
  assert(shader.fragmentShader.includes('edgeDist'))
  const ray = (point, dir) =>
    new T.Raycaster(
      new T.Vector3(...point),
      new T.Vector3(...dir),
    ).intersectObject(group)[0]?.distance
  // Entry and full approach, including fishing deck bulges, stay open.
  for (const x of [-0.72, 0, 0.72])
    assert(Math.abs(ray([x, 0.507, -1], [0, 0, 1]) - spec.length - 0.9) < 0.21)
  for (const { z } of spec.diamonds) {
    for (const d of [-1, 1])
      assert(Math.abs(ray([0, 0.714, z], [d, 0, 0]) - width(z) / 2) < 0.32)
  }
  // The reel and latched box stay in the 32 cm rail margin. Check both
  // possible box locations when the previous cap starts turning inland.
  for (const { z, side } of spec.fishing ?? []) {
    const half = width(z) / 2
    const contact = (at) => ray([0, 1.19, at], [side, 0, 0])
    const within = (at) =>
      contact(at) > half - 0.32 && contact(at) < half + 0.027
    assert(within(z))
    assert(within(z - 0.64) || within(z + 0.64))
  }
  const colors = group.getObjectByName('Wharf frame').geometry.attributes.color
  const orange = new T.Color(0xf34518)
  let redFoam = 0
  for (let i = 0; i < colors.count; i++) {
    if (
      Math.abs(colors.getX(i) - orange.r) < 1e-6 &&
      Math.abs(colors.getY(i) - orange.g) < 1e-6
    )
      redFoam++
  }
  assert(redFoam > 0)
  for (const { x, z, angle } of spec.benches) {
    assert(Math.abs(ray([x, 1, z], [0, -1, 0]) - 0.53) < 0.001)
    assert(
      Math.abs(
        ray([x, 0.73, z], [Math.sin(angle), 0, Math.cos(angle)]) - 0.156,
      ) < 0.004,
    )
  }
  console.log({ length: spec.length, low, triangles })
  return triangles
}
for (const spec of [
  ...waterfronts.sites.map((site) => site.spec),
  {
    length: 52,
    width: 6,
    diamonds: [
      { z: 11, length: 22, width: 13 },
      { z: 20, length: 21, width: 15 },
      { z: 51, length: 8, width: 11 },
    ],
    benches: [{ x: 2.1, z: 33, angle: 1.2 }],
    fishing: [{ side: 1, z: 38 }],
  },
]) {
  const full = check(spec, false)
  assert(check(spec, true) < full)
}
assert.throws(() =>
  wharfSections({
    length: 12,
    width: 4,
    diamonds: [{ length: 0, width: 5, z: 9 }],
  }),
)
for (const low of [false, true]) {
  const group = new T.Group()
  const positions = [
    { x: 4, y: 3, z: -5, angle: 1.2 },
    { x: 4.2, y: 3.2, z: 7, angle: -Math.PI / 2 },
  ]
  const heightAt = (_, z) => 3 + (z + 5) / 60
  plazaLamps(group, positions, low, heightAt)
  const pool = group.children[1].geometry.attributes.position
  for (let i = 0; i < pool.count; i++)
    assert(
      Math.abs(pool.getY(i) - heightAt(pool.getX(i), pool.getZ(i)) - 0.024) <
        1e-5,
    )
  assert.equal(group.children.length, 2)
  let cost = 0
  for (let i = 0; i < 2; i++) {
    const mesh = group.children[i],
      shader = { ...T.ShaderLib[i ? 'basic' : 'lambert'], uniforms: {} }
    mesh.material.onBeforeCompile(shader)
    assert(shader.fragmentShader.includes('plazaDusk'))
    assert(shader.uniforms.plazaDusk)
    for (const { array } of Object.values(mesh.geometry.attributes))
      assert(array.every(Number.isFinite))
    cost += mesh.geometry.attributes.position.count / 3
  }
  for (const { x, y, z, angle } of positions) {
    const c = Math.cos(angle),
      s = Math.sin(angle)
    const lamp = new T.Raycaster(
      new T.Vector3(x + 1.07 * c, y + 2, z - 1.07 * s),
      new T.Vector3(0, 1, 0),
    )
    const hit = lamp.intersectObject(group.children[0])[0]
    assert(hit && hit.distance > 2.55 && hit.distance < 2.7)
  }
  console.log({ low, trianglesPerLamp: cost / 2 })
}
