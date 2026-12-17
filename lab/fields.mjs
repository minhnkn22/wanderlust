import assert from 'node:assert/strict'
import { readFileSync } from 'node:fs'
import { inflateSync } from 'node:zlib'
import meta from '../src/data/coastal.json' with { type: 'json' }
import { plots, rowsForCell, canopyClimate } from '../src/cropRows.js'
const load = (name) => inflateSync(readFileSync('src/assets/' + name + '.bin'))
const packageData = JSON.parse(load('cropland'))
const data = plots(packageData)
const climate = canopyClimate(meta, load('leafClimate'))
const mapped = new Set()
let lines = 0
const best = [0, 1, 2].map(() => ({ length: 0 }))
for (const [cell, pieces] of Object.entries(data.cells)) {
  const [i, j] = cell.split(':').map(Number)
  assert.ok(Number.isInteger(i) && Number.isInteger(j))
  assert.ok(Number.isInteger(climate(i * 160 + 80, j * 160 + 80)))
  for (const [idx, , rings] of pieces) {
    mapped.add(idx)
    assert.ok(rings.length > 0)
    for (const ring of rings) {
      assert.ok(ring.length >= 6 && ring.length % 2 === 0)
      assert.ok(
        ring.every((x) => Number.isInteger(x) && x >= 0 && x <= data.size * 4),
      )
    }
  }
  const lengths = [0, 0, 0]
  rowsForCell(data, i, j, (p, line, lo, hi, across) => {
    lines++
    assert.ok(hi > lo && lo >= -228 && hi <= 228)
    lengths[p.kind] += hi - lo
    for (const u of [lo, hi]) {
      const x = u * p.c - across * p.s,
        z = u * p.s + across * p.c
      assert.ok(
        x >= -1e-6 &&
          x <= data.size + 1e-6 &&
          z >= -1e-6 &&
          z <= data.size + 1e-6,
      )
      assert.ok(
        Math.abs(
          (j * data.size + z) * p.c -
            (i * data.size + x) * p.s -
            line * p.spacing,
        ) < 1e-6,
      )
    }
  })
  lengths.forEach((length, k) => {
    if (length > best[k].length) best[k] = { length, i, j }
  })
}
const square = [0, 0, 640, 0, 640, 640, 0, 640]
const hole = [100, 100, 400, 100, 400, 400, 100, 400]
const fixture = {
  version: 1,
  size: 160,
  plots: [
    [100, 0, 2],
    [257, Math.PI / 4, 1],
  ],
  cells: {
    '-3:2': [[0, [100, 65, 50], [square, hole]]],
    '-2:2': [[1, [45, 80, 60], [square]]],
  },
}
let count = 0
rowsForCell(plots(fixture), -3, 2, (_, line, lo, hi, across) => {
  if (across > 25 && across < 100) {
    assert.ok(hi <= 25 || lo >= 100)
    count++
  }
})
assert.ok(count > 40)
assert.throws(() => plots({ ...fixture, plots: [[3, 2, 7]] }))
assert.throws(() => canopyClimate(meta, []))
assert.equal(climate(2e9, -3e9), 19)
assert.ok(best.every((t) => t.length > 100))
console.log({
  plots: data.profiles.length,
  mapped: mapped.size,
  classes: [0, 1, 2].map(
    (k) => data.profiles.filter((p) => p.n && p.kind === k).length,
  ),
  cells: Object.keys(data.cells).length,
  lines,
  best,
})
