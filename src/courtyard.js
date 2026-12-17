// Room coordinates: the street is on the negative U side of the entrance.
import { placed, roomPoint } from './builder/roomFrame'
import { bayDepth } from './parking'
import * as T from 'three'
import { Batch, paint, plane, rand } from './geometry'
import { streetCar } from './cars'
import { reduced } from './crowdDetail'
import { milled } from './textiles'

function wavePrint() {
  const map = paint(1536, 512, (ctx, w, h) => {
    ctx.strokeStyle = '#fff9e8'
    ctx.lineCap = ctx.lineJoin = 'round'
    ctx.lineWidth = 5
    const line = (p) => ctx.stroke(new Path2D(p))
    for (let j = 0; j < 3; j++) {
      ctx.save()
      ctx.translate(85 + j * 472, 95 + 36 * (j % 2))
      ctx.rotate(j === 1 ? 0.08 : -0.09)
      line(
        'M0 230 Q95 212 190 115 Q307 -4 358 84 Q300 47 277 123 Q253 202 410 232 Q372 242 340 235 L15 233',
      )
      line(
        'M36 219 C143 198 235 23 315 63 Q291 67 269 98 L252 93 L240 114 L230 109 L205 138 Q154 194 36 219',
      )
      line(
        'M235 152 Q206 188 110 219 M249 165 Q236 194 184 219 M249 189 Q265 216 303 217',
      )
      for (let n = 0; n < 12; n++) {
        ctx.beginPath()
        ctx.arc(
          287 + Math.sin(n * 7.5) * 40,
          39 - Math.cos(n * 0.81) * 23,
          2 + (n % 2),
          0,
          7,
        )
        ctx.stroke()
      }
      ctx.restore()
    }
  })
  return new T.MeshLambertMaterial({
    map,
    transparent: true,
    depthWrite: false,
  })
}
function sail(batch, points, tint) {
  const n = 13
  function vertex(i, j) {
    const u = i / n,
      v = j / n,
      t = 1 - u - v
    const p = [0, 1, 2].map(
      (k) => points[0][k] * u + points[1][k] * v + points[2][k] * t,
    )
    p[1] -= 0.51 * (u * v + v * t + t * u)
    return p
  }
  for (let i = 0; i < n; i++)
    for (let j = 0; i + j < n; j++) {
      const a = vertex(i, j),
        b = vertex(i + 1, j),
        c = vertex(i, j + 1)
      batch.tri(a, b, c, tint)
      if (i + j < n - 1) batch.tri(b, vertex(i + 1, j + 1), c, tint)
    }
  for (let k = 0; k < 3; k++)
    batch.pole(points[k], points[(k + 1) % 3], 0.015, 0.015, 0xb3a788)
}

