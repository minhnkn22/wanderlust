import * as T from 'three'
import { paint, plane, rand } from './geometry.js'
import { channel } from './channelRoad.js'

// All offsets are relative to a station on the existing road.
function frame(row, angle, m, side = 1) {
  const c = Math.cos(angle),
    sn = Math.sin(angle)
  const point = (u, y, v = 0) => {
    const [x, h, z] = row(side * u, y)
    return [x + sn * v, h, z + c * v]
  }
  function box(u, y, v, w, h, d, tone) {
    m.box(...point(u, y, v), w, h, d, tone, angle)
  }
  return { point, box }
}
export function guideBridge(group, m, row, angle, s, route) {
  const { box, point } = frame(row, angle, m)
  const metal = 0x868989,
    light = 0xacb2af,
    shadow = 0x454a4b
  for (const dir of [-1, 1]) {
    const x = 8.12 * dir
    const [X, , Z] = point(x, 0)
    group.userData.streetObstacles.push({ x: X, z: Z, radius: 0.4 })
    box(x, 0.13, 0, 0.72, 1.24, 0.76, 0xa6a299)
    for (const y of [0.78, 6.42, 7.83]) box(x, y, 0, 0.52, 0.12, 0.67, light)
    m.pole(point(x, 0.76), point(x, 8.1), 0.22, 0.17, metal, 10)
    const rows = channel.labels(s, dir)
    const map = paint(768, 300, (ctx, w, h) => {
      ctx.fillStyle = '#006346'
      ctx.fillRect(0, 0, w, h)
      ctx.strokeStyle = '#f3f6e8'
      ctx.lineWidth = 6
      ctx.beginPath()
      ctx.roundRect(7, 7, w - 14, h - 14, 16)
      ctx.stroke()
      ctx.fillStyle = '#fcfff3'
      ctx.textAlign = 'center'
      ctx.textBaseline = 'middle'
      const path = new Path2D(
        'M32 99 L59 80 Q90 97 116 79 Q143 97 174 80 L201 99 Q185 124 196 162 Q210 204 116 230 Q23 204 36 162 Q47 124 32 99 Z',
      )
      ctx.fill(path)
      ctx.fillStyle = '#10232b'
      ctx.font = 'bold 76px Arial'
      ctx.fillText(route, 116, 154, 147)
      ctx.fillStyle = '#fcfff3'
      ctx.font = 'bold 34px Arial'
      ctx.fillText(dir === 1 ? 'NORTH' : 'SOUTH', 116, 44)
      ctx.font = 'bold 58px Arial'
      for (let j = 0; j < rows.length; j++) {
        const y = rows.length === 1 ? 150 : 96 + 105 * j
        ctx.textAlign = 'left'
        ctx.fillText(rows[j][0], 226, y, 425)
        ctx.textAlign = 'right'
        ctx.fillText(rows[j][1], 733, y)
      }
    })
    const face = new T.MeshLambertMaterial({
      map,
      emissiveMap: map,
      emissive: 0xffffff,
      emissiveIntensity: 0.24,
    })
    face.userData.local = true
    face.addEventListener('dispose', () => map.dispose())
    const u = dir * 3.88
    plane(
      group,
      face,
      ...point(u, 7.14, 0.654 * dir),
      6.7,
      2.62,
      angle + (dir < 0 ? Math.PI : 0),
    )
    box(u, 7.14, 0.585 * dir, 6.76, 2.68, 0.106, metal)
    for (let i = -3; i <= 3; i++)
      box(u + i, 7.14, 0.46 * dir, 0.061, 2.6, 0.18, shadow)
    box(u, 5.71, 0.94 * dir, 6.85, 0.08, 0.69, shadow)
    for (const du of [-2.22, 0, 2.22]) {
      box(u + du, 5.79, 1.17 * dir, 0.69, 0.14, 0.26, metal)
      box(u + du, 5.87, 1.17 * dir, 0.57, 0.03, 0.19, 0xebe6c9)
    }
  }
  for (const v of [-0.33, 0.33]) {
    for (const y of [6.42, 7.83]) box(0, y, v, 16.68, 0.122, 0.125, light)
    for (let k = 0; k < 16; k++) {
      const a = 6.42 + (k % 2) * 1.41
      m.pole(
        point(k - 8, a, v),
        point(k - 7, 14.25 - a, v),
        0.055,
        0.055,
        metal,
        4,
      )
    }
  }
}
// Parked motorhomes. The occupant side opens away from the through lane.
export function campers(group, m, a, b, s, angle, camp) {
  const [, start, , spacing, side] = camp
  const { point, box } = frame(a, angle, m, side)
  const r = rand(Math.imul(131713, s - start + 93))
  const grey = 0x363d42
  m.quad(
    a(7.28 * side, -0.044),
    b(7.28 * side, -0.044),
    b(14.5 * side, -0.044),
    a(14.5 * side, -0.044),
    0x736f65,
  )
  if ((s - start) % spacing || r() < 0.31) return
  const cream = r() > 0.5 ? 0xe4dbca : 0xe6e9e5
  const band = [0x914934, 0x31585f, 0x52657c, 0xaa8046][Math.floor(r() * 4)]
  const glass = 0x182d39
  const x = 10.65 + r() * 0.87
  const d = 7.26 + 1.36 * r()
  const body = (dx, y, z, w, h, l, color) => box(x + dx, y, z, w, h, l, color)
  const [X, , Z] = point(x, 0)
  group.userData.streetObstacles.push({ x: X, z: Z, angle, w: 1.23, d: d / 2 })
  body(0, -0.023, 0, 2.85, 0.015, d + 0.35, 0x383739)
  // A deep windshield, a front grille, marker lights and fender mirrors.
  body(0, 1.12, d / 2, 0.97, 0.37, 0.12, grey)
  for (let j = 0; j < 4; j++)
    body(0, 1.01 + 0.069 * j, d / 2 + 0.069, 0.9, 0.025, 0.025, 0xada99e)
  body(0, 2.13, d / 2 + 0.046, 0.046, 1.18, 0.04, grey)
  for (const sign of [-1, 1]) {
    body(sign * 1.25, 1.65, d / 2 - 0.22, 0.41, 0.043, 0.07, grey)
    body(sign * 1.45, 1.86, d / 2 - 0.22, 0.15, 0.43, 0.14, grey)
    body(sign * 0.76, 2.9, d / 2, 0.24, 0.065, 0.11, 0xf58d3b)
  }
  body(0, 0.62, 0, 2.46, 0.54, d, grey)
  body(0, 1.86, 0, 2.42, 2.27, d - 0.08, cream)
  body(0, 3.02, 0, 2.48, 0.134, d, 0xc6c4ba)
  body(0.07, 3.21, 0.52, 0.88, 0.29, 1.42, 0xb6b9b5)
  body(-0.35, 3.14, -2, 0.71, 0.13, 0.83, 0x52646d)
  for (const t of [-1, 1]) {
    for (const z of [-d * 0.31, d * 0.31]) {
      m.pole(
        point(x + t * 0.93, 0.354, z),
        point(x + t * 1.25, 0.354, z),
        0.408,
        0.408,
        0x25252a,
        12,
      )
      m.pole(
        point(x + t * 1.251, 0.354, z),
        point(x + t * 1.28, 0.354, z),
        0.211,
        0.206,
        0xb6b4aa,
        8,
      )
    }
    body(t * 1.22, 2.89, 0, 0.068, 0.097, d, band)
    body(t * 1.23, 0.59, 0, 0.031, 0.39, 2.34, 0x7c8080)
    body(t * 1.252, 0.7, 0, 0.015, 0.049, 0.24, grey)
    body(t * 1.218, 1.14, 0, 0.028, 0.26, d - 0.1, band)
    body(t * 1.22, 1.39, 0, 0.024, 0.048, d - 0.1, grey)
    for (const z of [-2.64, -0.29, 2.34]) {
      body(t * 1.225, 2.2, z, 0.063, 0.92, 1.69, grey)
      body(t * 1.258, 2.2, z, 0.026, 0.817, 1.58, glass)
      body(t * 1.274, 2.26, z, 0.028, 0.04, 1.59, 0x93a2a3)
    }
    body(0, 2.14, (t * d) / 2, 2.24, 1.15, 0.074, t > 0 ? glass : cream)
    for (const dir of [-1, 1])
      body(
        dir * 0.91,
        0.83,
        (t * d) / 2,
        0.27,
        0.2,
        0.07,
        t > 0 ? 0xffebbc : 0xb72b19,
      )
    body(0, 0.55, t * (d / 2 + 0.04), 2.51, 0.15, 0.14, 0xacb2b0)
  }
  for (let i = 0; i < 8; i++)
    body(-0.68, 0.69 + 0.29 * i, -d / 2 - 0.12, 0.49, 0.035, 0.042, 0x555854)
  for (const dx of [-0.92, -0.44])
    body(dx, 1.74, -d / 2 - 0.12, 0.038, 2.47, 0.048, grey)
  if (r() > 0.26) {
    const [cx, , cz] = point(x + 2.36, 0)
    group.userData.streetObstacles.push({
      x: cx,
      z: cz,
      angle,
      w: 0.54,
      d: 0.92,
    })
    for (let k = 0; k < 14; k++)
      body(2.12, 2.64, -2.28 + k * 0.35, 1.9, 0.05, 0.351, k % 2 ? cream : band)
    for (const v of [-2.27, 2.28]) body(3, 1.24, v, 0.051, 2.8, 0.054, grey)
    body(2.36, 0.58, 0, 1.08, 0.075, 1.84, 0xb49666)
    body(2.36, 0.24, 0, 0.09, 0.71, 0.09, grey)
  }
}

