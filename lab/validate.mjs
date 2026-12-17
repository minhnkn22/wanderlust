import { readFileSync, writeFileSync, readdirSync } from 'node:fs'
import { inflateSync } from 'node:zlib'
import assert from 'node:assert/strict'
const json = (f) => JSON.parse(readFileSync(f, 'utf8'))
const validId = /^[a-z][a-z0-9_-]*$/
function check(p) {
  assert(validId.test(p.id))
  assert(Number.isInteger(p.length) && p.length >= 6 && p.length <= 1000)
  assert(Number.isFinite(p.start) && p.start >= 0 && Number.isFinite(p.seed))
  assert(p.verge >= 6.2 && p.verge <= 6.4)
  if (p.access != null) {
    assert(p.access >= 3 && p.access <= p.length - 3)
    assert.equal(
      (p.start + p.access - 3) % 6,
      0,
      'Gate must align with the six metre rail cells',
    )
  }
  const vehicle = json('lab/vehicles/' + p.vehicle + '.json')
  assert.equal(p.vehicle, vehicle.id)
  assert.equal(
    p.vehicle,
    'juniper',
    'Wire the new rig to the vehicle selector before registering it',
  )
  for (const [at, offset, span, width, height] of p.drifts || []) {
    assert(
      at >= 0 &&
        at < p.length &&
        span >= width &&
        width >= 2 &&
        height > 0 &&
        height / width < 0.36,
    )
    assert(offset - width > p.verge + 4)
  }
  for (const o of p.props) {
    assert(
      ['gate', 'bikes', 'callbox', 'rest', 'boards', 'parasol'].includes(
        o.type,
      ),
    )
    assert(o.at >= 0 && o.at < p.length && o.width > 0 && o.depth > 0)
    const w =
      (Math.abs(Math.cos(o.yaw)) * o.width +
        Math.abs(Math.sin(o.yaw)) * o.depth) /
      2
    assert(Math.abs(o.side) - w >= p.verge, 'Prop crosses the road')
    if (o.side < 0 && p.access != null)
      assert(
        Math.abs(o.at - p.access) > Math.hypot(o.width, o.depth) / 2 + 1.4,
        'Access blocked',
      )
  }
  for (const [name, [offset, hour]] of Object.entries(p.shots)) {
    assert(validId.test(name))
    assert(offset >= 0 && offset < p.length && hour >= 0 && hour < 24)
  }
}
if (process.argv[2] === 'copy') {
  const [src, id, start, label] = process.argv.slice(3)
  const p = json(src)
  Object.assign(p, {
    id,
    start: Number(start),
    label: label || id,
    seed: p.seed + Number(start),
  })
  check(p)
  writeFileSync(
    'lab/sites/' + id + '.json',
    JSON.stringify(p, null, 2) + '\n',
    { flag: 'wx' },
  )
}
const all = readdirSync('lab/sites')
  .filter((x) => x.endsWith('.json'))
  .sort()
  .map((x) => {
    const p = json('lab/sites/' + x)
    assert.equal(p.id + '.json', x)
    check(p)
    return p
  })
  .sort((a, b) => a.start - b.start)
for (let i = 1; i < all.length; i++)
  assert(
    all[i - 1].start + all[i - 1].length <= all[i].start,
    'Overlapping segments',
  )
const registry = all.map(({ id, start, length, access }) => ({
  id,
  start,
  length,
  access,
}))
const result = JSON.stringify(registry, null, 2) + '\n'
if (process.argv[2] === 'check')
  assert.equal(readFileSync('lab/registry.json', 'utf8'), result)
else writeFileSync('lab/registry.json', result)
const data = inflateSync(readFileSync('src/assets/juniper.bin'))
let n = 0
const counts = {}
while (n < data.length) {
  const key = data.toString('ascii', n, n + 24).split('\0')[0],
    v = data.readUInt32LE(n + 24),
    k = data.readUInt32LE(n + 28)
  assert(v > 0 && k % 3 === 0)
  n += 32
  for (let j = 0; j < v; j++, n += 16) {
    const normal = Math.hypot(
      ...[6, 8, 10].map((offset) => data.readInt16LE(n + offset) / 31000),
    )
    assert(normal > 0.99 && normal < 1.01, key + ' invalid normal')
  }
  for (let j = 0; j < k; j++, n += 2) assert(data.readUInt16LE(n) < v)
  counts[key] = k / 3
}
assert.equal(n, data.length)
for (const part of ['brow', 'rim', 'cowl', 'blade', 'weave', 'guide', 'welt'])
  assert(counts[part])
const clips = json('src/data/stride.json')
for (const clip of clips) {
  assert.equal(clip.length, 48)
  for (const pose of clip)
    assert(pose.length === 30 && pose.every(Number.isFinite))
}
console.log(registry, counts, 'Rig, motion and site checks passed')
