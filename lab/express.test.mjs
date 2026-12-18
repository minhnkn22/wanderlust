// Renderer-independent checks for the facial movement packed by
// art/expressions.py against the shared portrait.
import assert from 'node:assert/strict'
import { readFileSync } from 'node:fs'
import { inflateSync } from 'node:zlib'
const here = (p) => new URL(p, import.meta.url)
const { units, vertices } = JSON.parse(readFileSync(here('../src/data/express.json')))
const head = inflateSync(readFileSync(here('../src/assets/portrait.bin')))
const count = head.readUInt32LE(0)
assert.equal(count, vertices, 'portrait and expressions share one vertex order')
const packed = new Int16Array(head.buffer.slice(head.byteOffset + 8, head.byteOffset + 8 + count * 10))
const at = (i) => [0, 1, 2].map((k) => packed[i * 5 + k] / 1e5)
const raw = inflateSync(readFileSync(here('../src/assets/express.bin')))
const bank = new Int16Array(raw.buffer.slice(raw.byteOffset, raw.byteOffset + raw.length))
assert.equal(bank.length, units.length * count * 3)
const move = (u, i) => [0, 1, 2].map((k) => bank[(u * count + i) * 3 + k] / 1e5)
for (const name of ['blink', 'smile', 'jaw', 'browUp', 'browDown', 'squint'])
  assert.ok(units.includes(name), name)

// Every unit moves the front of the face and leaves the back of the head alone.
units.forEach((name, u) => {
  let moved = 0,
    left = 0,
    right = 0
  for (let i = 0; i < count; i++) {
    const d = Math.hypot(...move(u, i)),
      p = at(i)
    if (d < 1e-4) continue
    moved++
    assert.ok(p[2] > -0.03 || name === 'jaw', `${name} stays on the face`)
    if (p[0] > 0.004) left += d
    if (p[0] < -0.004) right += d
  }
  assert.ok(moved > 40, `${name} moves ${moved} vertices`)
  assert.ok(Math.abs(left - right) < 0.12 * (left + right), `${name} is balanced`)
})

// A blink lowers the upper lid most of the way across the eye opening.
const blink = units.indexOf('blink')
let drop = 0
for (let i = 0; i < count; i++) {
  const p = at(i)
  if (Math.abs(Math.abs(p[0]) - 0.0317) < 0.012 && Math.abs(p[1] - 0.11) < 0.012)
    drop = Math.max(drop, -move(blink, i)[1])
}
assert.ok(drop > 0.006 && drop < 0.014, `lid travel ${drop}`)
// The jaw opens downward and a smile lifts the mouth corners.
const far = (u, axis, sign) => {
  let best = 0
  for (let i = 0; i < count; i++) best = Math.max(best, sign * move(u, i)[axis])
  return best
}
assert.ok(far(units.indexOf('jaw'), 1, -1) > 0.02)
assert.ok(far(units.indexOf('smile'), 1, 1) > 0.004)
assert.ok(far(units.indexOf('browUp'), 1, 1) > 0.003)
console.log(`Facial movement passed: ${units.length} units on ${count} vertices, lid travel ${(drop * 1000).toFixed(1)} mm`)

// Teeth and tongue from art/mouth.py sit behind the lips and open with the jaw.
{
  const m = inflateSync(readFileSync(here('../src/assets/mouth.bin')))
  const n = m.readUInt32LE(0),
    k = m.readUInt32LE(4)
  const d = new Int16Array(m.buffer.slice(m.byteOffset + 8, m.byteOffset + 8 + n * 12))
  let front = -1,
    open = 0
  for (let i = 0; i < n; i++) {
    front = Math.max(front, d[i * 6 + 2] / 1e5)
    open = Math.max(open, -d[i * 6 + 4] / 1e5)
  }
  assert.equal(m.length, 8 + n * 12 + ((n + 3) & ~3) + k * 2)
  assert.ok(front < 0.1135, `teeth behind the lips at ${front}`)
  assert.ok(open > 0.02, `lower teeth follow the jaw by ${open}`)
  console.log(`Mouth passed: ${n} vertices, ${k / 3} triangles`)
}