// Evergreen screens, tall ornamental palms and dry oak groups. Reuse
// the roadside atlas so there is no separate mesh for each clump.
export function gardenEdge(s, zone, row, grove, palms, allow, obstacles) {
  const seed = rand(Math.imul(s - zone[1], 837353) + 4783922)
  for (const side of [-1, 1]) {
    if (!allow(side)) continue
    const clump =
      0.46 + 0.28 * Math.sin(s * 0.024 + side) + 0.16 * Math.cos(s * 0.106)
    if (seed() < zone[3] * clump) {
      const x = side * (12.55 + seed() * 6.63)
      const ht = 5.3 + seed() * 6.15
      const kind = seed() < 0.39 ? 1 : 2
      for (let i = 0; i < 2; i++) {
        const [X, H, Z] = row(x + side * (seed() - 0.5) * 3, -0.58)
        grove.at(
          X + (seed() - 0.5) * 3.2,
          H,
          Z + (seed() - 0.5) * 3.2,
          ht * (1 - i * 0.169),
          0.72 + seed() * 0.39,
          kind,
        )
      }
    }
    if (s % 42 === 0 && seed() < zone[4]) {
      const [x, h, z] = row(side * (10.25 + seed() * 2), -0.16)
      palms.palm(x, z, 10.6 + seed() * 6.15, h)
      obstacles.push({ x, z, radius: 0.19 })
    }
  }
}

