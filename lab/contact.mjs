// Lab-only CPU/WASM comparison. Spawn a moving vehicle at a mapped approach
// and verify both a body and a pedestrian capsule hit a fixed curb barrier.
import assert from 'node:assert/strict'
import { readFileSync } from 'node:fs'
import R from '@dimforge/rapier3d-compat'
import { Bone, SkinnedMesh, Skeleton } from 'three'
import { localRig } from '../src/localRig.js'
import { spatialIndex } from '../src/plots.js'
await R.init()
for (const id of ['sm', 'sf']) {
  const spec = JSON.parse(readFileSync('src/builder/districts/' + id + '.json'))
  const {
    center: [x, z],
    direction,
  } = spec.gateway
  const index = spatialIndex([
    { l: x - 9, u: x + 9, top: z - 0.15, bottom: z + 0.15 },
  ])
  for (const actor of ['car', 'walker']) {
    const world = new R.World({ x: 0, y: 0, z: 0 })
    world.timestep = 1 / 60
    world.createCollider(
      R.ColliderDesc.cuboid(9, 2, 0.15).setTranslation(x, 1, z),
    )
    const p = world.createRigidBody(
      R.RigidBodyDesc.dynamic()
        .setTranslation(x, 1, z + direction * 10)
        .lockRotations()
        .setCcdEnabled(true),
    )
    const car = actor === 'car',
      radius = car ? 2.38 : 0.32
    world.createCollider(
      car
        ? R.ColliderDesc.cuboid(0.96, 0.7, radius)
        : R.ColliderDesc.capsule(0.57, radius),
      p,
    )
    p.setLinvel({ x: 0, y: 0, z: -direction * (car ? 48 : 5) }, true)
    let contact = false
    for (let i = 0; i < 180; i++) {
      world.step()
      const a = p.translation()
      assert.ok((a.z - z) * direction > radius - 0.012)
      contact ||= index(x, a.z, radius + 0.07, () => true)
    }
    assert.ok(contact)
    assert.ok(Math.abs(p.linvel().z) < 0.05)
    console.log(
      id,
      actor,
      'barrier clearance',
      (Math.abs(p.translation().z - z) - radius - 0.15).toFixed(4),
      'm',
    )
    world.free()
  }
}
// Skinning must see the same pose after moving a half million metres.
const mesh = new SkinnedMesh(),
  bone = new Bone()
mesh.add(bone)
mesh.updateMatrixWorld(true)
mesh.bind(new Skeleton([bone]))
localRig(mesh)
bone.position.set(0.0378, 1.381, 0.3984)
let baseline
for (const offset of [0, 411000, -576000]) {
  mesh.position.set(-offset, 0, offset)
  mesh.rotation.y = offset * 0.00001
  mesh.scale.setScalar(1.09)
  mesh.updateMatrixWorld(true)
  mesh.skeleton.update()
  const result = Array.from(mesh.skeleton.boneMatrices)
  baseline ??= result
  assert.ok(result.every((v, i) => Math.abs(v - baseline[i]) < 1e-6))
}
console.log(
  'Local bone palette invariant under translation, rotation and scale',
)
