// Vehicle coordinates in metres. Local -Z is forward, X right, Y up.
// The same running gear is free in the lab and on four posts in the game.
// The posts let us sample the streamed world without a second world origin,
// a second steering controller, or a full highway collider in memory.
const gravity = 9.81
const step = 1 / 120
const bound = (x, max) => Math.min(max, Math.max(-max, x))

export function buildRig(R, car, mounts, constrained = false) {
  const { mass, stiffness, lever } = car.chassis
  const world = new R.World({ x: 0, y: -gravity, z: 0 })
  world.timestep = step
  const desc = R.RigidBodyDesc.dynamic()
    .setTranslation(0, lever, 0)
    .setCanSleep(false)
  if (constrained)
    desc
      .enabledTranslations(false, true, false)
      .enabledRotations(true, false, true)
  const body = world.createRigidBody(desc)
  world.createCollider(
    R.ColliderDesc.cuboid(0.9, 0.24, 0.74 * car.axle).setMass(mass),
    body,
  )
  const rig = world.createVehicleController(body)
  rig.indexUpAxis = 1
  rig.setIndexForwardAxis = 2
  mounts.forEach(({ x, z, radius }, i) => {
    const rest = lever - radius + gravity / (4 * stiffness)
    rig.addWheel(
      { x, y: 0, z },
      { x: 0, y: -1, z: 0 },
      { x: -1, y: 0, z: 0 },
      rest,
      radius,
    )
    rig.setWheelSuspensionStiffness(i, stiffness)
    rig.setWheelSuspensionCompression(i, 4.4)
    rig.setWheelSuspensionRelaxation(i, 5.2)
    rig.setWheelMaxSuspensionTravel(i, 0.16)
    rig.setWheelMaxSuspensionForce(i, mass * 10)
    rig.setWheelFrictionSlip(i, constrained ? 0.001 : 1.2)
  })
  function tick() {
    rig.updateVehicle(step, R.QueryFilterFlags.EXCLUDE_DYNAMIC)
    world.step()
    if (constrained) {
      // The road controller owns yaw. Locking angular velocity about Y does
      // not lock orientation: successive pitch and bank rotations accumulate
      // twist, eventually steering the raycasts off the four fixed posts.
      // Remove just the twist around world up, preserving tilt and travel.
      const q = body.rotation()
      const norm = Math.hypot(q.w, q.y)
      if (norm > 1e-6 && Math.abs(q.y) > 1e-7)
        body.setRotation(
          {
            x: (q.w * q.x - q.y * q.z) / norm,
            y: 0,
            z: (q.w * q.z + q.y * q.x) / norm,
            w: norm,
          },
          false,
        )
      const omega = body.angvel()
      if (Math.abs(omega.y) > 1e-7)
        body.setAngvel({ x: omega.x, y: 0, z: omega.z }, false)
    }
  }
  return { world, body, rig, tick }
}

export function chassis(R, car, mounts) {
  const { mass, lever } = car.chassis
  const { world, body, rig, tick } = buildRig(R, car, mounts, true)
  const posts = mounts.map(({ x, z }) =>
    world.createCollider(
      R.ColliderDesc.cuboid(0.48, 0.1, 0.48).setTranslation(x, -0.1, z),
    ),
  )
  const kicks = new Float64Array(4)
  let elapsed = 0

  const result = { height: 0, pitch: 0, bank: 0, loads: new Float32Array(4) }
  // Populate Rapier's query pipeline before sampling the first contact.
  world.step()
  // Tare at ride height, including any offset between the art origin and
  // axle midpoint. Do this once per rig, never when changing road tiles.
  for (let i = 0; i < 75; i++) tick()
  const restHeight = body.translation().y
  const rest = body.rotation()
  const restPitch = Math.asin(2 * (rest.w * rest.x - rest.y * rest.z))
  const restBank = Math.atan2(
    2 * (rest.w * rest.z + rest.x * rest.y),
    1 - 2 * (rest.x * rest.x + rest.z * rest.z),
  )
  return {
    dispose: () => world.free(),
    update(dt, forward, left, patches, impacts = []) {
      for (const strike of impacts) {
        const i = mounts.findIndex(
          ({ x, z }) =>
            Math.sign(x) === strike.side && Math.sign(z) === strike.end,
        )
        if (i >= 0) kicks[i] = 0.019 * strike.weight
      }
      elapsed += Math.min(0.1, dt)
      while (elapsed + 1e-10 >= step) {
        elapsed -= step
        posts.forEach((post, i) => {
          const { x, z } = mounts[i]
          post.setTranslation({
            x,
            y: bound(patches[i] + kicks[i], 0.085) - 0.1,
            z,
          })
          kicks[i] *= 0.58
        })
        // Effective tire forces at the road plane. Lateral acceleration to
        // the left loads the right wheels. Braking loads the front axle.
        const impulse = mass * lever * step
        body.applyTorqueImpulse(
          {
            x: impulse * bound(forward, 12),
            y: 0,
            z: -impulse * bound(left, 14),
          },
          true,
        )
        tick()
      }
      const q = body.rotation()
      result.pitch = bound(
        Math.asin(bound(2 * (q.w * q.x - q.y * q.z), 1)) - restPitch,
        0.074,
      )
      result.bank = bound(
        Math.atan2(
          2 * (q.w * q.z + q.x * q.y),
          1 - 2 * (q.x * q.x + q.z * q.z),
        ) - restBank,
        0.095,
      )
      result.height = bound(body.translation().y - restHeight, 0.09)
      for (let i = 0; i < 4; i++) result.loads[i] = rig.wheelSuspensionForce(i)
      return result
    },
  }
}