export function forecourt({ house, v, collide, bushes, shade }) {
  const m = new Batch(),
    r = rand(v.seed ^ 172),
    D = v.court.depth,
    W = v.court.width ?? 16,
    mid = v.court.offset ?? 0,
    H = v.court.buildingHeight ?? 4.25,
    B = v.court.buildingDepth ?? 12,
    stations = v.court.stations ?? [-4.7, 4.7]
  const white = 0xf0eee2,
    steel = 0x62655f,
    ash = 0xa29380,
    wood = 0x945e3b
  const box = (...args) => m.box(...args)
  const rod = (a, b, w, c) => m.pole(a, b, w, w, c, 7)
  const driveway = plane(
    house,
    milled('stone', 3.4, W / 3.5, 0x97928b),
    -D - 3.08,
    -0.009,
    mid,
    6.18,
    W,
  )
  driveway.rotation.x = -Math.PI / 2
  driveway.receiveShadow = true
  box(-D, 0.01, mid, 0.11, 0.068, W, 0x948f80)
  for (let i = 1; i < W / 2.7; i++)
    box(-D / 2, 0.034, mid - W / 2 + i * 2.7, D, 0.001, 0.011, 0xa99d8d)
  const slab = plane(
    house,
    milled('stone', D / 2.25, W / 3.4, 0xe4daca),
    -D / 2,
    0.033,
    mid,
    D,
    W,
  )
  slab.rotation.x = -Math.PI / 2
  slab.receiveShadow = true
  for (const z of [mid - W / 2 + 0.11, mid + W / 2 - 0.11]) {
    // Galvanized edges and adjoining industrial bays close the courtyard.
    const side = Math.sign(z),
      height = side < 0 ? H : 1.06
    const d = side < 0 ? D : D - 1.4
    box(-d / 2, height / 2, z, d, height, 0.22, 0x777f7e)
    collide(-d / 2, z, d, 0.22)
    for (let i = 0; i < height / 0.106; i++) {
      const y = 0.27 + i * 0.106
      box(
        -d / 2,
        y,
        z - side * 0.114,
        d,
        0.082,
        0.044,
        i % 3 ? 0x89918d : 0x929590,
      )
      box(-d / 2, y + 0.032, z - side * 0.139, d, 0.023, 0.03, 0xa9aea5)
    }
    for (let j = 0; j < 4; j++) {
      const x = -0.07 - (j * (d - 0.14)) / 3
      box(x, height / 2, z - side * 0.16, 0.058, height, 0.054, steel)
      for (let i = 0; i < 9; i++)
        box(x, 0.37 + i * 0.4, z - side * 0.19, 0.039, 0.033, 0.027, 0xc1c2b9)
    }
    box(-d / 2, 0.17, z - side * 0.09, d, 0.35, 0.28, ash)
    box(-d / 2, height, z, d + 0.13, 0.12, 0.41, 0x545d60)
    if (side < 0)
      plane(
        house,
        wavePrint(),
        -D * 0.51,
        1.81,
        z + 0.207,
        D * 0.97,
        2.65,
      ).receiveShadow = true
    // Complete the long industrial shell beyond the occupied dining room.
    const wing = Math.abs(z) + 0.11 - 8
    if (wing <= 0) continue
    const center = side * (8 + wing / 2)
    box(B / 2, H / 2, center, B, H, wing, 0xe3ded3)
    collide(B / 2, center, B, wing)
    box(B / 2, H, center, B + 0.2, 0.2, wing, 0xdadbd3)
    box(-0.07, H - 0.04, center, 0.21, 0.92, wing, white)
    box(-0.15, H + 0.43, center, 0.26, 0.12, wing, 0xf7f3e8)
    for (let u = 0; u < wing; u += 0.208) {
      box(B / 2, H + 0.12, side * (8 + u), B, 0.055, 0.04, 0xb4b6ac)
    }
    const panes = Math.max(1, Math.floor(wing / 3.3))
    for (let j = 0; j < panes; j++) {
      const width = wing / panes
      const at = side * (8 + width * (j + 0.5))
      box(-0.041, 1.91, at, 0.1, 1.98, width - 0.44, 0x36535b)
      for (let i = -1; i <= 1; i++) {
        const c = at + ((width - 0.52) * i) / 3
        box(-0.1, 1.93, c, 0.03, 1.8, (width - 0.65) / 3, 0x688589)
        for (let l = 0; l < 8; l++)
          box(
            -0.12,
            2.78 - l * 0.082,
            c,
            0.05,
            0.049,
            (width - 0.67) / 3,
            0xbfbab0,
          )
      }
      box(-0.2, 0.876, at, 0.39, 0.099, width - 0.28, white)
      box(-0.53, 3.01, at, 1.1, 0.1, width, 0xd6deda)
      box(-1.05, 2.96, at, 0.14, 0.18, width, 0xb6c3c2)
      const pipe = at - (side * (width - 0.25)) / 2
      rod([-0.13, 0.04, pipe], [-0.13, H + 0.21, pipe], 0.052, 0x919a95)
      for (let k = 0; k < 3; k++)
        box(-0.135, 0.4 + k * 1.2, pipe, 0.13, 0.052, 0.127, steel)
    }
  }
  // Both the physical bench and service anchors follow the same row and station.
  for (const u of v.court.rows)
    for (const z of stations) {
      const x = -u
      shade(x, z, 3.8, 3.25, 0.039)
      for (let k = -2; k <= 2; k++)
        box(
          x,
          0.806,
          z + k * 0.186,
          2.24,
          0.071,
          0.179,
          k % 2 ? white : 0xfffbef,
        )
      collide(x, z, 2.24, 0.91)
      for (const e of [-1, 1]) {
        const a = z + e * 0.865
        for (const k of [-1, 1])
          box(x, 0.461, a + k * 0.093, 2.31, 0.069, 0.181, white)
        collide(x, a, 2.31, 0.35)
        for (const k of [-1, 1]) {
          const b = x + k * 0.79
          rod([b, 0.07, z + e * 0.78], [b, 0.772, z + e * 0.22], 0.075, white)
          box(b, 0.373, z + e * 0.49, 0.12, 0.132, 1.06, white)
          box(b + k * 0.066, 0.395, a, 0.024, 0.037, 0.037, steel)
        }
      }
      box(x, 0.65, z, 1.62, 0.12, 0.1, white)
      // Rolled service, sea-glass bud vase and a drought-tolerant rosette.
      for (const e of [-1, 1]) {
        box(x - 0.426 * e, 0.847, z + 0.214 * e, 0.119, 0.009, 0.219, 0xdaaf84)
        for (let j = 0; j < 3; j++)
          box(
            x - 0.426 * e,
            0.852,
            z + e * (0.29 + j * 0.008),
            0.117,
            0.001,
            0.004,
            0x795238,
          )
        const u = x - 0.449 * e
        box(u, 0.856, z + 0.182 * e, 0.013, 0.008, 0.132, 0xb1afac)
        box(u, 0.857, z + 0.259 * e, 0.028, 0.006, 0.03, steel)
        for (let j = -1; j <= 1; j++)
          box(
            u + j * 0.012,
            0.858,
            z + 0.288 * e,
            0.004,
            0.005,
            0.036,
            0xcfcac1,
          )
        box(x - 0.395 * e, 0.857, z + 0.209 * e, 0.011, 0.007, 0.181, 0x827673)
        box(x - 0.391 * e, 0.857, z + 0.265 * e, 0.019, 0.006, 0.082, 0xc8c5b7)
      }
      const pot = x - 0.82
      m.pole([pot, 0.842, z], [pot, 0.968, z], 0.059, 0.089, 0xb56648, 14)
      m.pole([pot, 0.952, z], [pot, 0.977, z], 0.094, 0.094, 0xcc8052, 14)
      m.pole([pot, 0.974, z], [pot, 0.978, z], 0.086, 0, 0x49332a, 14)
      for (let leaf = 0; leaf < 32; leaf++) {
        const a = leaf * 2.4,
          radius = 0.142 - 0.003 * leaf
        const tip = [
          pot + radius * Math.cos(a),
          1.03 + 0.003 * leaf,
          z + radius * Math.sin(a),
        ]
        const base = [pot, 0.959, z]
        for (const side of [-1, 1])
          m.tri(
            base,
            [
              pot + 0.54 * radius * Math.cos(a + side * 0.51),
              1.006 + leaf * 0.002,
              z + 0.54 * radius * Math.sin(a + side * 0.51),
            ],
            tip,
            side > 0 ? 0x678a70 : 0x8ea987,
          )
      }
      for (let i = 0; i < 3; i++) {
        const a = [x + 0.76 + i * 0.085, 0.85, z - 0.17]
        const h = [0.16, 0.19, 0.1][i]
        m.pole(
          a,
          [a[0], 0.85 + h, a[2]],
          0.041,
          0.029,
          [0xcf3f1b, 0xdf9c53, 0xddd9c9][i],
          10,
        )
        box(a[0], 0.863 + h, a[2], 0.043, 0.026, 0.043, i ? steel : 0x588551)
      }
    }
  const canvas = new Batch()
  // Clear central entrance. Fabric shade and lights share post stations.
  const runs = []
  for (const side of [-1, 1]) {
    const end = Math.abs(mid + (side * W) / 2) - 0.43
    const n = Math.max(1, Math.ceil((end - 1.82) / 6.55))
    let prev
    for (let j = 0; j <= n; j++) {
      const z = side * (1.82 + ((end - 1.82) * j) / n)
      const post = [-D + 0.14, 3.17, z]
      const wall = [-0.21, H + 0.35, z]
      box(post[0], 1.585, z, 0.116, 3.17, 0.116, wood)
      box(post[0], 0.17, z, 0.143, 0.34, 0.143, steel)
      collide(post[0], z, 0.116, 0.116)
      rod([-0.22, H + 0.35, z], [0.01, H + 0.35, z], 0.03, steel)
      if (prev) {
        sail(canvas, [wall, prev.wall, post], j % 2 ? 0xf8f0dc : 0xe9e0d0)
        sail(
          canvas,
          [
            [post[0], 3.11, z],
            prev.post,
            [prev.wall[0], H + 0.21, prev.wall[2]],
          ],
          0xe8dbc5,
        )
        runs.push([prev.post, post])
      }
      prev = { post, wall }
    }
  }
  // Suspend the cafe fascia over the clear gap between the two sail runs.
  // The name comes from the venue so it stays legible from the guest bay.
  const entry = -D + 0.14
  box(entry, 3.145, 0, 0.135, 0.126, 3.95, wood)
  for (const z of [-1.29, 1.29]) {
    rod([entry, 3.14, z], [entry, 2.86, z], 0.013, steel)
    box(entry - 0.071, 3.14, z, 0.01, 0.042, 0.041, steel)
  }
  box(entry, 2.638, 0, 0.074, 0.64, 3.15, white)
  const nameplate = paint(1536, 320, (ctx, w, h) => {
    ctx.fillStyle = '#fff9ea'
    ctx.fillRect(0, 0, w, h)
    ctx.fillStyle = v.paint
    ctx.textAlign = 'center'
    ctx.font = 'bold 148px Arial'
    ctx.fillText(v.name.toUpperCase().split('').join(' '), w / 2, 176, w * 0.93)
    ctx.font = '600 39px Arial'
    ctx.fillText(
      v.locality.toUpperCase().split('').join(' '),
      w / 2,
      262,
      w * 0.81,
    )
    for (const x of [26, w - 26])
      for (const y of [28, h - 28]) {
        ctx.beginPath()
        ctx.arc(x, y, 7, 0, 7)
        ctx.fill()
      }
  })
  plane(
    house,
    new T.MeshStandardMaterial({ map: nameplate }),
    entry - 0.039,
    2.638,
    0,
    3.13,
    0.63,
    -Math.PI / 2,
  )
  const fabric = canvas.mesh(
    house,
    new T.MeshLambertMaterial({ vertexColors: true, side: T.DoubleSide }),
  )
  fabric.receiveShadow = true
  // Sagging festoon cables, ceramic sockets and warm glass.
  const glow = new Batch()
  for (const [a, b] of runs) {
    let prev = a
    for (let j = 1; j <= 11; j++) {
      const t = j / 11,
        pt = a.map((n, i) => n + (b[i] - n) * t)
      pt[1] -= 0.29 * Math.sin(t * Math.PI)
      rod(prev, pt, 0.009, 0x252427)
      prev = pt
      const [x, y, z] = pt
      rod(pt, [x, y - 0.12, z], 0.018, 0x242421)
      glow.pole([x, y - 0.11, z], [x, y - 0.17, z], 0.019, 0.047, 0xffdd92, 9)
      glow.pole([x, y - 0.17, z], [x, y - 0.216, z], 0.047, 0.015, 0xffefcf, 9)
    }
  }
  glow.mesh(
    house,
    new T.MeshBasicMaterial({ vertexColors: true, toneMapped: false }),
    false,
  )
  // Keep the wall-side service aisle and bench approaches clear.
  for (const [a, b] of runs) {
    for (const [x, t, size] of [
      [-D + 0.34, a[2] + Math.sign(a[2]) * 0.35, 1.42],
      [-D + 0.25, (a[2] + b[2]) / 2, 0.79],
    ]) {
      m.pole(
        [x, 0.035, t],
        [x, 0.62, t],
        0.283,
        0.41,
        t > 0 ? 0x386c63 : 0x98674b,
        16,
      )
      m.pole(
        [x, 0.6, t],
        [x, 0.65, t],
        0.425,
        0.425,
        t > 0 ? 0x26564f : 0x795039,
        16,
      )
      m.pole([x, 0.65, t], [x, 0.658, t], 0.389, 0.389, 0x44372a)
      shade(x, t, 1.8, 1.8, 0.04)
      collide(x, t, 0.76, 0.76)
      for (let k = 0; k < 4; k++) {
        const tip = [
          x + (r() - 0.5) * 0.63,
          0.74 + size * (0.26 + 0.51 * r()),
          t + (r() - 0.5) * 0.64,
        ]
        rod([x, 0.64, t], tip, 0.017, 0x554933)
        bushes.at(
          tip[0],
          tip[1] - 0.37,
          tip[2],
          size * (0.36 + 0.38 * r()),
          0.69 + r() * 0.28,
          4,
        )
      }
    }
  }
  for (const [i, z] of v.court.bays.entries()) {
    const x = bayDepth(v.court)
    const car = streetCar(
      i % 3,
      [0x283c49, 0xb9b8af, 0x54403b, 0x8e9d9a][i % 4],
    )
    car.root.position.set(x, 0, z)
    car.root.rotation.y = i % 2 ? -1.57 : 1.57
    car.root.geometry = reduced(car.root.geometry, 1)
    car.animate({ speed: 0, parked: true }, 1, 0, 48)
    house.add(car.root)
    const bay = {
      roof: car.roof,
      ...placed(v, x, z),
      angle: v.yaw + car.root.rotation.y,
      update() {
        const [u, w] = roomPoint(v, this.x, this.z)
        car.root.position.set(u, 0, w)
      },
    }
    collide(x, z, 4.86, 2.02, bay)
    box(-D - 0.64, 0.072, z, 0.19, 0.154, 1.86, ash)
    for (const side of [-1, 1])
      box(x, 0.003, z + 1.49 * side, 5.13, 0.008, 0.073, 0xd4c89c)
  }
  if (v.court.guestBay != null) {
    const x = bayDepth(v.court),
      z = v.court.guestBay
    for (const side of [-1, 1])
      box(x, 0.004, z + side * 1.62, 5.48, 0.009, 0.086, 0xfff0cb)
    box(-D - 0.38, 0.074, z, 0.16, 0.15, 1.86, ash)
    for (const d of [-0.7, -0.25, 0.25, 0.7])
      box(-D - 0.38, 0.151, z + d, 0.16, 0.009, 0.16, 0xfbd974)
    const map = paint(512, 256, (c) => {
      c.fillStyle = '#285654'
      c.fillRect(0, 0, 512, 256)
      c.fillStyle = '#fff5d7'
      c.textAlign = 'center'
      c.font = 'bold 174px sans-serif'
      c.fillText('P', 256, 166)
      c.font = 'bold 50px sans-serif'
      c.fillText('GUEST', 256, 229)
    })
    const mark = plane(
      house,
      new T.MeshStandardMaterial({ map }),
      x - 1.46,
      0.012,
      z,
      1.66,
      0.83,
    )
    mark.rotation.order = 'YXZ'
    mark.rotation.x = -Math.PI / 2
    mark.rotation.y = -Math.PI / 2
  }
  m.mesh(house)
}
