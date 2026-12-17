import assert from 'node:assert/strict'
import region from '../src/builder/passage.json' with { type: 'json' }
import pack from '../src/data/highland.json' with { type: 'json' }
import road from '../src/data/road.json' with { type: 'json' }
import { align } from '../src/alignment.js'
import { ridge } from '../src/highland.js'
import { arches, construction, ribAt } from '../src/spans.js'
import { castArch } from '../src/bridgeForm.js'
import { bridgeGeometry } from '../src/bridgeGeometry.js'

const paths = arches(region.arches, pack.bridges)
const route = align(road.points)
// Use the raw geographic ties in the offline geometry test. The game
// uses corner smoothing between these same anchors for the final roll.
const along = (s) => {
  const i = route.findIndex((p) => p[3] >= s)
  const a = route[i - 1],
    b = route[i],
    f = (s - a[3]) / (b[3] - a[3])
  return {
    x: a[0] + (b[0] - a[0]) * f,
    z: a[1] + (b[1] - a[1]) * f,
    angle: Math.atan2(a[0] - b[0], a[1] - b[1]),
  }
}
function check(q, along, terrain) {
  const dims = construction(q)
  const { first, last } = dims
  assert.equal((first + q.center) % 6, 0)
  assert.equal((last + q.center) % 6, 0)
  assert.equal(dims.columns.length + 1, dims.bays)
  assert.deepEqual(ribAt(q, q.span / 2), ribAt(q, -q.span / 2))
  assert(Math.abs(ribAt(q, 0)[0] - ribAt(q, 0)[1] - dims.crown) < 0.001)
  assert.equal(dims.towers.length, 2)
  let near = 0,
    far = 0
  for (const detailed of [true, false]) {
    const { geometry } = bridgeGeometry(q, along, terrain, detailed)
    const { position, uv, normal } = geometry.attributes
    assert(position.array.every(Number.isFinite))
    assert(uv.array.every(Number.isFinite))
    assert(normal.array.every(Number.isFinite))
    assert(geometry.index.array.every((i) => i < position.count))
    let zero = 0
    for (let i = 0; i < normal.count; i++) {
      if (Math.hypot(normal.getX(i), normal.getY(i), normal.getZ(i)) < 0.5)
        zero++
    }
    assert.equal(zero, 0)
    let quads = 0,
      footing = 0
    castArch(
      q,
      () => 120,
      (a, b, c, d) => {
        quads++
        for (const [t, w, y] of [a, b, c, d]) {
          assert(t >= first - 1 && t <= last + 1)
          if (y > 0) assert(Math.abs(w) > 4.2)
          if (y < -118) footing++
        }
      },
      detailed,
    )
    assert(footing > 0)
    const triangles = geometry.index.count / 3
    assert(
      triangles <= quads * 2 &&
        triangles >= quads * 2 - 12 * 9 * dims.approaches.length,
    )
    if (detailed) near = triangles
    else far = triangles
    geometry.dispose()
  }
  console.log({ id: q.id, near, far })
  assert(near < 54000 && far < near * 0.55)
}
for (const q of paths) check(q, along, ridge)
const moved = { ...paths[0], id: 'moved', bridge: 85, end: 301, center: 181 }
check(moved, (s) => ({ x: s, z: 12, angle: -Math.PI / 2 }), {
  terrain: () => 2,
  height: (s) => 65 + s * 0.04,
})
assert.throws(() =>
  construction({ ...moved, structure: { ...moved.structure, pitch: 0 } }),
)
assert.throws(() =>
  construction({ ...moved, structure: { ...moved.structure, bays: 0 } }),
)
assert.throws(() =>
  construction({ ...moved, structure: { ...moved.structure, crown: 5 } }),
)
