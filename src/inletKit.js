// Original metre-scale geometry for the water visible from a bluff. Local
// +Z is forward. Keep each independently moving section in one draw.
import * as T from 'three'
import { Batch, rand, tau } from './geometry.js'
import { graniteBlock, granitePack } from './bayCoast.js'
import { walker } from './walker.js'
import { crowdDetail } from './crowdDetail.js'
import { wetsuit } from './cliffLife.js'
import { seaY } from './cliffMotion.js'

// A section specifies longitudinal station, transverse width and height
// radii, and vertical centre. Omit zero-area triangles at the end caps.
function shell(m, sections, shade, n = 16) {
  const at = ([z, w, h, y], i) => [
    w * Math.sin((i * tau) / n),
    y + h * Math.cos((i * tau) / n),
    z,
  ]
  for (let j = 1; j < sections.length; j++) {
    const a = sections[j - 1],
      b = sections[j]
    for (let i = 0; i < n; i++) {
      const p = at(a, i),
        q = at(a, i + 1),
        r = at(b, i + 1),
        s = at(b, i)
      const col = shade(j, Math.min(i, n - 1 - i))
      if (a[1]) m.tri(p, r, q, col)
      if (b[1]) m.tri(p, s, r, col)
    }
  }
}

export function touringKayak(parent, index) {
  const group = new T.Group()
  parent.add(group)
  const m = new Batch(),
    dark = 0x242932,
    ember = 0xe74926,
    gold = 0xffb623
  const hull = index ? 0x1ba5b0 : gold
  const end = index ? 0x00546b : ember
  shell(
    m,
    [
      [-2.04, 0, 0, 0.28],
      [-1.82, 0.096, 0.166, 0.16],
      [-1.44, 0.204, 0.182, 0.092],
      [-0.84, 0.313, 0.184, 0.073],
      [-0.41, 0.353, 0.167, 0.061],
      [0.33, 0.367, 0.166, 0.053],
      [0.81, 0.324, 0.16, 0.047],
      [1.4, 0.205, 0.164, 0.081],
      [1.84, 0.086, 0.15, 0.14],
      [2.11, 0, 0, 0.24],
    ],
    (j, i) => (i === 4 ? dark : i > 4 ? end : j < 4 || j > 7 ? end : hull),
  )
  shell(
    m,
    [
      [-0.71, 0, 0, 0.22],
      [-0.45, 0.24, 0.026, 0.22],
      [0.38, 0.277, 0.047, 0.2],
      [0.85, 0, 0, 0.2],
    ],
    () => dark,
    10,
  )
  m.box(0, 0.298, -0.469, 0.41, 0.24, 0.06, dark)
  for (const dir of [-1, 1]) {
    m.pole(
      [dir * 0.12, 0.257, 1.34],
      [dir * 0.22, 0.23, 0.83],
      0.009,
      0.009,
      dark,
    )
    m.pole(
      [dir * 0.132, 0.257, 1.34],
      [-dir * 0.203, 0.238, 0.84],
      0.007,
      0.007,
      dark,
    )
    m.pole(
      [dir * 0.235, 0.226, -0.76],
      [-dir * 0.153, 0.27, -1.3],
      0.008,
      0.008,
      dark,
    )
    m.box(dir * 0.32, 0.154, -0.028, 0.022, 0.047, 0.246, dark)
  }
  m.mesh(group, undefined, false).name = 'Touring hull'
  const actor = walker(index ? 0x274e66 : 0x292634, undefined, false, index)
  const { root, skin, bones } = actor
  for (const child of root.children) if (child !== skin) child.visible = false
  bones.Head.getObjectByName('Driver').userData.cut(index)
  skin.castShadow = false
  wetsuit(skin)
  group.add(root)
  skin.scale.setScalar(1.22)
  root.position.z = -0.23
  bones.Hips.position.set(0, 0.241, 0)
  for (const name of ['Left', 'Right']) {
    bones[name + 'UpLeg'].rotation.x = -1.88
    bones[name + 'Leg'].rotation.x = 0.65
    bones[name + 'Foot'].rotation.x = -0.31
  }
  // Buoyancy aid, webbing and shoulder straps.
  const vest = index ? gold : ember
  shell(
    m,
    [
      [-0.16, 0, 0, 0.581],
      [-0.1, 0.193, 0.193, 0.587],
      [0.089, 0.199, 0.19, 0.586],
      [0.157, 0.063, 0.122, 0.579],
      [0.16, 0, 0, 0.58],
    ],
    () => vest,
    10,
  )
  for (const dir of [-1, 1]) {
    m.box(0.11 * dir, 0.581, 0.138, 0.038, 0.29, 0.021, dark)
    m.box(0.11 * dir, 0.621, 0.152, 0.027, 0.026, 0.014, 0xe7e4cc)
  }
  m.box(0, 0.514, 0.147, 0.292, 0.036, 0.031, dark)
  m.box(0, 0.581, 0.153, 0.011, 0.238, 0.011, dark)
  const jacket = m.mesh(root, undefined, false)
  jacket.scale.set(0.756, 0.697, 0.78)
  jacket.position.set(0, 0.043, 0.033)
  jacket.name = 'Flotation vest'
  const detail = crowdDetail(actor)
  const blade = index ? 0xfba627 : 0xf86430
  m.pole([-1.08, 0, 0], [1.08, 0, 0], 0.016, 0.016, dark)
  for (const dir of [-1, 1]) {
    const tip = (x, y) => [dir * x, y, 0.011 * x]
    let prev
    for (const [x, r] of [
      [0.65, 0.016],
      [0.83, 0.076],
      [1.033, 0.094],
      [1.119, 0.069],
      [1.154, 0.021],
    ]) {
      const a = tip(x, r),
        b = tip(x, -r)
      if (prev) m.quad(...prev, b, a, blade)
      prev = [a, b]
    }
    m.pole(tip(0.66, 0), tip(1.087, 0), 0.012, 0.009, dark, 5)
  }
  const shaft = m.mesh(group, undefined, false)
  shaft.name = 'Double paddle'
  const target = new T.Vector3()
  return {
    group,
    move(p) {
      detail(90, true)
      group.position.set(p.x, p.y, p.z)
      group.rotation.set(p.pitch, p.angle, p.bank, 'YXZ')
      const s = Math.sin(p.phase),
        c = Math.cos(p.phase)
      // Torso rotates into the stroke. As each blade dips below water the
      // hands pull it back before lifting. Solve the elbows from the grips.
      bones.Spine.rotation.set(0.07, 0.25 * c, 0.054 * s)
      bones.Neck.rotation.y = -0.19 * c
      jacket.rotation.set(0.04, 0.22 * c, 0.037 * s)
      shaft.position.set(0, 0.526 - 0.028 * s * s, 0.035 + 0.032 * c * c)
      shaft.rotation.set(0, 0.396 * c, 0.68 * s, 'YXZ')
      actor.sync?.()
      for (const dir of [-1, 1]) {
        target
          .set(dir * 0.293, 0, 0)
          .applyQuaternion(shaft.quaternion)
          .add(shaft.position)
          .sub(root.position)
        // Round the shaft, thumbs inward.
        actor.grip(target, dir > 0 ? 'Left' : 'Right', 1, 'small', {
          up: new T.Vector3(-dir, 0, 0).applyQuaternion(shaft.quaternion),
          radius: 0.016,
        })
      }
    },
  }
}

