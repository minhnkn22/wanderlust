import * as T from 'three'
import { Batch, tau, rand } from './geometry'
import { coastalScan } from './headlands'
import { terrainSample } from './parkGround'
import { sign } from './world'
import rockURL from './assets/aerial_rocks_02.webp?inline'

const strata = new T.TextureLoader().load(rockURL)
strata.colorSpace = T.SRGBColorSpace
strata.wrapS = strata.wrapT = T.RepeatWrapping
strata.anisotropy = 4
export const sandstone = new T.MeshStandardMaterial({
  map: strata,
  bumpMap: strata,
  bumpScale: 0.21,
  vertexColors: true,
  roughness: 0.93,
  side: T.DoubleSide,
})

// Closed cross-sections along a tilted half-ellipse leave a genuine opening.
// Broad jointing, small-scale fractures and dark water marks use different frequencies.
export function seaArch(group, base, profile) {
  const pos = [],
    uv = [],
    colors = [],
    indices = []
  const rows = 94,
    cols = 58
  for (let k = 0; k <= rows; k++) {
    const t = k / rows,
      theta = t * Math.PI,
      cs = Math.cos(theta),
      sn = Math.sin(theta)
    for (let i = 0; i <= cols; i++) {
      const a = (tau * i) / cols,
        c = Math.cos(a),
        s = Math.sin(a)
      const layers =
        0.21 * Math.sin(17 * theta + 3 * c) +
        0.12 * Math.sin(11 * a + theta * 6) +
        0.066 * Math.sin(57 * theta + 9 * s) +
        0.093 * Math.cos(7 * a + 19 * theta)
      const width = 2.19 + 0.84 * cs + 0.76 * (1 - sn) + layers
      const h = sn * (10 + 0.88 * cs) + c * sn * width - 2.05
      const fissure =
        0.12 * Math.sin(3 * h + cs * 11 + 2 * s) +
        0.065 * Math.cos(h * 6 + cs * 27)
      const u = cs * (6.32 + width * c) + 0.24 * h + fissure
      const w =
        17 +
        (0.76 + cs * 0.19) * (s * (5.7 + 1.65 * cs + layers * 2)) +
        cs * 1.4 +
        0.26 * sn +
        fissure
      if (profile) {
        pos.push(...profile({ cs, sn, c, s, layers, fissure, u, h, w }))
      } else pos.push(u, base + h, w)
      uv.push(0.194 * u + 0.133 * w, 0.19 * h + 0.044 * u + 0.045 * w)
      const light =
        (1.19 + 0.43 * c) *
        (0.83 + 0.12 * Math.sin(h * 4 + u + w) + layers * 0.12) *
        (0.28 + 0.72 * T.MathUtils.smoothstep(h, 0.1, 2.3))
      colors.push(light * 1.12, light * 1.07, light * 0.96)
      const j = k * (cols + 1) + i
      if (i < cols && k < rows)
        indices.push(j, j + 1, j + cols + 1, j + 1, j + cols + 2, j + cols + 1)
    }
  }
  const g = new T.BufferGeometry()
  g.setIndex(indices)
  for (const [key, array, size] of [
    ['position', pos, 3],
    ['color', colors, 3],
    ['uv', uv, 2],
  ])
    g.setAttribute(key, new T.Float32BufferAttribute(array, size))
  g.computeVertexNormals()
  const mesh = new T.Mesh(g, sandstone)
  mesh.receiveShadow = mesh.castShadow = true
  group.add(mesh)
  return mesh
}
function hotel(group, h, lodging) {
  const b = new Batch()
  const box = (x, y, z, w, dy, d, c) => b.box(x, h + y, z, w, dy, d, c)
  box(0, 5.9, 14, 31, 12, 14, 0xdfcdb0)
  for (let j = 0; j < 3; j++) {
    const y = j * 3.8
    box(0, y + 3.75, 6.3, 32, 0.3, 2.6, 0xffedcf)
    for (let k = -3; k <= 3; k++) {
      const x = k * 4.36
      box(x, y + 1.85, 6.94, 3.9, 3.34, 0.18, 0x283844)
      for (const d of [-1, 1])
        box(
          x + d * 0.92,
          y + 1.85,
          6.83,
          1.68,
          3.1,
          0.07,
          (k + j) % 3 ? 0x446371 : 0xffc17b,
        )
      box(x + 2.08, y + 1.85, 6.4, 0.22, 3.8, 1.42, 0xe9e1cf)
      if (j) {
        box(x, y + 0.95, 5.18, 4.35, 0.07, 0.08, 0x4b3e34)
        for (let i = -9; i <= 9; i++)
          box(x + i * 0.22, y + 0.49, 5.18, 0.036, 0.95, 0.04, 0x393432)
      }
    }
  }
  box(0, 3.45, 4.93, 9, 0.4, 4.9, 0x7a482d)
  box(0, 3.6, 2.4, 8.7, 1.15, 0.28, 0x163c42)
  for (const d of [-1, 1]) {
    box(d * 3.98, 1.72, 2.82, 0.39, 3.54, 0.39, 0x845634)
    box(d * 3.98, 2.3, 2.56, 0.21, 0.68, 0.18, 0xffdd98)
  }
  sign(
    group,
    lodging.name.toUpperCase().replace(/ (\S+)$/, '   /   $1'),
    0,
    h + 3.6,
    2.23,
    8.45,
    1,
    '#163c42',
    '#fff2c0',
    Math.PI,
  )
  b.mesh(group)
}
function lookout(group, h) {
  const m = new Batch()
  for (let i = -4; i <= 4; i++) {
    m.box(i * 1.75, h - 0.67, 3.92, 0.145, 3.18, 0.14, 0x745640)
  }
  for (const y of [0.29, 0.58, 0.89])
    m.box(0, h + y, 3.92, 14, 0.046, 0.047, 0x4f4440)
  m.box(0, h + 0.96, 3.92, 14.3, 0.087, 0.17, 0xa27a4a)
  m.mesh(group)
}
export function furnishPark(group, r, x0, z0, height, rng) {
  const inside = (x, z) => x >= x0 && x < x0 + 160 && z >= z0 && z < z0 + 160
  const end = r.points.at(-1)
  const kind = r.kind
  const models = new Map()
  function add(key, x, y, z, w, h, d, angle) {
    const a = coastalScan(key)
    const g = a.g
    if (!g.boundingBox) g.computeBoundingBox()
    const size = g.boundingBox.getSize(new T.Vector3())
    const scale = new T.Vector3(w / size.x, h / size.y, d / size.z)
    const t = new T.Matrix4()
      .makeRotationY(angle)
      .scale(scale)
      .setPosition(x, y - g.boundingBox.min.y * scale.y, z)
    if (!models.has(a)) models.set(a, [])
    models.get(a).push(t)
  }
  if (inside(end.x, end.z)) {
    const frame = new T.Group()
    frame.position.set(end.x, 0, end.z)
    frame.rotation.y = Math.atan2(...r.sea)
    group.add(frame)
    const h = height(end.x, end.z)
    if (kind === 'inn') hotel(frame, h, r.lodging)
    if (kind === 'summit' || kind === 'stack') lookout(frame, h)
    if (kind === 'arch') seaArch(frame, -r.base)
    if (kind === 'stack') promontory(frame, -r.base)
    const random = rand(r.station)
    if (['arch', 'summit', 'stack'].includes(kind)) {
      const radius = kind === 'arch' ? 21 : kind === 'stack' ? 81 : 148
      for (let i = 0; i < 19; i++) {
        const dir = i % 2 ? 1 : -1,
          d = (i < 5 ? 13 : 19 + random() * 104) * dir
        const v = radius + random() * 26
        const tall = i === 0 ? 7 : 1 + random() ** 3 * 5
        const w = tall * (1 + random()) + 5
        add(
          'reef',
          end.x + d * r.sea[1] + v * r.sea[0],
          -r.base - 3,
          end.z - d * r.sea[0] + v * r.sea[1],
          w,
          tall + 3,
          w * 0.78,
          random() * tau,
        )
      }
    }
  }
  const fence = new Batch()
  for (let k = 0; k < r.points.length; k++) {
    const { x, z } = r.points[k]
    if (!inside(x, z)) continue
    const { x: a, z: b } = r.points[k + 1] || r.points[k - 1]
    const angle = Math.atan2(a - x, b - z)
    for (const dir of [-1, 1]) {
      const xx = x + dir * 2.9 * Math.cos(angle),
        zz = z - dir * 2.9 * Math.sin(angle)
      if (!inside(xx, zz) || k === r.points.length - 1) continue
      const h = height(xx, zz)
      fence.box(xx, h + 0.29, zz, 0.125, 1.22, 0.13, 0x805a39, angle)
      fence.box(xx, h + 0.75, zz, 0.133, 0.082, 0.138, 0xf2cb83, angle)
    }
  }
  fence.mesh(group)
  for (let j = 0; j < 171; j++) {
    const x = x0 + 160 * rng(),
      z = z0 + 160 * rng(),
      q = terrainSample(x, z)
    if (!q || q.path >= 25 || q.path < 2.8 || q.shore < 1 || kind === 'inn')
      continue
    const y = height(x, z)
    const dry = q.shore > 23
    const size = 0.19 + rng() ** 3 * (dry ? 1.4 : 0.67)
    add(
      dry ? (j % 3 ? 'sage' : 'grass') : 'pebbles',
      x,
      y - size * 0.19,
      z,
      size * 1.5,
      dry ? size : size * 0.42,
      size * 1.28,
      rng() * tau,
    )
  }
  for (const [{ g, mat }, items] of models) {
    const mesh = new T.InstancedMesh(g, mat, items.length)
    items.forEach((m, k) => mesh.setMatrixAt(k, m))
    mesh.castShadow = mesh.receiveShadow = true
    group.add(mesh)
  }
}

