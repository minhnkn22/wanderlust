import assert from 'node:assert/strict'
import {
  mirrorSettings,
  mirrorLook,
  driverOptics,
  directionGear,
  advanceBlades,
  driverSeat,
} from '../src/cabinSystems.js'

for (const spec of [
  driverOptics,
  {
    mirrors: {
      right: {
        ...driverOptics.mirrors.left,
        center: [1, 1.19, -0.45],
        yaw: 25,
      },
      left: {
        ...driverOptics.mirrors.right,
        center: [-1.05, 1.2, -0.63],
        yaw: -25,
      },
    },
  },
]) {
  const angles = mirrorSettings(
    { left: { yaw: -47, tilt: 3 }, right: { yaw: Infinity } },
    spec,
  )
  assert.deepEqual(angles.left, { yaw: -13, tilt: 3 })
  assert.deepEqual(angles.right, { yaw: 0, tilt: 0 })
  const lens = spec.mirrors.right
  const ref = mirrorLook(lens, angles.right)
  assert(ref.yaw > 0)
  assert(mirrorLook(lens, angles.right, 0.05).pitch < ref.pitch)
  assert(mirrorLook(spec.mirrors.left, angles.left).yaw < 0)
  angles.left.tilt = 9
  assert.deepEqual(mirrorLook(lens, angles.right), ref)
}
assert.equal(directionGear('P', 0, -1), 'R')
assert.equal(directionGear('R', 0, 0), 'R')
assert.equal(directionGear('R', 0, 1), 'D')
assert.equal(directionGear('D', 1, -1), 'D')
assert.equal(directionGear('D', 0, 0, false, true, true), 'R')
assert.equal(directionGear('R', 0, 0, true), 'P')
const state = { phase: 0 }
const advance = (n, mode, rain = 0) => {
  for (let i = 0; i < n; i++) {
    const a = advanceBlades(state, 1 / 60, mode, rain, 8)
    assert(a >= 0.054 && a <= 1.513)
  }
}
advance(20, 0)
assert.equal(state.phase, 0)
advance(20, 0, 0.7)
assert(state.phase > 0)
advance(86, 1)
assert.equal(state.phase, 0)
advance(120, 2)
assert.equal(state.phase, 0)
assert(state.wait > 0)
advance(10, 5)
assert(state.phase > 1)
console.log('Independent optics, reverse selection and wiper park passed')

// Observe the actual Three camera poses, independent of WebGL hardware.
import * as T from 'three'
import { rearViews } from '../src/mirrors.js'
import { parkingCamera } from '../src/parkingCamera.js'
for (const yaw of [0, 2.36]) {
  const scene = new T.Scene(),
    root = new T.Group()
  root.position.set(151, 1.5, -262)
  root.rotation.y = yaw
  scene.add(root)
  const bindings = []
  const mirrors = rearViews(scene, root, (_, key) => bindings.push(key))
  const eye = new T.PerspectiveCamera(112, 2, 0.01, 120)
  eye.position.fromArray(driverSeat.eye)
  root.add(eye)
  const draws = []
  const sink = {
    setRenderTarget() {},
    render(scene, cam) {
      draws.push([
        root.worldToLocal(cam.position.clone()),
        cam
          .getWorldDirection(new T.Vector3())
          .applyQuaternion(root.quaternion.clone().invert()),
      ])
    },
  }
  const settings = mirrorSettings()
  mirrors.aim(settings, 0, false, 1)
  mirrors.render(sink, root, 1, eye, false)
  assert.deepEqual(bindings, ['mirror:left', 'mirror:center', 'mirror:right'])
  assert.equal(draws.length, 3)
  assert(draws[0][1].x < 0 && draws[2][1].x > 0)
  assert(draws.every(([_, direction]) => direction.z > 0.7))
  const left = draws[0][1]
  draws.length = 0
  settings.left.yaw = 4
  mirrors.aim(settings, 0, false, 0.01)
  mirrors.render(sink, root, 1.01, eye, false)
  assert.equal(draws.length, 1)
  assert(draws[0][1].x > left.x)
  mirrors.aim(settings, 0, true, 1)
  mirrors.render(sink, root, 1.8, eye, false)
  assert(draws[1][1].y < left.y)
  const parking = parkingCamera(scene, { material: {} })
  draws.length = 0
  parking.update(false, 0)
  parking.render(sink, root)
  assert.equal(draws.length, 0)
  parking.update(true, 0.15)
  parking.render(sink, root)
  assert.equal(draws.length, 1)
  assert(Math.abs(draws[0][0].z - 2.33) < 1e-6)
  assert(draws[0][1].z > 0.8 && draws[0][1].y < -0.35)
}
console.log(
  'Rotated optical fixtures, rearward cameras and isolated lens change passed',
)
