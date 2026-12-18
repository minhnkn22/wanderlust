// Renderer-independent checks for the measured figure produced by
// art/figure.py. They read the packed file the game ships.
import assert from 'node:assert/strict'
import { readFileSync } from 'node:fs'
import { inflateSync } from 'node:zlib'
const here = (p) => new URL(p, import.meta.url)
const raw = inflateSync(readFileSync(here('../src/assets/figure.bin')))
const [descLen, count, indexCount] = new Uint32Array(raw.buffer, raw.byteOffset, 3)
let at = 12
const rows = JSON.parse(raw.subarray(at, at + descLen).toString())
at += descLen
const pad = () => (at = (at + 3) & ~3)
const take = (Type, n) => {
  const view = new Type(raw.buffer.slice(raw.byteOffset + at, raw.byteOffset + at + n * Type.BYTES_PER_ELEMENT))
  at += n * Type.BYTES_PER_ELEMENT
  return view
}
pad()
const position = take(Int16Array, count * 3)
take(Int16Array, count * 3)
take(Int16Array, count * 2)
pad()
const joint = take(Uint8Array, count * 4),
  weight = take(Uint8Array, count * 4),
  index = take(Uint16Array, indexCount)
pad()
const part = take(Uint8Array, count)

// The garment patterns and procedural motion address bones by these names
// and rest positions, so the pattern columns must match the recorded rig.
const pattern = JSON.parse(readFileSync(here('../art/pattern-rig.json')))
assert.equal(rows.length, pattern.length)
rows.forEach((r, i) => {
  assert.equal(r.length, 17)
  assert.equal(r[0], pattern[i][0])
  assert.equal(r[1], pattern[i][1])
  assert.ok(r[1] < i, `${r[0]} follows its parent`)
  for (let k = 0; k < 3; k++)
    assert.ok(Math.abs(r[2 + k] - pattern[i][2 + k]) < 1e-4, `${r[0]} pattern position`)
  const d = r.slice(8)
  assert.ok(d.every(Number.isFinite))
  const det =
    d[0] * (d[4] * d[8] - d[5] * d[7]) -
    d[1] * (d[3] * d[8] - d[5] * d[6]) +
    d[2] * (d[3] * d[7] - d[4] * d[6])
  assert.ok(det > 0.05 && det < 20, `${r[0]} keeps volume orientation (${det})`)
})
// Left and right joints mirror in the measured pose.
const byName = new Map(rows.map((r) => [r[0], r]))
for (const r of rows) {
  if (!r[0].includes('Left')) continue
  const o = byName.get(r[0].replace('Left', 'Right'))
  assert.ok(o, r[0])
  // Finger joints keep the few millimetres of asymmetry in the recorded rig.
  const slack = /Hand./.test(r[0]) ? 1e-2 : 4e-3
  assert.ok(Math.abs(r[5] + o[5]) < slack && Math.abs(r[6] - o[6]) < slack, `${r[0]} mirrors`)
}

// Every vertex is fully weighted to real bones and every triangle is valid.
for (let i = 0; i < count; i++) {
  let sum = 0
  for (let k = 0; k < 4; k++) {
    sum += weight[i * 4 + k]
    if (weight[i * 4 + k]) assert.ok(joint[i * 4 + k] < rows.length)
  }
  assert.ok(Math.abs(sum - 255) <= 2, `vertex ${i} weight ${sum}`)
}
assert.ok(index.every((i) => i < count))
const parts = [0, 0, 0, 0, 0]
part.forEach((p) => parts[p]++)
assert.ok(parts.every((n) => n > 50), `body, shirt, trousers, uppers and soles present: ${parts}`)

// Applying the stored fit gives a standing adult: soles on the ground,
// believable stature and a leg length close to half of it.
let low = Infinity,
  high = -Infinity,
  waist = 0
for (let i = 0; i < count; i++) {
  const v = [0, 1, 2].map((k) => position[i * 3 + k] / 14000)
  let y = 0
  for (let k = 0; k < 4; k++) {
    const w = weight[i * 4 + k] / 255
    if (!w) continue
    const r = rows[joint[i * 4 + k]]
    y += w * (r[11] * (v[0] - r[2]) + r[12] * (v[1] - r[3]) + r[13] * (v[2] - r[4]) + r[6])
  }
  low = Math.min(low, y)
  high = Math.max(high, y)
  if (part[i] === 2) waist = Math.max(waist, y)
}
const neck = byName.get('mixamorigNeck') ?? rows.find((r) => /Neck/.test(r[0]))
const hip = rows.find((r) => /LeftUpLeg/.test(r[0]))
assert.ok(Math.abs(low) < 0.012, `soles at ${low}`)
assert.ok(hip[6] / neck[6] > 0.58 && hip[6] / neck[6] < 0.68, `hip to neck height ${hip[6] / neck[6]}`)
assert.ok(waist > hip[6] && waist < neck[6], 'trousers end between hip and neck')

// The hip table that jackets clear is ordered and plausible.
const { hips } = JSON.parse(readFileSync(here('../src/data/figure.json')))
hips.forEach((r, i) => {
  assert.ok(r.every(Number.isFinite) && r[1] > 0.08 && r[1] < 0.25 && r[2] > 0 && r[3] > 0)
  if (i) assert.ok(Math.abs(r[0] - hips[i - 1][0] - 0.02) < 1e-6)
})
console.log(
  `Measured figure passed: ${rows.length} joints, ${count} vertices, ${indexCount / 3} triangles, parts ${parts}, body top ${high.toFixed(3)}`,
)
