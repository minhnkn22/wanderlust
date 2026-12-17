import * as T from 'three'
import { Batch, paint, rand, tau } from './geometry.js'
import { nighttime } from './environment.js'
import { rides } from './boardwalkRides.js'

const cream = 0xffedc8,
  white = 0xfff5de,
  red = 0xc8382c,
  blue = 0x185868,
  brass = 0xe5a04c,
  iron = 0x283b45,
  gold = 0xffc856,
  sides = [-1, 1]
const solid = new T.MeshLambertMaterial({
  side: T.DoubleSide,
  vertexColors: true,
})
const light = new T.MeshBasicMaterial({
  side: T.DoubleSide,
  vertexColors: true,
})
function lightAtNight(shader) {
  shader.uniforms.fairNight = nighttime
  shader.fragmentShader =
    'uniform float fairNight;\n' +
    shader.fragmentShader.replace(
      '#include <opaque_fragment>',
      `
  outgoingLight*=mix(.83,2.76,fairNight);
  #include <opaque_fragment>
 `,
    )
}
light.onBeforeCompile = lightAtNight

// One atlas for the marquees and concession bands, including night lettering.
function lettering(group, config) {
  const m = new Batch(),
    uv = [],
    rows = []
  function sign(text, x, y, z, w, h, tone = red, heading = '') {
    const a = rows.length
    rows.push({ text, heading, tone })
    m.quad(
      [x - w / 2, y - h / 2, z],
      [x + w / 2, y - h / 2, z],
      [x + w / 2, y + h / 2, z],
      [x - w / 2, y + h / 2, z],
      white,
    )
    uv.push(
      0,
      a + 0.972,
      1,
      a + 0.972,
      1,
      a + 0.028,
      0,
      a + 0.972,
      1,
      a + 0.028,
      0,
      a + 0.028,
    )
  }
  const flush = () => {
    const tex = paint(768, 128 * rows.length, (c) => {
      rows.forEach(({ text, heading, tone }, k) => {
        c.save()
        c.translate(0, k * 128)
        c.fillStyle = '#' + tone.toString(16).padStart(6, '0')
        c.fillRect(0, 0, 768, 128)
        c.strokeStyle = '#ffd47c'
        c.lineWidth = 4
        c.strokeRect(9, 9, 750, 110)
        c.textAlign = 'center'
        c.textBaseline = 'middle'
        if (heading) {
          c.font = 'bold 25px sans-serif'
          c.fillStyle = '#ffe3a8'
          c.fillText(heading.toUpperCase(), 384, 31, 620)
        }
        c.font = '900 ' + (heading ? 70 : 87) + 'px Georgia, serif'
        c.fillStyle = '#401f20'
        c.fillText(text.toUpperCase(), 386, heading ? 84 : 71, 698)
        c.fillStyle = '#fff7e5'
        c.fillText(text.toUpperCase(), 384, heading ? 80 : 67, 698)
        c.restore()
      })
    })
    const mat = new T.MeshBasicMaterial({ map: tex, side: T.DoubleSide })
    mat.onBeforeCompile = lightAtNight
    const mesh = m.mesh(group, mat, false)
    mesh.geometry.setAttribute(
      'uv',
      new T.Float32BufferAttribute(
        uv.map((v, i) => (i % 2 ? 1 - v / rows.length : v)),
        2,
      ),
    )
    mesh.name = config.name + ' arcade marquees'
  }
  return { sign, flush }
}

