// The low scrub recipe is renderer-independent and shared by every region.
import assert from 'node:assert/strict'
import { understory } from '../src/canopyRecipe.js'
let near = 0,
  far = 0,
  n = 0
for (let x = -30000; x < 30000; x += 733)
  for (let z = -20000; z < 20000; z += 911) {
    const a = understory(x, z, 40),
      b = understory(x, z, 180)
    assert.ok(a >= 0 && a <= 1.2 && b >= 0 && b <= a + 1e-9)
    assert.equal(understory(x, z, 400), 0)
    assert.equal(a, understory(x, z, 40))
    near += a
    far += b
    n++
  }
assert.ok(near / n > 0.5 && near / n < 0.8, `mean cover near the road ${near / n}`)
assert.ok(far / n < 0.25 * (near / n), 'cover thins with distance')
console.log(`Understory recipe passed: mean chance ${(near / n).toFixed(2)} near, ${(far / n).toFixed(2)} at 180 m`)
