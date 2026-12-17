import * as T from 'three'
import { tau, bend, rand, Batch, paint, plane } from './geometry.js'
export const block = 120,
  width = 78,
  last = 4
export const road = (i, z) => (i === 0 ? bend(z) : width * i)
export const cross = (i) => block * i - 80
export const section = (z) => Math.floor((z + 80) / block)
export const roads = [
  'Ocean Drive',
  'Palm Avenue',
  'Sunset Boulevard',
  'Grand Avenue',
  'Vista Way',
]
export const streets = [
  'Pier Street',
  'Bay Street',
  'Coral Street',
  'Market Street',
  'Horizon Street',
  'Canyon Street',
  'Ocean Park Road',
]
export const street = (i) => streets[((i % 7) + 7) % 7]
const pick = (r, arr) => arr[Math.floor(r() * arr.length)]
const cream = 0xfff1d8,
  blue = 0x376e85,
  metal = 0x44505b,
  white = 0xfff6ea
const roadPaint = new T.MeshLambertMaterial({
  vertexColors: true,
  side: T.DoubleSide,
})
const signCache = new Map()
function sign(
  group,
  label,
  x,
  y,
  z,
  w,
  h,
  bg = '#20344a',
  fg = '#ffedcb',
  angle = -Math.PI / 2,
) {
  const key = label + bg + fg + (h > w)
  if (!signCache.has(key)) {
    const vertical = h > w
    const map = paint(vertical ? 128 : 768, vertical ? 768 : 128, (c, W, H) => {
      c.fillStyle = bg
      c.fillRect(0, 0, W, H)
      c.strokeStyle = fg
      c.lineWidth = 5
      c.strokeRect(7, 7, W - 14, H - 14)
      c.textAlign = 'center'
      c.textBaseline = 'middle'
      c.fillStyle = fg
      c.shadowColor = fg
      c.shadowBlur = 8
      c.font = 'bold 83px Arial'
      if (vertical) {
        ;[...label].forEach((l, i) =>
          c.fillText(l, W / 2, ((i + 0.56) * H) / label.length),
        )
      } else c.fillText(label, W / 2, H * 0.54, W * 0.91)
    })
    signCache.set(
      key,
      new T.MeshBasicMaterial({
        map,
        side: angle === 0 || h < w ? T.FrontSide : T.DoubleSide,
      }),
    )
  }
  plane(group, signCache.get(key), x, y, z, w, h, angle)
}
function speckle(base, scale, grain) {
  const map = paint(512, 512, (c, w, h) => {
    const pixels = c.createImageData(w, h)
    for (let i = 0; i < pixels.data.length; i += 4) {
      const value = (Math.random() - 0.5) * grain
      for (let j = 0; j < 3; j++) pixels.data[i + j] = base[j] + value
      pixels.data[i + 3] = 255
    }
    c.putImageData(pixels, 0, 0)
    for (let i = 0; i < 2500; i++) {
      c.fillStyle = 'rgba(29,24,32,.042)'
      c.fillRect(
        Math.random() * 512,
        Math.random() * 512,
        Math.random() * 5,
        Math.random() * 12,
      )
    }
  })
  map.wrapS = map.wrapT = T.RepeatWrapping
  map.repeat.set(scale, scale)
  return new T.MeshLambertMaterial({ map, side: T.DoubleSide })
}
const asphalt = speckle([73, 72, 80], 0.155, 47),
  sand = speckle([233, 197, 156], 0.09, 24),
  concrete = speckle([194, 181, 167], 0.25, 15)
