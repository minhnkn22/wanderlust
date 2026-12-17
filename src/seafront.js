import * as T from 'three'
import { Batch, paint, plane } from './geometry.js'
import { fitSeafront } from './seafrontRoom.js'

const ivory = 0xfff3db,
  gold = 0xd6a558,
  iron = 0x263234,
  ink = 0x202829
const finish = new T.MeshStandardMaterial({
  vertexColors: true,
  side: T.DoubleSide,
  roughness: 0.59,
})
const glazing = new T.MeshStandardMaterial({
  color: 0x98c9da,
  transparent: true,
  opacity: 0.13,
  side: T.DoubleSide,
  roughness: 0.11,
  metalness: 0.25,
  depthWrite: false,
  forceSinglePass: true,
})
const light = new T.MeshBasicMaterial({
  vertexColors: true,
  side: T.DoubleSide,
})
const signs = new Map()

function marquee(group, shop, width) {
  if (!signs.has(shop.uid)) {
    const map = paint(1024, 160, (c, w, h) => {
      const hotel = shop.kind === 'hotel'
      c.fillStyle = shop.accent
      c.fillRect(0, 0, w, h)
      c.strokeStyle = '#efd197'
      c.lineWidth = 2
      c.strokeRect(9, 8, w - 18, h - 16)
      c.textAlign = 'center'
      c.fillStyle = '#fff6db'
      c.font = hotel
        ? 'bold 83px Georgia,serif'
        : shop.kind === 'surf'
          ? 'italic 900 89px Arial,sans-serif'
          : 'italic bold 94px Georgia,serif'
      c.fillText(
        hotel || shop.kind === 'surf' ? shop.name.toUpperCase() : shop.name,
        w / 2,
        95,
        722,
      )
      c.font = 'bold 28px Arial,sans-serif'
      c.fillStyle = '#ffdf9b'
      c.fillText([...shop.subtitle].join(' '), w / 2, 134, 710)
      for (const x of [78, 946]) {
        c.save()
        c.translate(x, h / 2)
        c.beginPath()
        c.arc(0, -4, 24, Math.PI, 2 * Math.PI)
        c.fill()
        for (let i = 0; i < 4; i++) {
          c.beginPath()
          c.moveTo(-39, 3 + i * 7)
          c.bezierCurveTo(-17, -10 + i * 7, 16, 14 + i * 7, 39, 3 + i * 7)
          c.lineWidth = 3
          c.stroke()
        }
        c.restore()
      }
    })
    signs.set(shop.uid, new T.MeshBasicMaterial({ map }))
  }
  plane(group, signs.get(shop.uid), 0, 3.29, 0.383, width, 0.97)
}

function awning(m, lit, shop, s) {
  const { accent, kind } = shop
  const x = s * 3.52,
    n = 13
  for (let i = 0; i < n; i++) {
    const a = x + (i - n / 2) * 0.31,
      b = a + 0.31
    const color = i % 2 === 0 || kind === 'hotel' ? accent : ivory
    m.quad(
      [a, 3.07, 0.123],
      [a, 2.59, 1.21],
      [b, 2.59, 1.21],
      [b, 3.07, 0.123],
      color,
    )
    const hem = kind === 'surf' ? 0.09 : 0.035
    for (let j = 0; j < 4; j++) {
      const edge = (k) => [
        a + (0.31 * k) / 4,
        2.46 - hem * Math.sin((Math.PI * k) / 4),
        1.21,
      ]
      const p = edge(j),
        q = edge(j + 1)
      m.quad(p, q, [q[0], 2.59, 1.21], [p[0], 2.59, 1.21], color)
      m.quad(p, q, [q[0], q[1] - 0.019, 1.21], [p[0], p[1] - 0.019, 1.21], gold)
    }
    lit.box(a + 0.155, 2.53, 1.166, 0.038, 0.042, 0.04, 0xffe7ad)
  }
  for (const dx of [-1.97, 1.97]) {
    m.pole([x + dx, 2.21, 0.05], [x + dx, 2.55, 1.19], 0.022, 0.023, iron)
    m.pole([x + dx, 3.015, 0.06], [x + dx, 2.55, 1.19], 0.024, 0.024, iron)
  }
  m.box(x, 2.551, 1.17, 4.02, 0.042, 0.067, iron)
}

