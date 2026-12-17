import { waterfrontScenery } from './waterfrontKit.js'
import { harbor } from './harbor.js'
import * as T from 'three'
import { Batch, tau, paint, plane, rand } from './geometry.js'
import { sign } from './world.js'
import { pierBench } from './pierKit.js'
import { surface, placeProps } from './coastProps.js'
import { promenadeRig } from './wharfPeople.js'
import { phaseRate } from './gait.js'
import { openNow } from './localLife.js'
import { wheelPose } from './pierVisit.js'

const white = 0xfff4dc,
  steel = 0xb7cbd0,
  navy = 0x17374b,
  red = 0xd82b32,
  gold = 0xffaa14
const lamp = new T.MeshBasicMaterial({ vertexColors: true, side: T.DoubleSide })
function illustrated(group, x, y, z, width, height, angle, draw) {
  const map = paint(1024, 512, draw)
  plane(
    group,
    new T.MeshBasicMaterial({ map, alphaTest: 0.44, side: T.DoubleSide }),
    x,
    y,
    z,
    width,
    height,
    angle,
  )
}
function trailShield(group, m, [x, z], title) {
  m.box(x, 1.83, z, 0.147, 3.66, 0.147, navy)
  illustrated(group, x + 0.09, 2.86, z, 3.6, 2.04, Math.PI / 2, (c) => {
    c.translate(512, 0)
    c.fillStyle = '#fffbef'
    c.strokeStyle = '#15273a'
    c.lineWidth = 10
    c.beginPath()
    c.moveTo(-163, 94)
    c.lineTo(163, 94)
    c.lineTo(149, 234)
    c.quadraticCurveTo(160, 318, 0, 387)
    c.quadraticCurveTo(-160, 318, -149, 234)
    c.closePath()
    c.fill()
    c.stroke()
    c.textAlign = 'center'
    c.font = '1000 204px Arial'
    c.fillStyle = '#142433'
    c.fillText('66', 0, 291)
    for (const [a, b] of [
      [10, title],
      [376, 'End of the Trail'],
    ]) {
      c.fillStyle = '#fffbef'
      c.fillRect(-285, a, 570, 104)
      c.strokeRect(-285, a, 570, 104)
      c.fillStyle = '#122031'
      c.font = 'bold 68px Arial'
      c.fillText(b, 0, a + 77, 531)
    }
  })
}
function frontage(group, m, lit, s) {
  const { x, z, width: w, depth: d, trim: t, vendor: v, name } = s
  const burger = v?.style === 'diner',
    h = burger ? 5.58 : 4.85
  const b = (u, y, q, a, f, g, col) => m.box(x + u, y, z + q, a, f, g, col)
  b(0, h / 2, d / 2 + 1.4, w, h, d - 2.8, t)
  b(0, h - 0.03, d / 2, w + 0.3, 0.2, d + 0.4, navy)
  b(0, 4.24, 0.97, w, h - 3.03, 2.4, t)
  b(0, 0.5, 0.34, w, 0.96, 0.61, 0xe8e0c9)
  b(0, 0.17, -0.018, w, 0.26, 0.07, t)
  for (let j = 0; j < 8; j++)
    b(0, 0.31 + j * 0.081, -0.009, w, 0.014, 0.018, 0xbab3a4)
  for (const side of [-1, 1]) {
    b(side * (w / 2 - 0.13), 1.85, 1.43, 0.28, 3.7, 3.16, t)
    b(side * (w / 2 - 0.3), 1.6, -0.08, 0.12, 3.2, 0.1, white)
  }
  // A recessed kitchen with a separate service opening, cold case and menu.
  const u = v ? 4 : 0
  b(0, 1.76, 2.75, w - 0.5, 2.55, 0.16, 0x413435)
  b(0, 1.05, 1.95, w - 0.56, 0.98, 0.55, steel)
  for (let k = 0; k < 3; k++)
    b(0, 1.7 + k * 0.36, 2.51, w - 0.6, 0.04, 0.32, 0xa18663)
  for (let j = 0; j < w * 3; j++)
    b(
      -w / 2 + 0.59 + j * 0.302,
      1.81,
      2.49,
      0.16,
      0.22,
      0.18,
      [red, white, gold, 0x67a298][j % 4],
    )
  b(0, 1.025, -0.06, w - 0.36, 0.095, 0.53, 0x989595)
  b(0, 0.94, -0.02, w - 0.37, 0.06, 0.27, 0x49332f)
  const n = Math.round(w / 1.36)
  for (let j = 0; j < n; j++) {
    const k = ((j + 0.5) * (w - 0.5)) / n - (w - 0.5) / 2
    const open = v && Math.abs(k - u) < 1.58
    if (!open) {
      b(
        k,
        1.96,
        0.075,
        (w - 0.5) / n - 0.055,
        1.78,
        0.043,
        j % 3 === 2 ? 0x274455 : 0x365265,
      )
      b(k, 1.61, 0.021, (w - 0.5) / n - 0.067, 0.043, 0.044, 0x567180)
      b(k, 2.28, 0.02, (w - 0.5) / n - 0.064, 0.057, 0.047, 0x789090)
      if (j % 3 === 0) b(k, 1.77, 0.006, 0.42, 0.56, 0.036, 0xc4b99d)
    }
    b(k - (w - 0.5) / (2 * n), 1.96, 0.016, 0.065, 1.86, 0.138, white)
    b(k, 2.49, 0.006, (w - 0.5) / n, 0.065, 0.125, white)
    lit.box(
      x + k,
      2.697,
      z + 0.008,
      (w - 0.5) / n - 0.082,
      0.22,
      0.024,
      j % 2 ? 0xc88f5b : 0xffda92,
    )
  }
  if (v) {
    b(-2.5, 1.46, -0.08, 3.23, 2.98, 0.17, t)
    for (const side of [-1, 1]) {
      b(-2.5 + side * 0.66, 1.4, -0.19, 1.22, 2.54, 0.091, white)
      b(-2.5 + side * 0.66, 1.62, -0.26, 1.072, 1.87, 0.07, navy)
      b(-2.5 + side * 0.143, 1.22, -0.34, 0.065, 0.46, 0.087, steel)
    }
    b(u, 1.08, -0.18, 4.55, 0.095, 0.48, white)
    b(u + 0.97, 1.243, -0.15, 0.42, 0.25, 0.28, navy)
    for (let k = 0; k < 7; k++)
      m.pole(
        [x + u - 1.06, 1.13 + k * 0.034, z - 0.12],
        [x + u - 1.06, 1.24 + k * 0.034, z - 0.12],
        0.049,
        0.072,
        white,
      )
    sign(
      group,
      'ORDER  HERE',
      x + u,
      2.33,
      z - 0.14,
      1.54,
      0.29,
      '#91262a',
      '#ffedc5',
      Math.PI,
    )
    illustrated(group, x + 1.1, 1.83, z - 0.088, 1.57, 1.34, Math.PI, (c) => {
      c.fillStyle = '#173237'
      c.fillRect(0, 0, 1024, 512)
      c.font = 'bold 52px Arial'
      c.fillStyle = '#ffdc76'
      c.fillText('TODAY  /  AT THE WINDOW', 40, 68)
      c.font = '38px Arial'
      c.fillStyle = '#fff9e9'
      v.menu.forEach((row, i) => {
        c.fillText(row.name, 40, 143 + 62 * i, 706)
        c.fillText('$' + (row.price / 100).toFixed(2), 794, 143 + 62 * i)
      })
    })
  }
  // Return the trim and awning colour along the sides of each stall.
  for (const j of [-1, 1])
    for (let i = 1; i < d - 1; i += 2.25) {
      b((j * w) / 2, 1.7, i, 0.06, 3.26, 0.096, navy)
      if (i > 3) {
        b((j * w) / 2, 1.67, i + 0.9, 0.076, 1.57, 1.58, 0x284354)
        b((j * w) / 2, 2.5, i + 0.9, 0.12, 0.086, 1.84, white)
        b((j * w) / 2, 1.68, i + 0.91, 0.105, 1.59, 0.06, steel)
      }
    }
  const nStripe = Math.ceil(w / 0.48)
  for (let j = 0; j < nStripe; j++) {
    const a = x - w / 2 + (j * w) / nStripe,
      e = a + w / nStripe,
      shade = j % 2 ? t : white
    m.quad(
      [a, 3.76, z - 0.27],
      [a, 2.97, z - 2.24],
      [e, 2.97, z - 2.24],
      [e, 3.76, z - 0.27],
      shade,
    )
    b((a + e) / 2 - x, 2.84, -2.235, e - a, 0.275, 0.047, shade)
    if (j % 2)
      lit.box((a + e) / 2, 2.71, z - 2.268, 0.082, 0.074, 0.06, 0xffdf93)
  }
  for (let j = -w / 2 + 0.17; j < w / 2; j += 3.5)
    m.pole(
      [x + j, 2.99, z - 2.2],
      [x + j, 2.43, z - 0.1],
      0.031,
      0.031,
      navy,
      5,
    )
  if (burger) {
    b(0, 5.18, -0.31, 9.22, 0.94, 0.15, 0x761922)
    illustrated(group, x, 5.6, z - 0.47, 10, 3.6, Math.PI, (c) => {
      c.translate(511, 259)
      c.rotate(-0.045)
      c.textAlign = 'center'
      c.font = 'italic 1000 225px Arial'
      c.lineJoin = 'round'
      for (const [color, l] of [
        ['#311925', 46],
        ['#fae7be', 29],
        ['#ae1624', 20],
      ]) {
        c.strokeStyle = color
        c.lineWidth = l
        c.strokeText(name, 0, 17, 910)
      }
      c.fillStyle = '#fff3ca'
      c.fillText(name, 0, 17, 910)
      c.font = 'bold 38px Arial'
      c.fillText('BURGERS    ★    FROZEN CUSTARD', 0, 102)
    })
  } else
    sign(
      group,
      name,
      x,
      4.24,
      z - 0.31,
      Math.min(w * 0.78, 10),
      0.91,
      '#' + t.toString(16).padStart(6, '0'),
      '#fff5d9',
      Math.PI,
    )
}
function wheel(group, m, site) {
  const { w } = site,
    { x, z, radius: R, hub: H, yaw, cars } = w
  const base = new T.Group()
  group.add(base)
  base.position.set(x, H + 0.88, z)
  base.rotation.y = yaw
  const frame = new Batch(),
    rim = new Batch(),
    lights = new Batch()
  for (const j of [-1, 1])
    for (const k of [-1, 1]) {
      frame.pole(
        [k * 6.8, -H - 0.88, j * 3.6],
        [0, 0, j * 2.3],
        0.46,
        0.29,
        white,
      )
      frame.pole(
        [k * 5, -H * 0.72, j * 3.21],
        [0, -H * 0.46, j * 2.87],
        0.14,
        0.12,
        white,
      )
    }
  frame.pole([0, 0, -2.94], [0, 0, 2.94], 0.88, 0.88, steel, 18)
  frame.mesh(base)
  const point = (i, d, v) => [
    Math.sin((i * tau) / cars) * d,
    -Math.cos((i * tau) / cars) * d,
    v,
  ]
  for (const j of [-1, 1]) {
    for (let i = 0; i < cars; i++) {
      const a = point(i, R, j * 1.46)
      for (const f of [-0.6, 0.6])
        rim.pole(point(i + f, 1.03, j * 1.47), a, 0.072, 0.088, white, 5)
      rim.pole(a, point(i + 1, R - 0.92, j * 1.46), 0.057, 0.057, steel, 4)
      rim.pole(a, point(i + 1, R, -j * 1.46), 0.062, 0.062, white, 4)
      for (let k = 0; k < 3; k++) {
        for (const d of [R, R - 0.92, 1.06])
          rim.pole(
            point(i + k / 3, d, j * 1.46),
            point(i + (k + 1) / 3, d, j * 1.46),
            0.105,
            0.105,
            white,
            5,
          )
        lights.pole(
          point(i + k / 3, R, j * 1.582),
          point(i + (k + 1) / 3, R, j * 1.582),
          0.071,
          0.07,
          i % 2 ? 0xff6965 : 0xffde45,
          4,
        )
      }
      for (let k = 0; k < 7; k++) {
        const v = 1.26 + k * 1.63
        lights.pole(
          point(i, v, j * 1.58),
          point(i, v + 1.41, j * 1.58),
          0.076,
          0.074,
          [0xff3565, 0xffbd18, 0x36e2ff, 0x9143ff][(i + k) % 4],
          4,
        )
      }
    }
  }
  const spinning = new T.Group()
  base.add(spinning)
  rim.mesh(spinning)
  const glow = lights.mesh(spinning, lamp.clone(), false)
  // Every bucket shares one mesh, with instance colours on the body and a
  // second instance pass for the seat, grab rails and canvas canopy.
  const tubs = new Batch(),
    tops = new Batch()
  tubs.pole([0, -1.7, 0], [0, -0.98, 0], 0.89, 1.16, 0xffffff, 12)
  tops.pole([0, -1, 0], [0, -0.93, 0], 1.17, 1.17, white, 12)
  tops.pole([0, 0.29, 0], [0, 0.43, 0], 1.27, 0.91, navy, 12)
  tops.pole([0, 0.245, 0], [0, 0.29, 0], 1.28, 1.28, white, 12)
  for (const i of [-1, 1]) {
    tops.box(0, -1.26, i * 0.67, 1.26, 0.14, 0.42, red)
    for (const j of [-1, 1])
      tops.box(i * 0.72, -0.36, j * 0.72, 0.043, 1.28, 0.043, white)
  }
  tops.pole([0, 0.44, 0], [0, 1.02, 0], 0.056, 0.052, steel, 6)
  tops.pole([0, 0.88, -1.46], [0, 0.88, 1.46], 0.076, 0.076, steel, 6)
  const [car, cap] = [tubs, tops].map((b) => {
    const t = b.mesh(new T.Group()),
      mesh = new T.InstancedMesh(t.geometry, t.material, cars)
    mesh.frustumCulled = false
    mesh.castShadow = true
    base.add(mesh)
    return mesh
  })
  for (let i = 0; i < cars; i++)
    car.setColorAt(i, new T.Color([red, gold, red, gold][i % 4]))
  const mat = new T.Matrix4(),
    [gx, gz] = w.gate
  for (const side of [-1, 1])
    m.box(gx + side * 2, 1.66, gz + 0.64, 0.16, 3.26, 0.16, navy)
  sign(
    group,
    'PACIFIC WHEEL',
    gx,
    3.13,
    gz + 0.64,
    4.21,
    0.81,
    '#163655',
    '#ffe59a',
    Math.PI,
  )
  let offset = 0
  return (time, hour, ride) => {
    const riding = ride?.id === w.id
    if (riding) offset = time - ride.age
    const t = time - offset
    spinning.rotation.z = wheelPose(w, t).a
    glow.visible = hour >= 16.8 || hour < 7
    glow.material.color.setHSL((t * 0.135) % 1, 0.62, 0.74)
    for (let i = 0; i < cars; i++) {
      mat.makeTranslation(...point(i + (t * cars) / w.period, R, 0))
      mat.elements[13] -= 0.88
      car.setMatrixAt(i, mat)
      cap.setMatrixAt(i, mat)
    }
    car.instanceMatrix.needsUpdate = cap.instanceMatrix.needsUpdate = true
  }
}
function rails(group, m, site, track) {
  const line = new T.CatmullRomCurve3(
    track.map((q) => new T.Vector3(...q)),
    true,
  )
  const n = 176
  let last
  for (let i = 0; i <= n; i++) {
    const p = line.getPointAt(i / n),
      t = line.getTangentAt(i / n),
      right = new T.Vector3(-t.z, 0, t.x).normalize()
    const a = p.clone().addScaledVector(right, 0.64).toArray(),
      b = p.clone().addScaledVector(right, -0.64).toArray()
    if (i % 2 === 0) m.pole(a, b, 0.113, 0.113, gold, 4)
    if (last) {
      m.pole(last.a, a, 0.135, 0.135, 0xffb115, 6)
      m.pole(last.b, b, 0.135, 0.135, 0xffb115, 6)
      m.pole(last.low, [p.x, p.y - 0.56, p.z], 0.224, 0.224, gold, 6)
      m.pole(i % 2 ? a : b, last.low, 0.072, 0.072, gold, 4)
    }
    last = { a, b, low: [p.x, p.y - 0.56, p.z] }
    if (
      i < n &&
      i % 6 === 3 &&
      Math.hypot(p.x - site.w.x, p.z - site.w.z) > 16
    ) {
      m.pole([p.x, 0, p.z], last.low, 0.225, 0.159, 0x269173)
      m.box(p.x, 0.28, p.z, 0.86, 0.56, 0.86, 0x938678)
      site.block(p.x, p.z, 0.86, 0.86)
      for (const q of [a, b]) m.pole([p.x, p.y - 2, p.z], q, 0.1, 0.1, 0x148498)
    }
  }
  const cars = []
  for (let i = 0; i < 5; i++) {
    const b = new Batch()
    b.box(0, 0.41, 0, 1.38, 0.61, 1.86, red)
    b.box(0, 0.32, 0, 1.44, 0.127, 1.89, gold)
    for (const j of [-0.34, 0.34]) b.box(j, 0.82, -0.53, 0.56, 0.68, 0.19, navy)
    cars.push(b.mesh(group))
  }
  const length = line.getLength()
  return (t) =>
    cars.forEach((car, i) => {
      const u = ((t * 12 + length - i * 2.04) % length) / length
      car.position.copy(line.getPointAt(u))
      car.lookAt(line.getPointAt((u + 0.003) % 1))
    })
}
function promenade(group, site, spec) {
  const [left, right, lane] = spec.promenade
  const people = site.allStands
    .filter((s) => s.vendor)
    .map((s) => ({
      id: s.vendor.uid,
      vendor: s.vendor,
      seed: 3 + Math.abs(s.x),
      x: s.vendor.desk.x,
      z: s.z + s.vendor.side * (site.stands.includes(s) ? 0.64 : -0.92),
    }))
  for (let i = 0; i < 14; i++)
    people.push({ id: site.id + i, seed: 23 + i * 31, z: lane + (i % 4) * 1.7 })
  spec.extra?.strolls.forEach(([start, end, z], i) =>
    people.push({
      id: site.id + 'walk' + i,
      seed: 91 + 17 * i,
      z,
      path: [start, end],
    }),
  )
  return (p, t, dt, hour, low) => {
    for (const a of people) {
      const v = a.vendor
      const [first, last] = a.path ?? [left, right]
      const phase =
        t * (a.path ? 2.45 / (last - first) : 0.009) + a.seed * 1.713
      const x = v
        ? a.x
        : (first + last) / 2 + (Math.sin(phase) * (last - first)) / 2
      if (!v && !a.path && spec.alley) {
        const path = spec.alley,
          i = path.findIndex(([u]) => x >= u)
        const [x0, z0] = path[Math.max(0, i - 1)],
          [x1, z1] = path[i < 1 ? 1 : i]
        a.z =
          (i < 0 ? path.at(-1)[1] : z0 + ((z1 - z0) * (x - x0)) / (x1 - x0)) +
          ((a.seed % 4) - 1.5) * 1.6
      }
      const dist = Math.hypot(x - p.x, a.z - p.z)
      if (dist > (v ? 32 : low ? 19 : 48) || (v && !openNow(v, hour))) {
        if (a.actor) a.actor.root.visible = false
        continue
      }
      const { root, pose } = a.actor ?? promenadeRig(group, a)
      root.position.set(x, 0.034, a.z)
      root.visible = true
      root.rotation.y = v
        ? (v.side > 0 ? Math.PI : 0) + 0.14 * Math.sin(t)
        : (Math.sign(Math.cos(phase)) * Math.PI) / 2
      a.detail(dist, low)
      pose(
        t + a.seed,
        x * phaseRate(0) * Math.sign(Math.cos(phase)),
        v ? 0 : Math.abs(Math.cos(phase)),
        0,
        null,
        null,
        false,
        0,
        0,
        0,
        dt,
      )
    }
  }
}
export function pierScenery(parent, site, spec, map, polygon) {
  const group = new T.Group(),
    m = new Batch(),
    lit = new Batch(),
    boards = new Batch(),
    rng = rand(456)
  parent.add(group)
  for (const poly of map.pier) {
    polygon(boards, poly, 0.031, 0xf3e2c7)
    if (!spec.railGaps) continue
    for (let i = 2; i < poly.length; i += 2) {
      const x = poly[i - 2],
        z = poly[i - 1],
        a = poly[i],
        b = poly[i + 1]
      if (
        spec.railGaps.some(
          ([l, r, t, h]) =>
            (a + x) / 2 >= l &&
            (a + x) / 2 <= r &&
            (z + b) / 2 >= t &&
            (z + b) / 2 <= h,
        )
      )
        continue
      const n = Math.ceil(Math.hypot(a - x, b - z) / 3.21)
      for (let j = 0; j < n; j++) {
        const X = x + ((a - x) * j) / n,
          Z = z + ((b - z) * j) / n
        m.box(X, 0.48, Z, 0.132, 1.34, 0.14, white)
        if (j % 6 === 3) {
          m.pole([X, 0, Z], [X, 3.39, Z], 0.093, 0.071, 0x177795)
          m.pole([X, 3.33, Z], [X, 3.62, Z], 0.14, 0.285, navy)
          lit.pole([X, 3.62, Z], [X, 4, Z], 0.26, 0.18, 0xffdfab)
          m.pole([X, 4, Z], [X, 4.25, Z], 0.34, 0.049, navy)
        }
      }
      for (const y of [0.23, 0.51, 0.79, 1.11])
        m.pole([x, y, z], [a, y, b], 0.064, 0.064, y > 1 ? white : 0x337893, 4)
    }
  }
  // ShapeUtils winds triangles for XY. Reverse on XZ for the top surface.
  for (let i = 0; i < boards.p.length; i += 9)
    for (let k = 0; k < 3; k++) {
      const a = i + k
      ;[boards.p[a], boards.p[a + 3]] = [boards.p[a + 3], boards.p[a]]
    }
  const uv = []
  for (let i = 0; i < boards.p.length; i += 3)
    uv.push(boards.p[i] / 1.22, boards.p[i + 2] / 1.82)
  boards
    .mesh(group, surface('pier-deck'), false)
    .geometry.setAttribute('uv', new T.Float32BufferAttribute(uv, 2))
  pierBench(
    placeProps(
      group,
      'pier-seat',
      site.seats.map((q) => [q.x, 0.03, q.z, q.angle + Math.PI]),
    ),
  )
  let animate
  if (spec.carousel)
    animate = harbor(group, m, lit, lamp, site, spec, map.platforms)
  else {
    for (const s of site.stands) frontage(group, m, lit, s)
    trailShield(group, m, spec.trail, spec.deckTitle)
    gate(group, m, lit, site, spec)
    // A scalloped string of bulbs on the open side of the pedestrian spine.
    const [first, z, count] = spec.canopy
    for (let j = 0; j <= count; j++) {
      const x = first - j * 17.6
      m.pole([x, 0, z], [x, 5.05, z], 0.082, 0.058, navy)
      if (j === count) break
      const pin = (i) => [
        x - i * 1.1,
        5 - 0.94 * Math.sin((Math.PI * i) / 16),
        z,
      ]
      for (let i = 0; i < 16; i++) {
        m.pole(pin(i), pin(i + 1), 0.015, 0.015, navy, 4)
        const [u, h] = pin(i)
        lit.pole([u, h - 0.16, z], [u, h - 0.07, z], 0.058, 0.063, 0xffe6ab, 5)
        if (i % 2 === 1)
          m.tri(
            [u - 0.31, h, z],
            [u + 0.31, h, z],
            [u + 0.08, h - 0.77, z + 0.15],
            [red, gold, 0x1599bc][Math.floor(rng() * 3)],
          )
      }
    }
    const spin = wheel(group, m, site),
      train = rails(group, m, site, spec.track)
    animate = (p, t, hour, ride) => {
      spin(t, hour, ride)
      train(t)
    }
  }
  const outside = site.extra ? new T.Group() : group
  if (site.extra) {
    parent.add(outside)
    pierBench(
      placeProps(
        outside,
        'pier-seat',
        site.outsideSeats.map((q) => [q.x, 0.025, q.z, q.angle + Math.PI]),
      ),
    )
  }
  const visit =
    site.extra && waterfrontScenery(parent, site, map.data, map.inside)
  const people = promenade(outside, site, spec)
  m.mesh(group)
  lit.mesh(group, lamp, false)
  site.animate = (p, time, dt, hour, ride, low, cue) => {
    visit?.(p, time, ride, cue)
    group.visible = site.deckNear(p.x, p.z, low ? 340 : 490)
    if (group.visible) animate(p, time, hour, ride, low, cue)
    if (visit) outside.visible = site.near(p.x, p.z, 105)
    if (!outside.visible) return
    people(p, time, dt, hour, low)
  }
}

