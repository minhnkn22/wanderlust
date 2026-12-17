import { studCrossings } from '../src/suspension.js'
import assert from 'node:assert/strict'
const sensors = studCrossings(
  [-1.45, 1.45].flatMap((z) =>
    [-0.82, 0.82].map((x) => ({ position: { x, z } })),
  ),
)
const strikes = []
function test(s, x = 0.82) {
  sensors(
    { s, x, z: -s, angle: 0, speed: 48 },
    { x: 0, angle: 0, z: -s },
    (side, axle) => strikes.push([side, axle]),
  )
}
test(8)
test(13)
test(16)
assert.deepEqual(strikes, [
  [-1, -1],
  [-1, 1],
])
test(26, 1.5)
test(33, 1.5)
test(40, 1.5)
assert.equal(strikes.length, 2)
test(95, -0.82)
test(99, -0.82)
assert.deepEqual(strikes.at(-1), [1, 1])
test(95, -0.82)
test(92, -0.82)
assert.deepEqual(strikes.at(-1), [1, -1])
console.log('Stud crossings passed')
