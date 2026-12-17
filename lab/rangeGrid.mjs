import assert from 'node:assert/strict'
import { readFileSync } from 'node:fs'
import { inflateSync } from 'node:zlib'
import relief from '../src/data/ranges.json' with { type: 'json' }
import coast from '../src/data/coastal.json' with { type: 'json' }
import route from '../src/data/road.json' with { type: 'json' }
import links from '../src/data/refined.json' with { type: 'json' }
import { align } from '../src/alignment.js'
import { roadGrid } from '../src/roadSurvey.js'
import { rangeGrid, rangePatch } from '../src/rangeGrid.js'
const decode = (name) =>
  inflateSync(
    readFileSync(new URL('../src/assets/' + name + '.bin', import.meta.url)),
  )
const grid = rangeGrid(relief, decode('ranges'))
const buf = decode('coastal')
const shore = roadGrid(
  coast,
  new Int16Array(buf.buffer, buf.byteOffset, buf.length / 2),
  decode('cover'),
)
const line = align(route.points, links)
const length = line.at(-1)[3]
let idx = 1
function point(s) {
  while (idx > 1 && line[idx - 1][3] > s) idx--
  while (idx < line.length - 1 && line[idx][3] < s) idx++
  const a = line[idx - 1],
    b = line[idx]
  const t = (s - a[3]) / (b[3] - a[3])
  return [a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t]
}
// Check the complete footprint at every mile marker plus the destination.
// Check the outer corners on every 80 m interval between the markers.
let stations = 0,
  samples = 0,
  rings = 0
for (let m = 0; m <= Math.ceil(length / 1609.344); m++) {
  const [cx, cz] = point(Math.min(m * 1609.344, length)).map(
    (x) => 5 * Math.round(x / 320),
  )
  for (let i = -88; i <= 88; i++)
    for (let j = -88; j <= 88; j++) {
      const h = grid.at(cx + i, cz + j)
      if (!Number.isFinite(h) || h > 3000 || h < -4)
        throw Error('Missing or invalid terrain at mile ' + m)
      samples++
    }
  stations++
}
for (let s = 0; s < length; s += 80) {
  const [cx, cz] = point(s).map((x) => 5 * Math.round(x / 320))
  for (const i of [-88, 88])
    for (const j of [-88, 88])
      assert.ok(Number.isFinite(grid.at(cx + i, cz + j)))
  rings++
}
// Outward rays from exposed headlands used to pick up a flat island across the Pacific.
let wet = 0
for (const s of [506700, 501500]) {
  const [x, z] = point(s)
  for (let r = 900; r < 5250; r += 64) {
    const h = grid.at(Math.round((x - r) / 64), Math.round(z / 64))
    assert.equal(h, -4, 'Ocean relief at ' + [s, r])
    wet++
  }
}
let seams = 0,
  triangles = []
for (const station of [158915, 200705, 501500, 506700, 563054, 630300]) {
  const [x, z] = point(station).map((x) => 320 * Math.round(x / 320))
  const fine = rangePatch(grid, shore.shoreGround, x, z, true),
    outer = rangePatch(grid, null, x, z, false)
  for (const patch of [fine, outer]) {
    assert(patch.points.every(Number.isFinite))
    assert(patch.indices.every((n) => n < patch.points.length / 3))
    assert.equal(patch.indices.length % 3, 0)
  }
  triangles.push((fine.indices.length + outer.indices.length) / 3)
  const h = (p, n, i, j) => p.points[(i + j * n) * 3 + 1]
  for (let side of [0, 72])
    for (let j = 0; j <= 72; j++) {
      const a = Math.floor(j / 2),
        b = Math.ceil(j / 2),
        S = 70 + side / 2
      for (const v of [true, false]) {
        const read = (p, n, i, k) => (v ? h(p, n, i, k) : h(p, n, k, i))
        const y =
          (read(outer, 177, S, 70 + a) + read(outer, 177, S, 70 + b)) * 0.5
        assert.equal(read(fine, 73, side, j), y)
        assert.equal(fine.fine[v ? side + 73 * j : j + 73 * side], y)
        assert.equal(
          outer.fine[v ? S + 177 * (70 + a) : 70 + a + 177 * S],
          read(outer, 177, S, 70 + a),
        )
        seams++
      }
    }
}
// Relocation and order independent signed deltas on either side of the origin.
const meta = {
  version: 1,
  spacing: 64,
  side: 2,
  vertical: 2,
  tiles: [
    [0, 0],
    [-1, 0],
  ],
}
const data = new Uint8Array([
  7, 255, 6, 1, 3, 1, 4, 1, 0, 255, 0, 0, 0, 0, 0, 0,
])
const mock = rangeGrid(meta, data)
assert.equal(mock.at(1, 0), 12)
assert.equal(mock.at(-1, 0), 8)
assert.equal(mock.at(2, 0), undefined)
assert.equal(
  rangeGrid(
    {
      ...meta,
      tiles: [
        [30, -3],
        [-1, 0],
      ],
    },
    data,
  ).at(61, -6),
  12,
)
assert.equal(
  rangeGrid(
    { ...meta, tiles: meta.tiles.toReversed() },
    new Uint8Array([3, 1, 4, 1, 7, 255, 6, 1, 0, 0, 0, 0, 0, 255, 0, 0]),
  ).at(-1, 0),
  8,
)
assert.throws(() =>
  rangeGrid(
    {
      ...meta,
      tiles: [
        [1, 1],
        [1, 1],
      ],
    },
    data,
  ),
)
assert.throws(() => rangeGrid(meta, data.slice(1)))
console.log({ stations, samples, rings, seams, wet, triangles })
