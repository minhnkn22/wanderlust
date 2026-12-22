import assert from 'node:assert/strict'
import { surfMix } from '../src/swell.js'
import { wharfSound } from '../src/wharfSound.js'

// Two distinct coordinates, distances from the beach and camera bearings.
function listen(fps, x, z, distance, seaPan, rain, wood) {
  const calls = [],
    crests = []
  const tick = wharfSound((...args) => calls.push(args))
  for (let i = 0; i < 120 * fps; i++) {
    const t = i / fps
    const surf = surfMix(x, z, t, rain, distance)
    const p = tick(t, { surf, wharf: 1, seaPan, rain, wood }, true, true)
    assert(Math.abs(p.surfPan) < 0.07 && p.sprayPan * seaPan < 0)
    assert(p.foam >= 0.21 && p.foam <= 0.46)
    if (p.deck) {
      assert(surf.crash >= 0.52)
      assert(!crests.length || t - crests.at(-1) >= 3.4)
      crests.push(t)
    }
  }
  for (const [t, hz, end, span, gain, pan, attack] of calls) {
    assert([t, hz, end, span, gain, pan, attack].every(Number.isFinite))
    assert(span > attack && attack > 0 && gain > 0 && gain < 0.23)
    assert(Math.abs(pan) <= 1 && hz > 0 && end > 0)
  }
  assert(16 <= crests.length && crests.length <= 21)
  if (wood) assert(calls.length > 2 * crests.length)
  else assert.equal(calls.length, 2 * crests.length)
  return { calls, crests }
}
const dry = listen(24, -15153, -2710, 250, 1, 0, true)
const rain = listen(60, -15153, -2710, 250, -1, 1, true)
assert.equal(dry.crests.length, rain.crests.length)
for (const [i, t] of dry.crests.entries())
  assert(Math.abs(t - rain.crests[i]) < 0.05)
assert.equal(dry.calls[0][5], -rain.calls[0][5])
assert(dry.calls[0][4] < rain.calls[0][4])
listen(12, 72, 14, 4, -1, 0.45, false)

const calls = []
const tick = wharfSound((...args) => calls.push(args))
const high = { wharf: 1, seaPan: 1, surf: { crash: 0.82 } }
const low = { ...high, surf: { crash: 0 } }
assert.equal(tick(0, { deck: true }, true, true), null)
assert.equal(tick(1, high, false, true), null)
assert.equal(tick(2, { ...high, room: 'cafe' }, true, true), null)
assert(tick(3, { ...high, wharf: 0.1 }, true, true).sprayPan > 0)
tick(4, low, true, true)
tick(5, high, true, false)
tick(6, high, true, true)
assert.equal(calls.length, 0)
tick(7, low, true, true)
assert(tick(8, high, true, true).deck)
tick(8.5, low, true, true)
assert(!tick(9, high, true, true).deck)
assert.equal(calls.length, 2)
console.log(
  'Pier sound passed for two minutes per fixture, wet and dry waves, pan, mute and cooldown',
)
await import('./spatialSound.mjs')
