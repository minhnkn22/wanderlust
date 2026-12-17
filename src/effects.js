import * as T from 'three'
import { Batch, bend, rand, tau } from './geometry.js'

// Two strips of tire prints share a fixed-size ring buffer.
export function tireTracks(scene, mapped = false, floor = null, press = null) {
  const limit = 460
  const geo = new T.BufferGeometry()
  const positions = new T.BufferAttribute(new Float32Array(limit * 36), 3)
  positions.setUsage(T.DynamicDrawUsage)
  geo.setAttribute('position', positions)
  const mesh = new T.Mesh(
    geo,
    new T.MeshBasicMaterial({
      color: 0x301d19,
      transparent: true,
      opacity: 0.34,
      depthWrite: false,
      side: T.DoubleSide,
    }),
  )
  mesh.frustumCulled = false
  mesh.visible = false
  scene.add(mesh)
  let last = null,
    cursor = 0
  return ({ x, z, angle, speed }, drift) => {
    if (Math.abs(speed) < 1) {
      last = null
      return
    }
    const sand = floor
      ? floor(x, z) != null
      : mapped
        ? x < -235 && Math.abs(z - 91) > 46
        : x - bend(z) < -16
    if ((floor && !sand) || (!sand && !drift)) {
      last = null
      return
    }
    const sin = Math.sin(angle),
      cos = Math.cos(angle)
    const point = (d) => {
      const X = x + 1.41 * sin + d * cos,
        Z = z + 1.41 * cos - d * sin
      const Y = floor
        ? (floor(X, Z) ?? -0.11) + 0.011
        : mapped
          ? sand
            ? -0.039
            : 0.029
          : sand
            ? 0.076 + (X - bend(Z) + 15) * 0.0105
            : 0.029
      return [X, Y, Z]
    }
    // Sample along each tire, even if a slow frame spans multiple cells.
    if (press) {
      const travel = last
        ? Math.hypot(
            x + 1.41 * sin - 0.89 * cos - (last[0][0] + last[1][0]) * 0.5,
            z + 1.41 * cos + 0.89 * sin - (last[0][2] + last[1][2]) * 0.5,
          )
        : 0
      if (last && travel < 0.16) return
      const count = travel < 4 ? Math.max(1, Math.ceil(travel / 0.17)) : 1
      for (const i of [0, 2]) {
        const side = i === 0 ? -0.89 : 0.89
        const tx = x + 1.41 * sin + side * cos,
          tz = z + 1.41 * cos - side * sin
        const ax = last ? (last[i][0] + last[i + 1][0]) * 0.5 : tx,
          az = last ? (last[i][2] + last[i + 1][2]) * 0.5 : tz
        for (let j = 1; j <= count; j++)
          press(
            ax + ((tx - ax) * j) / count,
            az + ((tz - az) * j) / count,
            angle,
            true,
          )
      }
    }
    const next = [point(-1), point(-0.78), point(0.78), point(1)]
    if (last) {
      const distance = Math.hypot(
        next[0][0] - last[0][0],
        next[0][2] - last[0][2],
      )
      if (distance < (floor ? 0.16 : 0.28)) return
      if (
        distance < 7 &&
        Math.abs(last[0][1] - next[0][1]) < (floor ? 0.36 : 0.13)
      ) {
        let i = cursor * 12
        for (let k of [0, 2]) {
          for (let p of [
            last[k],
            next[k],
            next[k + 1],
            next[k + 1],
            last[k + 1],
            last[k],
          ])
            positions.setXYZ(i++, ...p)
        }
        cursor = (cursor + 1) % limit
        mesh.visible = true
        positions.needsUpdate = true
      }
    }
    last = next
  }
}

