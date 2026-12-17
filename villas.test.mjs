import assert from 'node:assert/strict'
import { frontFrame, villa } from './src/villas.js'
import { Batch } from './src/geometry.js'
import { readFileSync } from 'node:fs'

// Ensure the front faces the road and quarter-turning the local frame keeps
// all of the corners on the original parcel on both sides of the highway.
let checked = 0
for (let sector = 23; sector <= 33; sector++) {
  const parcels = JSON.parse(
    readFileSync('public/geo/' + sector + '.json', 'utf8'),
  )
  for (const [x, z, w, d, theta, h, at, measured] of parcels) {
    if (w <= 6 || d <= 5) continue
    for (const side of [-1, 1]) {
      const heading = Math.sin(at) * Math.PI
      const frame = frontFrame(w, d, theta, heading, side)
      assert.ok(-side * Math.sin(frame.a - heading) >= Math.SQRT1_2 - 1e-7)
      const absCos = Math.abs(Math.cos(frame.a - theta)),
        absSin = Math.abs(Math.sin(frame.a - theta))
      assert.ok(Math.abs(frame.w * absCos + frame.d * absSin - w) < 1e-6)
      assert.ok(Math.abs(frame.w * absSin + frame.d * absCos - d) < 1e-6)
      const material = new Batch(),
        glass = new Batch()
      const garden = {
        at(...args) {
          assert.ok(args.every(Number.isFinite))
        },
        cascade(position, ...args) {
          assert.ok([...position, ...args].every(Number.isFinite))
        },
      }
      villa(
        material,
        glass,
        {
          cedar: material,
          concrete: material,
          stone: material,
          coral: material,
        },
        garden,
        frame,
        x,
        0.55,
        z,
        Math.max(1, Math.min(4, Math.round((measured || h) / 3.22))),
        1.5,
      )
      for (const mesh of [material, glass]) {
        assert.ok(mesh.p.length > 0 && mesh.p.length % 9 === 0)
        assert.ok(mesh.p.every(Number.isFinite))
      }
      checked++
    }
  }
}
assert.ok(checked > 100)
console.log(checked, 'villa orientations and meshes passed')