// Mottled silver-grey harbour seal. A heavy belly flattens against the
// landing. Rear flippers stay together, fore flippers fold along the sides.
export function sealMeshes(seaLion = false) {
  const m = new Batch(),
    seed = rand(371),
    grey = 0x777369,
    dark = 0x464546
  const mat = new T.MeshStandardMaterial({
    vertexColors: true,
    side: T.DoubleSide,
    roughness: 0.51,
  })
  const form = [
    [-0.638, 0.066, 0.061, 0.142],
    [-0.401, 0.171, 0.135, 0.121],
    [-0.197, 0.203, 0.188, 0.168],
    [0.051, 0.232, 0.221, 0.194],
    [0.298, 0.222, 0.211, 0.19],
    [0.428, 0.176, 0.183, 0.212],
    [0.554, 0.123, 0.13, 0.263],
    [0.608, 0, 0, 0.31],
  ]
  if (seaLion)
    form.splice(
      5,
      3,
      [0.422, 0.19, 0.208, 0.328],
      [0.531, 0.148, 0.188, 0.488],
      [0.596, 0.119, 0.147, 0.601],
      [0.651, 0, 0, 0.65],
    )
  shell(
    m,
    form,
    (_, i) =>
      [
        grey,
        0x79756e,
        0x827f75,
        0x969182,
        0xaba391,
        0xbdb6a8,
        0xabaa9f,
        0xb4b1a4,
      ][i],
  )
  for (const side of [-1, 1]) {
    m.pole(
      [side * 0.032, 0.135, -0.53],
      [side * 0.074, 0.212, -0.796],
      0.05,
      0.011,
      dark,
    )
    for (let i = 0; i < 4; i++)
      m.quad(
        [side * 0.02, 0.148, -0.58],
        [side * 0.08, 0.139, -0.58],
        [side * (0.067 + i * 0.03), 0.225, -0.759 - i * 0.022],
        [side * (0.024 + i * 0.03), 0.23, -0.769 - i * 0.019],
        dark,
      )
    m.pole(
      [side * 0.174, 0.157, 0.308],
      [side * 0.245, 0.054, 0.048],
      0.069,
      0.042,
      grey,
    )
    for (let i = 0; i < 5; i++)
      m.pole(
        [side * (0.22 + i * 0.012), 0.057, 0.074],
        [side * (0.238 + i * 0.015), 0.012, -0.093 + i * 0.008],
        0.019,
        0.006,
        dark,
        5,
      )
  }
  // Follow the skin profile to keep the markings flush at each pose.
  for (let i = 0; !seaLion && i < 125; i++) {
    const k = Math.floor(seed() * (form.length - 2))
    const a = form[k],
      b = form[k + 1],
      theta = (seed() - 0.5) * 4.19,
      f = seed()
    const at = (u, v) => {
      const val = (j) => a[j] + (b[j] - a[j]) * (f + u)
      return [
        (val(1) + 0.001) * Math.sin(theta + v),
        val(3) + (val(2) + 0.001) * Math.cos(theta + v),
        val(0),
      ]
    }
    const size = 0.031 + seed() * 0.102
    m.quad(
      at(-size, 0),
      at(0, size),
      at(size, 0),
      at(0, -size),
      seed() < 0.66 ? 0x49494a : 0xbcbaa8,
    )
  }
  if (seaLion) {
    const pt = (a) => [0.29 * Math.cos(a), -0.009, 0.71 * Math.sin(a)]
    for (let i = 0; i < 16; i++)
      m.tri(
        [0, -0.009, 0],
        pt((i * tau) / 16),
        pt(((i + 1) * tau) / 16),
        0x423837,
      )
  }
  const body = m.mesh(new T.Group(), mat, false)
  shell(
    m,
    [
      [-0.098, 0, 0, -0.073],
      [-0.041, 0.116, 0.106, -0.035],
      [0.059, 0.127, 0.124, 0.004],
      [0.12, 0.109, 0.101, 0.002],
      [0.172, 0.075, 0.067, -0.026],
      [0.197, 0.04, 0.045, -0.036],
      [0.202, 0, 0, -0.039],
    ],
    (j, i) => (i >= 6 ? 0xbdb7ad : j > 3 ? 0xa09a91 : grey),
  )
  for (const side of [-1, 1]) {
    m.pole(
      [side * 0.074, 0.017, 0.108],
      [side * 0.095, 0.026, 0.141],
      0.027,
      0.021,
      0x111823,
      9,
    )
    m.pole(
      [side * 0.095, 0.026, 0.141],
      [side * 0.1, 0.026, 0.157],
      0.021,
      0.0001,
      0x161e25,
      9,
    )
    m.pole(
      [side * 0.1, 0.031, 0.152],
      [side * 0.1, 0.034, 0.162],
      0.006,
      0.003,
      0xe4e5df,
      5,
    )
    m.pole(
      [side * 0.018, -0.01, 0.194],
      [side * 0.012, -0.022, 0.208],
      0.016,
      0.012,
      0x221d20,
    )
    for (let i = 0; i < 7; i++)
      m.pole(
        [side * 0.051, -0.044, 0.187],
        [side * (0.128 + i * 0.007), -0.092 + i * 0.014, 0.209 - i * 0.004],
        0.0019,
        0.0007,
        0xddd4c9,
        3,
      )
  }
  if (seaLion)
    for (const f of [-1, 1])
      m.pole([0.1 * f, 0, 0.01], [0.145 * f, 0.065, -0.061], 0.024, 0.009, dark)
  const head = m.mesh(new T.Group(), mat, false)
  // Preserve the fur and spot colours, sharing normals at skin boundaries.
  for (const { geometry } of [head, body]) {
    const { position, normal } = geometry.attributes
    const keys = [],
      sum = new Map()
    for (let i = 0; i < position.count; i++) {
      const key =
        Math.round(position.getX(i) * 1e4) +
        ',' +
        Math.round(position.getY(i) * 1e4) +
        ',' +
        Math.round(position.getZ(i) * 1e4)
      if (!sum.has(key)) sum.set(key, new T.Vector3())
      sum.get(key).add(new T.Vector3().fromBufferAttribute(normal, i))
      keys.push(key)
    }
    keys.forEach((k, i) => {
      const n = sum.get(k).normalize()
      normal.setXYZ(i, n.x, n.y, n.z)
    })
  }
  return { body, head }
}
export function seals(parent, low) {
  const { body, head } = sealMeshes()
  const stone = granitePack(
    parent,
    [
      [0, -0.42, 0, 2.78, 1.18, 1.65, 0.08, 0.04, 1.12],
      [-2.24, -0.32, 1.26, 1.35, 0.85, 1.01, -0.16, -0.33, 0.76],
      [-1.27, -0.41, -1.45, 1.43, 0.78, 0.71, 0.52, 0.31, 1.16],
      [2.72, -0.19, 0.52, 1.11, 0.88, 1.31, -0.59, 0.13, 0.89],
      [0.72, -0.36, 1.59, 1.53, 0.79, 0.64, 0.34, -0.02, 1.15],
      [1.63, -0.25, -1.17, 1.17, 1.05, 0.65, -0.18, -0.21, 1.18],
    ],
    graniteBlock(low ? 1 : 3),
    'Haul out',
  )
  stone.updateMatrixWorld(true)
  const ray = new T.Raycaster(new T.Vector3(), new T.Vector3(0, -1, 0))
  function top(x, z) {
    ray.ray.origin.set(x, 2, z)
    return ray.intersectObject(stone, false)[0]?.point.y
  }
  if (!low) perch(parent, top)
  const colony = []
  const pads = [
    [-1.09, 0.12, 1.47, 1.06],
    [0.93, -0.19, -1.15, 0.958],
    [-0.37, -0.81, -1.07, 0.85],
    [0.41, 0.85, 1.67, 0.92],
  ]
  for (const [x, z, angle, scale] of pads.slice(0, low ? 2 : 4)) {
    const h = top(x, z)
    if (!(h > -0.08)) continue
    const p = body.clone(),
      nose = head.clone()
    const s = 0.38 * Math.sin(angle),
      c = 0.38 * Math.cos(angle)
    const pitch = Math.atan2(
      (top(x - s, z - c) ?? h) - (top(x + s, z + c) ?? h),
      0.76,
    )
    p.position.set(x, h - 0.008, z)
    p.rotation.set(pitch, angle, 0, 'YXZ')
    p.scale.setScalar(scale)
    nose.position.set(0, 0.324, 0.524)
    p.add(nose)
    parent.add(p)
    colony.push({ p, nose, scale })
  }
  return (origin, t) => {
    parent.position.set(origin.x, 0, origin.z)
    parent.rotation.y = origin.angle
    parent.scale.setScalar(origin.size)
    colony.forEach(({ p, nose, scale }, i) => {
      const a = t + i * 8.17
      p.scale.y = scale * (1 + 0.022 * Math.sin(a * 1.44))
      const turn = 0.5 + 0.5 * Math.cos(a * 0.38)
      nose.rotation.set(
        0.34 - 0.69 * turn,
        0.57 * Math.sin(a * 0.51),
        0.139 * Math.cos(a * 0.21),
        'YXZ',
      )
    })
  }
}