// Beach flocks lift off in response to a car or horn, then circle back to land.
export function gulls(scene, beachX = null, habitat = null) {
  const count = 36,
    r = rand(58931)
  const material = new T.MeshLambertMaterial({
    color: 0xfff9ea,
    side: T.DoubleSide,
  })
  // Rounded breast, tapered tail and folded primaries, dark eye,
  // orange bill and legs. All birds share two draw calls.
  material.vertexColors = true
  const ivory = 0xfff8e3,
    grey = 0x909aa1,
    dark = 0x212533,
    gold = 0xd99034
  const b = new Batch()
  // Remove duplicate triangles at the poles. Smooth the rounded volumes
  // with ellipsoid normals, keeping hard edges on bill, toes and feathers.
  const volumes = []
  function ell(x, y, z, w, h, d, col, steps = 7, rows = 5) {
    const start = b.p.length / 3
    const pt = (i, j) => [
      x + w * Math.cos((i * tau) / steps) * Math.sin((j * Math.PI) / rows),
      y + h * Math.cos((j * Math.PI) / rows),
      z + d * Math.sin((i * tau) / steps) * Math.sin((j * Math.PI) / rows),
    ]
    for (let i = 0; i < steps; i++)
      for (let j = 0; j < rows; j++) {
        const a = pt(i, j),
          c = pt(i + 1, j + 1)
        if (j > 0) b.tri(a, pt(i + 1, j), c, col)
        if (j + 1 < rows) b.tri(a, c, pt(i, j + 1), col)
      }
    volumes.push({ start, end: b.p.length / 3, x, y, z, w, h, d })
  }
  // Build each pose from the same stations. Mirroring the vertices rather
  // than the instance keeps both wing normals consistent, including shadows.
  function shape(build, ...poses) {
    const sculpt = (pose) => {
      build(pose)
      const geometry = b.mesh(new T.Group(), material).geometry
      const { position, normal } = geometry.attributes
      const n = new T.Vector3()
      for (const { start, end, x, y, z, w, h, d } of volumes) {
        for (let i = start; i < end; i++) {
          n.set(
            (position.getX(i) - x) / (w * w),
            (position.getY(i) - y) / (h * h),
            (position.getZ(i) - z) / (d * d),
          ).normalize()
          normal.setXYZ(i, n.x, n.y, n.z)
        }
      }
      volumes.length = 0
      return geometry
    }
    const base = sculpt(0)
    const targets = poses.map(sculpt)
    for (const name of ['position', 'normal'])
      base.morphAttributes[name] = targets.map((g) => g.attributes[name])
    const mesh = new T.InstancedMesh(base, material, count)
    mesh.instanceMatrix.setUsage(T.DynamicDrawUsage)
    mesh.castShadow = true
    mesh.frustumCulled = false
    scene.add(mesh)
    return mesh
  }
  // Local metres, bill along +Z. In flight extend the neck, fan the tail
  // and draw the feet up against the belly instead of dangling them.
  const body = shape((flying) => {
    const head = flying ? 0.049 : 0.114
    const neck = flying ? 0.205 : 0.141
    ell(0, 0, 0, 0.086, 0.105, 0.21, ivory, 12)
    ell(0, head, neck, 0.069, 0.077, 0.085, ivory, 9)
    b.pole(
      [0, head - 0.004, neck + 0.063],
      [0, head - 0.018, neck + 0.166],
      0.027,
      0.007,
      gold,
    )
    for (const dir of [-1, 1]) {
      ell(
        dir * 0.062,
        head + 0.015,
        neck + 0.018,
        0.008,
        0.011,
        0.01,
        dark,
        4,
        3,
      )
      ell(dir * 0.061, 0.029, -0.06, 0.036, 0.066, 0.192, grey, 7, 4)
      b.quad(
        [0, 0.03, -0.11],
        [0, 0.052, -0.322],
        [dir * (flying ? 0.118 : 0.051), 0.04, -0.288],
        [dir * 0.049, 0.015, -0.116],
        ivory,
      )
      const y = flying ? -0.065 : -0.192
      const z = flying ? -0.16 : -0.018
      b.pole(
        [dir * 0.041, -0.048, 0],
        [dir * 0.044, y, z],
        0.008,
        0.006,
        gold,
        5,
      )
      const toe = flying ? -1 : 1
      b.tri(
        [dir * 0.044, y, z],
        [dir * 0.02, y, z + toe * 0.071],
        [dir * 0.075, y, z + toe * 0.052],
        gold,
      )
    }
  }, 1)
  // Span, rise, leading and trailing edges. Keep camber through the
  // elbow, then sweep the primaries aft from a slightly raised wrist.
  const profile = [
    [0.038, 0, 0.106, -0.109],
    [0.152, 0.043, 0.127, -0.122],
    [0.278, 0.061, 0.146, -0.119],
    [0.365, 0.057, 0.153, -0.11],
    [0.462, 0.037, 0.126, -0.122],
    [0.536, 0.018, 0.086, -0.143],
  ]
  const wing = shape(
    (stroke) => {
      for (const side of [-1, 1]) {
        const point = (x, y, z) => {
          // The wrist folds into the recovery stroke and straightens on the
          // power stroke. Both tips lag the shoulder on the way back up.
          const tip = Math.max(0, x - 0.33)
          const sweep = stroke === 2 ? 0.36 : stroke === 1 ? 0.17 : 0
          const lift =
            stroke === 2
              ? -tip * 0.47
              : stroke === 1
                ? x * 0.79 - tip * 0.42
                : stroke * x * 0.54
          const tuck = stroke === 2 ? tip * 0.24 : Math.abs(lift) * 0.29
          return [side * (x - tuck), y + 0.054 + lift, z - sweep * tip]
        }
        const strip = (a, c, d, e, color) =>
          side > 0 ? b.quad(a, c, d, e, color) : b.quad(e, d, c, a, color)
        const section = ([x, y, front, back]) => [
          point(x, y, front),
          point(x, y + 0.021, front * 0.64 + back * 0.36),
          point(x, y - 0.002, front * 0.14 + back * 0.86),
          point(x, y - 0.014, back),
        ]
        let prior = section(profile[0])
        for (let i = 1; i < profile.length; i++) {
          const next = section(profile[i])
          for (let j = 0; j < 3; j++)
            strip(
              prior[j],
              next[j],
              next[j + 1],
              prior[j + 1],
              j === 2 ? ivory : j === 0 ? grey : 0xacb6be,
            )
          prior = next
        }
        // Six overlapping primaries, graduated lengths, small white mirrors.
        for (let k = 0; k < 6; k++) {
          const len = 0.206 - k * 0.014 - k * k * 0.002
          const edge = (t, w) =>
            point(
              0.532 + len * t + w * t * 0.009,
              0.009 +
                0.015 * Math.sin(((k + 0.5) * Math.PI) / 6) -
                0.044 * t +
                0.026 * t * t,
              0.066 -
                0.038 * k -
                (0.166 - 0.012 * k) * t +
                w * (0.024 - 0.019 * t * t),
            )
          let a = edge(0, 1),
            c = edge(0, -1)
          for (const t of [0.64, 0.83, 0.95, 1]) {
            const d = edge(t, 1),
              e = edge(t, -1)
            strip(a, d, e, c, (t === 0.83 && k < 2) || t === 1 ? ivory : dark)
            a = d
            c = e
          }
        }
      }
    },
    1,
    -1,
    2,
  )
  const posture = { morphTargetInfluences: [0] }
  const stroke = { morphTargetInfluences: [0, 0, 0] }
  body.setMorphAt(0, posture)
  wing.setMorphAt(0, stroke)
  const dummy = new T.Object3D()
  const flock = Array.from({ length: count }, (_, i) => ({
    baseZ: Math.floor(i / 6) * 50 - 144 + r() * 8,
    offset: 18 + r() * 8,
    phase: r() * tau,
    rate: (i % 4 < 2 ? 1 : -1) * (0.49 + (i % 5) * 0.038),
    flight: i % 6 === 1 ? 1 : 0,
    timer: i % 6 === 1 ? 10 : 0,
  }))
  // Each home belongs to a fixed station. Wrap an individual slot only
  // beyond its visible range, including when fast travelling or turning back.
  return ({ x, z, s }, time, dt, horn, ground = null) => {
    const at = habitat ? s : z
    flock.forEach((bird, i) => {
      if (!bird.home || Math.abs(bird.baseZ - at) > 150) {
        bird.baseZ += 300 * Math.round((at - bird.baseZ) / 300)
        bird.home = habitat
          ? habitat(bird.baseZ, bird.offset)
          : { x: (beachX ?? bend(bird.baseZ)) - bird.offset, z: bird.baseZ }
        bird.flight = i % 6 === 1 ? 1 : 0
        bird.timer = 0
        bird.elevation = null
        bird.turn = bird.phase
        bird.yaw =
          bird.phase + (bird.flight * Math.sign(bird.rate) * Math.PI) / 2
      }
      const home = bird.home
      const scale = home
        ? 1 - T.MathUtils.smoothstep(Math.abs(at - bird.baseZ), 111, 149)
        : 0
      if (!scale) {
        dummy.position.set(0, 0, 0)
        dummy.scale.setScalar(0)
        dummy.updateMatrix()
        body.setMatrixAt(i, dummy.matrix)
        wing.setMatrixAt(i, dummy.matrix)
        return
      }
      const distance = Math.hypot(x - home.x, z - home.z)
      const startled = distance < (horn ? 58 : 7 + (i % 5) * 0.85)
      if (startled) {
        if (bird.timer <= 0 && bird.flight < 0.05) {
          bird.turn =
            Math.atan2(home.x - x, home.z - z) + 0.23 * Math.sin(bird.phase)
        }
        bird.timer = 6 + (i % 4)
      } else bird.timer -= dt
      const airborne = bird.timer > 0 || i % 6 === 1
      // Launch away from the player, climb in an arc, then bank and glide.
      const previous = bird.flight
      bird.flight = T.MathUtils.damp(
        bird.flight,
        airborne ? 1 : 0,
        airborne ? 0.78 : 0.53,
        dt,
      )
      const { phase, flight } = bird
      // Each coastal updraft crosses a small part of the flock at once.
      // Gulls coast between short groups of strokes. Launching and
      // braking for the landing override that gliding rhythm.
      const gust = Math.sin(time * 1.45 + home.x * 0.09 + home.z * 0.14)
      const cruise = T.MathUtils.smoothstep(flight, 0.43, 0.9)
      const burst = T.MathUtils.smoothstep(
        Math.sin(time * (1.02 + 0.08 * Math.cos(phase)) + phase * 2),
        0.16,
        0.78,
      )
      const effort = 1 - cruise * (1 - burst)
      const beat = time * (15.1 + Math.cos(phase) * 1.1) + phase
      const wave = Math.sin(beat)
      const lift = effort * wave + 0.054 * gust * (1 - effort)
      const rate = bird.rate * flight * (1 + 0.12 * gust)
      bird.turn += dt * rate
      const reach = flight * 10
      const dx = Math.sin(bird.turn),
        dz = Math.cos(bird.turn)
      const X = home.x + dx * reach,
        Z = home.z + dz * reach
      const floor = ground?.(X, Z) ?? -0.05
      bird.elevation = T.MathUtils.damp(
        bird.elevation ?? floor,
        floor,
        flight > 0.25 ? 1.5 : 15,
        dt,
      )
      const y =
        Math.max(
          floor,
          bird.elevation +
            flight *
              (4 +
                (i % 5) +
                Math.sin(bird.turn + phase) +
                0.21 * gust -
                0.036 * effort * wave),
        ) + 0.192
      const radial = ((flight - previous) / Math.max(0.001, dt)) * 10
      const heading = bird.turn + Math.atan2(rate * reach, radial)
      // Follow the actual tangent. Damping the shortest angular error
      // prevents a complete spin when a returning bird crosses ±pi.
      const delta = (flight > 0.025 ? heading : phase) - bird.yaw
      bird.yaw +=
        Math.atan2(Math.sin(delta), Math.cos(delta)) * (1 - Math.exp(-dt * 9))
      const bank =
        cruise *
        (-Math.atan((rate * Math.abs(rate) * reach) / 9.81) + 0.047 * gust)
      const pitch =
        -0.23 * (1 - cruise) * Math.min(1, flight * 8) +
        flight * (0.026 * lift - 0.038 * Math.cos(bird.turn + phase))
      dummy.position.set(X, y, Z)
      dummy.rotation.set(pitch, bird.yaw, bank, 'YXZ')
      dummy.scale.setScalar(scale)
      dummy.updateMatrix()
      body.setMatrixAt(i, dummy.matrix)
      posture.morphTargetInfluences[0] = T.MathUtils.smoothstep(
        flight,
        0.03,
        0.42,
      )
      body.setMorphAt(i, posture)
      const span = T.MathUtils.smoothstep(flight, 0.015, 0.27)
      dummy.scale.setScalar(scale * span)
      dummy.updateMatrix()
      wing.setMatrixAt(i, dummy.matrix)
      const weights = stroke.morphTargetInfluences
      weights[0] = Math.max(0, lift)
      weights[1] = Math.max(0, -lift)
      weights[2] = effort * Math.max(0, Math.cos(beat)) * (1 - Math.abs(wave))
      wing.setMorphAt(i, stroke)
    })
    body.morphTexture.needsUpdate = wing.morphTexture.needsUpdate = true
    body.instanceMatrix.needsUpdate = wing.instanceMatrix.needsUpdate = true
  }
}