// Jointed stone panels with a tile cap and recessed garden side. Each
// six-metre piece shares the verge frame and can stop at an access break.
export function stoneScreen(m, a, b, side, s, obstacles, shrubs) {
  const start = a(10.9 * side, 0),
    end = b(10.9 * side, 0)
  const dx = start[0] - end[0],
    dz = start[2] - end[2]
  const angle = Math.atan2(dx, dz),
    length = Math.hypot(dx, dz)
  const seed = rand(Math.imul(s, 829) + side)
  const pt = (t, w, h) =>
    start.map(
      (value, i) =>
        value +
        (end[i] - value) * t +
        [Math.cos(angle) * w * side, h, -Math.sin(angle) * w * side][i],
    )
  const box = (w, h, x, y, z, col) =>
    m.box(...pt(0.5, w, h), x, y, z, col, angle)
  obstacles.push({
    x: (start[0] + end[0]) / 2,
    z: (start[2] + end[2]) / 2,
    w: 0.27,
    d: length / 2,
    angle,
  })
  box(0, 0.86, 0.39, 2.64, length + 0.035, 0xa8876a)
  const stone = [0xc6a184, 0xb99a7d, 0xc4a78a, 0xd0ab87, 0xb79673]
  for (let j = 0; j < 6; j++) {
    const y = j * 0.35
    let t = 0
    while (t < 1) {
      const u = Math.min(1, t + 0.123 + seed() * 0.13)
      if (u > t + 0.009)
        m.quad(
          pt(t, -0.202, y),
          pt(u - 0.005, -0.202, y),
          pt(u - 0.005, -0.202, y + 0.332),
          pt(t, -0.202, y + 0.332),
          stone[Math.floor(seed() * stone.length)],
        )
      t = u
    }
  }
  box(0, 2.155, 0.46, 0.126, length + 0.01, 0x896555)
  box(0, 2.265, 0.5, 0.12, length + 0.022, 0xe3c59e)
  m.box(...pt(0.01, 0, 1), 0.53, 2.68, 0.44, 0xd2ad88, angle)
  m.box(...pt(0.01, 0, 2.39), 0.61, 0.14, 0.57, 0xa4593c, angle)
  for (let j = 0; j < 6; j++)
    shrubs.at(...pt(seed(), -0.67, -0.23), 0.94 + seed() * 1.37, 0.93, 4)
}