function station(m, b, sign, park, low) {
  const { coaster, cable, name, marquee } = park.config
  const { gateX, lane, line } = park
  const x = gateX - 7,
    z = lane
  // Open island platform and canopy over the moving train.
  for (const [left, right] of [
    [x - 12.5, gateX - 1.28],
    [gateX + 1.28, x + 12.5],
  ]) {
    const u = (left + right) / 2,
      width = right - left,
      front = z + 4.014
    m.box(u, 0.631, z + 2.8, width, 1.26, 2.41, blue)
    m.box(u, 1.269, z + 2.8, width, 0.086, 2.42, cream)
    for (const y of [0.157, 1.126, 1.612, 2.302])
      m.box(u, y, front, width, 0.095, 0.108, y > 2 ? red : cream)
    const count = Math.ceil(width / 1.84)
    for (let j = 0; j <= count; j++) {
      const x0 = left + (width * j) / count
      m.box(x0, 1.188, front, 0.121, 2.376, 0.143, cream)
      m.box(x0, 2.399, front, 0.157, 0.114, 0.15, brass)
      if (j && !low) {
        const y = width / count
        for (const d of sides)
          m.pole(
            [x0 - y, 0.626 - d * 0.469, front],
            [x0, 0.626 + d * 0.469, front],
            0.039,
            0.039,
            cream,
            4,
          )
        for (let k = 1; k < 6; k++)
          m.box(x0 - (y * k) / 6, 1.945, front, 0.031, 0.665, 0.031, iron)
      }
    }
  }
  // Lattice, ticket kiosk and two handrails frame the cut-out stair.
  const booth = gateX - 4.1
  m.box(booth, 2.791, z + 2.77, 3.4, 3.04, 2.105, red)
  m.box(booth, 3.05, z + 3.867, 3.08, 1.396, 0.124, 0x293c45)
  for (const u of [-1.56, -0.505, 0.505, 1.56])
    m.box(booth + u, 3.071, z + 3.935, 0.097, 1.467, 0.103, cream)
  m.box(booth, 2.329, z + 3.965, 3.51, 0.105, 0.439, brass)
  m.box(booth, 4.117, z + 3.951, 3.74, 0.659, 0.108, blue)
  sign(park.config.tickets, booth, 4.117, z + 4.022, 3.61, 0.591, red)
  for (let i = -6; i <= 6; i++)
    m.box(
      booth + i * 0.31,
      4.503,
      z + 3.034,
      0.309,
      0.148,
      2.45,
      i % 2 ? cream : red,
    )
  for (const d of sides) {
    const u = gateX + d * 1.204
    for (let i = 0; i < 3; i++)
      m.box(
        u,
        0.675 + i * 0.49,
        z + 3.865 - i * 0.77,
        0.067,
        1.094,
        0.067,
        brass,
      )
    m.pole([u, 1.201, z + 3.88], [u, 2.21, z + 2.29], 0.056, 0.056, red, 7)
  }
  for (const d of sides) {
    for (let i = -2; i <= 2; i++) {
      const u = x + i * 5.96
      m.box(u, 2.585, z + 3.52 * d, 0.19, 5.17, 0.21, cream)
      m.box(u, 4.74, z + 3.52 * d, 0.37, 0.27, 0.31, brass)
      m.pole(
        [u, 3.78, z + d * 3.52],
        [u, 4.91, z + d * 1.99],
        0.108,
        0.108,
        white,
        4,
      )
    }
    m.box(x, 4.98, z + d * 3.95, 25.61, 0.281, 0.205, red)
    m.quad(
      [x - 12.93, 5.14, z + 4.17 * d],
      [x - 12.93, 6.22, z],
      [x + 12.93, 6.22, z],
      [x + 12.93, 5.14, z + 4.17 * d],
      red,
    )
    for (let i = -24; i <= 24; i++)
      b.box(
        x + i * 0.51,
        4.81,
        z + d * 3.96,
        0.12,
        0.137,
        0.143,
        i % 3 ? cream : gold,
      )
  }
  for (let i = 0; i < 6; i++) {
    const h = (i + 1) * 0.215
    m.box(
      gateX,
      h / 2,
      z + 3.849 - i * 0.335,
      2.53,
      h,
      0.33,
      i % 2 ? 0xbe8c5b : 0xd6ac7e,
    )
  }
  const panel = (title, u, y, v, width, height, color, heading) => {
    m.box(u, y, v, width + 0.43, height + 0.38, 0.26, blue)
    m.box(u, y, v + 0.083, width + 0.176, height + 0.147, 0.213, brass)
    sign(title, u, y, v + 0.21, width, height, color, heading)
    for (const d of sides) {
      for (let i = -14; i <= 14; i++)
        b.box(
          u + (i * width) / 28,
          y + d * (height / 2 + 0.108),
          v + 0.214,
          0.075,
          0.088,
          0.087,
          i % 2 ? cream : gold,
        )
    }
  }
  panel(coaster.name, gateX, 5.19, z + 4.29, 10.63, 1.94, red, name)
  for (const u of [cable.x, cable.end])
    panel(cable.name, u, 5.53, cable.z + 4.61, 8.54, 1.29, blue)
  // The signature entrance rises from the adjacent concession roofs.
  const [x1, center, , depth] = park.config.arcades.find(
    (a) => a[5] === park.config.entrance,
  )
  const a = center + depth / 2
  panel(marquee, x1, 12.72, a + 0.76, 24.8, 4.7, red, name)
  // Timber perimeter follows the solid ride footprint. No fences span a gate.
  const d = park.extent
  const sideWidth = line.half + d
  const fence = (left, right, zz) => {
    const N = Math.ceil((right - left) / (low ? 4 : 2.46))
    for (let j = 0; j <= N; j++)
      m.box(
        left + (j * (right - left)) / N,
        0.643,
        zz,
        0.136,
        1.287,
        0.137,
        cream,
      )
    for (const h of [0.264, 0.72, 1.18])
      m.box(
        (left + right) / 2,
        h,
        zz,
        right - left,
        0.116,
        0.087,
        h > 1 ? red : cream,
      )
  }
  fence(coaster.x - sideWidth, coaster.x + sideWidth, coaster.z - d)
  fence(coaster.x - sideWidth, x - 12.5, coaster.z + d)
  fence(x + 12.5, coaster.x + sideWidth, coaster.z + d)
  for (const k of sides) {
    const u = coaster.x + k * sideWidth
    for (let i = -9; i <= 9; i++)
      m.box(u, 0.632, coaster.z + (d * i) / 9, 0.145, 1.263, 0.145, cream)
    for (const h of [0.264, 0.72, 1.18])
      m.box(u, h, coaster.z, 0.09, 0.116, 2 * d, h > 1 ? red : cream)
  }
}

