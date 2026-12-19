// Original metric construction details. The pier, shop and terrace all
// submit into the same opaque and window batches. +Z faces the ocean.
import * as T from 'three'
import { paint, plane, rand, tau } from './geometry'
import { buildings, nighttime } from './environment'
import { seaWind } from './weather'
import { shore, offshore, entrance, gatePosts, picnic } from './pierLayout'

const white = 0xf4f3eb,
  cream = 0xe4dfd2,
  zinc = 0x474c4c,
  green = 0x456860,
  brass = 0xaf8745,
  blue = 0x16376e,
  wood = 0x956646,
  shadow = 0x313640,
  joint = 0x979891,
  sides = [-1, 1]
// Orient a set of construction details once for each face. Distances in
// the third coordinate grow outward, including on the return walls.
function wall(m, glass, x, z, axis, side) {
  const face = (u, y, d = 0) =>
    axis === 'x' ? [x + d * side, y, z + u] : [x + u, y, z + d * side]
  const box = (u, y, d, w, h, b, c) =>
    m.box(...face(u, y, d), axis === 'x' ? b : w, h, axis === 'x' ? w : b, c)
  const line = (u, v, y, d, r, c) =>
    m.quad(
      face(u, y - r, d),
      face(v, y - r, d),
      face(v, y + r, d),
      face(u, y + r, d),
      c,
    )
  const window = (u, y, w, h, count = 2, diagonal = false) => {
    const a = u - w / 2,
      b = u + w / 2,
      top = y + h / 2,
      base = y - h / 2
    const pane = (l, r, t, k, d, c, batch) =>
      batch.quad(face(l, k, d), face(r, k, d), face(r, t, d), face(l, t, d), c)
    pane(a - 0.067, b + 0.067, top + 0.065, base - 0.063, 0.029, shadow, m)
    pane(a, b, top, base, 0.037, white, glass)
    // The wall hides the backs and joints of the rails. Draw just the
    // three exposed faces of each rib, keeping the sills fully modelled.
    const rib = (l, r, low, high, isPost) => {
      pane(l, r, high, low, 0.119, white, m)
      for (const k of sides) {
        const s = k === 1
        const x = s ? r : l,
          y = s ? high : low
        const point = (end, d) =>
          isPost ? face(x, end ? high : low, d) : face(end ? r : l, y, d)
        m.quad(
          point(false, 0.037),
          point(false, 0.119),
          point(true, 0.119),
          point(true, 0.037),
          cream,
        )
      }
    }
    for (let i = 0; i <= count; i++)
      rib(
        a + (i * w) / count - 0.029,
        a + (i * w) / count + 0.029,
        base - 0.041,
        top + 0.041,
        true,
      )
    for (const j of [base, base + h * 0.7, top])
      rib(a - 0.052, b + 0.052, j - 0.03, j + 0.03, false)
    box(u, base - 0.075, 0.086, w + 0.215, 0.073, 0.214, cream)
    line(a - 0.12, b + 0.12, base - 0.138, 0.031, 0.029, joint)
    if (diagonal)
      for (let i = 0; i < count; i++)
        for (const sign of sides) {
          const p = a + ((i + 0.5) * w) / count
          for (const k of [0, 1])
            m.pole(
              face(p + (sign * 0.5 * w) / count, base + h * 0.35 * k, 0.11),
              face(
                p - (sign * 0.5 * w) / count,
                base + h * 0.35 * (k + 1),
                0.11,
              ),
              0.019,
              0.019,
              white,
              4,
            )
        }
  }
  const port = (u, h, r, decor = false) => {
    const p = (i, d, k = 1) =>
      face(
        u + Math.cos((i * tau) / 20) * r * k,
        h + Math.sin((i * tau) / 20) * r * k,
        d,
      )
    for (let i = 0; i < 20; i++) {
      m.tri(
        face(u, h, 0.027),
        p(i, 0.027),
        p(i + 1, 0.027),
        i < 10 ? shadow : 0x385368,
      )
      m.quad(
        p(i, 0.04),
        p(i + 1, 0.04),
        p(i + 1, 0.04, 1.15),
        p(i, 0.04, 1.15),
        decor ? joint : zinc,
      )
    }
    if (decor)
      for (const s of sides)
        for (const t of sides) {
          const point = (i, f) =>
            face(
              u + s * r * (1 - f * Math.cos((i * Math.PI) / 16)),
              h + t * r * (1 - f * Math.sin((i * Math.PI) / 16)),
              0.061,
            )
          for (let i = 0; i < 8; i++)
            m.quad(
              point(i, 0.9),
              point(i + 1, 0.9),
              point(i + 1, 1.13),
              point(i, 1.13),
              white,
            )
        }
  }
  return { face, box, line, window, port }
}
// Chamfered wall, cornice, hipped roof and trim share the same section.
function octagon(m, x, z, w, d, cut) {
  const half = w / 2,
    l = d / 2
  const outline = [
    [-half + cut, -l],
    [half - cut, -l],
    [half, -l + cut],
    [half, l - cut],
    [half - cut, l],
    [-half + cut, l],
    [-half, l - cut],
    [-half, -l + cut],
  ]
  const point = (i, y, k) => [
    x + outline[i % 8][0] * k,
    y,
    z + outline[i % 8][1] * k,
  ]
  return (bottom, top, a, b, col, seams = 0) => {
    for (let i = 0; i < 8; i++) {
      const p = point(i, bottom, a),
        q = point(i + 1, bottom, a),
        r = point(i + 1, top, b),
        s = point(i, top, b)
      m.quad(p, q, r, s, col)
      if (seams) {
        m.pole(p, s, seams * 1.2, seams, col, 5)
        const n = Math.ceil(Math.hypot(p[0] - q[0], p[2] - q[2]) / (seams * 11))
        for (let j = 1; j < n; j++) {
          const t = j / n
          const at = (v, w) => [
            v[0] + (w[0] - v[0]) * t,
            v[1] + 0.013,
            v[2] + (w[2] - v[2]) * t,
          ]
          m.pole(at(p, q), at(s, r), seams, seams * 0.46, col, 4)
        }
      }
    }
  }
}
function finial(m, x, z, y, size) {
  const ring = (h, k, a, b, col) =>
    m.pole(
      [x, y + h * size, z],
      [x, y + k * size, z],
      size * a,
      size * b,
      col,
      8,
    )
  ring(0, 0.36, 0.163, 0.163, green)
  ring(0.33, 0.39, 0.18, 0.18, zinc)
  ring(0.37, 0.91, 0.174, 0.018, green)
  ring(0.91, 1, 0.045, 0.015, brass)
}
function vent(m, x, y, z, s) {
  m.box(x, y + 0.38 * s, z, 0.64 * s, 0.86 * s, 0.64 * s, green)
  for (let i = 0; i < 5; i++)
    m.box(
      x,
      y + (0.2 + i * 0.117) * s,
      z,
      0.687 * s,
      0.049 * s,
      0.687 * s,
      shadow,
    )
  m.pole(
    [x, y + 0.8 * s, z],
    [x, y + 1.33 * s, z],
    0.624 * s,
    0.102 * s,
    green,
    4,
  )
  finial(m, x, z, y + 1.26 * s, s * 0.58)
}
function rail(m, x, y, z, axis, n, w) {
  const a = wall(m, null, x, z, axis, 1)
  for (let j = 0; j <= n; j++)
    a.box((j / n - 0.5) * w, y + 0.537, 0, 0.102, 1.092, 0.105, white)
  for (const h of [0.21, 0.483, 0.75, 1.025])
    a.box(0, y + h, 0, w + 0.09, 0.139, 0.097, white)
  a.box(0, y + 1.114, 0, w + 0.139, 0.05, 0.159, cream)
}
// One copy of each sign per loaded place, retained across streaming.
const labels = new Map()
function lettering(dock, text, x, y, z, w, h, angle = 0) {
  const key = JSON.stringify(text)
  if (!labels.has(key)) {
    const deco = Array.isArray(text)
    const map = paint(deco ? 1536 : 768, deco ? 456 : 174, (c, W, H) => {
      c.textAlign = 'center'
      const rng = rand(1821)
      if (deco) {
        // Stepped sheet-metal cabinet with rolled upper corners.
        c.beginPath()
        c.moveTo(9, H - 9)
        c.lineTo(9, 153)
        c.lineTo(289, 153)
        c.arcTo(289, 9, 359, 9, 70)
        c.lineTo(W - 359, 9)
        c.arcTo(W - 289, 9, W - 289, 79, 70)
        c.lineTo(W - 289, 153)
        c.lineTo(W - 9, 153)
        c.lineTo(W - 9, H - 9)
        c.closePath()
        const g = c.createLinearGradient(0, 0, 0, H)
        g.addColorStop(0, '#3474aa')
        g.addColorStop(0.65, '#245590')
        g.addColorStop(1, '#203f73')
        c.fillStyle = g
        c.fill()
        c.strokeStyle = '#b4cbd0'
        c.lineWidth = 11
        c.stroke()
        c.clip()
        for (let j = 0; j < 1800; j++) {
          c.fillStyle = j % 2 ? '#14344a18' : '#bed7df0e'
          c.fillRect(rng() * W, rng() * H, 1 + rng() * 4, rng() * 34)
        }
        for (let j = 0; j < 3; j++) {
          c.font = 'bold ' + [180, 125, 86][j] + 'px sans-serif'
          const str = text[j].split('').join(j ? ' ' : ' ')
          const y = [151, 298, 415][j],
            width = [841, 1445, 1450][j]
          c.fillStyle = '#122b49'
          c.fillText(str, W / 2 + 3, y + 5, width)
          c.fillStyle = '#fff9de'
          c.fillText(str, W / 2, y, width)
          c.lineWidth = 2
          c.strokeStyle = '#d4d3be'
          c.strokeText(str, W / 2, y, width)
        }
      } else {
        c.fillStyle = '#172b3d'
        c.fillRect(0, 0, W, H)
        c.fillStyle = '#f0f1ec'
        c.fillRect(12, 12, W - 24, H - 24)
        c.font = 'bold 104px sans-serif'
        c.fillStyle = '#152c40'
        c.fillText(text, W / 2, 123, W - 58)
      }
    })
    const material = new T.MeshLambertMaterial({ map, alphaTest: 0.48 })
    material.onBeforeCompile = (s) => {
      s.uniforms.dark = nighttime
      s.fragmentShader =
        'uniform float dark;\n' +
        s.fragmentShader.replace(
          '#include <opaque_fragment>',
          `
    vec3 enamel = diffuseColor.rgb;
    outgoingLight += enamel * (.08+dark*(.32+smoothstep(.3,.72,enamel.r)*1.37))*vec3(.77,.945,1.);
    #include <opaque_fragment>`,
        )
    }
    labels.set(key, material)
  }
  plane(dock, labels.get(key), x, y, z, w, h, angle)
}
function entry(m, dock, gate, posts) {
  const { z, half, height: h, text } = gate
  for (const post of posts) {
    const x = post.x
    m.pole([x, 0, z], [x, h + 0.22, z], 0.108, 0.092, cream, 12)
    m.box(x, 0.062, z, 0.366, 0.12, 0.337, zinc)
    for (const y of [0.19, 0.25, 1.08, h - 0.09])
      m.pole([x, y, z], [x, y + 0.055, z], 0.126, 0.126, white, 10)
  }
  const width = half * 2 + 1.23
  m.box(0, h + 0.674, z, width - 0.09, 1.294, 0.185, blue)
  m.box(0, h + 1.72, z, width * 0.568, 0.826, 0.188, blue)
  for (const y of [h + 0.039, h + 1.36])
    m.box(0, y, z, width - 0.09, 0.05, 0.225, zinc)
  for (const side of sides)
    lettering(
      dock,
      text,
      0,
      h + 1.324,
      z + side * 0.123,
      width,
      2.66,
      side > 0 ? 0 : Math.PI,
    )
}
// Low restaurant with a clipped terracotta lookout and a lower porch.
function restaurant(dock, m, g, { x, z, width: w, depth: d, label }) {
  const f = z - d / 2,
    b = z + d / 2
  m.box(x, 1.76, z, w, 3.52, d, white)
  for (const s of sides) {
    const edge = x + (s * w) / 2
    const a = wall(m, g, edge, z, 'x', s)
    for (let i = -3; i <= 3; i++)
      a.window(i * 1.815, 1.78, 1.561, 2.04, 2, i === 0)
    for (const y of [0.15, 0.536, 3.14, 3.39])
      a.box(0, y, 0.069, d, 0.132, 0.121, y < 0.3 ? joint : white)
    for (let j = -6; j <= 6; j++)
      a.box(j, 3.19, 0.216, 0.079, 0.161, 0.51, cream)
    const e = edge + 0.48 * s
    m.quad(
      [x, 5.09, f - 0.47],
      [e, 3.48, f - 0.47],
      [e, 3.48, b + 0.47],
      [x, 5.09, b + 0.47],
      0x767b7b,
    )
    m.box(e, 3.425, z, 0.131, 0.175, d + 0.94, white)
    for (const u of [-d / 2, d / 2]) {
      const face = z + u
      m.tri([edge, 3.48, face], [x, 5.07, face], [x, 3.48, face], white)
      m.pole(
        [e, 3.502, face + 0.452 * Math.sign(u)],
        [x, 5.103, face + 0.452 * Math.sign(u)],
        0.088,
        0.088,
        white,
        4,
      )
    }
    const v = z + (s * d) / 2
    const end = wall(m, g, x, v, 'z', s)
    for (let j = -2; j <= 2; j++)
      end.window(j * 1.625, 1.78, 1.431, 2.075, 2, !j)
    for (let i = 1; i <= 7; i++)
      end.line(
        -w / 2 + i * 0.48,
        w / 2 - i * 0.48,
        3.4 + i * 0.184,
        0.017,
        0.009,
        0xc6c5bf,
      )
    lettering(
      dock,
      label,
      x,
      3.885,
      v + 0.061 * s,
      3.124,
      0.69,
      s > 0 ? 0 : Math.PI,
    )
    m.quad(
      [x - 3.79, 3.362, v],
      [x + 3.79, 3.362, v],
      [x + 3.79, 2.967, v + s * 1.15],
      [x - 3.79, 2.967, v + s * 1.15],
      zinc,
    )
    end.box(0, 2.949, 1.15, 7.68, 0.172, 0.129, white)
    for (const t of sides)
      m.pole(
        end.face(t * 3.61, 2.21, 0.105),
        end.face(t * 3.61, 2.91, 1.131),
        0.062,
        0.062,
        cream,
        4,
      )
  }
  m.box(x, 5.096, z, 0.188, 0.091, d + 1, zinc)
  vent(m, x, 5.05, z, 1.02)
}
function lookout(m, g, x, z) {
  const h = 7.16
  const band = octagon(m, x, z, 3.46, 3.57, 0.55)
  band(2.78, h, 1, 1, white)
  band(h - 1.64, h - 1.47, 1.061, 1, cream)
  band(h - 0.15, h - 0.024, 1, 1.061, 0xe3ded1)
  band(h - 0.024, h + 0.07, 1.063, 1.063, white)
  for (const s of sides) {
    wall(m, g, x, z + s * 1.785, 'z', s).port(0, h - 0.832, 0.425, true)
    wall(m, g, x + s * 1.73, z, 'x', s).port(0, h - 0.832, 0.425, true)
  }
  const rng = rand(95)
  const terracotta = [0xb25232, 0xce714b, 0x974329, 0xb45f39, 0x8a3c2b]
  // Fluted courses, alternating sun-bleached caps and darker valleys.
  band(h + 0.07, h + 0.959, 1.13, 0.05, 0x74332a)
  for (const axis of ['x', 'z']) {
    for (const s of sides) {
      const face = wall(m, g, x, z, axis, s)
      for (let k = -7; k <= 7; k++) {
        const u = k * 0.174
        const rise = 0.86 * (1 - Math.abs(u) * 0.54)
        const e = axis === 'x' ? 1.978 : 2.033
        const pt = (t) => face.face(u, h + 0.09 + rise * t, e - rise * 2.09 * t)
        m.pole(
          pt(0),
          pt(1),
          0.088,
          0.071,
          terracotta[Math.floor(rng() * terracotta.length)],
          6,
        )
      }
    }
  }
  finial(m, x, z, h + 0.881, 0.927)
}
function cabana(dock, m, g, { x, z, width: w, depth: d, label }) {
  const a = z - d / 2,
    b = z + d / 2
  const rng = rand(550)
  const roof = 3.17
  m.box(x, roof, z, w + 0.303, 0.19, d + 0.377, white)
  m.box(x, roof + 0.128, z, w + 0.348, 0.079, d + 0.401, zinc)
  m.box(x, 1.5, z + 1.05, w, 3, d - 2.1, cream)
  m.box(x, 1.495, a + 2.049, w, 2.99, 0.068, shadow)
  lookout(m, g, x - 2.59, z - 0.424)
  for (const s of sides) {
    const e = x + s * (w * 0.5 - 0.08)
    m.box(e, 1.53, a + 1.08, 0.16, 3.06, 2.169, white)
    const side = wall(m, g, x + (s * w) / 2, z, 'x', s)
    for (let i = 0; i < 3; i++)
      side.window(-1.978 + i * 2.02, 1.724, 1.828, 2.09)
    side.box(0, 0.353, 0.061, d, 0.665, 0.11, blue)
  }
  // The watch room sits back from a short red tile lean-to.
  const tx = x - 2.59
  m.quad(
    [tx - 1.62, 4.73, a + 1.57],
    [tx + 1.62, 4.73, a + 1.57],
    [tx + 1.62, 3.38, a - 0.153],
    [tx - 1.62, 3.38, a - 0.153],
    0x9c4933,
  )
  m.box(tx, 3.342, a + 0.014, 3.26, 0.199, 0.321, white)
  for (let j = -9; j <= 9; j++) {
    const dx = tx + j * 0.172
    m.pole(
      [dx, 3.396, a - 0.154],
      [dx, 4.753, a + 1.577],
      0.081,
      0.081,
      [0xb95437, 0x994630, 0xc2663d][(j + 9) % 3],
      6,
    )
  }
  for (const t of sides)
    m.tri(
      [tx + t * 1.62, 3.38, a - 0.145],
      [tx + t * 1.62, 4.73, a + 1.568],
      [tx + t * 1.62, 3.38, a + 1.568],
      cream,
    )
  const beach = wall(m, g, x, b, 'z', 1)
  beach.box(0, 0.45, 0.1, w, 0.89, 0.16, white)
  for (const i of [-1, 0, 1]) beach.window(i * 2.654, 1.923, 2.46, 2.13)
  const face = wall(m, g, x, a, 'z', -1)
  // Recessed display bay, striped canvas, tie rods and folded parasols.
  for (let i = 0; i < 31; i++) {
    const strip = w / 31
    const u = (i - 15) * strip
    face.box(u, 2.889, 0.018, strip, 0.474, 0.157, i % 2 ? white : blue)
    face.box(u, 3.072, 0.091, strip, 0.074, 0.123, i % 2 ? cream : blue)
    if (Math.abs(i - 15) > 9)
      face.box(u, 1.315, 0.019, strip, 2.666, 0.156, i % 2 ? white : blue)
  }
  for (const u of [-2.78, 0, 2.78]) {
    face.box(u, 1.316, 0.014, 0.142, 2.645, 0.17, white)
    face.box(u, 0.261, 0.014, 0.197, 0.534, 0.21, blue)
    for (const v of [0.607, 2.422])
      face.box(u, v, 0.015, 0.181, 0.046, 0.184, zinc)
  }
  for (const s of sides) {
    for (let j = 0; j < 3; j++) {
      const u = s * (3.188 + j * 0.476)
      const tint = j === 1 ? 0xe6e4d4 : 0xabcad7
      m.pole(
        face.face(u, 0.181, 0.091),
        face.face(u, 2.42, 0.091),
        0.212,
        0.051,
        tint,
        7,
      )
      for (const y of [0.667, 1.164])
        m.pole(
          face.face(u, y, 0.091),
          face.face(u, y + 0.066, 0.091),
          0.185,
          0.169,
          blue,
          7,
        )
    }
    // Float rings and small beach goods below the chalkboard.
    const u = s * 1.97
    for (let j = 0; j < 16; j++) {
      const point = (i) =>
        face.face(
          u + 0.292 * Math.sin((i * tau) / 16),
          2.858 + 0.292 * Math.cos((i * tau) / 16),
          0.19,
        )
      m.pole(
        point(j),
        point(j + 1),
        0.074,
        0.074,
        j % 4 === 0 ? 0xc8bba9 : white,
        5,
      )
    }
    for (const shelf of [0.46, 1.18, 1.907]) {
      face.box(s * 1.69, shelf, -1.614, 2.69, 0.063, 0.59, wood)
      for (let j = 0; j < 8; j++) {
        const u = s * (0.62 + j * 0.294)
        face.box(
          u,
          shelf + 0.165,
          -1.562,
          0.232,
          0.243 + rng() * 0.169,
          0.235,
          [blue, white, 0x4b96ab, 0xc98257][j % 4],
        )
      }
    }
    face.box(s * 1.417, 0.495, -0.274, 2.41, 0.96, 0.556, 0x285072)
    face.box(s * 1.417, 1.009, -0.279, 2.52, 0.087, 0.722, cream)
    for (let j = 0; j < 9; j++) {
      const p = s * (0.388 + j * 0.24)
      const tint = [0x3478ad, 0x109ca3, 0x63bcc7, 0xd2ae67][j % 4]
      m.pole(
        face.face(p, 1.05, -0.172),
        face.face(p, 1.302, -0.172),
        0.072,
        0.104,
        tint,
        7,
      )
      m.pole(
        face.face(p, 1.295, -0.172),
        face.face(p, 1.338, -0.172),
        0.109,
        0.111,
        white,
        7,
      )
    }
  }
  lettering(
    dock,
    label.toUpperCase(),
    x,
    2.763,
    a - 0.128,
    2.937,
    0.422,
    Math.PI,
  )
}
function court(m, g, { x, z, width: w, depth: d }) {
  const edge = w * 0.5 - 0.102
  for (const s of sides) {
    const a = wall(m, g, x + s * edge, z, 'x', s)
    rail(m, x + s * edge, 0.01, z, 'x', 12, d)
    for (let i = -2; i <= 2; i++) {
      const q = i * (d - 0.191) * 0.25
      a.box(q, 1.622, 0, 0.145, 3.244, 0.145, white)
      for (const t of sides) {
        if (Math.abs(q + t * 0.58) >= d * 0.5) continue
        m.pole(
          a.face(q, 2.611, 0),
          a.face(q + t * 0.58, 3.159, 0),
          0.065,
          0.065,
          white,
          4,
        )
      }
    }
    a.box(0, 3.144, 0, d, 0.223, 0.172, white)
    // Low linen parasols, small tables and open café chairs.
    for (const j of sides) {
      const u = x + s * 2.23,
        v = z + j * 1.96
      m.pole([u, 0.001, v], [u, 2.794, v], 0.039, 0.033, wood)
      m.pole([u, 0.741, v], [u, 0.786, v], 0.777, 0.787, wood, 14)
      m.pole([u, 0.786, v], [u, 0.797, v], 0.787, 0, 0xbd996f, 14)
      m.pole([u, 2.223, v], [u, 2.789, v], 1.642, 0.099, white, 8)
      m.pole([u, 2.115, v], [u, 2.225, v], 1.643, 1.642, cream, 8)
      for (const t of sides) {
        m.box(u, 0.426, v + t * 1.046, 0.482, 0.067, 0.46, wood)
        m.box(u, 0.724, v + t * 1.26, 0.483, 0.391, 0.052, zinc)
        for (const p of sides)
          m.box(u + p * 0.184, 0.207, v + t * 1.046, 0.047, 0.413, 0.397, zinc)
      }
    }
  }
  rail(m, x, 0.012, z + d * 0.5, 'z', 11, w - 0.229)
  for (let j = -8; j <= 8; j++)
    m.box(x, 3.314, z + j * 0.477, w + 0.387, 0.13, 0.109, white)
  for (const side of sides) {
    m.box(x, 3.113, z + (side * d) / 2, w + 0.135, 0.168, 0.16, white)
    for (const t of sides)
      m.pole(
        [x + t * edge, 2.49, z + (side * d) / 2],
        [x + t * (edge - 0.641), 3.121, z + (side * d) / 2],
        0.067,
        0.067,
        white,
        4,
      )
  }
}
function pavilion(m, g, { x, z, width: w, depth: d, counter }) {
  const s = Math.sign(x)
  // The recessed bar fits into the existing counter's return walls.
  if (counter) {
    m.box(x + 1.5 * s, 2.355, z, w - 3, 4.71, d, white)
    for (const end of sides)
      m.box(
        x - s * (w * 0.5 - 1.5),
        2.355,
        z + end * (d * 0.25 + 1.5),
        3,
        4.71,
        (d - 6) * 0.5,
        white,
      )
    m.box(x - s * (w * 0.5 - 1.5), 4.402, z, 3, 0.616, 6, white)
  } else m.box(x, 2.355, z, w, 4.71, d, white)
  for (const end of sides) {
    const v = z + d * 0.5 * end
    const face = wall(m, g, x, v, 'z', end)
    for (let j = -2; j <= 2; j++)
      face.window(j * 1.685, 1.933, 1.53, 2.159, 2, j === 0)
    for (const h of [3.71, 4.675]) face.box(0, h, 0.073, w, 0.112, 0.109, cream)
    for (let j = -4; j <= 4; j++)
      face.box(j, 4.191, 0.029, 0.027, 0.932, 0.05, 0xcacbc7)
    rail(m, x, 4.957, v + end * 0.369, 'z', 10, w + 0.71)
  }
  const u = x + s * w * 0.5
  const outer = wall(m, g, u, z, 'x', s)
  for (let j = -4; j <= 4; j++) outer.window(j * 1.779, 1.891, 1.547, 2.173)
  for (const side of sides)
    rail(m, x + side * (w * 0.5 + 0.368), 4.966, z, 'x', 14, d + 0.65)
  for (const [y, over, h, tint] of [
    [4.766, 0.682, 0.138, zinc],
    [4.868, 0.943, 0.16, white],
    [4.959, 0.87, 0.05, joint],
  ])
    m.box(x, y, z, w + over, h, d + over, tint)
  // Photographed paired upper pavilions with clipped corners, broad front
  // glazing, portholes and low hipped standing-seam roofs.
  const tw = w - 0.847,
    td = d * 0.715,
    cut = 1.21,
    top = 7.627
  const tower = octagon(m, x, z, tw, td, cut)
  tower(4.971, top, 1, 1, white)
  tower(top - 0.166, top - 0.04, 1.019, 1.031, cream)
  tower(top - 0.036, top + 0.058, 1.063, 1.063, zinc)
  tower(top + 0.058, top + 1.648, 1.063, 0.089, 0xa89c8a, 0.029)
  for (const side of sides) {
    const face = wall(m, g, x, z + side * td * 0.5, 'z', side)
    face.window(0, 6.457, 3.409, 1.32, 5)
    for (const k of sides) face.port(k * 2.544, 6.581, 0.267)
    const sidewall = wall(m, g, x + side * tw * 0.5, z, 'x', side)
    for (let j = -1; j <= 1; j++)
      sidewall.window(j * 2.404, 6.44, 1.937, 1.308, 3)
  }
  m.box(x, top + 1.632, z, 0.867, 0.075, 1.132, zinc)
  vent(m, x, top + 1.541, z, 1.05)
}
// The real connecting gallery ties the two upper decks together.
function gallery(m, a, b) {
  const left = a.x + a.width / 2,
    right = b.x - b.width / 2
  const w = right - left,
    x = (left + right) * 0.5,
    z = a.z - a.depth / 2 + 1.84
  m.box(x, 4.801, z, w, 0.283, 2.133, cream)
  for (const side of sides) {
    m.box(x, 4.718, z + side * 0.968, w, 0.27, 0.156, white)
    rail(m, x, 4.956, z + side * 0.951, 'z', 8, w)
  }
  for (let k = -3; k <= 3; k++)
    m.box(x + k, 4.57, z, 0.098, 0.217, 2.208, white)
  m.pole([x, 4.917, z], [x, 9.92, z], 0.06, 0.038, white)
  finial(m, x, z, 9.82, 0.37)
  return [x, 9.02, z]
}
let stars
export function pennant(dock, at) {
  if (!stars) {
    const map = paint(380, 200, (c, w, h) => {
      c.fillStyle = '#fff8ee'
      c.fillRect(0, 0, w, h)
      c.fillStyle = '#af2937'
      for (let i = 0; i < 13; i += 2) c.fillRect(0, (i * h) / 13, w, h / 13)
      c.fillStyle = '#243e63'
      c.fillRect(w * 0.6, 0, w * 0.4, (h * 7) / 13)
      c.fillStyle = '#fff8ee'
      for (let i = 0; i < 9; i++)
        for (let j = 0; j < 6 - (i % 2); j++) {
          c.beginPath()
          c.arc(
            w * 0.6 + ((j + 0.5 + (i % 2) * 0.5) * w * 0.4) / 6,
            ((i + 1) * h * 7) / 130,
            3,
            0,
            tau,
          )
          c.fill()
        }
    })
    stars = new T.MeshLambertMaterial({ map, side: T.DoubleSide })
  }
  const cloth = new T.PlaneGeometry(2.48, 1.31, 14, 4)
  const flag = new T.Mesh(cloth, stars)
  dock.add(flag)
  flag.position.set(...at)
  const points = cloth.attributes.position
  const rest = points.array.slice()
  points.setUsage(T.DynamicDrawUsage)
  return (t) => {
    const gust = 0.19 + 0.1 * seaWind.value + 0.044 * Math.cos(t * 1.8)
    for (let i = 0; i < points.count; i++) {
      const u = (1.24 - rest[i * 3]) / 2.48
      const v = rest[i * 3 + 1]
      const phase = u * 8.7 + v * 0.6 - t * 5.38
      points.setXYZ(
        i,
        -2.31 * u,
        v - u * (0.232 + 0.097 * Math.sin(phase)),
        u * (0.71 + gust * Math.sin(phase) * 1.65),
      )
    }
    points.needsUpdate = true
    cloth.computeVertexNormals()
  }
}
export function* buildPierFronts(dock, m, glass) {
  entry(m, dock, entrance, gatePosts)
  const kit = {
    gable: restaurant,
    shop: cabana,
    pergola: (_, m, g, a) => court(m, g, a),
    pavilion: (_, m, g, a) => pavilion(m, g, a),
  }
  for (const house of [...shore, ...offshore]) {
    yield
    kit[house.type](dock, m, glass, house)
  }
  for (const setting of picnic) picnicTable(m, setting)
  return pennant(dock, gallery(m, ...offshore))
}