// Dark cormorants stand just above the wet band. Keep the hooked bill,
// long neck and slightly spread tail legible from a distant viewpoint.
function perch(parent, top) {
  const m = new Batch()
  for (const [x, z, angle, scale] of [
    [-2.21, 1.27, 0.3, 1],
    [-1.85, 1.52, 0.54, 0.94],
    [2.73, 0.53, -1.2, 1.12],
    [1.94, -1.16, -0.47, 0.88],
  ]) {
    const h = top(x, z)
    if (!(h > 0)) continue
    const c = Math.cos(angle),
      s = Math.sin(angle)
    const at = (u, y, r = 0) => [
      x + scale * (u * c + r * s),
      h + y * scale,
      z + scale * (-s * u + r * c),
    ]
    for (const side of [-1, 1]) {
      m.pole(
        at(side * 0.04, -0.051, 0),
        at(side * 0.046, 0.18, 0),
        0.016,
        0.023,
        0x23201d,
        5,
      )
      m.tri(
        at(0, 0.149, -0.121),
        at(0.047 * side, 0.04, -0.32),
        at(0.069 * side, 0.13, -0.141),
        0x1a2021,
      )
    }
    const pts = [
      [-0.21, 0.089, 0.021],
      [-0.063, 0.215, 0.092],
      [0.075, 0.28, 0.083],
      [0.132, 0.323, 0.048],
      [0.082, 0.468, 0.038],
      [0.152, 0.55, 0.053],
      [0.213, 0.543, 0.037],
      [0.294, 0.521, 0.012],
      [0.298, 0.495, 0.002],
    ]
    for (let j = 1; j < pts.length; j++) {
      const [a, b, r] = pts[j - 1],
        [d, e, q] = pts[j]
      m.pole(
        at(0, b, a),
        at(0, e, d),
        r * scale,
        q * scale,
        j > 6 ? 0x918369 : j === 2 ? 0x2c3637 : 0x161e22,
        7,
      )
    }
  }
  const birds = m.mesh(parent, undefined, false)
  if (birds) birds.name = 'Rock cormorants'
}

