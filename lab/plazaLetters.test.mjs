import assert from 'node:assert/strict'
import * as T from 'three'
import { plazaLetters } from '../src/plazaLetters.js'
import { plazaShade } from '../src/plazaShade.js'

function cost(group) {
  let triangles = 0,
    bytes = 0
  group.traverse((m) => {
    if (!m.geometry) return
    const { index, attributes } = m.geometry
    triangles += (index || attributes.position).count / 3
    bytes += index?.array.byteLength ?? 0
    for (const a of Object.values(attributes)) {
      assert(a.array.every(Number.isFinite))
      bytes += a.array.byteLength
    }
  })
  return { triangles, bytes }
}
const close = (a, b) => assert(Math.abs(a - b) < 0.001)
for (const [title, width] of [
  ['PISMO BEACH', 13],
  ['SANTA CRUZ', 15],
  ['CABO', 5.2],
]) {
  const group = new T.Group()
  const tick = plazaLetters(group, { title, width })
  const [frame, face, spill] = group.children
  const bounds = new T.Box3().setFromObject(frame)
  close(bounds.min.x, -width / 2)
  close(bounds.max.x, width / 2)
  close(bounds.min.y, 0)
  close(bounds.max.y, 2.134)
  assert(bounds.min.z >= -0.22 && bounds.max.z <= 0.22)
  assert(
    face.geometry.attributes.normal.array.every(
      (v, i) => i % 3 !== 2 || v < -0.99,
    ),
  )
  assert(!spill.visible)
  const hues = face.geometry.attributes.color
  const initial = hues.array.slice()
  tick(18)
  const dusk = spill.material.opacity
  tick(23.9)
  assert(spill.visible && dusk > 0 && dusk < spill.material.opacity)
  assert.notDeepEqual(hues.array, initial)
  const version = hues.version
  tick(0)
  assert.equal(hues.version, version)
  tick(12)
  assert.deepEqual(hues.array, initial)
  const hit = (x, y) =>
    new T.Raycaster(
      new T.Vector3(x, y, -8),
      new T.Vector3(0, 0, 1),
    ).intersectObjects(group.children)
  if (title === 'PISMO BEACH') {
    // P reads on screen left from −Z. Its counter and lower right are open.
    assert(hit(6.38, 0.82).length)
    assert.equal(hit(5.94, 1.5).length, 0)
    assert.equal(hit(5.9, 0.55).length, 0)
    // The hatch behind the S must not occlude the lower opening.
    assert.equal(hit(4.18, 0.48).length, 0)
  }
  const result = cost(group)
  assert(result.triangles < 5900)
  console.log(title, result)
}
for (const title of ['', '???'])
  assert.throws(() => plazaLetters(new T.Group(), { title }))
const scene = new T.Group()
const a = plazaShade(scene),
  b = plazaShade(scene)
b.position.x = 9
b.rotation.y = Math.PI
assert.equal(a.children.length, 2)
for (let i = 0; i < 2; i++)
  assert.equal(a.children[i].geometry, b.children[i].geometry)
const box = new T.Box3().setFromObject(a)
close(box.min.y, 0)
assert(box.max.y <= 4.8 && box.max.y >= 4.76)
assert(box.max.x <= 3.5 && box.min.x >= -3.5)
const fabric = new T.Box3().setFromObject(a.children[1])
assert(fabric.min.y >= 2.14)
const result = cost(a)
assert(result.triangles < 3300)
console.log('Canopy', result)
