import * as T from 'three'
import { Batch } from './geometry'
import { lure } from './outings'

const railRadius = 0.029
function boardRail(u, side) {
  const z = (u - 0.5) * 2.32
  return [
    Math.sin(Math.PI * u) ** 0.45 * 0.295 * side,
    0.045 + 0.082 * z * z + Math.max(0, z - 0.72) ** 2 * 0.37,
    z,
  ]
}

export function longboard(group, segments = 40) {
  const m = new Batch()
  const rail = (i, side) => boardRail(i / segments, side)
  for (let i = 0; i < segments; i++)
    for (const side of [-1, 1]) {
      for (const [a, b, color] of [
        [0, 0.035, 0xeeb73f],
        [0.035, 0.72, 0xfff1cd],
        [0.72, 0.8, 0x15475b],
        [0.8, 1, 0x13aba6],
      ]) {
        m.quad(
          rail(i, a * side),
          rail(i, b * side),
          rail(i + 1, b * side),
          rail(i + 1, a * side),
          color,
        )
      }
      m.pole(rail(i, side), rail(i + 1, side), railRadius, railRadius, 0x209f9c, 7)
    }
  m.box(0, -0.046, -0.75, 0.018, 0.26, 0.19, 0x15475b)
  const mat = new T.MeshStandardMaterial({
    vertexColors: true,
    side: T.DoubleSide,
    roughness: 0.27,
  })
  const board = m.mesh(group, mat)
  board.userData.rail = { centre: boardRail(0.5, -1), radius: railRadius }
  return board
}

function cycle(group) {
  const bike = new T.Group()
  group.add(bike)
  const wheels = []
  for (const d of [-1, 1]) {
    const m = new Batch()
    const point = (i, r, x = 0) => [
      x,
      r * Math.cos((i * Math.PI) / 20),
      r * Math.sin((i * Math.PI) / 20),
    ]
    for (let i = 0; i < 40; i++) {
      for (const [r, w, c] of [
        [0.32, 0.028, 0x211f22],
        [0.289, 0.011, 0xd5d3cd],
      ])
        m.pole(point(i, r), point(i + 1, r), w, w, c, 7)
      if (i % 2 === 0)
        m.pole(
          point(i, 0.28),
          [i % 4 ? 0.032 : -0.032, 0, 0],
          0.002,
          0.002,
          0xd4dce1,
          4,
        )
    }
    const wheel = m.mesh(bike)
    wheel.position.set(0, 0.346, d * 0.55)
    wheels.push(wheel)
  }
  const m = new Batch()
  const a = [0, 0.35, -0.55],
    b = [0, 0.32, 0],
    c = [0, 0.78, -0.14],
    e = [0, 0.35, 0.55],
    f = [0, 0.75, 0.41]
  for (const [u, v] of [
    [a, b],
    [a, c],
    [c, b],
    [b, f],
    [e, f],
    [c, f],
  ])
    m.pole(u, v, 0.021, 0.019, 0x128580, 10)
  m.pole(c, [0, 0.91, -0.18], 0.016, 0.018, 0xb9c8ca)
  m.box(0, 0.91, -0.18, 0.176, 0.049, 0.24, 0x5a331f)
  m.pole(f, [0, 1.05, 0.345], 0.02, 0.016, 0xccc8bf)
  m.pole([-0.326, 1.05, 0.345], [0.326, 1.05, 0.345], 0.015, 0.015, 0xc9cac9)
  for (const d of [-1, 1])
    m.pole(
      [0.203 * d, 1.05, 0.345],
      [0.34 * d, 1.05, 0.345],
      0.022,
      0.022,
      0x492f26,
    )
  m.mesh(bike)
  return { bike, wheels }
}

