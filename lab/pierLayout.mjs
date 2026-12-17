import assert from 'node:assert/strict'
import {
  shore,
  offshore,
  entrance,
  gatePosts,
  picnic,
  pierBlocked,
} from '../src/pierLayout.js'
import region from '../src/builder/malibu.json' with { type: 'json' }

const huts = [...shore, ...offshore]
assert.equal(new Set(huts.map((a) => a.id)).size, huts.length)
for (const h of huts) {
  assert.ok([h.x, h.z, h.depth, h.width].every(Number.isFinite))
  assert.ok(
    h.width > 0 &&
      h.depth > 0 &&
      Math.abs(h.x) + h.width / 2 < (h.z > 180 ? 17 : 16),
  )
  assert.ok(['shop', 'gable', 'pergola', 'pavilion'].includes(h.type))
  assert.ok(pierBlocked(h.x, h.z, 0.27))
}
for (const post of gatePosts) {
  assert.equal(post.z, entrance.z)
  assert.ok(pierBlocked(post.x, post.z, 0.27))
  assert.equal(pierBlocked(post.x, post.z - 0.7, 0.27), false)
}
for (let x = -3.1; x < 3.1; x += 0.1) {
  for (let z = -6.9; z < 221.5; z += 0.1)
    assert.equal(pierBlocked(x, z, 0.27), false)
}
for (const [i, [x, z]] of region.drive.promenade.entries()) {
  if (!i) continue
  const [u, v] = region.drive.promenade[i - 1]
  for (let n = 0; n <= 100; n++)
    assert.equal(
      pierBlocked(u + ((x - u) * n) / 100, v + ((z - v) * n) / 100, 0.27),
      false,
    )
}
// Portability fixture. Relocate, mirror and reorder the shop, pergola,
// gates and seaward structures. Replay the same test route on each.
const moved = [...gatePosts, ...huts, ...picnic]
  .reverse()
  .map((a) => ({ ...a, x: 30 - a.x, z: a.z + 400 }))
for (let z = -7; z < 222; z += 0.37) {
  for (let x = -16; x <= 16; x += 0.27)
    assert.equal(
      pierBlocked(30 - x, z + 400, 0.28, moved),
      pierBlocked(x, z, 0.28),
    )
}
console.log(
  'Pier footprints, supports, promenade and mirrored/relocated layout passed',
)
