// The former fish works, packers' crossings and light station. Everything
// below is original geometry. Local datums and measured footprints in
// bayFootprint.js. The façade kit works in metres on either side of a street.
import * as T from 'three'
import { Batch, paint, tau } from './geometry.js'
import { buildings } from './environment.js'
import { paving } from './world.js'
import { StreetSurface, sidewalk } from './townPaving.js'
import { panes } from './glazing.js'
import { worldAt } from './boarding.js'
import { surfaces } from './surfaces.js'
import { pennant } from './pierKit.js'
import { lanternEye } from './lanternEye.js'
import { rowPlan as row, pinosPlan, bayFrames } from './bayFootprint.js'

const pi = Math.PI,
  half = pi / 2,
  sides = [-1, 1]
const ivory = 0xfff5df,
  plaster = 0xeeeade,
  red = 0xaa4038,
  iron = 0x2b3136,
  eave = 0x8d8680,
  zinc = 0x69727b,
  amber = 0xdba475,
  blue = 0x304c58
const lettering = [
  ['MONTEREY  CANNING  CO.'],
  ['MONTEREY'],
  ['CANNING COMPANY'],
  ['THE   CLEMENT   MONTEREY', '#f4eee2', '#554d46'],
  ['MONTEREY BAY AQUARIUM', '#1c2227'],
  ['PORTOLA\nS A R D I N E S', '#fffdf1', '#171b21'],
  ['THE OPEN SEA', '#fffbec', '#205674'],
  ['KELP FOREST', '#fffbec', '#346859'],
  ['CANNERY ROW', '#421413', '#f7dbad'],
  ['C O F F E E', '#ffe8bb', '#644431'],
  ['SALT   &   SURF', '#fce0b7', '#225157'],
  ['OYSTER  BAR', '#feefdf', '#752d2a'],
  ['P A C K I N G   H O U S E', '#ffefd4', '#232f3c'],
  ['1855', '#fcecc3', '#243c39'],
  ['MONTEREY BAY AQUARIUM', '#ffffff', '#174365'],
  ['SARDINE  HOUSE', '#faeccf', '#20344a'],
]
let ink
function signSheet() {
  if (!ink) {
    const map = paint(1024, 2048, (c, w) => {
      lettering.forEach(([label, fg = '#fff9e9', bg], i) => {
        const y = i * 128
        if (bg) {
          c.fillStyle = bg
          c.fillRect(0, y, w, 128)
          c.strokeStyle = fg
          c.lineWidth = 2
          c.strokeRect(11, y + 6, w - 22, 116)
        }
        const lines = label.split('\n')
        lines.forEach((line, j) => {
          c.save()
          c.fillStyle = fg
          c.font = '900 122px Arial,sans-serif'
          c.textAlign = 'center'
          c.textBaseline = 'middle'
          c.translate(512, y + ((j + 0.53) * 128) / lines.length)
          c.scale(951 / c.measureText(line).width, 1.08 / lines.length)
          c.fillText(line, 0, 0)
          c.restore()
        })
      })
    })
    ink = new T.MeshStandardMaterial({
      map,
      emissiveMap: map,
      emissive: new T.Color().setScalar(0.18),
      alphaTest: 0.32,
      roughness: 0.76,
    })
  }
  return ink
}
function kit(group, low) {
  const shell = new Batch(),
    fine = new Batch(),
    glass = new Batch(),
    scan = surfaces(),
    text = new Batch(),
    uv = []
  const face = (x, z, rad = 0) => {
    const c = Math.cos(rad),
      s = Math.sin(rad)
    const p = (u, y, v = 0) => [x + c * u + s * v, y, z - s * u + c * v]
    const box = (u, y, v, w, h, d, tone, m = shell) =>
      m.box(...p(u, y, v), w, h, d, tone, rad)
    const panel = (u, y, v, w, h, tone, m = shell) => {
      const l = u - w / 2,
        r = u + w / 2,
        a = y - h / 2,
        b = y + h / 2
      m.quad(p(l, a, v), p(r, a, v), p(r, b, v), p(l, b, v), tone)
    }
    const label = (u, y, v, w, h, index) => {
      panel(u, y, v, w, h, 0xffffff, text)
      const t = 1 - (index + 0.024) / 16,
        b = 1 - (index + 0.976) / 16
      uv.push(0.003, b, 0.997, b, 0.997, t, 0.003, b, 0.997, t, 0.003, t)
    }
    function sash(u, y, w, h, n = 4, k = 2, tone = ivory, v = 0, door = false) {
      panel(u, y, v + 0.021, w + 0.21, h + 0.19, tone)
      if (low) {
        n = Math.min(n, 3)
        k = Math.min(k, 2)
      }
      panel(u, y, v + 0.044, w, h, ivory, glass)
      // Build just the reveal and sill surfaces that are visible from the street.
      if (!low) {
        for (const sign of sides) {
          const edge = u + sign * w * 0.5
          panel(edge + sign * 0.042, y, v + 0.155, 0.084, h + 0.168, tone)
          fine.quad(
            p(edge, y - h / 2, v + 0.035),
            p(edge, y + h / 2, v + 0.035),
            p(edge, y + h / 2, v + 0.155),
            p(edge, y - h / 2, v + 0.155),
            tone,
          )
          panel(u, y + sign * (h * 0.5 + 0.042), v + 0.155, w, 0.084, tone)
          const level = y + (sign * h) / 2
          fine.quad(
            p(u - w / 2, level, v + 0.035),
            p(u + w / 2, level, v + 0.035),
            p(u + w / 2, level, v + 0.155),
            p(u - w / 2, level, v + 0.155),
            tone,
          )
        }
      }
      for (let i = 1; i < n; i++) {
        const a = u + (i / n - 0.5) * w
        panel(a, y, v + 0.092, i % 3 === 0 ? 0.082 : 0.033, h, tone)
      }
      for (let j = 1; j < k; j++)
        panel(
          u,
          y + (j / k - 0.5) * h,
          v + 0.099,
          w,
          j === 1 ? 0.056 : 0.036,
          tone,
        )
      if (door) {
        panel(u, y - h / 2 + 0.17, v + 0.136, w, 0.29, tone)
        for (const a of sides)
          panel(u + a * 0.14, y - 0.22, v + 0.154, 0.043, 0.64, 0xbd965f, fine)
      }
    }
    function awning(u, y, w, color) {
      const l = u - w * 0.5,
        r = u + w * 0.5
      shell.quad(p(l, y, 1), p(r, y, 1), p(r, y + 0.65), p(l, y + 0.65), color)
      for (const a of [l, r])
        shell.tri(p(a, y), p(a, y + 0.65), p(a, y, 1), color)
      box(u, y - 0.124, 1, w, 0.26, 0.048, color)
      panel(u, y - 0.2, 1.028, w, 0.032, ivory, fine)
    }
    return { p, box, panel, label, sash, awning }
  }
  function finish() {
    scan.build(group)
    shell.mesh(group, buildings)
    const trim = fine.mesh(group, buildings, false)
    glass.mesh(group, panes, false)
    if (uv.length) {
      const signs = text.mesh(group, signSheet(), false)
      signs.geometry.setAttribute('uv', new T.Float32BufferAttribute(uv, 2))
    }
    return trim
  }
  return { shell, fine, scan, face, low, finish }
}

