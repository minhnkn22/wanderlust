import assert from 'node:assert/strict'
import { fitView, maneuvers, movingScale } from '../src/wayfinding.js'
import { laneGuide } from '../src/townDrive.js'
import { bluffProfile } from '../src/bluff.js'
import { moveStack, curb, payMeter, timeLeft } from '../src/travelLife.js'
import spec from '../src/builder/districts/sm.json' with { type: 'json' }
import data from '../src/data/sm.json' with { type: 'json' }

const bends = [0, 0, 0, -61, -64, -61, -64, -190]
assert.deepEqual(
  maneuvers(bends, 0).map((t) => t.kind),
  ['left', 'right'],
)
assert.equal(maneuvers(bends, Math.PI)[0].kind, 'uturn')
assert.equal(maneuvers([0, 0, 0, 0, 0, -100], 0).length, 0)
assert(movingScale(true, false, 54) < movingScale(true, false, 15))
assert(movingScale(false, true, 3) > movingScale(false, false, 0))
for (const [w, h, line] of [
  [340, 540, [...bends, -560000, -345000]],
  [1200, 720, bends],
]) {
  const f = fitView(line, w, h, 60)
  for (let i = 0; i < line.length; i += 2) {
    assert(Math.abs(line[i] - f.x) * f.k <= w / 2 - 59.999)
    assert(Math.abs(line[i + 1] - f.z) * f.k <= h / 2 - 59.999)
  }
}
const go = laneGuide(data, null, null, 1)
for (const [x, z] of [
  [1.7, -875],
  [1.7, -915],
]) {
  const leg = go({ x, z, angle: 0 })
  const turn = maneuvers(leg, 0)[0]
  assert.equal(turn.kind, 'left')
  assert(Math.abs(turn.d - (z + 969)) < 12)
  assert.deepEqual(leg.slice(-2), data.entry)
}
for (const [x, z] of [
  [0, 0],
  [125, -355],
]) {
  const shift = ([u, v]) => [u + x, v + z]
  const b = spec.bluff
  const g = bluffProfile(
    { ...b, crest: shift(b.crest), bottom: shift(b.bottom) },
    {
      labels: data.labels
        .filter((a) => a[0] === b.name)
        .map(([k, l]) => [k, l.map((a, i) => a + (i % 2 ? z : x))]),
    },
  )
  assert.equal(g.height(g.x, g.z), b.rise)
  assert.equal(g.height(g.bx, g.bz), 0)
  for (let v = g.bz; v + 1 <= g.z; v++) {
    const dy = g.height(g.center(v + 1), v + 1) - g.height(g.center(v), v)
    assert(dy >= 0 && dy < 0.08)
  }
}
for (const [k, field, n] of [
  ['coffee', 'sips', 2],
  ['water', 'ml', 375],
  ['meal', 'bites', 1],
]) {
  const pack = {
    [k]: 2,
    [field]: n,
    held: k,
    servings: { [k]: [{ serial: '21.1' }] },
  }
  const bin = {}
  assert(moveStack(pack, bin, k))
  assert.equal(pack.held, null)
  assert.equal(pack[k], 0)
  pack[k] = 1
  assert(moveStack(structuredClone(bin), pack, k))
  assert.equal(pack[k], 3)
  assert.equal(pack[field], n)
  assert.equal(pack.servings[k][0].serial, '21.1')
  assert(!moveStack(bin, pack, k))
}
for (const [zone, car] of [
  [spec.parking, { x: 6, z: -661 }],
  [
    { ...spec.parking, start: [0, 0], end: [55, 0] },
    { x: 21, z: -7 },
  ],
]) {
  const plan = { parking: zone, id: 'test' }
  const wallet = { cash: 245 }
  assert(!curb(zone, { x: zone.start[0], z: zone.start[1] }))
  assert(payMeter(wallet, 23.5, plan, 'EV', car))
  assert.equal(timeLeft(wallet, 0, plan.id, 'EV', car), 30)
  assert.equal(timeLeft(wallet, 0.55, plan.id, 'EV', car), 0)
  assert.equal(timeLeft(wallet, 0, plan.id, '4x4', car), 0)
  assert(!payMeter(wallet, 0, plan, 'EV', car))
  assert.equal(wallet.cash, 45)
}
console.log(
  'Incline grade, lane guidance, speed zoom, route bounds, vehicle stacks and meter expiry passed',
)