// Eroded outcrop with dipping beds, talus and a closed crown.
function promontory(frame, base) {
  const pos = [],
    uv = [],
    colors = [],
    indices = [],
    n = 83
  for (let j = 0; j <= 46; j++)
    for (let k = 0; k <= n; k++) {
      const t = j / 46,
        a = (tau * k) / n
      const ridge =
        Math.sin(8 * a + t * 4) +
        0.34 * Math.sin(23 * a + 7 * t) +
        0.4 * Math.cos(a * 13 - t)
      const b = 1.2 - 0.45 * t - 0.39 * Math.sqrt(t) - 0.36 * t ** 8
      const r =
        b *
        (24 +
          ridge * 3.1 +
          Math.cos(4 * a) * 2 +
          1.1 * Math.sin(t * 54 + 2 * a))
      const x = -19 + r * Math.cos(a) + t * 4,
        z = 81 + r * Math.sin(a) * 0.8
      const y = base - 6 + t * 42 + 0.37 * (x + 19) * t + t * ridge * b * 5
      pos.push(x, y, z)
      uv.push((k / n) * 13, t * 4)
      const tone = 0.57 + 0.14 * ridge + 0.135 * Math.sin(t * 85 + a) + 0.8 * t
      colors.push(tone * 1.22, tone * 1.1, tone)
      if (j && k) {
        const i = j * (n + 1) + k
        indices.push(i, i - 1, i - n - 1, i - n - 2, i - n - 1, i - 1)
      }
    }
  const g = new T.BufferGeometry()
  for (const [k, v, s] of [
    ['position', pos, 3],
    ['uv', uv, 2],
    ['color', colors, 3],
  ])
    g.setAttribute(k, new T.Float32BufferAttribute(v, s))
  g.setIndex(indices)
  g.computeVertexNormals()
  const model = new T.Mesh(g, sandstone)
  model.castShadow = model.receiveShadow = true
  frame.add(model)
}