// Conventional ridge aligned with local X. Both rakes carry a visible
// thickness, unlike a double-sided plane at the silhouette.
function roof(k, x, y, z, w, d, rise, tone, wall, rim = iron) {
  const m = k.shell
  for (const sign of sides) {
    const end = z + (sign * d) / 2,
      l = x - w / 2,
      r = x + w / 2,
      a = y + rise
    const high = (u) => [u, a, z],
      low = (u) => [u, y, end]
    m.quad(high(l), high(r), low(r), low(l), tone)
    m.box(x, y - 0.035, end, w, 0.15, 0.128, rim)
    const u = x + sign * (w / 2 - 0.12)
    m.tri([u, y, z - d / 2], high(u), [u, y, z + d / 2], wall)
    for (const b of [l, r]) m.pole(high(b), low(b), 0.083, 0.083, rim, 6)
    if (!k.low)
      for (let i = 1; i < Math.ceil(d * 1.13); i++) {
        const v = i / Math.ceil(d * 1.13),
          line = y + rise * (1 - v) + 0.007,
          q = z + sign * d * 0.5 * v
        k.fine.quad(
          [l, line, q],
          [r, line, q],
          [r, line + 0.016, q - sign * 0.029],
          [l, line + 0.016, q - sign * 0.029],
          rim,
        )
      }
  }
}

function warehouse(k, bounds, h, tone, rise = 1.6, overWater = false, n = 1) {
  const [l, a, r, b] = bounds,
    w = r - l,
    d = b - a,
    x = (l + r) * 0.5,
    z = (a + b) * 0.5
  const from = overWater ? -0.28 : -3.9
  const cladding = tone === plaster ? k.shell : k.scan.concrete
  cladding.box(x, (h + from) / 2, z, w, h - from, d, tone)
  if (overWater) {
    k.shell.box(x, -0.23, z, w + 0.47, 0.58, d + 0.47, 0x8a7d72)
    const count = Math.ceil(w / 6)
    for (let i = 0; i <= count; i++)
      for (const side of sides) {
        const v = x + (i / count - 0.5) * (w - 1.6),
          s = z + side * (d / 2 - 0.77)
        k.shell.box(v, -6, s, 0.89, 11.8, 0.89, 0x706055)
        k.shell.box(v, -0.7, s, 1.6, 0.63, 1.49, 0xb4a699)
        if (i < count && !k.low)
          k.fine.pole(
            [v, -0.52, s],
            [v + (w - 1.6) / count, -5.4, s],
            0.16,
            0.16,
            0x56433c,
            5,
          )
      }
    for (let i = 2; i < d - 1; i += 5)
      k.shell.box(r - 0.86, -6, a + i, 0.89, 11.8, 0.89, 0x706055)
  }
  for (let i = 0; i < n; i++) {
    const t = a + ((i + 0.5) * d) / n
    roof(
      k,
      x,
      h,
      t,
      w + (tone === red ? -0.42 : 0.27),
      d / n + 0.07,
      rise,
      zinc,
      tone,
    )
    if (rise > 1.3 && w > 18 && tone !== red) {
      k.shell.box(x, h + rise + 0.36, t, w * 0.72, 0.93, 2.2, 0x41444a)
      k.shell.box(x, h + rise + 0.9, t, w * 0.72 + 0.5, 0.16, 2.56, 0x55565b)
      for (let j = 0; j < w * 0.7; j += 1.4)
        k.face(x, t + 1.106).panel(
          -w * 0.34 + j,
          h + rise + 0.36,
          0,
          0.08,
          0.93,
          eave,
          k.fine,
        )
    }
  }
  return { l, a, r, b, w, d, x, z, h }
}

