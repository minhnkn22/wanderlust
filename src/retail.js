import * as T from 'three'
import { Batch, paint, plane, rand } from './geometry'
import { surfaces } from './surfaces'

const brass = 0xcca265,
  ink = 0x252729,
  cream = 0xfff0d4,
  leather = 0x843c2a
const rack = [0x233551, 0xc05a41, 0xe5af5e, 0x9bac96, 0xf6ecd6, 0x4f716d]
function fascia(parent, name, sub, color, x, y, z, w, h) {
  const map = paint(1024, 192, (c, W, H) => {
    c.fillStyle = color
    c.fillRect(0, 0, W, H)
    c.fillStyle = '#fff1d8'
    c.textAlign = 'center'
    c.font = 'italic bold 108px Georgia,serif'
    c.fillText(name, W / 2, 106, W - 85)
    c.font = '600 27px sans-serif'
    c.fillText(sub.toUpperCase().split('').join(' '), W / 2, 161, 840)
    for (const i of [0, 1]) c.fillRect(i ? 752 : 62, 149, 210, 2)
  })
  plane(parent, new T.MeshBasicMaterial({ map }), x, y, z, w, h, Math.PI / 2)
}
function barber(m, x, z) {
  m.pole([x, 0.135, z], [x, 0.21, z], 0.405, 0.37, ink, 16)
  m.pole([x, 0.19, z], [x, 0.59, z], 0.126, 0.102, brass, 12)
  m.box(x, 0.655, z, 0.62, 0.19, 0.69, leather)
  m.box(x - 0.26, 0.991, z, 0.16, 0.67, 0.65, leather)
  m.box(x - 0.26, 1.4, z, 0.142, 0.17, 0.32, leather)
  m.box(x + 0.47, 0.36, z, 0.29, 0.049, 0.49, ink)
  for (const d of [-1, 1]) {
    m.box(x + 0.33, 0.48, z + 0.2 * d, 0.055, 0.32, 0.032, brass)
    m.box(x, 0.795, z + 0.33 * d, 0.44, 0.21, 0.035, brass)
    m.box(x, 0.936, z + 0.33 * d, 0.59, 0.08, 0.104, ink)
  }
}
function rail(m, x, z, r) {
  for (const u of [-1, 1]) m.box(x + u * 1.23, 1, z, 0.05, 1.8, 0.05, brass)
  m.box(x, 1.89, z, 2.58, 0.05, 0.05, brass)
  for (let i = 0; i < 14; i++) {
    const u = x - 1.06 + i * 0.16,
      tone = rack[(Math.floor(i / 3) + Math.floor(r() * 1.3)) % 6],
      h = 0.64 + r() * 0.22
    m.box(u, 1.799, z, 0.02, 0.16, 0.02, brass)
    m.box(u, 1.66 - h / 2, z, 0.137, h, 0.432, tone)
    for (const d of [-1, 1])
      m.box(u, 1.524, z + 0.257 * d, 0.132, 0.26, 0.124, tone)
    m.box(u, 1.664, z, 0.124, 0.033, 0.148, ink)
  }
}
export function retail(parent, plan, solids) {
  if (!plan.mall) return () => {}
  const {
    front: [front, center],
    name,
    kind,
  } = plan.mall
  const glazed = kind === 'gallery',
    group = new T.Group(),
    masonry = surfaces(),
    metal = new Batch(),
    glass = new Batch(),
    lit = new Batch()
  const { coral, cedar, concrete } = masonry
  const interiors = []
  const shadowMap = paint(128, 128, (ctx) => {
    const g = ctx.createRadialGradient(64, 64, 6, 64, 64, 64)
    g.addColorStop(0, '#180f0de0')
    g.addColorStop(0.65, '#180f0d6e')
    g.addColorStop(1, '#180f0d00')
    ctx.fillStyle = g
    ctx.fillRect(0, 0, 128, 128)
  })
  const material = new T.MeshBasicMaterial({
    map: shadowMap,
    transparent: true,
    depthWrite: false,
  })

  parent.add(group)
  const floor = plan.shell.floor
  concrete.box(front - 3.5, floor - 0.105, center, 7, 0.21, 27, 0xe7dfcf)
  concrete.box(front + 1.77, 0.006, center, 3.54, 0.068, 27, 0xf5e5db)
  const frame = glazed ? ink : 0x864831
  metal.box(front + 3.31, 3.89, center, 0.21, 0.24, 27.25, frame)
  for (let i = -18; i <= 18; i++) {
    const z = center + 0.75 * i
    metal.box(front + 1.54, 3.87, z, 3.77, 0.162, 0.079, frame)
    if (glazed && i < 18)
      glass.box(front + 1.57, 3.96, z + 0.375, 3.48, 0.024, 0.73, 0xa9dbdc)
  }
  for (const k of [-1.5, -0.5, 0.5, 1.5]) {
    const z = center + k * 8.91
    metal.box(front + 3.3, 1.96, z, 0.18, 3.91, 0.18, frame)
    solids.push([front + 3.3, z, 0.119, 0.119])
    coral.box(front + 3.3, 0.39, z, 0.61, 0.74, 0.61)
  }
  fascia(
    group,
    name,
    glazed ? 'Galleria' : 'Shops',
    '#233532',
    front + 3.46,
    4.09,
    center,
    5.8,
    0.97,
  )
  for (const v of plan.shops) {
    const { x, z, accent } = v,
      r = rand(v.seed),
      room = new T.Group(),
      m = new Batch(),
      salon = v.kind === 'barber'
    group.add(room)
    interiors.push([v, room])
    // Branded woven entrance runner.
    m.box(x - 0.81, floor + 0.005, z, 1.36, 0.009, 2.36, accent)
    for (const d of [-1, 1])
      for (const offset of [0.51, 0.56])
        m.box(
          x - 0.81 + d * offset,
          floor + 0.011,
          z,
          0.023,
          0.003,
          2.31,
          cream,
        )

    function solid(u, d, w, l) {
      solids.push([x + u, z + d, w * 0.5, l * 0.5])
      if (w > 0.3 && l > 0.3)
        plane(
          room,
          material,
          x + u,
          floor + 0.005,
          z + d,
          w + 0.85,
          l * 1.45 + 0.55,
        ).rotation.x = -Math.PI / 2
    }
    coral.box(x - 6.9, 2.33, z, 0.2, 4.66, 9)
    solid(-6.9, 0, 0.2, 9)
    cedar.box(x - 3.5, 3.93, z, 7, 0.22, 9)
    coral.box(x - 0.08, 3.91, z, 0.26, 1.88, 8.99)
    metal.box(x - 3.5, 4.81, z, 7.25, 0.13, 9, frame)
    metal.box(x + 0.08, 3.05, z, 0.42, 0.11, 8.99, ink)
    lit.box(x + 0.15, 2.986, z, 0.09, 0.022, 8.78, 0xffe5be)
    fascia(
      group,
      v.name,
      v.rates.title,
      v.paint,
      x + 0.202,
      3.46,
      z,
      4.69,
      0.764,
    )
    metal.box(x - 6.76, 1.85, z, 0.11, 3.49, 3.52, accent)
    fascia(room, v.name, v.rates.title, v.paint, x - 6.69, 2.42, z, 3.34, 0.61)
    // Fluted cash desk with inset brass plinth, terminal and receipt printer.
    solid(-5, 0, 0.78, 3.32)
    cedar.box(x - 5, 0.637, z, 0.744, 0.864, 3.24)
    m.box(x - 5, 0.184, z, 0.664, 0.118, 3.12, ink)
    m.box(x - 5, 1.09, z, 0.79, 0.082, 3.32, cream)
    for (let i = -20; i <= 20; i++)
      m.box(x - 4.62, 0.645, z + i * 0.078, 0.035, 0.827, 0.029, 0x884f31)
    m.box(x - 5, 1.24, z + 0.83, 0.092, 0.23, 0.092, ink)
    m.box(x - 5, 1.407, z + 0.83, 0.071, 0.28, 0.413, ink)
    m.box(x - 4.954, 1.407, z + 0.83, 0.028, 0.232, 0.372, 0x80a7b1)
    m.box(x - 4.941, 1.223, z - 0.86, 0.224, 0.18, 0.184, ink)
    for (const side of [-1, 1]) {
      const dz = (n) => z + n * side
      coral.box(x - 3.5, 2.34, dz(4.449), 7, 4.68, 0.101)
      solid(-3.5, 4.45 * side, 7, 0.1)
      // Open central threshold flanked by glazed display windows.
      solid(-0.06, 2.92 * side, 0.18, 3.16)
      glass.box(x - 0.04, 1.52, dz(2.84), 0.04, 2.86, 2.99, 0x8ca5ae)
      for (const n of [1.34, 2.82, 4.34])
        metal.box(x, 1.55, dz(n), 0.134, 3, 0.078, ink)
      metal.box(x, 2.608, dz(2.87), 0.129, 0.067, 3.08, ink)
      coral.box(x, 0.226, dz(2.89), 0.281, 0.45, 3.1)
      for (let j = 0; j < 4; j++)
        cedar.box(x + 0.079, 1.81, dz(4.13 + 0.095 * j), 0.21, 3.61, 0.061)
      // Wall shelves
      solid(-6.51, side * 3, 0.64, 2.41)
      m.box(x - 6.744, 1.43, dz(3), 0.107, 2.61, 2.41, 0x532d21)
      for (let j = 0; j < 5; j++) {
        const h = 0.491 + 0.488 * j
        m.box(x - 6.52, h, dz(3), 0.53, 0.049, 2.42, 0xb67a43)
        for (let i = 0; i < (salon ? 10 : 5); i++) {
          const d = dz(1.994 + i * (salon ? 0.225 : 0.49))
          if (salon) {
            const size = 0.138 + 0.115 * r()
            m.pole(
              [x - 6.418, h, d],
              [x - 6.418, h + size, d],
              0.072,
              0.062,
              i % 3 ? ink : leather,
              7,
            )
            m.box(x - 6.418, h + size, d, 0.067, 0.065, 0.067, brass)
            m.box(x - 6.351, h + 0.107, d, 0.013, 0.084, 0.084, cream)
          } else
            for (let n = 0; n < 3; n++)
              m.box(
                x - 6.455,
                h + 0.072 + n * 0.084,
                d,
                0.387,
                0.082,
                0.382,
                rack[(j + i + n) % 6],
              )
        }
      }
      for (let i = 0; i < 3; i++) {
        const u = x - 1.08 - i * 2.12
        m.box(u, 3.572, dz(2.39), 0.015, 0.51, 0.015, ink)
        m.pole(
          [u, 3.361, dz(2.39)],
          [u, 3.108, dz(2.39)],
          0.073,
          0.242,
          brass,
          12,
        )
        lit.box(u, 3.112, dz(2.39), 0.279, 0.021, 0.279, 0xffebbe)
      }
      if (salon) {
        for (let i = 0; i < 16; i++)
          metal.pole(
            [x + 0.22, 1.28 + i * 0.069, dz(1.49)],
            [x + 0.22, 1.28 + (i + 1) * 0.069, dz(1.49)],
            0.089,
            0.089,
            [cream, 0xc03325, cream, 0x163e70][i % 4],
            12,
          )
        for (let j = 0; j < 2; j++) {
          const u = x - 1.45 - j * 2.04
          barber(m, u, dz(2.64))
          solid(u - x, 2.64 * side, 1.23, 0.929)
          m.box(u, 1.814, dz(4.333), 1.42, 1.87, 0.103, brass)
          m.box(u, 1.814, dz(4.266), 1.32, 1.76, 0.054, 0x8399a0)
          for (const k of [-1, 1])
            lit.box(u + k * 0.74, 1.86, dz(4.183), 0.057, 1.52, 0.084, 0xffe8c2)
          m.box(u, 1.072, dz(4.022), 1.64, 0.074, 0.646, 0x4c372c)
          solid(u - x, 4.022 * side, 1.64, 0.646)
        }
      } else {
        if (v.kind === 'outlet') {
          // Eyewear merchandising wall with paired frames and shelf-edge lights.
          m.box(x - 2.25, 1.64, dz(3.57), 2.5, 2.81, 0.137, accent)
          for (let j = 0; j < 5; j++) {
            const h = 0.81 + 0.39 * j
            m.box(x - 2.25, h, dz(3.41), 2.59, 0.036, 0.351, cream)
            for (let k = 0; k < 7; k++) {
              const a = x - 3.31 + 0.351 * k
              m.box(a, h + 0.107, dz(3.325), 0.19, 0.014, 0.013, brass)
              for (const d of [-1, 1]) {
                m.box(
                  a + 0.052 * d,
                  h + 0.092,
                  dz(3.316),
                  0.083,
                  0.056,
                  0.017,
                  j % 2 ? ink : 0x3b241e,
                )
                m.box(
                  a + 0.085 * d,
                  h + 0.105,
                  dz(3.394),
                  0.013,
                  0.018,
                  0.164,
                  brass,
                )
              }
            }
          }
        } else rail(m, x - 2.25, dz(3.39), r)
        solid(-2.25, 3.39 * side, 2.64, 0.8)
        cedar.box(x - 1.24, 0.49, dz(2.49), 1.23, 0.72, 1.77)
        solid(-1.24, 2.49 * side, 1.23, 1.77)
        for (let i = 0; i < 3; i++)
          for (let j = 0; j <= i + 1; j++)
            m.box(
              x - 1.24,
              0.9 + j * 0.102,
              dz(2.01 + i * 0.49),
              0.612,
              0.101,
              0.432,
              rack[(i + j) % 6],
            )
      }
    }
    m.mesh(room, undefined, false)
  }
  masonry.build(group)
  metal.mesh(group)
  glass.mesh(
    group,
    new T.MeshStandardMaterial({
      vertexColors: true,
      transparent: true,
      opacity: 0.205,
      depthWrite: false,
      roughness: 0.19,
    }),
    false,
  )
  lit.mesh(group, new T.MeshBasicMaterial({ vertexColors: true }), false)
  return (p, economy) => {
    group.visible = Math.hypot(p.x - front, p.z - center) < (economy ? 90 : 155)
    for (const [v, g] of interiors)
      g.visible = Math.hypot(p.x - v.x, p.z - v.z) < (economy ? 17 : 31)
  }
}
