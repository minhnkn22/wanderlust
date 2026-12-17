// Geometry and signage regression. No WebGL, DOM, network or image loading.
import assert from 'node:assert/strict'
import * as T from 'three'
import { plazaTrailer } from '../src/plazaTrailer.js'
import { money } from '../src/goods.js'

const labels = []
const ctx = new Proxy(
  { fillText: (s) => labels.push(s) },
  {
    get: (t, k) => t[k] ?? (() => {}),
  },
)
const previous = globalThis.document
globalThis.document = { createElement: () => ({ getContext: () => ctx }) }

function inspect(spec, rotation) {
  const group = new T.Group()
  labels.length = 0
  plazaTrailer(group, spec)
  assert(labels.includes(spec.name))
  assert(labels.includes(spec.subtitle.toUpperCase()))
  for (const item of spec.menu) {
    assert(labels.includes(item.name))
    assert(labels.includes(money(item.price)))
  }
  let calls = 0,
    triangles = 0
  const maps = new Set()
  group.traverse((o) => {
    if (!o.isMesh) return
    calls++
    const { index, attributes } = o.geometry
    for (const attr of Object.values(attributes)) {
      assert.equal(attr.count, attributes.position.count)
      assert(attr.array.every(Number.isFinite))
    }
    if (index) assert(index.array.every((i) => i < attributes.position.count))
    triangles += (index ?? attributes.position).count / 3
    if (o.material.map) maps.add(o.material.map)
  })
  const box = new T.Box3().setFromObject(group)
  assert(box.max.x < 3.35 && box.min.x > -3.35)
  assert(box.max.z < 2.2 && box.min.z > -1.35)
  assert(Math.abs(box.min.y) < 0.003 && box.max.y < 3.35)
  assert(calls <= 12 && triangles < 24000)
  const pixels = [...maps].reduce(
    (sum, { image }) => sum + image.width * image.height,
    0,
  )
  group.position.set(291552, 7.3, -173624)
  group.rotation.y = rotation
  group.updateMatrixWorld(true)
  const shoot = (x, y, z, dz, length) => {
    const start = group.localToWorld(new T.Vector3(x, y, z))
    const direction = group
      .localToWorld(new T.Vector3(x, y, z + dz))
      .sub(start)
      .normalize()
    return new T.Raycaster(start, direction, 0, length).intersectObjects(
      group.children,
    )
  }
  // The server can see customers through the aperture. The closed shell
  // behind it, counter edge and wheel wells remain in their own frames.
  for (let x = -1.49; x <= 1.5; x += 0.1) {
    assert.equal(shoot(x, 1.94, 2.8, -1, 2.2).length, 0)
    assert(shoot(x, 1.94, 0.6, -1, 2).length)
  }
  for (let y = 0.45; y <= 2.2; y += 0.125) {
    for (const x of [-0.22, 0, 0.22])
      assert.equal(shoot(x, y, 0.32, 1, 0.55).length, 0)
  }
  const counter = shoot(0, 1.31, 2.5, -1, 2)
  assert(Math.abs(counter[0].distance - 1.12) < 1e-5)
  return { calls, triangles, pixels }
}
try {
  const order = [
    { name: 'Harbor fries', price: 750 },
    { name: 'Cold brew', price: 450 },
  ]
  const first = inspect(
    { name: 'Tide', subtitle: 'Beach kitchen', accent: 0x156057, menu: order },
    0,
  )
  const moved = inspect(
    {
      name: 'Pearl',
      subtitle: 'Surf shack',
      accent: 0x983631,
      menu: [...order].reverse(),
    },
    1.37,
  )
  assert.deepEqual(first, moved)
  console.log('Plaza trailer', first)
} finally {
  if (previous === undefined) delete globalThis.document
  else globalThis.document = previous
}