function crossing(k, z, from, to, w, index, color, trim) {
  const x = (from + to) / 2,
    len = to - from
  const m = k.shell
  m.box(x, 7.54, z, len, 3.82, w, color)
  m.box(x, 5.61, z, len, 0.17, w + 0.14, iron)
  m.box(x, 9.48, z, len, 0.26, w + 0.41, trim)
  m.box(x, 9.67, z, len, 0.13, w + 0.27, iron)
  for (const s of sides) {
    const f = k.face(x, z + (s * w) / 2, s === 1 ? 0 : pi)
    for (let i = -2; i <= 2; i++) {
      f.sash(i * len * 0.191, 8.22, len * 0.154, 1.46, 5, 2, trim)
      if (i !== 2)
        f.box(
          (i + 0.5) * len * 0.191,
          7.55,
          0.064,
          0.072,
          3.8,
          0.08,
          eave,
          k.fine,
        )
    }
    f.box(0, 6.46, 0.105, len - 0.18, 1.46, 0.145, color)
    f.label(0, 6.46, 0.189, len * 0.84, 1.325, index)
    for (const v of [-1, 1]) {
      f.box(v * (len * 0.5 - 0.14), 7.59, 0.091, 0.27, 3.85, 0.204, trim)
      m.pole(
        f.p(v * (len * 0.5 - 0.28), 4.09),
        f.p(v * (len * 0.5 - 1.92), 5.67),
        0.14,
        0.14,
        iron,
        5,
      )
    }
    for (let i = 0; i < 46; i++)
      f.panel(
        ((i + 0.5) / 46 - 0.5) * len,
        5.53,
        0.133,
        0.086,
        0.102,
        amber,
        k.fine,
      )
  }
}

function packing(k) {
  const m = k.shell
  for (const [lot, s] of [
    [row.works, 1],
    [row.wharf, -1],
  ]) {
    const { l, r, b, w, d, x, z, h } = warehouse(
      k,
      lot,
      9.26,
      red,
      2.65,
      s < 0,
      1,
    )
    const faceX = s === 1 ? r : l,
      f = k.face(faceX, z, s * half)
    for (const side of sides) {
      const o = side * (d / 2 - 0.32)
      f.box(o, h / 2, 0.117, 0.52, h, 0.25, red)
      for (const y of [9.27, 9.56, 9.81])
        f.box(o, y, 0.13, 1.02, 0.205, 0.427, ivory)
      f.box(o, 9.55, 0.11, 0.84, 0.69, 0.31, ivory)
    }
    // Scalloped stepped parapet on the two red packing-house fronts.
    const top = (u) => {
      const t = Math.abs((2 * u) / d)
      return (
        9.64 +
        3.01 * (1 - t) +
        0.42 * Math.cos(t * 9.9) +
        (t < 0.54 ? 0.56 : 0) +
        (t < 0.38 ? 0.24 : 0)
      )
    }
    for (let j = 0; j < 40; j++) {
      const u = (j / 40 - 0.5) * d,
        v = u + d / 40,
        y = top(u),
        t = top(v)
      m.quad(
        f.p(u, 9.2, 0.02),
        f.p(v, 9.2, 0.02),
        f.p(v, t, 0.02),
        f.p(u, y, 0.02),
        red,
      )
      m.quad(
        f.p(u, y - 0.23, 0.08),
        f.p(v, t - 0.23, 0.08),
        f.p(v, t, 0.08),
        f.p(u, y, 0.08),
        ivory,
      )
    }
    f.label(0, 11.8, 0.12, 10.8, 1.45, 1)
    f.label(0, 10.19, 0.12, 17.2, 1.41, 2)
    for (let i = -3; i <= 3; i++) {
      const u = (i * d) / 7
      const door = i === 0 || i === -3
      f.sash(
        u,
        door ? 1.65 : 2.16,
        door ? 2.89 : 3.65,
        door ? 3.12 : 2.9,
        6,
        3,
        ivory,
        0,
        door,
      )
      if (Math.abs(z - s * u) > 4) f.sash(u, 6.94, 3.96, 2.69, 8, 3)
      f.box(u, 4.36, 0.16, 3.63, 0.83, 0.21, iron)
      f.label(u, 4.36, 0.28, 3.55, 0.78, [10, 11, 12, 8, 9, 15, 11][3 + i])
      if (!k.low) {
        // Flush ribbing on the packing-house sheet metal and a short gooseneck
        // above each shopfront. The amber bulb uses the common night shader.
        if (Math.abs(z - s * u) > 3.4) {
          f.box(u, 5.32, 0.318, 0.037, 0.037, 0.629, iron, k.fine)
          f.box(u, 5.24, 0.638, 0.052, 0.181, 0.049, iron, k.fine)
          m.pole(
            f.p(u, 5.14, 0.638),
            f.p(u, 5.02, 0.638),
            0.061,
            0.235,
            iron,
            9,
          )
          m.pole(
            f.p(u, 5.057, 0.638),
            f.p(u, 4.96, 0.638),
            0.132,
            0.079,
            amber,
            8,
          )
        }
      }
      if (!k.low)
        for (let j = -4; j <= 4; j++)
          f.panel(u + j * 0.514, 8.94, 0.029, 0.029, 0.62, 0x74372d, k.fine)
    }
    const n = k.face(x, b)
    const count = Math.round(w / 5.4)
    for (let i = 0; i < count; i++) {
      const u = ((i + 0.5) / count - 0.5) * w
      n.sash(u, 2.1, 3.79, 2.8, 6, 3)
      n.sash(u, 6.95, 3.72, 2.72, 6, 3)
    }
    const exterior = k.face(r, z, half)
    if (s < 0)
      for (let i = -3; i <= 3; i++)
        exterior.sash(i * 5.13, 4, 4.11, 6.48, 5, 5, iron)
  }
  crossing(k, 0, -9.68, 9.68, 3.64, 0, red, ivory)
}