// Two narrow foam lines follow the kayak to port and starboard. Match
// the existing ocean surface sampling even when the kayak heels in a turn.
export function wake(group, site) {
  const seg = 9
  const g = new T.BufferGeometry(),
    p = new T.BufferAttribute(new Float32Array(12 * (seg + 1)), 3)
  const rgb = [],
    idx = []
  for (let i = 0; i <= seg; i++) {
    const alpha = 0.56 * Math.sin((Math.PI * i) / seg)
    for (let j = 0; j < 4; j++) rgb.push(0.85, 0.96, 1, alpha)
    if (i)
      for (const j of [4 * i - 4, 4 * i - 2])
        idx.push(j, j + 1, j + 4, j + 4, j + 1, j + 5)
  }
  g.setIndex(idx)
  p.setUsage(T.DynamicDrawUsage)
  g.setAttribute('position', p)
  g.setAttribute('color', new T.Float32BufferAttribute(rgb, 4))
  const foam = new T.Mesh(
    g,
    new T.MeshBasicMaterial({
      vertexColors: true,
      side: T.DoubleSide,
      transparent: true,
      depthWrite: false,
    }),
  )
  foam.name = 'Bow wave'
  foam.frustumCulled = false
  group.add(foam)
  return (boat, t, wind) => {
    const c = Math.cos(boat.angle),
      s = Math.sin(boat.angle)
    foam.position.set(boat.x, 0, boat.z)
    for (let i = 0; i <= seg; i++) {
      const v = 1.66 - i * 0.65,
        h = 0.042 + i * 0.012
      for (const side of [-1, 1]) {
        const u = side * (0.207 + i * 0.155 + 0.038 * Math.cos(i * 3 + t * 5))
        const x = c * u + s * v,
          z = c * v - s * u
        const y = seaY(site, boat.x + x, boat.z + z, t, wind) + 0.048
        const j = i * 4 + 1 + side
        p.setXYZ(j, x - h * c, y, z + h * s)
        p.setXYZ(j + 1, x + h * c, y, z - h * s)
      }
    }
    p.needsUpdate = true
  }
}
