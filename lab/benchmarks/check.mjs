import { Scene, PerspectiveCamera, Vector3, DirectionalLight } from 'three'
import { coastalSun } from '../../src/coastalSun.js'
import { followSun, configureDaylight } from '../../src/sunlight.js'
import assert from 'node:assert/strict'
import { cycleRuns } from '../../src/builder/bikeway.js'
import sm from '../../src/builder/districts/sm.json' with { type: 'json' }
import map from '../../src/data/sm.json' with { type: 'json' }
import views from './views.json' with { type: 'json' }

for (const [name, [kind, station, eye, aim, hour, fov]] of Object.entries(
  views,
)) {
  assert.ok(
    kind &&
      (Number.isFinite(station) ||
        (station.length === 3 && station.every(Number.isFinite))),
    name,
  )
  assert.ok(
    eye.concat(aim).length === 6 && eye.concat(aim).every(Number.isFinite),
  )
  assert.ok(hour >= 0 && hour < 24 && fov > 15 && fov < 105)
}
for (const [x, z] of [
  [0, 0],
  [-310913, -261836],
  [-16281, -2922],
]) {
  for (const max of [2048, 4096]) {
    const scene = new Scene(),
      sun = new DirectionalLight()
    scene.add(sun, sun.target)
    configureDaylight(sun.shadow, max)
    const follow = followSun(sun),
      select = coastalSun(scene, sun, max)
    for (const angle of [1, 2.8, 5]) {
      const cam = new PerspectiveCamera(53, 1.77, 0.23, 1100)
      cam.position.set(x, 2, z)
      cam.rotation.y = angle
      cam.updateMatrixWorld()
      const axis = new Vector3(-0.78, 0.63, 0.37).normalize()
      follow(axis, cam.position, 0, cam.getWorldDirection(new Vector3()))
      for (const mode of [0, 1, 2, 1]) {
        select(mode)
        scene.updateMatrixWorld()
        const active = scene.children.filter((o) => o.isLight && o.visible)
        assert.equal(active.length, 1)
        const lamp = active[0],
          shadow = lamp.shadow
        assert.equal(shadow, scene.userData.sunShadow)
        if (max < 3584 || mode === 2) {
          assert.equal(lamp, sun)
          continue
        }
        assert.ok(lamp.isSunLight && lamp.position.distanceTo(axis) < 1e-7)
        assert.ok(
          shadow.mapSize.x * 2 <= max &&
            shadow.mapSize.x * shadow.mapSize.y * 2 <= 2560 ** 2,
        )
        shadow.updateMatrices(lamp, cam)
        for (const [i, d] of [
          [0, 1],
          [0, 32],
          [1, 59],
          [1, 113],
          [1, 155],
        ]) {
          const world = cam.localToWorld(new Vector3(0, 0, -d))
          assert.ok(shadow.getFrustum(i).containsPoint(world))
          const uv = world.applyMatrix4(shadow.getMatrix(i))
          assert.ok(
            uv.x > 0.5 * i && uv.x < 0.5 * (i + 1) && uv.y > 0 && uv.y < 1,
          )
        }
      }
    }
  }
}

const runs = cycleRuns(sm.bikeway, map.roads)
assert.equal(runs.length, sm.bikeway.blocks.length)
const length = runs.reduce((sum, r) => sum + r.length, 0)
assert.ok(length > 310 && length < 313)
for (const segment of runs) {
  const a = segment.at(0, 0, 0),
    b = segment.at(segment.length, 0, 0)
  for (const z of [-129.2, -16, 2.8, 75.9, 85.7, 172.5])
    assert.ok((a[2] - z) * (b[2] - z) > 0)
}
const lanes = [
  [11, [90, 20, 180, 20]],
  [16, [120, 22, 162, 22], 0, 1],
]
for (const side of [-1, 1]) {
  const plan = { width: 1.65, side, blocks: [[130, 20, 159, 20]] }
  const reversed = [lanes[1], [11, [180, 20, 90, 20]]]
  for (const geo of [lanes, reversed]) {
    const [block] = cycleRuns(plan, geo)
    assert.deepEqual(block.at(3, 0.26, 0), [133, 0, 20 + side * 5.5])
  }
  assert.throws(() => cycleRuns(plan, [lanes[1]]))
  assert.throws(() => cycleRuns({ ...plan, width: -2 }, lanes))
}
console.log(
  'Sun atlas, rotating street fixtures, camera poses and',
  length.toFixed(1),
  'm of painted cycle lane passed',
)