function clement(k) {
  const cornice = 0xb0977b
  for (const [lot, s] of [
    [row.hotel, 1],
    [row.lodge, -1],
  ]) {
    const { l, r, d, z, b, x, w } = warehouse(
      k,
      lot,
      12.31,
      s === 1 ? 0xe8dec9 : 0xdeb799,
      1.13,
      false,
      Math.round((lot[3] - lot[1]) / 24),
    )
    const street = s === 1 ? r : l,
      f = k.face(street, z, s * half)
    const count = Math.floor(d / 5.26)
    for (let j = 0; j < count; j++) {
      const u = ((j + 0.5) / count - 0.5) * d
      f.sash(u, 1.79, 4.09, 3.25, 4, 2, iron, 0, j % 4 === 0)
      f.awning(u, 3.74, 4.51, s === 1 ? 0x6e212a : 0x3e453e)
      if (Math.abs(z - s * u + 74.4) > 4)
        for (const y of [6.4, 10.33]) {
          f.sash(u, y, 3.15, 2.22, 4, 2, plaster)
          f.box(u, y - 1.18, 0.337, 3.86, 0.172, 0.83, iron)
          f.panel(u, y - 0.31, 0.65, 3.74, 0.073, iron)
          for (let i = -5; i <= 5; i++)
            f.panel(u + i * 0.36, y - 0.76, 0.646, 0.04, 0.81, iron, k.fine)
        }
      f.panel(u + d / count / 2, 6.12, 0.048, 0.34, 12.2, cornice)
    }
    for (const y of [4.33, 8.32, 12.15]) f.box(0, y, 0.12, d, 0.28, 0.46, ivory)
    const end = k.face(x, b)
    for (let i = -1; i <= 1; i++)
      for (const h of [2.1, 6.42, 10.25]) end.sash(i * w * 0.261, h, 4.8, 2.48)
  }
  for (const lot of [row.north, row.south]) {
    const { z, r, d } = warehouse(k, lot, 11.95, 0xe9c5aa, 1.39, true)
    const f = k.face(r, z, half)
    for (let i = -1; i <= 1; i++)
      for (const h of [2.15, 6.21, 10.05])
        f.sash(i * d * 0.304, h, 5.45, 2.94, 5, 3, iron)
  }
  crossing(k, -74.4, -10.62, 9.87, 3.04, 3, 0x615751, 0xe8e0d1)
}

