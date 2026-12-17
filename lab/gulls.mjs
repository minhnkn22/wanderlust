// Run with node lab/gulls.mjs. Synthetic level beach, then a rotated,
// elevated shore. Both use the same local gull rig and coastal clock.
import assert from 'node:assert/strict'
import { Group, Matrix4, Vector3 } from 'three'
import { gulls } from '../src/effects.js'

for (const coastal of [false, true]) {
  const flock = new Group()
  const habitat = coastal
    ? (s, offset) => ({ x: s - 44000, z: 8765 - offset })
    : null
  const update = gulls(flock, 0, habitat)
  const [body, wings] = flock.children
  assert.equal(flock.children.length, 2)
  const triangles = flock.children.reduce(
    (sum, g) => sum + (g.count * g.geometry.attributes.position.count) / 3,
    0,
  )
  assert.ok(triangles <= 19656, 'original triangle budget')
  for (const g of flock.children) {
    const { attributes, morphAttributes } = g.geometry
    for (const key of ['position', 'normal']) {
      for (const pose of morphAttributes[key]) {
        assert.equal(pose.count, attributes[key].count)
        assert.ok(pose.array.every(Number.isFinite))
      }
    }
  }
  const at = { x: 30, z: 300, s: 300 }
  const dt = 1 / 60
  const floor = () => (coastal ? 15.5 : 0)
  const weights = { morphTargetInfluences: [0, 0, 0] }
  const pose = new Matrix4()
  const heading = new Vector3()
  let glides = 0,
    longest = 0,
    raised = 0,
    recovery = 0
  let previous
  for (let tick = 0; tick < 720; tick++) {
    update(at, tick * dt, dt, false, floor)
    // The two nearest circling birds fly in opposite directions.
    for (const i of [13, 19]) {
      body.getMatrixAt(i, pose)
      assert.ok(pose.elements[13] > floor() + 1)
      assert.ok(
        pose.elements[1] * (i === 13 ? -1 : 1) > 0.09,
        'bank toward turn',
      )
      if (i === 19) {
        heading.setFromMatrixColumn(pose, 2)
        if (previous)
          assert.ok(heading.dot(previous) > 0.99, 'continuous yaw through pi')
        previous = heading.clone()
      }
    }
    wings.getMorphAt(19, weights)
    const [up, down, flex] = weights.morphTargetInfluences
    assert.ok(up + down + flex <= 1.000001)
    if (up > 0.8) raised++
    if (flex > 0.7) recovery++
    glides = up + down + flex < 0.06 ? glides + 1 : 0
    longest = Math.max(longest, glides)
  }
  assert.ok(
    raised > 20 && recovery > 10 && longest > 120,
    'wingbeats and long glides',
  )
  wings.getMatrixAt(18, pose)
  assert.equal(pose.determinant(), 0, 'wings folded on ground')
  // A horn on either beach wakes the same grounded bird, even when
  // the player is outside its ordinary flight distance.
  body.getMatrixAt(18, pose)
  const initial = new Vector3().setFromMatrixPosition(pose)
  const car = { x: initial.x + 23, z: initial.z, s: at.s }
  for (let tick = 0; tick < 60; tick++) {
    update(car, 12 + tick * dt, dt, true, floor)
  }
  wings.getMatrixAt(18, pose)
  assert.ok(pose.determinant() > 0.99)
  assert.ok(pose.elements[13] > initial.y + 1)
  const posture = { morphTargetInfluences: [0] }
  body.getMorphAt(18, posture)
  assert.equal(posture.morphTargetInfluences[0], 1, 'feet tucked in flight')
  console.log(
    coastal ? 'Coast' : 'Town',
    triangles,
    'triangles, longest glide',
    longest * dt,
    's',
  )
}
