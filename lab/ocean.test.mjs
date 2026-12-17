import assert from 'node:assert/strict'
import { existsSync } from 'node:fs'
import pacific from '../src/builder/pacificWater.json' with { type: 'json' }
import {
  marineClimate,
  fieldWidth,
  coastStep,
  strandField,
} from '../src/seaField.js'
const at = marineClimate(pacific)
for (const [s, photo, ...v] of pacific.samples) {
  assert(
    existsSync(
      new URL('../src/assets/journey/' + photo + '.webp', import.meta.url),
    ),
  )
  at(s, []).forEach((a, i) => assert(Math.abs(v[i] - a) < 1e-8))
}
assert(at(503735, [])[1] > at(285000, [])[1])
for (let s = 0; s < 727158; s += 32) {
  const a = at(s, []),
    b = at(s + 32, [])
  assert(a.every((v, k) => v >= 0 && v <= 1 && Math.abs(v - b[k]) < 0.04))
}
assert.throws(() =>
  marineClimate({ ...pacific, samples: [...pacific.samples].reverse() }),
)
const transformed = marineClimate({
  ...pacific,
  samples: pacific.samples.map(([s, ...args]) => [s + 3200, ...args]),
})
assert.deepEqual(transformed(17894, []), at(14694, []))
const n = fieldWidth
for (const [x, z, rot] of [
  [0, 0, false],
  [-119040, 27520, true],
]) {
  const map = strandField()
  const labels = (u, v) => ((rot ? v - z : u - x) >= 0 ? 8 : 1)
  const byte = (u, v) =>
    map.data[2 * ((u - map.x) / coastStep + ((v - map.z) / coastStep) * n)]
  assert(map.update(x, z, labels))
  assert.equal(byte(x, z), 144)
  assert.equal(byte(rot ? x : x - 32, rot ? z - 32 : z), 112)
  const before = map.data.slice()
  assert(!map.update(x + 2, z - 4, labels))
  assert(map.update(x + 128, z - 128, labels))
  for (let i = 10; i < n - 10; i++)
    for (let j = 10; j < n - 10; j++)
      assert.equal(map.data[2 * (j * n + i)], before[2 * ((j - 4) * n + i + 4)])
}
const grid = strandField()
grid.update(0, 0, (u, v) => (u >= 0 ? 8 : undefined))
assert(
  grid.data.every((v, i) =>
    i % 2 ? v === 255 || v === 0 : v === 254 || v === 0,
  ),
)
console.log(
  'Sampled 27 regional water profiles, rotated and shifted shore masks, unknown data and recentered textures.',
)
