// Local +Z is the direction of travel, not the game camera's optical axis.
import * as T from 'three'
import { Batch, tau } from './geometry.js'
const white = 0xf9efdc,
  iron = 0x303944,
  red = 0xcf3025,
  steel = 0x9ca5ab,
  gold = 0xffcf48,
  cream = 0xffefc7
const sides = [-1, 1]
const point = ({ p, r, u }, x, y) => p.map((a, i) => a + r[i] * x + u[i] * y)

function timber(m, lights, park, low) {
  const { line } = park
  const spans = Math.ceil(line.length / (low ? 4.42 : 3.31)),
    segments = low ? 3 : 5
  const n = spans * segments,
    step = line.length / n
  const samples = Array.from({ length: n }, (_, i) => line.sample(i * step))
  let prev = samples.at(-1)
  // Continuous ribbons follow camber and grade, even along the turnarounds.
  for (let i = 0; i < n; i++) {
    const row = samples[i]
    const ribbon = (a, h, b, k, tone) =>
      m.quad(
        point(prev, a, h),
        point(row, a, h),
        point(row, b, k),
        point(prev, b, k),
        tone,
      )
    ribbon(-1.23, -0.216, 1.23, -0.216, 0x6d3827)
    for (const k of sides) {
      const edge = k * 1.21,
        x = k * 0.74
      ribbon(edge, -0.51, edge, 0.051, red)
      ribbon(k * 1.04, 0.049, edge, 0.049, 0xff6652)
      ribbon(x - 0.078, 0, x + 0.078, 0, steel)
      ribbon(x - k * 0.078, 0, x - k * 0.078, -0.196, iron)
      ribbon(edge, 0.85, edge, 0.896, white)
      if (!low) {
        ribbon(edge, 0.433, edge, 0.464, iron)
        ribbon(edge, -0.445, k * 1.15, -0.517, 0x77201d)
      }
    }
    if (!low || i % 2 === 0)
      m.quad(
        point(prev, -1.078, -0.176),
        point(prev, 1.078, -0.176),
        point(row, 1.078, -0.172).map(
          (v, k) => 0.24 * v + 0.76 * point(prev, 1.078, -0.172)[k],
        ),
        point(row, -1.078, -0.172).map(
          (v, k) => 0.24 * v + 0.76 * point(prev, -1.078, -0.172)[k],
        ),
        0xbc9267,
      )
    prev = row
  }
  // Uprights follow the outside of their own rail. Each cross tie is below
  // the track, leaving the rider clearance independent of the bank angle.
  for (let i = 0; i < n; i += segments) {
    const row = samples[i],
      next = samples[(i + segments) % n]
    const beam = (a, b, r = 0.088, c = white) => m.pole(a, b, r, r, c, 4)
    const post = (s, k, h = 0) => {
      const p = point(s, k * 1.25, -0.38)
      return [p[0], h, p[2]]
    }
    beam(point(row, -1.47, -0.5), point(row, 1.47, -0.5), 0.142)
    const tie = Math.min(row.p[1], next.p[1]) - 1.08
    for (const k of sides) {
      const base = post(row, k),
        p = point(row, k * 1.25, -0.38)
      beam(base, p, 0.139)
      beam(p, point(row, k * 1.25, 1.02), 0.058)
      if (i % (segments * 2) === 0)
        lights.box(...point(row, k * 1.25, 1.022), 0.114, 0.142, 0.114, cream)
      for (let h = 0.35, j = 0; h < tie; h += low ? 4.8 : 3.15, j++) {
        beam(post(row, k, h), post(next, k, h), 0.073)
        const y = Math.min(h + (low ? 4.8 : 3.15), tie)
        if (y - h > 0.68 && (!low || j % 2 === 0)) {
          const swap = (i / segments + j) % 2 === 0
          beam(
            post(row, k, swap ? y : h),
            post(next, k, swap ? h : y),
            0.079,
            0xece3d7,
          )
        }
      }
    }
    if (!low && i % (segments * 2) === 0 && tie > 3)
      for (const k of sides)
        beam(post(row, k, 0.3), point(row, -k * 1.24, -0.64), 0.078)
    if (row.p[1] > 18.8 && i % (segments * 4) === 0) {
      const a = point(row, -1.25, 1.08),
        b = [a[0], a[1] + 2.27, a[2]]
      beam(a, b, 0.039)
      m.tri(
        b,
        [b[0] + 1.38, b[1] - 0.43, b[2] + 0.24],
        [b[0], b[1] - 0.68, b[2]],
        i % (segments * 8) === 0 ? gold : red,
      )
    }
  }
}