// Project the same window assembly onto the return walls. Inset reveals,
// mullions, shadow line and balconies stay aligned when the upper floors vary.
function upper(m, lights, shop) {
  const {
    accent,
    levels,
    stucco,
    room: { width: w, depth: d },
  } = shop
  const floor = 3.92,
    storey = 2.96,
    top = floor + levels * storey
  m.box(0, floor - 0.17, -d / 2, w, 0.36, d, stucco)
  for (let i = 0; i < levels; i++) {
    const y = floor + storey * i
    m.box(0, y + storey / 2, -d / 2, w, storey, d, stucco)
    m.box(0, y + 0.04, -d / 2, w + 0.26, 0.21, d + 0.23, ivory)
    for (const side of [-1, 1]) {
      m.box(
        side * (w / 2 - 0.19),
        y + storey / 2,
        0.08,
        0.37,
        storey,
        0.19,
        ivory,
      )
      for (let k = 0; k < 4; k++) {
        const z = -1.23 - k * 2.31
        m.box(side * (w / 2 + 0.035), y + 1.55, z, 0.085, 1.95, 1.38, ivory)
        m.box(side * (w / 2 + 0.089), y + 1.55, z, 0.045, 1.81, 1.22, iron)
        m.box(side * (w / 2 + 0.113), y + 1.55, z, 0.032, 1.7, 1.11, 0x496170)
        m.box(side * (w / 2 + 0.147), y + 1.55, z, 0.047, 0.062, 1.19, ivory)
        m.box(side * (w / 2 + 0.121), y + 0.549, z, 0.25, 0.099, 1.51, accent)
      }
    }
    for (let k = 0; k < 4; k++) {
      const x = 2.8 * (k - 1.5)
      m.box(x, y + 1.31, 0.052, 2.29, 2.4, 0.137, iron)
      m.box(x, y + 1.31, 0.125, 2.17, 2.28, 0.058, 0x304d58)
      if ((3 * k + i) % 4 !== 0)
        lights.box(x, y + 1.31, 0.158, 2.08, 2.15, 0.018, 0xffd39a)
      for (const side of [-1, 1]) {
        m.box(x + side * 0.966, y + 1.31, 0.17, 0.144, 2.19, 0.032, 0xe5cbac)
        m.box(x + side * 1.13, y + 1.31, 0.17, 0.089, 2.29, 0.089, ivory)
      }
      m.box(x, y + 1.31, 0.17, 0.062, 2.28, 0.091, iron)
      m.box(x, y + 2.03, 0.17, 2.15, 0.052, 0.091, iron)
      m.box(x, y + 2.565, 0.17, 2.45, 0.129, 0.428, ivory)
      m.box(x, y + 0.083, 0.49, 2.62, 0.11, 1.05, 0xe4d2bb)
      m.box(x, y + 1.077, 1.01, 2.56, 0.058, 0.081, accent)
      m.box(x, y + 0.23, 1.01, 2.56, 0.045, 0.047, iron)
      for (let j = -7; j <= 7; j++) {
        m.box(
          x + j * 0.179,
          y + 0.642,
          1.01,
          j % 7 ? 0.022 : 0.046,
          0.861,
          0.034,
          iron,
        )
      }
      for (const a of [-1, 1])
        m.box(x + a * 1.25, y + 1.077, 0.51, 0.051, 0.058, 1, iron)
    }
  }
  m.box(0, top + 0.085, -d / 2, w + 0.39, 0.18, d + 0.52, iron)
  m.box(0, top + 0.241, -d / 2, w + 0.18, 0.22, d + 0.21, accent)
  if (shop.kind !== 'hotel') {
    for (const side of [-1, 1]) {
      const x = side * (w / 2 + 0.26)
      m.tri(
        [0, top + 0.234, 0.12],
        [x, top + 0.234, 0.12],
        [0, top + 1.68, 0.12],
        stucco,
      )
      m.tri(
        [0, top + 0.234, -d],
        [x, top + 0.234, -d],
        [0, top + 1.68, -d],
        stucco,
      )
      m.quad(
        [0, top + 1.68, 0.37],
        [x, top + 0.24, 0.37],
        [x, top + 0.24, -d - 0.24],
        [0, top + 1.68, -d - 0.24],
        iron,
      )
      for (let j = 0; j < 17; j++) {
        const z = 0.37 - j * 0.61
        m.pole(
          [0, top + 1.68, z],
          [x, top + 0.24, z],
          0.042,
          0.059,
          j ? 0x516369 : ivory,
          5,
        )
      }
    }
    m.box(0, top + 0.87, 0.145, 0.96, 0.51, 0.093, accent)
    for (let i = -2; i <= 2; i++)
      m.box(0, top + 0.87 + i * 0.09, 0.205, 0.88, 0.025, 0.035, ivory)
  }
}