function paving(batch, group, material) {
  const obj = batch.mesh(group, material, false),
    v = obj.geometry.attributes.position,
    uv = []
  for (let i = 0; i < v.count; i++) uv.push(v.getX(i), v.getZ(i))
  obj.geometry.setAttribute('uv', new T.Float32BufferAttribute(uv, 2))
  return obj
}
function palm(m, x, z, h, r, far = false) {
  const lean = (r() - 0.5) * h * 0.21
  const a = [x, 0, z],
    b = [x + lean * 0.65, h * 0.45, z],
    c = [x + lean, h, z]
  m.pole(a, b, 0.29, 0.185, 0x765041)
  m.pole(b, c, 0.185, 0.15, 0x825945)
  m.pole([c[0], h - 0.92, z], c, 0.42, 0.27, 0x54382b)
  let phase = r() * tau
  for (let i = 0; i < (far ? 9 : 16); i++) {
    const angle = phase + i * 2.4,
      s = Math.sin(angle),
      q = Math.cos(angle)
    const span = (2.7 + r() * 1.95) * Math.min(1, h / 9),
      lift = 2.45 - i * 0.19
    const tone = pick(r, [0x264d33, 0x355d37, 0x516530, 0x5b7439, 0x2c5234])
    const pos = (t, d, fall = 0) => [
      c[0] + q * t * span - s * d,
      h + lift * t + Math.sin(t * 3.5) * 1.12 - t * t * 0.92 - fall,
      z + s * t * span + q * d,
    ]
    const n = far ? 3 : 8
    for (let j = 0; j < n; j++) {
      const t = j / n,
        k = (j + 1) / n,
        u = 0.43 * Math.sin(Math.PI * t) ** 0.6,
        v = 0.43 * Math.sin(Math.PI * k) ** 0.6
      for (let side of [-1, 1])
        m.quad(
          pos(t, 0),
          pos(k, 0),
          pos(k + 0.04, v * side, 0.15 + v * 0.42),
          pos(t + 0.035, u * side, 0.27 + u * 0.5),
          tone,
        )
    }
  }
}
function lamp(m, x, z, s) {
  m.pole([x, 0, z], [x, 7, z], 0.118, 0.072, metal)
  m.pole([x, 6.9, z], [x + s * 1.1, 8, z], 0.08, 0.055, metal)
  m.pole([x + s * 1.1, 8, z], [x + s * 2.9, 8.2, z], 0.055, 0.055, metal)
  m.box(x + s * 2.9, 8.19, z, 1, 0.16, 0.38, metal)
  m.box(x + s * 2.9, 8.08, z, 0.91, 0.09, 0.33, 0xfffee0)
}
function hut(m, x, z, tone) {
  const roof = 0xece1cd
  for (let dx of [-1, 1])
    for (let dz of [-1, 1]) m.box(x + dx, 1, z + dz, 0.16, 2.7, 0.16, cream)
  m.box(x, 1.8, z, 4, 0.26, 4, tone)
  m.box(x, 2.5, z, 2.8, 1.4, 2.9, tone)
  m.box(x, 3.48, z, 2.7, 0.63, 2.8, 0x2e5769)
  m.box(x, 3.94, z, 3.85, 0.24, 3.74, roof)
  for (let dx of [-1, 1])
    for (let dz of [-1, 1])
      m.box(x + dx * 1.36, 3.49, z + dz * 1.4, 0.13, 0.86, 0.13, white)
  for (let i = 0; i < 9; i++)
    m.box(x + 2 + i * 0.43, 1.8 - i * 0.255, z, 0.47, 0.18, 1.25, roof)
  m.pole([x, 4, z], [x, 6, z], 0.04, 0.04, cream)
  m.tri([x, 6, z], [x, 5.4, z], [x + 1.2, 5.56, z + 0.35], 0xfa4221)
}
function pier(m, z, r, x = bend(z) - 95) {
  m.box(x, 0.44, z, 158, 0.42, 12, 0x986747)
  for (let i = -76; i < 76; i += 7)
    for (let j of [-5, 5]) {
      m.pole([x + i, -1, z + j], [x + i, 1.6, z + j], 0.23, 0.17, 0x694231)
    }
  for (let j of [-5, 5]) m.box(x, 1.55, z + j, 154, 0.1, 0.1, cream)
  for (let i = 0; i < 8; i++) {
    m.box(x - 63 + i * 8, 2.1, z, 7, 3, 7, pick(r, [cream, blue, 0xec8778]))
    m.box(x - 63 + i * 8, 3.74, z, 7.8, 0.4, 8, cream)
  }
  const center = [x + 10, 17, z],
    pt = (a, d, z0) => [
      center[0] + Math.sin(a) * d,
      17 + Math.cos(a) * d,
      z + z0,
    ]
  for (let i of [-1, 1])
    for (let j of [-1, 1])
      m.pole([center[0] + i * 6, 0.5, z + j * 4], center, 0.4, 0.26, 0xcf6955)
  for (let i = 0; i < 28; i++) {
    const t = (i * tau) / 28,
      t2 = ((i + 1) * tau) / 28
    for (let j of [-0.8, 0.8]) {
      m.pole(pt(t, 14, j), pt(t2, 14, j), 0.17, 0.17, cream, 4)
      m.pole(center, pt(t, 14, j), 0.059, 0.059, white, 3)
    }
    const [X, Y, Z] = pt(t, 14, 0)
    m.box(X, Y - 0.7, Z, 1.43, 1.48, 2.4, pick(r, [0xff6a56, 0xffad33, blue]))
    m.box(X, Y - 0.36, Z, 1.46, 0.56, 2.43, metal)
    m.box(X, Y, Z, 1.54, 0.135, 2.5, cream)
  }
}
function garden(m, x, z, length, r) {
  m.box(x, 0.38, z, 1.48, 0.52, length, 0xdcc7ae)
  m.box(x, 0.69, z, 1.4, 0.32, length - 0.09, 0x375039)
  for (let i = 0; i < length * 3; i++) {
    const zx = z + (r() - 0.5) * (length - 0.21),
      xx = x + r() - 0.5
    for (let j = 0; j < 6; j++) {
      const t = (j * tau) / 6,
        h = 0.95 + r() * 0.76,
        dx = 0.52 * Math.cos(t),
        dz = 0.52 * Math.sin(t)
      m.tri(
        [xx - 0.26 * dz, 0.72, zx + 0.26 * dx],
        [xx + 0.26 * dz, 0.72, zx - 0.26 * dx],
        [xx + dx, h, zx + dz],
        pick(r, [0x386638, 0x47682e, 0x657934, 0x92a054]),
      )
    }
    if (i % 2 === 0)
      m.box(
        xx,
        1.25,
        zx,
        0.16,
        0.17,
        0.15,
        pick(r, [0xff8751, 0xe64a54, 0xffc438]),
      )
  }
}
function coast(m, group, idx, r, solids) {
  const z0 = cross(idx)
  const decor = rand(352 + idx)
  for (let i = 0; i < 4; i++) {
    const z = z0 + 17 + i * 30
    garden(m, bend(z) - 10.15, z, 4.6, decor)
  }
  if (idx % 6 === -1 || idx % 6 === 5) pier(m, z0 + 32, r)
  for (let i = 0; i < 7; i++) {
    const z = z0 + 9 + i * 16 + r() * 2,
      x = bend(z) - 10.4
    palm(m, x, z, 9 + r() * 7, r)
    solids.push([x, z, 0.32, 0.32])
    if (i % 3 === 1) lamp(m, x + 1, z, 1)
    if (i % 3 === 0) {
      m.box(x - 2.5, 0.42, z, 1, 0.18, 2.7, 0xa66e48)
      for (let j of [-1, 1])
        m.box(x - 2.5, 0.21, z + j, 0.45, 0.52, 0.18, metal)
    }
  }
  for (let i = 0; i < 30; i++) {
    const z = z0 + i * 4
    const edge = (t) => [bend(t) - 15, 0.73, t]
    m.pole([bend(z) - 15, 0, z], edge(z), 0.063, 0.063, metal, 5)
    if (i % 10 !== 0 && i % 10 !== 1)
      m.pole(edge(z), edge(z + 4), 0.055, 0.055, metal, 5)
  }
  const hz = z0 + 66,
    hx = bend(hz) - 33
  hut(m, hx, hz, idx % 2 ? 0xf1936c : 0x4aabbc)
  solids.push([hx, hz, 2, 2])
  for (let i = 0; i < 15; i++) {
    const z = z0 + r() * 120,
      x = bend(z) - 28 - r() * 19
    if (Math.abs(z - hz) < 7) continue
    const col = pick(r, [0xff7145, 0x359da8, 0xffb034, 0xed5d78])
    m.pole([x, -0.45, z], [x, 2, z], 0.038, 0.032, cream)
    const at = (k) => [
      x + 1.36 * Math.sin((k * tau) / 10),
      1.55,
      z + 1.36 * Math.cos((k * tau) / 10),
    ]
    for (let k = 0; k < 10; k++)
      m.tri(at(k), at(k + 1), [x, 2, z], k % 2 ? col : white)
    m.box(x, -0.09, z + 1, 2, 0.15, 1, col)
  }
  for (let i = 0; i < 4; i++) {
    const x = -93 - r() * 165,
      z = z0 + r() * 120
    m.box(x, 0.01, z, 2, 0.83, 5, cream)
    m.tri([x, 0.52, z - 2], [x, 8, z], [x, 0.52, z + 0.17], white)
    m.tri(
      [x, 1, z + 0.36],
      [x, 7, z + 0.36],
      [x, 1, z + 2.5],
      i % 2 ? cream : 0xe57855,
    )
  }
}
const facades = [
  0xffdbbd, 0xf9eee1, 0xeaa288, 0xdbccba, 0x8ab5b5, 0xf6b297, 0xf4d79d,
]
const shops = [
  'SALT  &  SURF',
  'PALM  CAFE',
  'OCEAN  CLUB',
  'PIZZA',
  'MARINA',
  'MOTEL',
  'GELATO',
  'RIVIERA',
  'THE  TIDE',
  'SUNSET',
]
function building(m, lod, group, r, x, z, w, d, floors, front, hotel) {
  const base = pick(r, facades),
    trim = pick(r, [0xfff2db, 0xf7e2ce, 0xc9d1cc]),
    glass = pick(r, [0x456379, 0x345362, 0x56758a, 0x497788])
  const h = floors * 3.25 + 1.1,
    left = x - w / 2
  const tall = floors > 8
  lod.box(x, h / 2, z, w, h, d, tall ? glass : base)
  for (let y = 5; y < h; y += 3.25)
    lod.box(x, y, z, w + 0.16, 1.5, d + 0.16, tall ? base : glass)
  m.box(x, h / 2, z, w, h, d, tall ? glass : base)
  m.box(x, h, z, w + 0.74, 0.48, d + 0.74, trim)
  m.box(x, h + 0.93, z, w * 0.5, 1.8, d * 0.5, base)
  if (tall) {
    for (let i = 1; i < floors; i++)
      m.box(x, 3.25 * i, z, w + 0.22, 0.42, d + 0.22, trim)
    for (let i = -2; i <= 2; i++)
      m.box(x + i * w * 0.238, h / 2, z, 0.39, h, d + 0.32, trim)
  } else {
    for (let f = 1; f < floors; f++) {
      const y = 2.65 + f * 3.25
      m.box(x, y, z, w + 0.09, 1.85, d - 1.7, glass)
      m.box(x, y, z, w - 1.7, 1.85, d + 0.09, glass)
      if (front) {
        m.box(left - 0.53, y - 1.31, z, 1.6, 0.24, d, trim)
        m.box(left - 1.33, y - 0.86, z, 0.13, 0.63, d - 0.16, 0x74929a)
        m.box(left - 1.33, y - 0.5, z, 0.15, 0.09, d, trim)
      }
    }
    for (let i = -2; i <= 2; i++) {
      m.box(x + i * w * 0.217, h / 2, z, 0.64, h, d + 0.17, base)
      m.box(x, h / 2, z + i * d * 0.217, w + 0.17, h, 0.59, base)
    }
  }
  // Street-level shopfronts on the cross streets.
  for (let side of [-1, 1]) {
    const at = z + side * (d / 2 + 0.1)
    m.box(x, 1.88, at, w - 1.2, 3.38, 0.15, 0x25485a)
    m.box(x, 3.71, at, w - 1, 0.31, 1.38, trim)
    for (let j = -3; j <= 3; j++)
      m.box(x + w * j * 0.146, 1.86, at, 0.28, 3.56, 0.29, base)
  }
  if (!front) return
  m.box(left, 1.9, z, 0.32, 3.65, d - 0.6, 0x254355)
  for (let i = -3; i <= 3; i++)
    m.box(left - 0.2, 1.95, z + i * d * 0.157, 0.35, 3.8, 0.25, trim)
  const accent = pick(r, [0x1b9294, 0xf05c40, 0xfcab39, 0x427b9c])
  for (let i = 0; i < 23; i++)
    m.box(
      left - 1,
      3.49,
      z - d * 0.46 + i * d * 0.042,
      2.24,
      0.32,
      d * 0.042,
      i % 2 ? cream : accent,
    )
  sign(
    group,
    hotel ? 'CASA  DEL  SOL' : pick(r, shops),
    left - 2.15,
    3.92,
    z,
    8,
    1.14,
  )
  if (hotel || r() < 0.22) {
    m.box(left - 1.72, 9.6, z + d * 0.43, 2, 9.2, 0.64, 0x14636b)
    sign(
      group,
      hotel ? 'HOTEL' : 'SURF',
      left - 1.72,
      9.6,
      z + d * 0.43 + 0.34,
      1.96,
      9.11,
      hotel ? '#da493a' : '#116477',
      '#fff6be',
      0,
    )
  }
}
function city(m, group, r, idx, solids) {
  const z0 = cross(idx),
    decor = rand(372819 + idx)
  for (let j = 0; j < last; j++) {
    const lod = new Batch()
    const a = road(j, z0),
      span = width * (j + 1) - a
    for (let k = 0; k < 3; k++) {
      const x = a + span * (0.24 + 0.25 * k),
        z = z0 + 8.45
      palm(m, x, z, 7 + decor() * 5, decor, true)
      garden(m, x, z0 - 8.5, 3, decor)
      solids.push([x, z, 0.34, 0.34])
    }
    lamp(m, a + span * 0.6, z0 - 7.5, -1)
    for (let i = 0; i < 4; i++) {
      const z = z0 + 24 + i * 24
      const x0 = road(j, z) + 14 + (j ? 0 : 1.7),
        x1 = road(j + 1, z) - 11
      const d = 21 + r() * 2.7
      const hotel = idx === 0 && j === 0 && i === 2
      const h = hotel
        ? 6
        : j === 0
          ? 2 + Math.floor(4 * r())
          : 3 + Math.floor(r() ** 2 * 15)
      const w = 21 + r() * 5
      building(m, lod, group, r, x0 + w / 2, z, w, d, h, j === 0, hotel)
      building(
        m,
        lod,
        group,
        r,
        x1 - 11,
        z,
        22,
        d,
        2 + Math.floor(r() ** 2 * 12),
        false,
        false,
      )
      solids.push([x0 + w / 2, z, w / 2, d / 2], [x1 - 11, z, 11, d / 2])
    }
    for (let i = 0; i < 6; i++) {
      const z = z0 + 13 + i * 18,
        x = road(j, z) + (j ? 7.7 : 10.1)
      if (j === 0 || i % 3 === 1) {
        palm(m, x, z, 8 + r() * 7, r, j > 0)
        solids.push([x, z, 0.32, 0.32])
      }
      if (i % 2 === 1) lamp(m, x - 0.61, z + 3, -1)
      if (!j) garden(m, x + 1.16, z + 4, 4.1, decor)
    }
    const near = m.mesh(group),
      far = lod.mesh(group, undefined, false)
    near.userData.near = true
    far.userData.far = true
    far.userData.bounds = near.geometry
  }
  for (let i = 0; i < 15; i++) {
    const x = width * last + 36 + r() * 57,
      z = z0 + r() * block,
      h = 17 + r() * 69
    m.pole(
      [x, -7, z],
      [x + 5, h * 0.68, z],
      31 + r() * 18,
      9,
      pick(r, [0x858263, 0x8b7957, 0x687552]),
      7,
    )
  }
}
function intersection(m, group, z, j) {
  const x = road(j, z),
    w = j ? 6 : 8.5
  for (let s of [-1, 1]) {
    for (let i = -w + 0.8; i < w; i += 1.1)
      m.box(x + i, 0.021, z + s * 7.72, 0.54, 0.01, 2.7, white)
    m.box(x + s * w * 0.5, 0.026, z + s * 9.84, w - 0.21, 0.015, 0.22, white)
    const xx = x + w + 0.63
    m.pole([xx, 0, z + s * 7], [xx, 6.62, z + s * 7], 0.108, 0.089, metal)
    m.box(xx - w * 0.5, 6.45, z + s * 7, w, 0.14, 0.14, metal)
    m.box(xx - w * 0.62, 5.88, z + s * 7, 0.56, 1.51, 0.44, 0x26242b)
    for (let i = 0; i < 3; i++)
      m.box(
        xx - w * 0.62,
        6.34 - i * 0.45,
        z + s * 7,
        0.31,
        0.3,
        0.47,
        i === 2 ? 0x27ffbf : 0x552627,
      )
    if (j === 0)
      sign(
        group,
        street(section(z)).toUpperCase(),
        xx - 1.9,
        5.87,
        z + s * 7 + s * 0.09,
        3.33,
        0.74,
        '#19705f',
        '#ffffff',
        s < 0 ? Math.PI : 0,
      )
  }
}
export function createBlock(idx) {
  const group = new T.Group(),
    solids = [],
    r = rand(993 + idx * 13629),
    z0 = cross(idx)
  const m = new Batch(),
    floor = new Batch(),
    path = new Batch(),
    beach = new Batch(),
    painted = new Batch()
  for (let i = 0; i < 40; i++) {
    const a = z0 + i * 3,
      b = a + 3
    const strip = (batch, l, u, y, col = white, lo = l, up = u, y2 = y) => {
      batch.quad([l, y, a], [lo, y, b], [up, y2, b], [u, y2, a], col)
    }
    const x = bend(a),
      y = bend(b)
    strip(floor, x - 9, 326, 0, white, y - 9, 326)
    strip(beach, x - 61, x - 14, -0.43, white, y - 61, y - 14, 0.064)
    strip(path, x - 15, x - 8.5, 0.127, white, y - 15, y - 8.5)
    strip(path, 318, 350, 0.13)
    m.box(
      (x + y) / 2 - 8.55,
      0.068,
      a + 1.5,
      0.22,
      0.137,
      3.08,
      i % 6 < 2 ? 0xd35745 : cream,
      Math.atan2(y - x, 3),
    )
    const line = (l, u, col) =>
      strip(painted, x + l, x + u, 0.014, col, y + l, y + u)
    line(-8.0, -7.86)
    if (i < 2 || i >= 38) continue
    strip(path, x + 8.5, width - 6, 0.129, white, y + 8.5, width - 6)
    for (let j = 1; j < last; j++)
      strip(path, j * width + 6, (j + 1) * width - 6, 0.13)
    if (i === 2 || i >= 37) continue
    for (let s of [-1, 1]) {
      line(s * 0.156 - 0.066, s * 0.156 + 0.066, 0xffbc31)
      if (i % 3 === 1) line(s * 4 - 0.079, s * 4 + 0.079)
    }
    line(7.85, 8)
  }
  for (let j = 0; j <= last; j++) {
    intersection(m, group, z0, j)
    if (j > 0) {
      for (let s of [-1, 1])
        m.box(width * j + s * 0.16, 0.014, z0 + 60, 0.13, 0.012, 100, 0xffbf44)
      const u = road(j - 1, z0) + (j === 1 ? 9 : 6),
        v = width * j - 6
      for (let s of [-1, 1])
        m.box((u + v) / 2, 0.014, z0 + s * 0.14, v - u, 0.01, 0.11, 0xffbf44)
    }
  }
  paving(floor, group, asphalt)
  paving(beach, group, sand)
  paving(path, group, concrete)
  painted.mesh(group, roadPaint, false)
  coast(m, group, idx, r, solids)
  m.mesh(group)
  city(m, group, r, idx, solids)
  m.mesh(group)
  group.updateMatrixWorld(true)
  group.traverse((node) => {
    node.matrixAutoUpdate = false
    if (node.geometry) {
      node.geometry.computeBoundingSphere()
      node.geometry.computeBoundingBox()
    }
  })
  return { group, solids }
}
export function world(scene) {
  const chunks = new Map()
  const maintain = (x, z) => {
    const current = section(z)
    for (const [i, c] of chunks)
      if (Math.abs(i - current) > 3) {
        scene.remove(c.group)
        c.group.traverse((n) => n.geometry?.dispose())
        chunks.delete(i)
      }
    for (let i = current - 3; i <= current + 3; i++)
      if (!chunks.has(i)) {
        const chunk = createBlock(i)
        scene.add(chunk.group)
        chunks.set(i, chunk)
      }
    const focus = new T.Vector3(x, 1, z)
    for (const chunk of chunks.values()) {
      for (const mesh of chunk.group.children) {
        const distance = (
          mesh.userData.bounds || mesh.geometry
        ).boundingBox.distanceToPoint(focus.clone().sub(mesh.position))
        mesh.visible =
          distance < 355 &&
          (!mesh.userData.near || distance < 145) &&
          (!mesh.userData.far || distance >= 145)
      }
    }
  }
  return { maintain, obstacles: (z) => chunks.get(section(z))?.solids || [] }
}

export { paving, asphalt, sand, concrete, sign, palm, lamp, garden, hut, pier }