function cableway(m, b, park, low) {
  const {
    lift,
    config: { cable: q },
  } = park
  const steps = low ? 162 : 300
  for (let i = 0; i < steps; i++)
    m.pole(
      lift.sample((i * lift.length) / steps).p,
      lift.sample(((i + 1) * lift.length) / steps).p,
      0.041,
      0.041,
      iron,
      5,
    )
  for (let k = 0; k <= q.bays; k++) {
    const x = q.x + (k * lift.span) / q.bays,
      z = q.z
    const y = lift.heightAt(x)
    m.pole([x, 0, z], [x, y - 0.43, z], 0.32, 0.191, 0xd29335, 10)
    m.box(x, 0.227, z, 0.71, 0.454, 0.71, iron)
    m.box(x, y - 0.42, z, 0.296, 0.227, q.radius * 2 + 0.83, 0xd29b43)
    for (const side of sides) {
      const rail = z + side * q.radius
      m.pole([x, y - 2.17, z], [x, y - 0.42, rail], 0.094, 0.095, iron, 5)
      for (const s of sides)
        m.pole(
          [x + s * 0.23, y - 0.194, rail - 0.083],
          [x + s * 0.23, y - 0.194, rail + 0.083],
          0.186,
          0.186,
          iron,
          10,
        )
    }
    if (k && k !== q.bays) continue
    const roof = 0x398c91
    for (const d of sides) {
      m.box(x, 5.64, z + d * 2.23, 10.6, 0.246, 4.68, roof)
      m.box(x, 5.42, z + d * 4.42, 10.62, 0.319, 0.182, cream)
      m.box(x, 0.216, z + d * 3.82, 10.25, 0.434, 0.84, 0xb39470)
      for (const s of sides)
        m.box(x + s * 4.85, 2.76, z + d * 3.93, 0.19, 5.54, 0.19, 0xa14a34)
      for (let i = -7; i <= 7; i++)
        b.box(
          x + i * 0.67,
          5.2,
          z + d * 4.42,
          0.133,
          0.114,
          0.157,
          i % 2 ? cream : gold,
        )
    }
  }
}

const moving = new T.MeshStandardMaterial({
  vertexColors: true,
  roughness: 0.54,
  metalness: 0.14,
  side: T.DoubleSide,
})
function fleet(group, m, count, name) {
  const geo = new T.BufferGeometry()
  geo.setAttribute('position', new T.Float32BufferAttribute(m.p, 3))
  geo.setAttribute('color', new T.Float32BufferAttribute(m.c, 3))
  geo.computeVertexNormals()
  const mesh = new T.InstancedMesh(geo, moving, count)
  mesh.instanceMatrix.setUsage(T.DynamicDrawUsage)
  mesh.name = name
  mesh.frustumCulled = false
  mesh.castShadow = true
  mesh.receiveShadow = true
  group.add(mesh)
  return mesh
}