export function shoreGear(actor) {
  const group = new T.Group()
  actor.root.add(group)
  const board = longboard(group),
    { bike, wheels } = cycle(group)
  const m = new Batch()
  const handle = new T.Line3(new T.Vector3(0.05, 0.98, 0.17), new T.Vector3(0.05, 1.23, 0.54))
  const axis = handle.delta(new T.Vector3()).normalize()
  const radius = 0.023
  m.pole(handle.start.toArray(), handle.end.toArray(), radius, radius, 0xae7643)
  m.pole(handle.end.toArray(), [0.05, 2.38, 2.75], 0.014, 0.004, 0x242738)
  m.pole([0.05, 2.38, 2.75], [0.05, -2.39, 9.6], 0.0031, 0.002, 0xece3ce)
  m.pole([0.05, -2.51, 9.6], [0.05, -2.31, 9.6], 0.053, 0.03, 0xff4311, 10)
  const rod = m.mesh(group)
  rod.name = 'Fishing rod'
  // Swing about the lower hand. Both contacts travel with the cork.
  rod.pivot = handle.at(0.135, new T.Vector3())
  const upper = handle.at(0.568, new T.Vector3())
  // The float and the lower end of the line share an endpoint. Work
  // backwards from sea level in the local frame of the animated rod.
  const points = rod.geometry.attributes.position
  const rest = points.array.slice()
  const floatIndices = []
  for (let i = 0; i < points.count; i++)
    if (points.getZ(i) > 9) floatIndices.push(i)
  rod.frustumCulled = false
  let spin = 0
  group.visible = false
  return (state, t, speed, dt, water, waterY) => {
    const { cast, ride } = state
    board.visible = ride === 'board'
    bike.visible = ride === 'bike'
    rod.visible = !!cast
    group.visible = !!(ride || cast)
    const swim = !board.visible && water?.swim
    if (!group.visible && !swim) return
    const bones = actor.bones,
      hips = bones.Hips
    const reach = (side, x, y, z, shape) =>
      actor.grip(new T.Vector3(x, y, z), side, 1, 'cup', shape)
    if (cast) {
      rod.rotation.x =
        (lure(t, cast) === 'bite' ? 0.034 * Math.abs(Math.sin(t * 12)) : 0) -
        0.69 * Math.max(0, 1 - (t - cast.time) * 2)
      rod.updateMatrix()
      if (Number.isFinite(waterY)) {
        const wave = 0.043 * Math.sin(3.5 * t) + 0.02 * Math.cos(1.84 * t)
        const y = (waterY - actor.root.position.y) / actor.root.scale.y
        const bite =
          lure(t, cast) === 'bite' ? 0.21 * Math.abs(Math.sin(t * 12)) : 0
        const release = T.MathUtils.smoothstep(t - cast.time, 0, 0.53)
        const drop = release * (y + 2.39 + wave - bite)
        for (const i of floatIndices) points.setY(i, rest[3 * i + 1] + drop)
        points.needsUpdate = true
      }
      // Both hands round the cork, wherever the cast has swung it.
      const cork = (point) => ({
        at: point.clone().applyMatrix4(rod.matrix),
        up: axis.clone().applyQuaternion(rod.quaternion),
        radius,
      })
      reach('Right', 0.05, 1.04, 0.28, cork(rod.pivot))
      reach('Left', 0.05, 1.15, 0.44, cork(upper))
      return
    }
    if (swim) {
      const cycle = t * (speed > 0.3 ? 4.35 : 2.3)
      hips.rotation.x = 1.12
      bones.Neck.rotation.x = -0.74
      for (const d of [-1, 1]) {
        const side = d > 0 ? 'Left' : 'Right'
        const u = cycle + (d * Math.PI) / 2
        bones[side + 'UpLeg'].rotation.x = 0.28 * Math.sin(2 * u)
        bones[side + 'Leg'].rotation.x = 0.2 + 0.18 * Math.cos(2 * u)
        bones[side + 'Arm'].rotation.set(u, 0.1, d * 0.86)
        bones[side + 'ForeArm'].rotation.y = -d * 0.43
      }
      actor.sync?.()
      return
    }
    if (board.visible) {
      board.rotation.z = 0.054 * Math.sin(t * 3.4)
      board.rotation.x = 0.052 * Math.cos(t * 2.9)
      hips.rotation.set(0.12, 1.26, 0.04 * Math.cos(t * 2.9))
      hips.position.y -= 0.059
      bones.Spine1.rotation.y = -0.65
      for (const d of [-1, 1]) {
        const side = d > 0 ? 'Left' : 'Right'
        bones[side + 'UpLeg'].rotation.set(-0.31, 0, -d * 0.375)
        bones[side + 'Leg'].rotation.x = 0.55
      }
      actor.sync?.()
      // Open hands, out for balance.
      for (const d of [-1, 1])
        reach(d > 0 ? 'Left' : 'Right', 0.65 * d, 1.24 + 0.095 * d * Math.sin(t * 3.4), 0.06, false)
    } else {
      spin += (speed * dt) / 0.346
      for (const wheel of wheels) wheel.rotation.x = spin
      bike.position.z = 0.19
      hips.rotation.x = 0.34
      bones.Neck.rotation.x = -0.27
      for (const d of [-1, 1]) {
        const side = d > 0 ? 'Left' : 'Right'
        const a = spin * 0.44 + (d * Math.PI) / 2
        bones[side + 'UpLeg'].rotation.set(
          -1.02 + 0.44 * Math.sin(a),
          0,
          -d * 0.09,
        )
        bones[side + 'Leg'].rotation.x =
          1.29 - 0.59 * Math.sin(a) - 0.29 * Math.cos(a)
      }
      actor.sync?.()
      // Round the grips of the bar, thumbs inward.
      for (const d of [-1, 1])
        reach(d > 0 ? 'Left' : 'Right', 0.265 * d, 1.05, 0.465, {
          at: new T.Vector3(0.272 * d, 1.05, 0.345 + bike.position.z),
          up: new T.Vector3(-d, 0, 0),
          radius: 0.022,
        })
    }
  }
}