function arcades(m, b, sign, config, low) {
  const tone = [0xd89259, 0x609e99, 0xd35641, 0x4993a9, 0xe7be6e, 0xe89671]
  for (const [x, z, w, d, h, label] of config.arcades) {
    const random = rand(config.seed ^ Math.imul(x * 100, 2654435761))
    const tile = tone[Math.floor(random() * tone.length)],
      y = h - 1.57
    m.box(x, y * 0.5, z, w, y, d, tile)
    for (const k of sides) {
      const front = z + d * 0.5 * k
      m.quad(
        [x - w * 0.51, y, front + k * 0.48],
        [x + w * 0.51, y, front + k * 0.48],
        [x + w * 0.51, h, z],
        [x - w * 0.51, h, z],
        0x8c4a36,
      )
      m.box(x, y - 0.092, front, w + 0.76, 0.327, 0.72, cream)
      m.box(x, 3.84, front, w, 0.64, 0.47, red)
      const count = Math.ceil(w / 4.58),
        pitch = w / count
      for (let j = 0; j < count; j++) {
        const u = x - w * 0.5 + (j + 0.5) * pitch
        m.box(u, 1.91, front + k * 0.072, pitch - 0.27, 3.37, 0.169, 0x243746)
        m.box(u, 1.32, front + k * 0.18, pitch - 0.52, 1.34, 0.13, 0x394f58)
        m.box(u, 0.46, front + k * 0.238, pitch - 0.29, 0.87, 0.17, blue)
        for (const level of [2.85, 5.95, 9.48]) {
          if (level > h - 2.1) break
          const ht = level < 3 ? 0.68 : 1.88
          m.box(u, level, front + k * 0.19, pitch - 0.65, ht, 0.13, 0x435e70)
          if (random() < 0.39)
            b.box(
              u,
              level,
              front + k * 0.262,
              pitch - 0.89,
              ht - 0.23,
              0.038,
              0xe89b59,
            )
          for (let i = -1; i <= 1; i++)
            m.box(
              u + i * (pitch - 0.64) * 0.5,
              level,
              front + k * 0.277,
              0.078,
              ht + 0.16,
              0.072,
              cream,
            )
          m.box(
            u,
            level - ht * 0.5,
            front + k * 0.233,
            pitch - 0.49,
            0.111,
            0.218,
            white,
          )
        }
        m.box(u - pitch / 2 + 0.09, 1.877, front, 0.216, 3.75, 0.545, cream)
        if (k > 0 && !low)
          for (let i = 0; i < 10; i++) {
            const a = u - pitch * 0.5 + (pitch * i) / 10,
              v = a + pitch / 10,
              ink = i % 2 ? cream : tile
            m.quad(
              [a, 3.57, front + 0.24],
              [a, 3.01, front + 1.23],
              [v, 3.01, front + 1.23],
              [v, 3.57, front + 0.24],
              ink,
            )
            m.box(
              (a + v) / 2,
              2.906,
              front + 1.23,
              pitch / 10,
              0.23,
              0.044,
              ink,
            )
          }
        for (let i = -1; i <= 1; i++)
          b.box(
            u + i * 1.12,
            3.558,
            front + k * 0.333,
            0.149,
            0.131,
            0.127,
            gold,
          )
      }
      if (k > 0) {
        const sw = Math.min(15, w * 0.59)
        m.box(x, 4.24, front + 0.396, sw + 0.365, 1.7, 0.238, blue)
        sign(label, x, 4.24, front + 0.53, sw, 1.48, blue)
      }
    }
    for (const k of sides) {
      const u = x + k * w * 0.5
      m.tri([u, y, z - d * 0.5], [u, y, z + d * 0.5], [u, h, z], cream)
      if (w > 50) {
        const X = u - k * 3.6
        m.box(X, h * 0.52, z, 7, h * 1.04, d + 0.32, tile)
        m.box(X, h, z, 7.5, 0.463, d + 0.95, cream)
        for (let i = -1; i <= 1; i++)
          m.box(
            X + i * 1.82,
            h - 2.1,
            z + d * 0.5 + 0.211,
            1.195,
            2.15,
            0.109,
            blue,
          )
        const peak = [X, h + 4.1, z + d * 0.5 - 3.2]
        for (let j = 0; j < 4; j++) {
          const p = (i) => [
            X + 5.43 * Math.sin((i * tau) / 4 + Math.PI / 4),
            h + 0.12,
            z + d * 0.5 - 3.2 + 5.43 * Math.cos((i * tau) / 4 + Math.PI / 4),
          ]
          m.tri(p(j), p(j + 1), peak, red)
        }
        m.pole(peak, [X, h + 6.55, peak[2]], 0.052, 0.041, iron)
        m.tri(
          [X, h + 6.54, peak[2]],
          [X + 1.88, h + 6.12, peak[2] - 0.31],
          [X, h + 5.66, peak[2]],
          gold,
        )
      }
    }
  }
}

