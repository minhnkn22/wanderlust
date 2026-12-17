import assert from 'node:assert/strict'
import { Vector3, DirectionalLight } from 'three'
import { solarLight, followSun } from './src/sunlight.js'

const noon = solarLight(1, 0)
const low = solarLight(0.07, 0)
assert.ok(noon.intensity > low.intensity && low.intensity > 0)
assert.ok(noon.blue > low.blue && low.blue < low.green && low.green < 1)
assert.equal(solarLight(-0.1, 0).intensity, 0)
assert.equal(solarLight(1, 1).intensity, 0)
assert.ok(Math.abs(solarLight(1, 0.5).intensity / noon.intensity - 0.25) < 1e-8)
for (let i = -100; i <= 100; i++) {
  for (const k of Object.values(solarLight(i / 100, 0.4)))
    assert.ok(Number.isFinite(k) && k >= 0)
}
const light = new DirectionalLight()
const track = followSun(light)
const sun = new Vector3(0.4, 0.4, 0.8).normalize()
const right = new Vector3(sun.z, 0, -sun.x).normalize()
const step =
  (light.shadow.camera.right - light.shadow.camera.left) /
  light.shadow.mapSize.x
for (const [move, expected] of [
  [0.1, 0],
  [0.45, 0],
  [0.7, 1],
  [-1.95, -2],
]) {
  track(sun, right.clone().multiplyScalar(move * step), 0)
  assert.ok(Math.abs(light.target.position.dot(right) / step - expected) < 1e-8)
  assert.ok(
    light.position
      .clone()
      .sub(light.target.position)
      .normalize()
      .distanceTo(sun) < 1e-8,
  )
}
console.log('Solar response and shadow grid passed')

import { configureDaylight } from './src/sunlight.js'
import { ShaderChunk, Group, Matrix4 } from 'three'
import { gulls } from './src/effects.js'
const day = new DirectionalLight()
configureDaylight(day.shadow, 4096)
configureDaylight(day.shadow, 4096)
assert.equal(
  ShaderChunk.shadowmap_pars_fragment.split('vec2 coastShadowEdge =').length,
  2,
)
const follow = followSun(day)
const axis = new Vector3(1, 0, 0)
follow(new Vector3(0, 0.4, 1), new Vector3(), 0, axis)
assert.ok(Math.abs(day.target.position.x + day.shadow.camera.right - 96) < 0.04)
assert.ok((day.shadow.camera.right * 2) / day.shadow.mapSize.x <= 0.05)
for (const mapped of [false, true]) {
  const group = new Group()
  const birds = gulls(group, 0, mapped ? (s, u) => ({ x: -u, z: s }) : null)
  const at = (x, z) => ({ x, z, s: z })
  const m = new Matrix4()
  const read = () => {
    group.children[0].getMatrixAt(18, m)
    assert.ok(m.determinant() > 0.99)
    return new Vector3().setFromMatrixPosition(m)
  }
  birds(at(30, 300), 0, 0, false)
  const home = read()
  let last = home
  for (let i = 1; i <= 180; i++) {
    birds(at(home.x + 1, home.z), i / 60, 1 / 60, false)
    const p = read()
    assert.ok(p.distanceTo(last) < 0.26)
    last = p
  }
  assert.ok(last.y > home.y + 2.4 && last.x < home.x + 1)
  for (let i = 181; i <= 1560; i++) birds(at(30, 300), i / 60, 1 / 60, false)
  assert.ok(read().distanceTo(home) < 0.03)
}
console.log(
  'Forward shadow coverage and continuous gull takeoff and landing passed',
)
