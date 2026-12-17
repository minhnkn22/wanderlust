import assert from 'node:assert/strict'
import { palmForm, offshoot, scrubCoverage } from '../src/canopyRecipe.js'
import { rand } from '../src/geometry.js'
const kinds = new Set()
const palm = (h, id) => palmForm(h, rand(id))
let triangles = 0,
  vertices = 0
for (let i = 0; i < 300; i++) {
  const h = 7 + (i % 12),
    r = rand(i),
    control = rand(i)
  const f = palmForm(h, r)
  for (let j = 0; j < 66; j++) control()
  assert.equal(control(), r(), 'A palm must not move the next roadside prop')
  kinds.add(f.fan)
  assert(f.girth > 0.1 && f.girth < 0.25)
  assert(
    f.fronds.length === 32 && f.fronds[0].rise > 1 && f.fronds.at(-1).rise < 0,
  )
  for (const blade of f.fronds) {
    assert(blade.reach > 0 && blade.span > 0 && blade.reach < 5.1)
    assert(
      Object.values(blade).every(
        (v) => typeof v === 'boolean' || Number.isFinite(v),
      ),
    )
  }
  const strips = f.fan ? 4 : 5
  triangles += 192 + strips * 32 * 4
  vertices += 117 + (strips + 1) * 32 * 3
}
assert.equal(kinds.size, 2)
assert(vertices < 300 * 700 && triangles < 300 * 860)
const fixture = [
  { seed: 49, height: 12, x: 0, z: 0 },
  { seed: 391, height: 8, x: 50, z: -90 },
]
const orchard = (sites) =>
  Object.fromEntries(
    sites.map(({ seed, height }) => [seed, palm(height, seed)]),
  )
const moved = fixture
  .toReversed()
  .map(({ x, z, ...row }) => ({ ...row, x: z - 311800, z: -x - 9950 }))
assert.deepEqual(orchard(fixture), orchard(moved))
let cover = 0,
  margin = 0,
  count = 0
for (const [x, z, y] of [
  [100, 900, 22],
  [-310895, -261737, 138],
]) {
  const ground = (u, v) => y + 0.54 * (u - x) - 0.29 * (v - z)
  const p = offshoot(x, y, z, 2.3, 0.145, ground)
  assert(p && Math.abs(p[1] + 0.24 * p[3] - ground(p[0], p[2])) < 1e-6)
  assert(Math.hypot(p[0] - x, p[2] - z) <= 2)
  for (const skip of [undefined, () => undefined, () => -2, () => 900])
    assert.equal(offshoot(x, y, z, 2.3, 0.121, skip), undefined)
  assert.equal(offshoot(x, y, z, 2.3, 0.95, ground), undefined)
  for (let i = -80; i <= 80; i += 5)
    for (let j = 0; j < 160; j += 5) {
      const a = scrubCoverage(x + i, z + j, 100),
        b = scrubCoverage(x + i, z + j, 344)
      assert(a >= b && b >= 0 && a < 1)
      cover += a
      margin += b
      count++
    }
}
console.log(
  'Trees',
  kinds.size,
  'mean vertices / triangles per palm',
  vertices / 300,
  triangles / 300,
  'shrub density near / far',
  cover / count,
  margin / count,
)
