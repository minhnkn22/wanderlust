import assert from 'node:assert/strict'
import { readFileSync } from 'node:fs'
import { inflateSync } from 'node:zlib'
import { plots, farming, cropBand, stations } from '../src/cropRows.js'
import { cropBeds, bedStyle } from '../src/cropBeds.js'
import pacific from '../src/builder/coastFarms.json' with { type: 'json' }

// The atlas reserves bands 5, 6 and 7 for foliage fringe and hardware.
assert.deepEqual(
  Object.values(bedStyle)
    .map((style) => style.band)
    .sort(),
  [0, 1, 2, 3, 4],
)
for (const [kind, style] of Object.entries(bedStyle)) {
  assert.ok(
    style.width > 0 && style.width < (kind === 'vine' ? 3.05 : 2.12) * 0.5,
  )
  assert.ok(style.height > 0 && style.rgb.length === 3)
}
const farm = farming(pacific)
const fixture = {
  version: 1,
  belts: [
    { id: 'coast', from: 200, to: 300, beds: ['globe'] },
    { id: 'flats', from: 0, to: 100, beds: ['berry'] },
  ],
}
const use = farming(fixture)
assert.deepEqual(
  use({ at: 250, kind: 0 }),
  farming({ ...fixture, belts: [...fixture.belts].reverse() })({
    at: 250,
    kind: 0,
  }),
)
for (const invalid of [
  { id: 'coast', from: 340, to: 360, beds: ['leaf'] },
  { id: 'bay', from: 280, to: 500, beds: ['leaf'] },
  { id: 'oops', from: 310, to: 320, beds: ['petrol'] },
]) {
  assert.throws(() =>
    farming({ ...fixture, belts: fixture.belts.concat(invalid) }),
  )
}
for (const [at, kind, expect] of [
  [250, 0, 'globe'],
  [55, 0, 'berry'],
  [55, 1, 'tree'],
  [250, 2, 'vine'],
  [100, 0, 'leaf'],
])
  assert.equal(cropBand(use({ at, kind, dry: false }), 246), expect)
const sites = (origin, lo, hi) => {
  const all = []
  stations(lo, hi, origin, 5.8, (t, k) => {
    if (k !== null) all.push([k, Number((t + origin).toFixed(6))])
  })
  return all
}
assert.deepEqual(
  [...sites(-320, 0.2, 159.8), ...sites(-160, 0.2, 159.8)],
  sites(-320, 0.2, 319.8),
)
const ground = (x, z) =>
  4 + 0.08 * Math.cos(x * 0.01) + 0.41 * Math.sin(z * 0.02)
const allow = () => true
function read(pack, select = farm) {
  const data = plots(pack)
  for (const p of data.profiles) p.plan = select(p)
  return data
}
const square = [0, 0, 640, 0, 640, 640, 0, 640]
const patch = (i, at, kind) =>
  read(
    {
      version: 1,
      size: 160,
      plots: [[at, 0.66, kind]],
      cells: { [i + ':2']: [[0, [111, 152, 87], [square]]] },
    },
    use,
  )
for (const [i, at, kind] of [
  [-3, 250, 0],
  [3, 55, 0],
  [-90, 80, 2],
  [214, 5, 1],
]) {
  const sample = patch(i, at, kind)
  const render = (permit) => {
    const roots = []
    const mesh = cropBeds(sample, i, 2, ground, permit, (...p) => roots.push(p))
    return { ...mesh, roots }
  }
  const mesh = render(allow)
  assert.deepEqual(mesh, render(allow))
  assert.equal(render(() => false).positions.length, 0)
  assert.equal(mesh.roots.length > 0, kind === 1)
  assert.ok(mesh.indices.length > 200)
}
const data = read(
  JSON.parse(inflateSync(readFileSync('src/assets/cropland.bin'))),
)
const counts = {}
for (const p of data.profiles)
  counts[p.plan.bed] = (counts[p.plan.bed] || 0) + 1
assert.ok(Object.keys(counts).length === 5)
const main = data.profiles.find((p) => p.at === 563054)
assert.deepEqual(
  new Set(Array.from({ length: 32 }, (_, i) => cropBand(main.plan, i))),
  new Set(['earth', 'globe']),
)
const metrics = {}
let max = 0
for (const key of Object.keys(data.cells)) {
  const [i, j] = key.split(':').map(Number)
  let trees = 0
  const { positions, indices, uv, tints } = cropBeds(
    data,
    i,
    j,
    ground,
    allow,
    () => trees++,
  )
  const n = positions.length / 3
  assert.ok(
    positions.every(
      (v, k) =>
        Number.isFinite(v) && (k % 3 === 1 || (v >= 0 && v <= data.size)),
    ),
  )
  assert.equal(uv.length, 2 * n)
  assert.equal(tints.length, 3 * n)
  assert.ok(uv.every(Number.isFinite) && tints.every(Number.isFinite))
  assert.ok(indices.every((k) => Number.isInteger(k) && k >= 0 && k < n))
  const triangles = indices.length / 3 + 6 * trees
  max = Math.max(max, triangles)
  if (['-1200:-755', '-509:-216', '-1303:-923'].includes(key))
    metrics[key] = { triangles: triangles + 2, trees }
}
assert.ok(max < 31000)
console.log({ cells: Object.keys(data.cells).length, counts, metrics, max })
