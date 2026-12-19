import assert from 'node:assert/strict'
import { terrainFringe, sameTerrainWindow } from '../src/terrain.js'
import { along, points, project, rawPoint } from '../src/drivePath.js'
import { bankPlant } from '../src/canopyRecipe.js'
import habitat from '../src/builder/pacificHabitat.json' with { type: 'json' }

assert.deepEqual(terrainFringe(159, 0), [])
assert.deepEqual(terrainFringe(159, 0, { x: -500, z: 0 }), [])
assert.equal(terrainFringe(159, 0, { x: 159, z: 0 }), undefined)
assert.deepEqual(terrainFringe(-80, -80, { x: -79, z: -80 }), [])
for (const dx of [-1, 0, 1])
  for (const dz of [-1, 0, 1]) {
    if (!dx && !dz) continue
    const x = -160 + dx * 79 - 80,
      z = 160 + dz * 79 + 80
    const ring = (x, z) => {
      const center = [Math.floor(x / 160), Math.floor(z / 160)]
      return Array.from({ length: 49 }, (_, k) =>
        [center[0] + Math.floor(k / 7) - 3, center[1] + (k % 7) - 3].join(':'),
      )
    }
    const current = new Set(ring(x, z))
    const needed = new Set(
      [
        ...ring(x + 2 * dx, z),
        ...ring(x, z + 2 * dz),
        ...ring(x + 2 * dx, z + 2 * dz),
      ].filter((k) => !current.has(k)),
    )
    const next = terrainFringe(x, z, { x: x - dx, z: z - dz })
    assert.equal(next.length, needed.size)
    assert.deepEqual(new Set(next.map((pair) => pair.join(':'))), needed)
    assert.deepEqual(terrainFringe(x, z, { x: x + dx, z: z + dz }), [])
  }

// A returning arm inside the new search window could change the ground.
const fold = [
  [-3120, 80, 0, 0],
  [-1000, 80, 0, 2120],
  [80, 80, 0, 3200],
  [1185, 80, 0, 4305],
  [1185, 120, 0, 4345],
  [120, 120, 0, 5410],
  [70, 120, 0, 5460],
]
assert.equal(
  sameTerrainWindow(0, 0, 3200, 3260, fold.slice(0, 4), fold[2]),
  true,
)
assert.equal(sameTerrainWindow(0, 0, 3200, 3260, fold, fold[2]), false)
assert.equal(sameTerrainWindow(0, 0, 3260, 3200, fold, fold[2]), false)
assert.equal(sameTerrainWindow(0, 0, 3200, 5600, fold, fold[2]), false)

let reused = 0
for (const s of [15460, 16840, 17510, 22920, 299278, 535000]) {
  for (const dir of [-1, 1]) {
    const a = along(s),
      b = along(s + dir * 64)
    for (const [i, j] of terrainFringe(a.x, a.z, along(s - dir))) {
      if (!sameTerrainWindow(i, j, s, b.s, points, rawPoint(s))) continue
      for (let u = -5; u <= 165; u += 10)
        for (let v = -5; v <= 165; v += 10) {
          const x = i * 160 + u,
            z = j * 160 + v
          assert.deepEqual(project(x, z, s, 2200), project(x, z, b.s, 2200))
        }
      reused++
    }
  }
}
assert(reused >= 14)
console.log('Terrain fringe and projection windows passed for', reused, 'cells')

for (const [x, z] of [
  [-15180, -3200],
  [-15740, -3160],
]) {
  const plant = (d, seed, yaw) => bankPlant(x, z, d, seed, yaw, habitat.wind)
  for (const d of [-20, 0, 12, 13, 34, 60])
    assert.equal(plant(d, 0, 0), undefined)
  const toe = plant(15, 0, 0.5),
    upper = plant(27, 0, 0.5)
  assert.equal(toe.form, 'grass')
  assert.equal(upper.form, 'sage')
  assert(upper.height > toe.height && upper.dryness < toe.dryness)
  assert.deepEqual(upper, plant(27, 0, 0.5))
  assert.equal(plant(13.1, 0.1, 0.5), undefined)
  assert.equal(plant(33.9, 0.1, 0.5), undefined)
}