// The loop-and-bulb marquee and shade tents share the deck's two static passes.
function gate(group, m, lit, site, spec) {
  const [x, z] = spec.entry
  // Strings sag between lamp standards along the midway.
  for (let j = 0; j < 6; j++) {
    const v = z + 4 + j * 7
    for (const k of [-1, 1]) {
      const u = x + 5 * k
      m.pole([u, 0, v], [u, 5, v], 0.081, 0.053, navy, 6)
      m.box(u, 0.34, v, 0.55, 0.67, 0.55, 0x24658b)
      site.block(u, v, 0.55, 0.55)
      for (let t = 0; t < 9; t++) {
        const a = (t * tau) / 9
        m.tri(
          [u, 0.66, v],
          [u + Math.cos(a + 0.29) * 0.42, 1, v + Math.sin(a + 0.29) * 0.42],
          [
            u + Math.cos(a) * 0.57,
            1.06 + 0.33 * Math.sin(a * 5),
            v + Math.sin(a) * 0.57,
          ],
          0x498258,
        )
      }
    }
    const pt = (k) => [
      x - 5 + k / 2,
      4.94 - 1.03 * Math.sin((Math.PI * k) / 20),
      v,
    ]
    for (let k = 0; k < 20; k++) {
      m.pole(pt(k), pt(k + 1), 0.023, 0.023, navy, 4)
      const [u, h] = pt(k)
      lit.box(
        u,
        h - 0.086,
        v,
        0.116,
        0.167,
        0.116,
        [red, gold, white, 0x1ed4cc][(j + k) % 4],
      )
      if (k % 2)
        m.tri(
          [u - 0.25, h, v],
          [u + 0.25, h, v],
          [u + 0.08, h - 0.59, v + 0.16],
          [red, gold, 0x29aaca][(k + j) % 3],
        )
    }
  }
  for (const j of [-1, 1]) {
    site.block(x + j * 4.47, z, 0.75, 0.81)
    m.box(x + j * 4.47, 2.12, z, 0.6, 4.24, 0.72, 0x1c5e68)
    m.box(x + j * 4.47, 0.42, z, 0.91, 0.84, 0.94, 0x194154)
    const pt = (i) => [
      x + j * (5.4 + 2.4 * Math.cos((tau * i) / 32)),
      5 + 2.41 * Math.sin((tau * i) / 32),
      z + 0.22,
    ]
    for (let i = 0; i < 32; i++) {
      const p = pt(i)
      m.pole(p, pt(i + 1), 0.094, 0.094, steel, 5)
      lit.box(p[0], p[1], z, 0.135, 0.126, 0.11, i % 2 ? gold : white)
    }
  }
  for (let i = 0; i < 6; i++)
    m.pole(
      [x, 4.89 + i * 0.296, z],
      [x, 5.02 + i * 0.296, z],
      1.29,
      1.31,
      0x324556,
      16,
    )
  m.box(x, 4.35, z, 10.3, 1.35, 0.46, navy)
  illustrated(group, x, 4.62, z - 0.27, 10.42, 3.9, Math.PI, (c) => {
    c.font = '1000 129px Arial'
    c.textAlign = 'center'
    c.lineJoin = 'round'
    for (const [l, ink] of [
      [26, '#172f42'],
      [19, '#ffefe0'],
      [11, '#b12620'],
    ]) {
      c.lineWidth = l
      c.strokeStyle = ink
      c.strokeText(spec.marquee, 512, 321, 960)
    }
    c.fillStyle = '#ffae23'
    c.fillText(spec.marquee, 512, 321, 960)
  })
  for (const [a, b, col] of spec.pavilions) {
    site.block(a, b, 5.6, 4.65)
    m.box(a, 0.54, b, 5.6, 1.02, 4.64, col)
    m.box(a, 1.1, b, 5.81, 0.13, 4.84, white)
    m.box(a, 1.87, b, 5.21, 1.54, 2.53, navy)
    for (let i = 0; i < 9; i++) {
      for (let j = 0; j < 3; j++)
        m.box(
          a + i * 0.55 - 2.21,
          1.38 + j * 0.45,
          b - 1.33,
          0.31,
          0.28,
          0.34,
          [red, white, gold][(i + j) % 3],
        )
    }
    for (const k of [-1, 1])
      for (const j of [-1, 1])
        m.box(a + 2.62 * j, 1.88, b + k * 2.06, 0.12, 1.72, 0.12, white)
    const pt = (i) => [
      a + 3.74 * Math.sin((tau * i) / 12),
      2.69,
      b + 3.74 * Math.cos((tau * i) / 12),
    ]
    for (let i = 0; i < 12; i++) {
      const q = pt(i)
      m.tri(q, pt(i + 1), [a, 4.36, b], i % 2 ? white : col)
      lit.box(q[0], 2.68, q[2], 0.14, 0.123, 0.14, 0xffdd88)
    }
  }
}