function train(group, n, low) {
  const m = new Batch()
  m.box(0, 0.252, 0, 1.664, 0.312, 2.84, 0x781d19)
  m.box(0, 0.438, 0, 1.565, 0.12, 2.79, 0x523021)
  m.box(0, 0.691, 1.38, 1.671, 0.688, 0.17, red)
  m.box(0, 0.72, 1.485, 1.257, 0.384, 0.035, cream)
  m.box(0, 0.994, 1.4, 1.697, 0.088, 0.23, gold)
  for (const k of sides) {
    m.box(k * 0.82, 0.658, 0, 0.111, 0.74, 2.84, red)
    m.box(k * 0.882, 0.632, 0, 0.022, 0.089, 2.793, gold)
    m.box(k * 0.82, 1.027, 0, 0.125, 0.06, 2.79, gold)
    const z = k * 0.682
    m.box(0, 0.521, z, 1.49, 0.242, 0.763, 0x462f31)
    m.box(0, 0.825, z - 0.435, 1.56, 0.79, 0.196, 0x2b2529)
    m.box(0, 1.221, z - 0.435, 1.557, 0.106, 0.205, 0x583339)
    m.pole(
      [-0.815, 0.902, z + 0.496],
      [0.815, 0.902, z + 0.496],
      0.049,
      0.049,
      steel,
      6,
    )
    if (!low)
      for (const s of sides) {
        const x = 0.736 * s
        m.pole(
          [x - 0.096, 0.144, z],
          [x + 0.096, 0.144, z],
          0.143,
          0.143,
          iron,
          9,
        )
        m.box(s * 0.268, 0.931, z + 0.496, 0.235, 0.054, 0.104, iron)
      }
  }
  return fleet(group, m, n, 'Coaster cars')
}

function chair(group, n, low) {
  const m = new Batch()
  m.box(0, -2.254, 0, 1.372, 0.16, 0.618, 0x303239)
  m.box(0, -1.958, -0.299, 1.389, 0.64, 0.114, 0xe3d9cc)
  m.box(0, -2.337, 0, 1.496, 0.17, 0.847, 0xffffff)
  m.box(0, -0.677, 0, 1.63, 0.111, 1.166, 0xffffff)
  m.box(0, -0.604, 0, 1.278, 0.048, 0.89, 0xfaf3de)
  for (const k of sides) {
    const s = k * 0.713
    m.pole([s, -2.33, -0.209], [s, -0.727, -0.316], 0.037, 0.037, steel, 6)
    m.pole([s, -0.683, 0], [0, -0.028, 0], 0.037, 0.037, iron, 6)
    m.box(s, -2.057, 0.057, 0.086, 0.464, 0.782, 0xffffff)
    if (!low)
      m.pole([s, -1.923, 0.29], [s, -2.831, 0.636], 0.019, 0.019, iron, 4)
  }
  m.pole(
    [-0.704, -1.895, 0.423],
    [0.704, -1.895, 0.423],
    0.034,
    0.034,
    steel,
    6,
  )
  if (!low) m.box(0, -2.843, 0.636, 1.389, 0.068, 0.134, iron)
  const mesh = fleet(group, m, n, 'Suspended chairs')
  const palette = [0xf45f4f, 0x45bfe0, 0xfccf42, 0x5ac484, 0xff827a, 0xe290e8]
  for (let i = 0; i < n; i++)
    mesh.setColorAt(i, new T.Color(palette[i % palette.length]))
  return mesh
}

export function rides(group, m, b, park, low) {
  timber(m, b, park, low)
  cableway(m, b, park, low)
  const { config, line, lift } = park,
    { coaster, cable } = config
  const cars = train(group, coaster.cars, low),
    chairs = chair(group, cable.chairs, low)
  const matrix = new T.Matrix4(),
    r = new T.Vector3(),
    u = new T.Vector3(),
    f = new T.Vector3()
  function pose(mesh, i, q) {
    matrix
      .makeBasis(r.fromArray(q.r), u.fromArray(q.u), f.fromArray(q.f))
      .setPosition(...q.p)
    mesh.setMatrixAt(i, matrix)
  }
  const phase = new Map()
  function clock(time, active, ride) {
    if (active?.id === ride.id) phase.set(ride.id, active.age - time)
    return (
      (((time + (phase.get(ride.id) ?? ride.duration * 0.31)) % ride.duration) +
        ride.duration) %
      ride.duration
    )
  }
  return (time, active) => {
    const d = line.distance(clock(time, active, coaster))
    for (let i = 0; i < cars.count; i++)
      pose(cars, i, line.sample(d - 3.19 * i))
    cars.instanceMatrix.needsUpdate = true
    const s = lift.distance(clock(time, active, cable))
    for (let i = 0; i < chairs.count; i++)
      pose(chairs, i, lift.sample(s + (lift.length * i) / chairs.count))
    chairs.instanceMatrix.needsUpdate = true
  }
}