// Printed exhibit banners. The kelp fronds and schools of fish are vector
// shapes in the same batch as the building, avoiding another texture load.
function tidalBanner(f, k, center, y, width, height, kelp) {
  const p = (u, v) => f.p(center + u * width, y + v * height, 0.335)
  const m = k.shell
  f.box(center, y, 0.231, width, height, 0.146, kelp ? 0x114947 : 0x0a4062)
  for (const edge of sides)
    f.box(
      center,
      y + edge * height * 0.5,
      0.256,
      width + 0.05,
      0.056,
      0.18,
      iron,
    )
  if (kelp) {
    for (const [start, n] of [
      [-0.32, 5],
      [0.03, 9],
      [0.29, 6],
    ]) {
      const x = (i) => start + 0.047 * Math.sin(i * 1.22)
      for (let i = 0; i < n; i++) {
        const v = -0.5 + i * 0.087,
          d = i % 2 ? 0.127 : -0.127,
          h = v + 0.086
        m.quad(
          p(x(i), v),
          p(x(i + 1), h),
          p(x(i + 1) + 0.017, h),
          p(x(i) + 0.017, v),
          0xe5bc69,
        )
        m.quad(
          p(x(i), v),
          p(x(i) + 0.56 * d, v + 0.034),
          p(x(i) + d, h + 0.012),
          p(x(i) + d * 0.81, v + 0.019),
          i % 3 ? 0xa9b05f : 0xd2ac57,
        )
      }
    }
  } else {
    for (let i = 0; i < 22; i++) {
      const u = 0.35 * Math.sin(i * 4.32),
        v = -0.326 + 0.024 * i + 0.065 * Math.sin(i)
      const t = i % 3 ? 0xbce3df : 0x71bfc7
      m.quad(
        p(u - 0.059, v),
        p(u, v + 0.018),
        p(u + 0.097, v),
        p(u, v - 0.017),
        t,
      )
      m.tri(
        p(u - 0.088, v - 0.022),
        p(u - 0.047, v),
        p(u - 0.088, v + 0.022),
        t,
      )
    }
  }
  f.label(
    center,
    y + 0.373 * height,
    0.361,
    width * 0.93,
    0.107 * height,
    kelp ? 7 : 6,
  )
}

function aquarium(k) {
  const m = k.shell
  const { b, z, x, w } = warehouse(k, row.foyer, 12.1, plaster, 2.81)
  const f = k.face(x, b)
  for (let i = -6; i <= 6; i++) {
    const u = i * 5.46
    f.box(u - 2.7, 6, 0.14, 0.36, 12, 0.43, ivory)
    f.sash(u, 10, 3.55, 3.29, 5, 4, iron)
    f.sash(u, 2.35, 4.61, 4.64, 5, 3, iron, 0, true)
    if (i % 4 === 0) f.box(u, 10.07, 0.33, 0.171, 4.23, 0.22, plaster)
    if (i < -2) f.sash(u, 6.55, 4.37, 1.44, 5, 2, iron)
  }
  for (const i of [-3, -2, 1])
    tidalBanner(f, k, i * 5.46, 2.61, 1.84, 4.14, i === -2)
  for (const y of [4.92, 7.89, 12.04])
    f.box(0, y, 0.206, w, 0.269, 0.396, ivory)
  f.box(-2.73, 7.05, 0.36, 16.14, 1.28, 0.188, plaster)
  f.label(-2.73, 7.05, 0.478, 15.68, 1.055, 4)
  f.label(2.73, 5.65, 0.396, 4.22, 1.33, 5)
  for (let j = 0; j < 3; j++) {
    const ox = 7.8 + 11.6 * j,
      h = [19.3, 28.4, 15.96][j],
      axis = (y) => [ox, y, z - 0.22]
    m.pole(axis(13.1), axis(h), 0.91, 0.65, 0xd4dad7, 18)
    for (let i = 14; i < h; i += 4.2) {
      const r = 0.96 - (0.26 * (i - 13.1)) / (h - 13.1)
      m.pole(axis(i), axis(i + 0.155), r, r, iron, 16)
    }
    m.pole(axis(h), axis(h + 0.24), 0.73, 0.76, iron, 18)
    if (j === 1)
      for (const side of sides)
        m.pole(
          axis(h - 4.3),
          [ox + side * 10, 13, z + 4],
          0.028,
          0.022,
          iron,
          5,
        )
  }
  m.box(-5, 15.16, z, 7.27, 4.63, 6.81, 0xb7b9ad)
  roof(k, -5, 17.49, z, 7.6, 7.11, 1.5, zinc, plaster)
  const logo = k.face(-5, z + 3.45)
  // Abstract roundel in the gable, without reproducing a trademark.
  for (let i = 0; i < 4; i++) {
    const p = (j, t) =>
      logo.p(
        (1.46 - 0.284 * i) * Math.sin((j * tau) / 26),
        15.86 + (1.46 - 0.284 * i) * Math.cos((j * tau) / 26),
        t,
      )
    for (let j = 0; j < 21; j++) {
      const edge = (j) =>
        logo.p(
          (1.28 - 0.284 * i) * Math.sin((j * tau) / 26),
          15.86 + (1.28 - 0.284 * i) * Math.cos((j * tau) / 26),
          0.05,
        )
      m.quad(
        p(i + j, 0.05),
        p(i + j + 1, 0.05),
        edge(i + j + 1),
        edge(i + j),
        blue,
      )
    }
  }
  for (const area of [row.annex, row.exchange, row.office]) {
    const tall = area === row.exchange,
      sgn = area === row.office ? 1 : -1
    const { l, r, z, d, h, b, x, w } = warehouse(
      k,
      area,
      tall ? 7.4 : 8.76,
      plaster,
      1.33,
      false,
      Math.max(1, Math.round((area[3] - area[1]) / 22)),
    )
    if (!tall) {
      const bays = Math.floor(w / 6.42)
      for (const [front, span, n] of [
        [k.face(x, b), w, bays],
        [k.face(sgn === 1 ? l : r, z, -half * sgn), d, Math.ceil(d / 7.1)],
      ])
        for (let i = 0; i < n; i++) {
          const u = ((i + 0.5) / n - 0.5) * span
          front.sash(u, 4.12, span / n - 1.18, 6.72, 5, 4, iron)
          front.box(u + span / n / 2, 4.1, 0.09, 0.47, 8.2, 0.35, ivory)
        }
    }
    const f = k.face(sgn === 1 ? r : l, z, sgn * half)
    const count = Math.round(d / 5.65)
    for (let i = 0; i < count; i++) {
      const u = ((i + 0.5) / count - 0.5) * d
      f.sash(u, 1.83, 4.16, 3.26, 4, 3, iron, 0, i % 4 === 3)
      if (Math.abs(z - u * sgn + 202) > 4.05)
        f.sash(u, h - 1.5, 2.89, 1.98, 3, 2, iron)
      if (i % 4 !== 0) f.awning(u, 3.49, 4.35, 0xb58778)
      if (i % 4 === 0) f.label(u, 4.07, 0.224, 3.49, 0.79, i % 8 ? 7 : 6)
    }
  }
  crossing(k, -202.4, -10.22, 9.5, 2.86, 14, 0xd6d1c5, iron)
  for (const lot of [row.turbine, row.ocean, row.tank, row.reef]) {
    const { x, z, w, d, r, b } = warehouse(
      k,
      lot,
      13.8,
      0xd7d6c8,
      2.52,
      true,
      lot === row.tank ? 2 : 1,
    )
    for (const [f, span] of [
      [k.face(r, z, half), d],
      [k.face(x, b), w],
    ]) {
      const count = Math.ceil(span / 10)
      for (let i = 0; i < count; i++) {
        const u = ((i + 0.5) / count - 0.5) * span
        f.sash(u, 6.94, span / count - 1.1, 10.56, 5, 7, iron)
        f.box(u + span / count / 2, 6.52, 0.14, 0.48, 13.5, 0.49, plaster)
      }
    }
  }
}

