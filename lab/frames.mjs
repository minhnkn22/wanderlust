import { bodyFrame } from '../src/bodyFrame.js'
import { quote } from '../src/livelihood.js'
import assert from 'node:assert/strict'
const unit = { x: 1, y: 1, z: 1, w: 1 }
const man = bodyFrame(2, unit),
  woman = bodyFrame(1, unit)
assert(man.shoulder > woman.shoulder + 0.015)
for (const style of [0, 1, 2, 3, 4, 5]) {
  const depth = (body, h) => body.panel(h, 0, 1, style)[1]
  const rise = (body) => depth(body, 1.194) - depth(body, 1.11)
  assert(rise(man) < 0.016, 'Flat front on men')
  assert(rise(woman) > rise(man) + 0.012, 'Distinct fitted contour')
  assert(
    man.panel(1.24, 1, 0, style)[0] > woman.panel(1.24, 1, 0, style)[0] + 0.025,
  )
}
for (const gender of [0, 1, 2, 3])
  for (const size of [0.78, 1, 1.4]) {
    const body = bodyFrame(gender, { x: size, y: size, z: size, w: size })
    for (const cut of [0, 1, 2, 3, 4, 5]) {
      for (let y = 0.86; y <= 1.34; y += 0.005) {
        const left = body.panel(y, 0.6, 0.8, cut),
          right = body.panel(y, -0.6, 0.8, cut)
        assert(
          left[0] > 0 &&
            left[0] === -right[0] &&
            left[1] === right[1] &&
            Number.isFinite(left[1]),
        )
      }
    }
  }
for (const created of [false, true]) {
  const start = {
    owned: [],
    created,
    hair: 0,
    top: 0,
    shades: false,
    jacket: '#ffcc11',
    denim: '#abcdfe',
  }
  for (let hair = 0; hair <= 6; hair++)
    for (let top = 0; top <= 5; top++) {
      const receipt = quote(
        start,
        {
          ...start,
          hair,
          top,
          shades: true,
          hairColor: '#212427',
          jacket: '#553355',
          denim: '#332233',
        },
        null,
        { cash: 0 },
      )
      assert(receipt.ok && !receipt.missing && receipt.cost === 0)
    }
}
console.log(
  'All six cuts, frame silhouettes and 84 zero-balance creator combinations passed',
)

// Exercise the head-local meshes across both default cuts and alternatives.
import { locks } from '../src/locks.js'
import { scalp } from '../src/groom.js'
for (const cut of [1, 2, 4, 5, 6]) {
  const mesh = locks(cut)
  assert.equal(mesh, locks(cut))
  assert(mesh.attributes.position.array.every(Number.isFinite))
  for (const i of mesh.index.array) assert(i < mesh.attributes.position.count)
  for (let j = 0; j <= 28; j++) {
    const a = scalp(Math.PI, j / 28, cut),
      b = scalp(-Math.PI, j / 28, cut)
    assert(Math.hypot(...a.map((n, i) => n - b[i])) < 1e-7, 'Closed back seam')
  }
  mesh.computeBoundingBox()
  assert(mesh.boundingBox.max.y > 0.234)
  if (cut === 2) {
    assert(mesh.boundingBox.min.y > 0)
    for (let i = -4; i <= 4; i++) {
      const [, y, z] = scalp(i * 0.1, 1, cut)
      assert(y < 0.19 && z > 0.085, 'Covered forehead')
    }
  }
  if (cut === 4) assert(mesh.boundingBox.min.y < -0.24, 'Length past shoulders')
}
console.log('Shared cap, fringe coverage, lengths and geometry checks passed')