function exterior(group, shop) {
  const m = new Batch(),
    lit = new Batch(),
    glass = new Batch(),
    upperLight = new Batch()
  const {
    accent,
    wood,
    stucco,
    room: { width: w, height: h, depth: d, opening },
  } = shop
  m.box(0, h / 2, -d + 0.08, w, h, 0.16, stucco)
  m.box(0, h + 0.05, -d / 2, w, 0.115, d, ivory)
  m.box(0, 3.36, 0.115, w + 0.18, 0.83, 0.25, accent)
  m.box(0, 3.76, 0.162, w + 0.44, 0.117, 0.55, ivory)
  m.box(0, 3.29, 0.298, 6.37, 1.06, 0.158, gold)
  marquee(group, shop, 6.27)
  for (const s of [-1, 1]) {
    m.box(s * (w / 2 - 0.09), h / 2, -d / 2, 0.18, h, d, stucco)
    for (let i = 0; i < 12; i++) {
      m.box(
        s * (w / 2 + 0.012),
        0.21 + i * 0.276,
        -d / 2,
        0.042,
        0.042,
        d,
        ivory,
      )
    }
    const edge = opening / 2
    const bay = w / 2 - edge
    const x = s * (w / 2 - bay / 2)
    m.box(x, 0.298, 0, bay, 0.59, 0.21, accent)
    m.box(x, 0.15, 0.112, bay, 0.2, 0.085, iron)
    m.box(x, 0.604, 0.03, bay, 0.091, 0.375, wood)
    m.box(x, 2.91, 0, bay, 0.23, 0.239, wood)
    glass.quad(
      [s * edge, 0.63, 0],
      [(s * w) / 2, 0.63, 0],
      [(s * w) / 2, 2.88, 0],
      [s * edge, 2.88, 0],
      0xffffff,
    )
    for (let i = 0; i <= 4; i++) {
      const end = i === 0 || i === 4
      m.box(
        s * (edge + (bay * i) / 4),
        1.49,
        0,
        end ? 0.2 : 0.063,
        2.98,
        end ? 0.28 : 0.115,
        end ? accent : iron,
      )
      m.box(
        s * (edge + (bay * i) / 4),
        1.49,
        0.057,
        end ? 0.03 : 0.014,
        2.98,
        end ? 0.186 : 0.017,
        gold,
      )
    }
    m.box(x, 2.29, 0.017, bay, 0.061, 0.148, iron)
    for (let i = 0; i < 16; i++)
      m.box(
        s * (edge + 0.14 + (i * bay) / 16),
        0.39,
        0.12,
        0.023,
        0.287,
        0.022,
        wood,
      )
    awning(m, lit, shop, s)
    m.box(s * edge, 2.24, 0.16, 0.18, 0.56, 0.168, iron)
    lit.box(s * edge, 2.23, 0.237, 0.113, 0.39, 0.127, 0xffedbe)
    m.box(s * edge, 2.23, 0.309, 0.014, 0.422, 0.014, iron)
  }
  upper(m, upperLight, shop)
  m.mesh(group, finish)
  lit.mesh(group, light, false)
  glass.mesh(group, glazing, false)
  if (upperLight.p.length) {
    const windows = upperLight.mesh(group, light, false)
    windows.visible = false
    return windows
  }
}

export function seafront(root, site) {
  const houses = site.shops.map((shop) => {
    const group = new T.Group()
    group.name = shop.uid
    group.position.set(shop.x, site.level, shop.z)
    group.rotation.y = shop.angle
    root.add(group)
    const windows = exterior(group, shop)
    return { shop, group, windows }
  })
  return (p, time, dt, hour, economy) => {
    for (const h of houses) {
      const d = Math.hypot(p.x - h.shop.x, p.z - h.shop.z)
      h.group.visible = d < (economy ? 215 : 330)
      if (h.windows) h.windows.visible = hour < 6.25 || hour > 17.55
      if (d < (economy ? 54 : 82)) {
        if (!h.room) {
          h.room = new T.Group()
          h.room.position.y = 0.03
          h.group.add(h.room)
          fitSeafront(h.room, h.shop)
        }
        h.room.visible = true
      } else if (h.room) h.room.visible = false
    }
  }
}
