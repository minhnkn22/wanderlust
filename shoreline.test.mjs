import assert from 'node:assert/strict'
import { swellAt, safeSurge, waterCeiling, maxSurge } from './src/swell.js'
import { ankle, phaseRate } from './src/gait.js'

// Unsurveyed highway, through the transition to the high relief near
// Carbon Beach. Check even where the shoreline estimate lands on a bend.
let peak = -Infinity,
  prior = -Infinity,
  count = 0
for (const wind of [0, 0.4, 1])
  for (let i = 0; i < 3600; i++) {
    const t = i / 60,
      x = -22500 - t * 38,
      z = -2570 + t * 7
    for (const q of [-160, -35, -10, -4, 0, 3, 7, 24, 39, 87]) {
      const { height } = swellAt(x, z, q, t, wind)
      prior = Math.max(prior, -0.32 + height)
      assert(Math.abs(height) <= maxSurge)
      for (const level of [-0.32, -0.345, -0.54, -1, -1.72, -2.4]) {
        const y = level + safeSurge(level, height)
        assert(y <= waterCeiling + 1e-8)
        peak = Math.max(peak, y)
        if (level === -2.4) assert.equal(y, level + height)
        count++
      }
    }
  }
assert(prior > 0 && peak < -0.11)
console.log('Road clearance passed', { count, peak, prior })
for (const run of [0, 0.5, 1]) {
  const rate = phaseRate(run)
  for (const dir of [-1, 1]) {
    const base = dir === 1 ? Math.PI : 0
    const landed = ankle(base, dir, run, 1)
    const midway = ankle(base + rate * 0.36, dir, run, 1)
    assert(Math.abs(landed.z - midway.z - 0.36) < 1e-6)
    assert.equal(midway.lift, 0)
    for (let i = 0; i <= 120; i++) {
      const step = ankle(base + (i * Math.PI) / 60, dir, run, 1, 0.3)
      assert(Number.isFinite(step.pitch + step.z) && step.lift >= 0)
    }
  }
}
console.log('Stance speed and foot clearance passed')

// Verify that the exact index buffers and contact heights agree, including
// diagonal edges and negative world coordinates across a tile boundary.
const { terrainTile, slopePace } = await import('./src/terrain.js')
const banks = [
  { x: 0, z: -76, c: 0.97, s: 0.243, length: 17, width: 5.6, h: 1.48 },
]
function meshTile(x0, n) {
  const xyz = [],
    weights = []
  for (let i = 0; i <= n; i++)
    for (let j = 0; j <= n; j++) {
      const x = x0 + (i * 160) / n,
        z = -160 + (j * 160) / n
      xyz.push(x, 0.06 * Math.sin(x * 0.5) * Math.cos(z * 0.13), z)
      weights.push(x, 1)
    }
  return terrainTile(x0, -160, n, xyz, weights, banks)
}
for (const n of [16, 40]) {
  const a = meshTile(-160, n),
    b = meshTile(0, n)
  for (let j = 0; j < 1600; j++)
    assert(
      Math.abs(a.height(0, -160 + j / 10) - b.height(0, -160 + j / 10)) < 1e-6,
    )
  for (const tile of [a, b]) {
    const { points, index } = tile
    for (let i = 0; i < index.length; i += 3) {
      const centroid = (k) =>
        (points[3 * index[i] + k] +
          points[3 * index[i + 1] + k] +
          points[3 * index[i + 2] + k]) /
        3
      assert(
        Math.abs(tile.height(centroid(0), centroid(2)) - centroid(1)) < 1e-6,
      )
    }
  }
}
assert(slopePace(0.28) < slopePace(-0.28) && slopePace(-0.28) < slopePace(0))
console.log(
  'Dense and coarse terrain triangles, tile boundaries and slope response passed',
)

// Deformation is part of the collision mesh and must agree on both
// sides of the tile border, including after repeated tire passes.
for (const n of [16, 40]) {
  const pair = [meshTile(-160, n), meshTile(0, n)]
  const start = pair[0].height(0, -76)
  for (const tire of [false, true, true]) {
    for (const tile of pair) {
      tile.press(0, -76, 0.33, tire, () => {})
      assert(
        Math.abs(start - tile.height(0, -76) - (tire ? 0.032 : 0.014)) < 1e-6,
      )
    }
    for (let i = -5; i <= 5; i++) {
      const z = -76 + i * 0.07
      assert(Math.abs(pair[0].height(0, z) - pair[1].height(0, z)) < 1e-6)
    }
  }
}
const { suspension } = await import('./src/suspension.js')
for (const fps of [24, 60, 144]) {
  const wheels = [-1, 1].flatMap((s) =>
    [-1, 1].map((d) => ({
      position: { x: s * 0.873, y: 0.368, z: d * 1.445 },
    })),
  )
  const settle = suspension(wheels)
  const a = { x: 0, z: 0, angle: 0 }
  const bump = (x, z) => (x < 0 && z < 0 ? 0.107 : 0)
  settle(a, () => 0, 1, 1 / fps)
  const start = settle(a, bump, 1, 1 / fps)
  assert(start.y > 0 && start.y < 0.024 && wheels[0].position.y > 0.44)
  let end
  for (let i = 0; i < fps * 2; i++) end = settle(a, bump, 1, 1 / fps)
  assert(Math.abs(end.y - 0.107 / 4) < 0.00001 && end.bank < 0 && end.pitch > 0)
  assert(wheels[1].position.y < 0.36 && wheels[0].position.y > 0.38)
  settle(a, null, 0, 1 / fps)
  assert(wheels.every((w) => w.position.y === 0.368))
}
console.log('Sand compaction, border continuity and suspension response passed')

const { supportFoot } = await import('./src/gait.js')
for (const run of [0, 1]) {
  const lock = supportFoot()
  const root = { position: { x: 0, z: 0 }, rotation: { y: 0 } }
  const x = run ? 0.054 : 0.07
  const first = ankle(0, -1, run, 1)
  for (let i = 0; i <= 16; i++) {
    root.rotation.y = i * 0.005
    const distance = i * 0.026
    root.position.z = distance
    root.position.x = distance * 0.01
    const step = ankle(distance * phaseRate(run), -1, run, 1)
    const side = lock(root, step, x, run, 1, true)
    const c = Math.cos(root.rotation.y),
      s = Math.sin(root.rotation.y)
    assert(Math.abs(root.position.x + c * side + s * step.z - x) < 1e-6)
    assert(Math.abs(root.position.z - s * side + c * step.z - first.z) < 1e-6)
  }
}
console.log('Ankle anchors hold through a gentle turn')
