import assert from 'node:assert/strict'
import { bay } from '../src/bayRoute.js'
import { cliff } from '../src/cliffRoute.js'
import { crossings, streetPaint } from '../src/streetPaint.js'
const rows = crossings(bay),
  bars = rows.flatMap((q) => q.marks)
assert.equal(crossings(cliff).length, 0)
assert.deepEqual(rows, crossings({ ...bay, cuts: [...bay.cuts].reverse() }))
assert(bars.length > 25)
for (const d of bars)
  for (const cut of bay.cuts)
    assert(Math.abs(bay.roadAt(cut.x, cut.z).d - d) >= 8)
function sample(low, span) {
  let red = 0,
    area = 0
  for (let a = 0; a < bay.length; a += span) {
    const b = Math.min(bay.length, a + span)
    const paint = streetPaint(
      bay,
      a,
      b,
      {},
      (_, d, e, u, v, h, color) => {
        assert([d, e, u, v, h, color].every(Number.isFinite) && e > d)
        if (h < 0.05) area += (e - d) * Math.abs(v - u)
      },
      low,
    )
    for (let d = a; d < b; d += 2) if (paint(d, Math.min(d + 2, b)).red) red++
  }
  return { red, area }
}
const full = sample(false, 200)
assert.deepEqual(full, sample(true, 100))
assert(full.red > 100)
console.log({ crosswalks: bars.length, ...full })