// The load-bearing frame under the public boardwalk. Longitudinal joists,
// crosscaps, centreline piles and alternating diagonal braces.
export function buildBents(m, lo, hi, w) {
  const half = Math.round(w / 0.92)
  for (let i = -half; i <= half; i++)
    m.box(
      ((w - 0.31) * i) / half,
      -0.51,
      (lo + hi) * 0.5,
      0.127,
      0.247,
      hi - lo,
      0x715644,
    )
  for (let z = lo; z < hi; z += 5) {
    m.box(0, -0.727, z, w * 2 + 0.08, 0.238, 0.311, 0x705847)
    const n = w > 10 ? 6 : 2
    for (let i = 1; i < n; i++) {
      const x = w * ((2 * i) / n - 1)
      m.pole([x, -8.56, z], [x, -0.791, z], 0.243, 0.213, 0x433327, 7)
    }
    for (const side of sides) {
      const sx = side * ((z - lo) % 10 === 0 ? 1 : -1)
      m.pole(
        [sx * (w - 0.125), -0.741, z + 0.227],
        [0, -2.051, z + 0.227],
        0.109,
        0.109,
        0x654b39,
        4,
      )
    }
  }
}
export function railLight(m, x, z, side) {
  const p = (k) => [x - side * k, 0.724, z]
  m.pole(p(0.096), p(0.157), 0.166, 0.176, 0xb5b5a9, 12)
  m.pole(p(0.157), p(0.214), 0.139, 0.08, 0xdba475, 12)
  m.pole(p(0.214), p(0.224), 0.084, 0, 0xdba475, 10)
  m.box(x - side * 0.217, 0.724, z, 0.026, 0.024, 0.295, white)
  m.box(x - side * 0.221, 0.724, z, 0.023, 0.294, 0.022, white)
}
let blueBench
export function pierBench(mesh) {
  if (!blueBench) {
    blueBench = mesh.material.clone()
    blueBench.onBeforeCompile = (shader) => {
      shader.vertexShader =
        'varying vec3 seat;\n' +
        shader.vertexShader.replace(
          '#include <begin_vertex>',
          '#include <begin_vertex>\n seat=position;',
        )
      shader.fragmentShader =
        'varying vec3 seat;\n' +
        shader.fragmentShader.replace(
          '#include <map_fragment>',
          `
     #include <map_fragment>
     float pigment=clamp(diffuseColor.r*1.8+diffuseColor.g*.3,.13,1.);
     float support=max(step(.49,abs(seat.x)),1.-step(.364,seat.y));
     vec3 paint=mix(vec3(.027,.092,.191),vec3(.823,.752,.626),support);
     diffuseColor.rgb=mix(diffuseColor.rgb,paint*pigment,.92);
    `,
        )
    }
  }
  mesh.castShadow = true
  mesh.material = blueBench
}

