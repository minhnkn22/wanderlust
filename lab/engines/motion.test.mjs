import assert from 'node:assert/strict'
import { readFileSync } from 'node:fs'
import { createMotion } from './web/motion.js'
const block = JSON.parse(
  readFileSync(process.argv[2] || 'dist/compare/layout.json'),
)
assert.equal(block.id, 'sf/golden-gate')
assert.equal(block.model.electric, true)
for (const layout of [
  block,
  {
    ...block,
    grade: -0.11,
    parking: [-4.7, 3.2],
    trees: [-12, 13],
    bays: [16, -18],
  },
]) {
  const m = createMotion(layout)
  const run = (s, ...keys) => {
    const k = new Set(keys)
    for (let i = 0; i < 90 * s; i++) m.tick(1 / 90, k)
    assert(m.frame(0).every(Number.isFinite))
  }
  for (let i = 0; i < 5; i++) {
    m.start(i)
    assert.equal(m.frame(1).length, 20)
  }
  m.start(1)
  run(5.5, 'KeyW')
  assert(m.player.x > 1, 'walk through the front door')
  run(6, 'KeyS')
  assert(m.player.x < -6)
  m.start(1)
  run(1.2, 'KeyD')
  run(6, 'KeyW')
  assert(m.player.x < -1, 'wall beside entrance')
  m.start(1)
  Object.assign(m.player, { x: m.car.x - 1.65, z: m.car.z })
  m.board()
  assert(m.player.drive)
  m.board()
  assert(!m.player.drive)
  run(0.14, 'Space')
  assert(m.player.lift > 0.1)
  run(1)
  assert.equal(m.player.lift, 0)
  m.start(2)
  run(2, 'KeyW')
  assert(m.car.z < 24 && m.car.speed > 4)
  assert(m.board().includes('Brake'))
  run(0.3, 'KeyW', 'KeyA')
  assert(m.car.angle > 0)
  run(2, 'Space')
  assert.equal(m.car.speed, 0)
  m.start(2)
  run(11, 'KeyW')
  assert(m.car.z < -65 && m.car.z > -layout.extent)
  run(1, 'KeyS')
  assert(m.car.speed < 0)
  assert.equal(m.frame(0)[8], m.car.z * layout.grade - 0.018)
  console.log(
    'Block, lobby, boarding, road grade and bounds OK',
    layout.grade,
  )
}