function keeper(k, g) {
  const m = k.shell,
    white = 0xfffbeb,
    green = 0x3c4840,
    shingle = 0x63574d
  const [l, a, r, b] = pinosPlan.keep,
    z = (a + b) * 0.5,
    h = 4.38
  const [, u, , v] = pinosPlan.porch
  m.box(0, (h - 2) / 2, z, r - l, h + 2, b - a, white)
  roof(k, 0, h, z, r - l + 0.27, b - a + 0.28, 2.23, shingle, white, white)
  for (const s of sides) {
    const f = k.face(5.71 * s, z, half * s)
    f.sash(0.06, 4.89, 0.81, 1.58, 2, 2, green)
    f.sash(-1.1, 1.8, 1.02, 1.4, 2, 2, green)
    m.box(s * 5.25, 6.53, z, 0.59, 2.27, 0.64, 0x8e4638)
    m.box(s * 5.25, 7.67, z, 0.71, 0.127, 0.75, 0xa55d45)
    for (const q of sides)
      m.pole(
        [s * 5.25, 7.69, z + q * 0.157],
        [s * 5.25, 7.98, z + q * 0.157],
        0.139,
        0.12,
        0xab674d,
        8,
      )
    const wall = k.face(0, z + s * 3.18, s === 1 ? 0 : pi)
    if (s === -1)
      for (const x of [-3.98, -1.3, 1.3, 3.98])
        wall.sash(x, 1.72, 1.24, 1.6, 3, 2, green)
    for (const x of [-3.43, 3.43]) {
      const p = (t, y, d) => [x + t, y, z + s * d]
      m.box(x, 4.99, z + 2.09 * s, 1.46, 1.54, 2.13, white)
      m.tri(
        p(-0.74, 5.76, 3.155),
        p(0.74, 5.76, 3.155),
        p(0, 6.31, 3.155),
        white,
      )
      for (const end of sides) {
        m.quad(
          p(0.98 * end, 5.68, 3.39),
          p(0, 6.35, 3.39),
          p(0, 6.35, 0.4),
          p(0.98 * end, 5.68, 0.4),
          shingle,
        )
        m.pole(
          p(0.98 * end, 5.68, 3.39),
          p(0, 6.35, 3.39),
          0.085,
          0.085,
          white,
          6,
        )
      }
      k.face(x, z + s * 3.154, s > 0 ? 0 : pi).sash(
        0,
        5.02,
        0.89,
        1.32,
        2,
        2,
        green,
      )
    }
  }
  const front = k.face(0, v)
  m.box(0, 0.68, (u + v) * 0.5, r - l, 4.68, v - u, white)
  for (let y = 0.23; y < 2.91; y += 0.196) {
    front.panel(0, y, 0.007, r - l, 0.015, 0xbbbdb4, k.fine)
    for (const s of sides)
      k.face(s * 5.71, (u + v) / 2, s * half).panel(
        0,
        y,
        0.008,
        v - u,
        0.017,
        0xb6b7ad,
        k.fine,
      )
  }
  front.box(0, 0.1, 0.028, r - l, 0.23, 0.069, 0xd6d7ce)
  for (const s of sides) {
    front.box(s * 5.6, 1.52, 0.02, 0.16, 2.96, 0.1, white)
    front.box(s * 5.42, 1.51, 0.216, 0.081, 3.06, 0.081, 0xaaa89e)
    front.box(s * 5.4, 0.12, 0.317, 0.09, 0.085, 0.221, 0x888a81)
  }
  m.quad(
    [l - 0.12, 4.25, u],
    [r + 0.12, 4.25, u],
    [r + 0.12, 3, v + 0.24],
    [l - 0.12, 3, v + 0.24],
    shingle,
  )
  m.box(0, 3, v + 0.24, r - l + 0.27, 0.16, 0.14, white)
  for (const s of sides) {
    const x = s * 5.71
    m.tri([x, 2.93, u], [x, 4.28, u], [x, 2.93, v + 0.22], white)
    m.pole([x, 4.25, u], [x, 3, v + 0.24], 0.08, 0.08, white, 6)
    k.face(x, (u + v) * 0.5, s * half).sash(0, 1.52, 0.82, 1.36, 3, 3, green)
  }
  for (const x of [-1.64, 1.45, 3.94])
    front.sash(
      x,
      1.66,
      x === 3.94 ? 0.98 : 1.78,
      1.46,
      x === 3.94 ? 3 : 6,
      4,
      green,
    )
  front.box(-4.15, 1.28, 0.05, 1.23, 2.56, 0.15, green)
  front.sash(-4.15, 1.83, 0.83, 0.94, 3, 2, iron, 0.12)
  front.box(-4.6, 1.05, 0.18, 0.098, 0.098, 0.13, 0xc79159)
  front.box(-3.12, 1.66, 0.057, 0.5, 0.32, 0.094, green)
  front.label(-3.12, 1.66, 0.114, 0.48, 0.29, 13)
  for (const [l, a, r, b] of [pinosPlan.shed, pinosPlan.oil]) {
    const w = r - l,
      d = b - a,
      x = (l + r) / 2,
      z = (a + b) / 2
    m.box(x, 0.44, z, w, 4.64, d, white)
    roof(k, x, 2.76, z, w + 0.28, d + 0.22, 1.26, shingle, white, iron)
    const f = k.face(l, z, -half)
    f.box(-0.67, 1.16, 0.04, 1.03, 2.32, 0.123, green)
    f.sash(0.68, 1.52, 0.72, 0.96, 2, 2, green)
  }
  const shaft = (y, t, lo, hi, color, n = k.low ? 16 : 28) =>
    m.pole([0, y, z], [0, t, z], lo, hi, color, n)
  // Circular gallery, deck and a ribbed metal cap. The lantern is hollow so
  // the occulting lens is visible between the mullions from either side.
  shaft(4.75, 7.87, 1.59, 1.52, white)
  shaft(7.87, 8.12, 1.52, 1.87, 0xd5d5ca)
  shaft(8.12, 8.4, 1.87, 2.12, iron)
  shaft(8.4, 8.52, 2.2, 2.2, iron)
  shaft(8.52, 9.75, 1.39, 1.39, iron)
  shaft(9.75, 9.85, 1.41, 1.36, 0x202631)
  shaft(9.84, 10.22, 0.195, 0.18, 0x51575a)
  shaft(10.21, 10.28, 0.48, 0.48, 0x908461)
  shaft(11.5, 11.7, 1.39, 1.51, iron)
  const ribs = k.low ? 5 : 9
  for (let i = 0; i < ribs; i++) {
    const a = (i * half) / ribs,
      b = ((i + 1) * half) / ribs
    shaft(
      11.7 + Math.sin(a) * 0.88,
      11.7 + Math.sin(b) * 0.88,
      1.4 * Math.cos(a),
      1.4 * Math.cos(b),
      0x363f47,
    )
  }
  shaft(12.51, 12.77, 0.156, 0.26, iron)
  shaft(12.77, 12.99, 0.26, 0.061, iron)
  shaft(12.98, 14.39, 0.036, 0.006, iron, 6)
  const n = k.low ? 24 : 48
  for (let i = 0; i < n; i++) {
    const p = (y, r, j = i) => [
      Math.cos((j * tau) / n) * r,
      y,
      z + Math.sin((j * tau) / n) * r,
    ]
    m.tri(p(8.49, 2.15), [0, 8.49, z], p(8.49, 2.15, i + 1), iron)
    m.pole(p(8.4, 2.06), p(9.51, 2.06), 0.022, 0.018, iron, 5)
    m.pole(p(9.48, 2.06), p(9.48, 2.06, i + 1), 0.043, 0.043, iron, 5)
    if (i % (n / 12) === 0) {
      m.pole(p(9.81, 1.32), p(11.57, 1.32), 0.034, 0.034, iron, 5)
      for (const y of [10.61, 11.43])
        m.pole(p(y, 1.32), p(y, 1.32, i + n / 12), 0.021, 0.021, iron, 5)
      if (!k.low)
        for (let j = 0; j < 6; j++) {
          const arc = (j) =>
            p(
              11.7 + 0.89 * Math.sin((j * pi) / 12),
              1.42 * Math.cos((j * pi) / 12),
            )
          k.fine.pole(arc(j), arc(j + 1), 0.024, 0.024, iron, 5)
        }
    }
  }
  for (let i = -5; i <= 5; i++) {
    const r = 0.45 - 0.01 * i * i,
      y = 10.83 + 0.103 * i
    shaft(y - 0.019, y + 0.018, r, r, 0xd8dbd2, 16)
  }
  const [left, near, right, far] = pinosPlan.mast,
    mx = (left + right) / 2,
    mz = (near + far) / 2
  m.pole([mx, -1, mz], [mx, 8.73, mz], 0.081, 0.037, white, 9)
  m.pole([mx, 8.73, mz], [mx, 8.88, mz], 0.098, 0.073, 0xbf9b57, 9)
  const flag = pennant(g, [mx, 7.94, mz])
  flag(0)
  const eye = lanternEye(
    g,
    0,
    10.83,
    z,
    (t) => Math.max(0, Math.min(1, 10 * (Math.sin((t - 0.5) * half) + 0.707))),
    2.12,
  )
  return (time, night, distance) => {
    eye(time, night, distance)
    if (distance < 240) flag(time)
  }
}