// Preserve the shared coastal stucco and night response. A single extra
// sample of the existing CC0 timber scan breaks up flat painted corners
// and follows the direction of the grain on the white horizontal boards.
let enamel
export function pierPaint(scan) {
  if (enamel) return enamel
  enamel = buildings.clone()
  enamel.onBeforeCompile = (shader) => {
    buildings.onBeforeCompile(shader)
    shader.uniforms.pierWood = { value: scan.map }
    shader.vertexShader =
      'varying vec2 woodUv;\n' +
      shader.vertexShader.replace(
        '#include <begin_vertex>',
        `
    #include <begin_vertex>
    vec3 axes=abs(normal);
    float vertical=axes.y<.75?1.:0.;
    float along=axes.x>axes.z?position.z:position.x;
    woodUv=mix(position.xz,vec2(position.y,along),vertical)*vec2(.813,.467);
   `,
      )
    shader.fragmentShader =
      'uniform sampler2D pierWood; varying vec2 woodUv;\n' +
      shader.fragmentShader.replace(
        '#include <opaque_fragment>',
        `
     float grain=texture2D(pierWood,woodUv).r;
     float pale=smoothstep(.35,.72,vColor.b);
     float height=facade.y;
     float widthAA=fwidth(height)*5.;
     float lap=smoothstep(.04,.07+widthAA,abs(fract(height*5.)-.5));
     float shiplap=(1.-lap)*(1.-smoothstep(.04,.35,widthAA))*step(1.21,height)*pale;
     float weathered=.853+min(.264,grain*1.58);
     outgoingLight*=weathered*(1.-.22*shiplap);
     outgoingLight*=.62+.38*smoothstep(.0,.32,abs(height-4.87));
     outgoingLight+=diffuseColor.rgb*night*vec3(.15,.084,.037)*exp(-.39*pow(abs(height-1.95),2.));
     #include <opaque_fragment>
   `,
      )
  }
  return enamel
}