function rotunda(m, b, sign, park) {
  const { x, z, radius: r, name } = park.config.rotunda
  const N = 28
  const p = (i, h, d = r) => [
    x + Math.sin((i * tau) / N) * d,
    h,
    z + Math.cos((i * tau) / N) * d,
  ]
  for (let i = 0; i < N; i++) {
    m.pole(p(i, 0), p(i, 6.04), 0.165, 0.112, cream, 8)
    const panel = (y0, y1, d0, d1, tone) =>
      m.quad(
        p(i, y0, d0),
        p(i + 1, y0, d0),
        p(i + 1, y1, d1),
        p(i, y1, d1),
        tone,
      )
    panel(0, 0.925, r, r, blue)
    panel(0.925, 4.971, r - 0.45, r - 0.45, 0x664a3d)
    panel(4.97, 5.69, r, r, red)
    panel(5.69, 9.55, r + 0.71, r * 0.49, i % 2 ? 0xb63828 : 0xc94e32)
    panel(9.55, 10.98, r * 0.49, r * 0.49, blue)
    panel(10.98, 14.6, r * 0.535, 0.034, red)
    m.pole(p(i, 5.69, r + 0.71), p(i, 9.55, r * 0.49), 0.103, 0.109, cream, 4)
    for (let j = 0; j < 3; j++)
      b.box(...p(i + j / 3, 5.12, r + 0.08), 0.158, 0.153, 0.145, gold)
    m.pole(p(i, 1.1, r - 0.23), p(i, 4.91, r - 0.23), 0.026, 0.025, brass, 4)
  }
  m.pole([x, 14, z], [x, 17.78, z], 0.078, 0.048, iron)
  m.tri([x, 17.75, z], [x + 3.15, 17.15, z + 0.39], [x, 16.5, z], red)
  sign(name, x, 5.36, z + r + 0.137, 10.9, 1.89, red)
}

export function boardwalk(group, park, low = false) {
  const m = new Batch(),
    b = new Batch()
  const { sign, flush } = lettering(group, park.config)
  arcades(m, b, sign, park.config, low)
  rotunda(m, b, sign, park)
  station(m, b, sign, park, low)
  const update = rides(group, m, b, park, low)
  flush()
  m.mesh(group, solid).name = 'Boardwalk timber and arcades'
  b.mesh(group, light, false).name = 'Fairground bulbs'
  update(0)
  return update
}