// Grade the paved forecourts using the same triangle sampler as the walker.
// Ramp into the kerb and leave the existing sidewalk as the top surface.
function courtyard(site, frame, group, low, isLight) {
  const pieces = isLight
    ? [
        [-7.2, 4.6, 7.2, 6.08],
        [-4.97, 6.08, -3.37, 15.4],
        [-7.2, -5.6, -5.7, 4.6],
      ]
    : [
        [-36, -253, 10.16, -228],
        [6.78, -228, 10.16, 24],
        [-10.8, -207, -6.68, 17],
      ]
  const m = new StreetSurface()
  for (const [l, a, r, b] of pieces) {
    const step = low ? 3.05 : 1.82
    const nx = Math.ceil((r - l) / step),
      nz = Math.ceil((b - a) / step)
    const dx = (r - l) / nx,
      dz = (b - a) / nz
    const pts = []
    for (let i = 0; i <= nx; i++) {
      const u = l + i * dx
      const column = []
      for (let j = 0; j <= nz; j++) {
        const v = a + j * dz
        const { x, z } = worldAt(frame, u, v)
        const grade = site.terrainHeight(x, z)
        const street = site.roadAt(x, z)
        const ramp = T.MathUtils.smoothstep(
          (street.u < 0 ? 9.17 : 10.45) - street.dist,
          0,
          1.74,
        )
        const h =
          grade +
          0.028 +
          (site.ground(x, z) + (street.dist < 5.5 ? -0.19 : 0.049) - grade) *
            ramp
        column.push([u, h - group.position.y, v])
        if (i && j) {
          // Skip the portion of the court directly over the curved street.
          const nw = pts[i - 1][j - 1],
            c = worldAt(frame, nw[0] + dx / 2, nw[2] + dz / 2)
          if (site.roadAt(c.x, c.z).dist < 4.56 + Math.hypot(dx, dz) / 2)
            continue
          m.patch(u - dx, u, v - dz, v, 12, 0)
          m.quad(nw, column[j - 1], column[j], pts[i - 1][j], 0xeee5dc)
        }
      }
      pts.push(column)
    }
  }
  paving(m, group, sidewalk).name = 'Forecourt'
}

export function bayLandmarks(root, site, low) {
  const { row, light } = bayFrames(site)
  const all = []
  function place(name, origin, z, build) {
    const group = new T.Group()
    group.name = name
    const p = worldAt(origin, 0, z)
    group.position.set(origin.x, site.terrainHeight(p.x, p.z), origin.z)
    group.rotation.y = origin.angle
    root.add(group)
    const k = kit(group, low),
      tick = build(k, group),
      trim = k.finish()
    if (build === keeper || build === aquarium)
      courtyard(site, origin, group, low, build === keeper)
    all.push({ p, group, trim, tick })
  }
  place('Monterey Canning Co.', row, 0, packing)
  place('The Clement Monterey', row, -74, clement)
  place('Monterey Bay Aquarium', row, -236, aquarium)
  place('Point Pinos Light', light, 0, keeper)
  return (x, z, time, night) => {
    for (const { p, group, trim, tick } of all) {
      const distance = Math.hypot(p.x - x, p.z - z)
      group.visible = distance < (low ? 510 : 730)
      if (!group.visible) continue
      if (trim) trim.visible = distance < (low ? 92 : 170)
      tick?.(time, night, distance)
    }
  }
}
