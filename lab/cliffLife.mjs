// Check geography, contact, timing, sound and replay independently of WebGL.
import assert from 'node:assert/strict'
import { cliff, compileCliff } from '../src/cliffRoute.js'
import pack from '../src/builder/cliffLife.json' with { type: 'json' }
import input from '../src/builder/westCliff.json' with { type: 'json' }
import {
  cliffMix,
  offshore,
  seaY,
  surferPose,
  podPose,
} from '../src/cliffMotion.js'
import { surfBreak } from '../src/cliffBreak.js'
const { hypot, abs, cos, sin } = Math
const delta = (a, b) => hypot(a.x - b.x, a.z - b.z)
const check = (site) => {
  const { moorings, pods, breaks } = offshore(site)
  let min = Infinity,
    max = 0
  assert.equal(breaks.length, 2)
  assert.equal(moorings.length, 8)
  assert.equal(pods.length, 4)
  for (const p of moorings) {
    assert.ok(site.shore(p.x, p.z) < -100)
    assert.ok(Math.abs(seaY(site, p.x, p.z, 70, 1) + 0.32) < 0.61)
  }
  for (const center of breaks) {
    let rides = 0
    for (let tick = 0; tick <= 2400; tick++) {
      const t = tick / 20
      const group = []
      for (let i = 0; i < 4; i++) {
        const a = surferPose(site, center, t, i),
          b = surferPose(site, center, t + 0.05, i)
        assert.ok(Object.values(a).every(Number.isFinite))
        assert.ok(delta(a, b) < 0.36 && abs(a.y - b.y) < 0.33)
        assert.ok(cos(a.angle - b.angle) > 0.966)
        assert.ok(site.shore(a.x, a.z) < -60)
        for (const p of group) min = Math.min(min, delta(p, a))
        for (const p of moorings) assert.ok(delta(a, p) > 30)
        max = Math.max(max, delta(a, b) * 20)
        if (a.ride > 0.999) {
          const u =
            (a.x - center[0]) * cos(0.17) + (a.z - center[1]) * sin(0.17)
          const w = surfBreak(center, t, u, (i * 2) % 4)
          assert.ok(w.fade > 0.9 && abs(w.y - a.y) < 0.47 && delta(w, a) < 0.79)
          rides++
        }
        group.push(a)
      }
    }
    assert.ok(rides > 1800 && min > 6)
  }
  for (const pod of pods) {
    for (let i = 0; i < 3; i++) {
      for (let t = 0; t < 98; t += 0.13) {
        const a = podPose(pod, i, t)
        assert.ok(site.shore(a.x, a.z) < -27)
        assert.ok(moorings.every((m) => delta(a, m) > 16))
        assert.ok(breaks.every(([x, z]) => hypot(a.x - x, a.z - z) > 77))
      }
    }
  }
  for (let d = 0; d < site.length; d += 3) {
    const { x, z } = site.at(d, -3)
    const a = cliffMix(site, x, z, 71.1, 0, 0.43),
      b = cliffMix(site, x, z, 71.1, 0, 0.43 + Math.PI)
    assert.ok(abs(a.seaPan) <= 1 && abs(a.seaPan + b.seaPan) < 1e-6)
    assert.deepEqual(a.surf, b.surf)
    assert.ok(a.distance >= 6 && a.distance < 235)
    assert.ok(Object.values(a.surf).every(Number.isFinite))
  }
  console.log(
    'Minimum board separation',
    min.toFixed(2),
    'm, peak speed',
    max.toFixed(2),
    'm/s',
  )
}
check(cliff)
const offset = ([x, z]) => [x + 22, z - 84]
const moved = compileCliff(
  {
    ...input,
    road: input.road.map(offset),
    coast: input.coast.map(offset),
    points: Object.fromEntries(
      Object.entries(input.points).map(([id, p]) => [id, offset(p)]),
    ),
    surf: input.surf.toReversed(),
  },
  { x: -300, z: 400, s: 3 },
)
check(moved)
const opts = pack.sites[cliff.id]
assert.throws(() =>
  offshore(cliff, { ...opts, moorings: [['absent', 0, 0, 0, 1]] }),
)
assert.throws(() =>
  offshore(cliff, { ...opts, pods: [['light', 0, 0, NaN, 1]] }),
)
assert.throws(() => offshore({ ...cliff, surf: ['none'] }))
console.log('Lookouts, motion, shoreline audio and shifted site passed')