function picnicTable(m, { x, z, width, depth }) {
  const center = z - 0.362
  for (let i = -2; i <= 2; i++)
    m.box(
      x + 0.158 * i,
      0.763,
      center,
      0.15,
      0.078,
      depth - 0.79,
      i % 2 ? 0x805f49 : 0xa38060,
    )
  for (const s of sides) {
    const u = x + s * 0.687
    m.box(u, 0.431, center, 0.327, 0.076, depth - 0.79, wood)
    for (const t of sides)
      m.box(u, 0.211, center + 0.929 * t, 0.273, 0.419, 0.142, zinc)
    m.box(x, 0.376, center + s * 0.922, width * 0.37, 0.738, 0.163, wood)
  }
  const v = z + depth / 2 - 0.357
  m.pole([x, 0, v], [x, 0.647, v], 0.285, 0.226, zinc, 9)
  m.pole([x, 0.642, v], [x, 1.854, v], 0.054, 0.046, shadow, 8)
  m.pole([x, 1.854, v], [x, 2.122, v], 0.161, 0.174, 0xa99376, 12)
  m.pole([x, 2.147, v], [x, 2.258, v], 0.425, 0.135, shadow, 14)
  m.pole([x, 2.12, v], [x, 2.144, v], 0.423, 0.424, cream, 14)
}
