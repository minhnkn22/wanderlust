import { placeProps } from './coastProps'
import * as T from 'three'
import { Batch, paint, plane, rand } from './geometry'
export const sites = Object.values(
  import.meta.glob('../lab/sites/*.json', { eager: true, import: 'default' }),
).sort((a, b) => a.start - b.start)
import masonry from './assets/yellow_stone_wall_Diffuse.webp?inline'
import relief from './assets/yellow_stone_wall_nor_gl.webp?inline'
export const origin =
  sites.find((s) => s.id === 'malibu')?.start ?? sites[0].start
export const siteAt = (s) =>
  sites.find((d) => s >= d.start && s < d.start + d.length)
const stone = new T.MeshStandardMaterial({
  map: new T.TextureLoader().load(masonry),
  normalMap: new T.TextureLoader().load(relief),
  roughness: 0.89,
})
stone.normalScale.setScalar(0.68)
for (const t of [stone.map, stone.normalMap]) {
  t.wrapS = t.wrapT = T.RepeatWrapping
  t.repeat.set(1.54, 0.36)
  t.anisotropy = 8
}
stone.map.colorSpace = T.SRGBColorSpace
const signs = new Map()
function board(o) {
  const key = JSON.stringify([o.type, o.title, o.caption])
  if (signs.has(key)) return signs.get(key)
  const map = paint(1536, 624, (c, w, h) => {
    const gate = o.type === 'gate',
      r = rand(163)
    c.fillStyle = gate ? '#12414a' : '#104081'
    c.fillRect(0, 0, w, h)
    c.fillStyle = c.strokeStyle = '#fff1c8'
    c.lineWidth = 9
    c.beginPath()
    c.roundRect(20, 20, w - 40, h - 40, 21)
    c.stroke()
    c.textAlign = 'center'
    c.font = 'bold 224px Arial'
    c.fillText(o.title, gate ? 927 : 768, 316, gate ? 1050 : 1370)
    if (gate) {
      c.save()
      c.beginPath()
      c.arc(205, 219, 150, 0, Math.PI * 2)
      c.clip()
      for (const [i, col] of [
        '#e5704c',
        '#f59953',
        '#ffd99a',
        '#f7e6b3',
        '#65b9ac',
        '#47878b',
        '#1b5868',
      ].entries()) {
        c.fillStyle = col
        c.fillRect(44, 62 + 43 * i, 320, 44)
      }
      c.beginPath()
      c.arc(190, 215, 77, 0, Math.PI * 2)
      c.fillStyle = '#fff1c8'
      c.fill()
      for (let i = 0; i < 4; i++) {
        c.fillStyle = ['#136570', '#66abb0', '#ffe9bd', '#174958'][i]
        c.beginPath()
        c.moveTo(32, 196 + i * 34)
        c.bezierCurveTo(162, 326 + i * 34, 225, 115 + i * 32, 380, 220 + i * 28)
        c.lineTo(380, 420)
        c.lineTo(32, 420)
        c.fill()
      }
      c.restore()
    }
    c.fillRect(63, 396, 1410, 6)
    c.font = 'bold 126px Arial'
    c.fillText(o.caption, 768, 539, 1350)
    for (let i = 0; i < 14000; i++) {
      c.fillStyle = r() > 0.4 ? '#fff1' : '#0013'
      c.fillRect(r() * w, r() * h, r() * 5, r() * 2)
    }
  })
  const mat = new T.MeshStandardMaterial({ map, roughness: 0.67 })
  signs.set(key, mat)
  return mat
}
const ink = 0x242b2e,
  zinc = 0x979a91,
  cedar = 0x9e653c,
  cream = 0xffe7be
function gate(g, m, o) {
  const foot = new T.Mesh(new T.BoxGeometry(3.49, 0.74, 0.69), stone)
  foot.position.y = 0.23
  foot.castShadow = foot.receiveShadow = true
  g.add(foot)
  m.box(0, 0.627, 0, 3.54, 0.085, 0.736, 0xd0bb9a)
  for (const s of [-1, 1]) {
    m.box(1.29 * s, 1.39, 0, 0.177, 1.62, 0.211, cedar)
    m.box(1.29 * s, 0.79, 0, 0.188, 0.18, 0.226, ink)
    m.box(1.29 * s, 0.867, 0.115, 0.025, 0.025, 0.013, zinc)
    m.box(1.29 * s, 2.184, 0, 0.196, 0.062, 0.222, ink)
  }
  m.box(0, 1.514, 0.128, 3.196, 1.334, 0.096, 0x342b27)
  plane(g, board(o), 0, 1.514, 0.18, 3.146, 1.281).receiveShadow = true
  for (let j = -1; j <= 1; j++)
    m.box(
      0,
      1.514 + j * 0.436,
      0.068,
      3.14,
      0.427,
      0.058,
      [0x7c503a, 0x825740, 0x855642][j + 1],
    )
  for (const x of [-1.517, 1.517])
    for (const y of [1.005, 2.03])
      m.pole([x, y, 0.18], [x, y, 0.2], 0.017, 0.018, zinc, 8)
}
function bikes(g, m) {
  const tube = (a, b, r = 0.018, c = zinc) => m.pole(a, b, r, r, c, 8)
  function ring(x, y, z, rad, r, col, count = 24) {
    const at = (i) => [
      x + rad * Math.sin((i * 2 * Math.PI) / count),
      y + rad * Math.cos((i * 2 * Math.PI) / count),
      z,
    ]
    for (let i = 0; i < count; i++) tube(at(i), at(i + 1), r, col)
  }
  for (const z of [-0.58, 0, 0.58]) {
    for (const s of [-1, 1]) {
      tube([0.28 * s, -0.18, z], [0.28 * s, 0.71, z], 0.025)
      tube([0.28 * s, 0.71, z], [0.19 * s, 0.8, z], 0.025)
      tube([0.28 * s, -0.09, z], [0.28 * s, -0.048, z], 0.073)
    }
    tube([-0.19, 0.8, z], [0.19, 0.8, z], 0.025)
  }
  for (const [z, color, dir] of [
    [0.075, 0x509f9f, 1],
    [-0.49, 0xc36845, -1],
  ]) {
    const v = (x, y, k = 0) => [dir * x, y, z + k],
      bar = (a, b, r = 0.018, c = color) => tube(v(...a), v(...b), r, c)
    for (const s of [-1, 1]) {
      const x = dir * s * 0.573
      ring(x, 0.252, z, 0.304, 0.034, ink, 32)
      ring(x, 0.252, z, 0.286, 0.016, cream, 32)
      tube([x, 0.252, z - 0.061], [x, 0.252, z + 0.061], 0.031, zinc)
      for (let j = 0; j < 20; j++) {
        const a = (j * Math.PI) / 10
        tube(
          [x, 0.252, z + (j % 2 ? -0.032 : 0.032)],
          [x + Math.sin(a) * 0.28, 0.252 + Math.cos(a) * 0.28, z],
          0.002,
          zinc,
        )
      }
      bar([-0.573, 0.252, s * 0.054], [-0.144, 0.73, s * 0.029], 0.012)
      bar([-0.573, 0.252, s * 0.054], [0, 0.246, s * 0.037], 0.014)
      bar([0.573, 0.252, s * 0.05], [0.378, 0.714, s * 0.018], 0.016)
      bar(
        [0, 0.246, s * 0.072],
        [s * 0.107, 0.246 + s * 0.072, s * 0.072],
        0.01,
        zinc,
      )
      m.box(
        ...v(s * 0.107, 0.246 + s * 0.072, s * 0.12),
        0.076,
        0.025,
        0.106,
        ink,
      )
      bar([0.364, 0.903], [0.245, 0.967, s * 0.244], 0.014, zinc)
      bar([0.245, 0.967, s * 0.244], [0.147, 0.973, s * 0.262], 0.022, cedar)
    }
    bar([-0.179, 0.86], [0, 0.246], 0.022)
    bar([0, 0.246], [0.392, 0.676], 0.024)
    bar([-0.137, 0.723], [0.395, 0.641], 0.019)
    bar([0.378, 0.707], [0.364, 0.903], 0.016, zinc)
    m.box(...v(-0.186, 0.846), 0.21, 0.044, 0.15, 0x402521)
    ring(0, 0.246, z + 0.064, 0.101, 0.01, zinc)
  }
}
function callbox(g, m, o) {
  m.box(0, 1.21, 0, 0.094, 2.79, 0.094, zinc)
  m.box(0, 1.26, 0.105, 0.334, 0.584, 0.218, 0xf5aa22)
  m.box(0, 1.268, 0.218, 0.292, 0.47, 0.022, 0xe89721)
  m.box(0.102, 1.166, 0.235, 0.026, 0.162, 0.037, ink)
  for (let i = 0; i < 7; i++)
    m.box(0, 1.45 - i * 0.016, 0.232, 0.177, 0.006, 0.006, ink)
  m.box(0, 1.58, 0.129, 0.413, 0.048, 0.362, ink)
  m.box(0, 2.334, 0, 0.65, 0.327, 0.116, ink)
  plane(g, board(o), 0, 2.334, 0.061, 0.64, 0.308)
  m.box(0, 2.653, 0, 0.487, 0.048, 0.363, 0x1a2536)
}
// The cached bench scan faces +Z. A pair of surfboards leans on
// the timber rack at the far end of the access path.
function rest(g, m) {
  placeProps(g, 'pier-seat', [[0, -0.11, 0, 0]]).castShadow = true
  for (const x of [-0.52, 0.52])
    m.box(x, -0.104, 0, 0.226, 0.05, 0.62, 0x91826c)
}
function boards(g, m) {
  for (const x of [-0.85, 0.85]) {
    m.pole([x, -0.2, 0], [x, 1.44, 0], 0.062, 0.055, cedar)
    for (let i = 0; i < 5; i++)
      m.pole(
        [x, 1.16 + 0.032 * i, 0],
        [x, 1.18 + 0.032 * i, 0],
        0.07,
        0.07,
        cream,
        12,
      )
  }
  for (const y of [0.16, 1.145]) m.box(0, y, 0, 1.86, 0.073, 0.123, cedar)
  for (let j = 0; j < 3; j++) {
    const color = [0xc56d42, 0xf3e6bf, 0x539999][j],
      h = [2.18, 2.49, 1.88][j]
    const pos = (t, u, v) => [
      (j - 1) * 0.57 + u + 0.082 * t,
      -0.105 + t * h,
      0.38 - 0.36 * t + v + 0.16 * t ** 5,
    ]
    const point = (i, k) => {
      const t = 0.5 - 0.499 * Math.cos((i * Math.PI) / 26)
      const a = (Math.PI * k) / 10
      const r = Math.pow(Math.sin(Math.PI * t), 0.405) * (0.246 + 0.024 * j)
      return pos(t, Math.sin(a) * r, (0.036 * Math.cos(a) * r) / 0.256)
    }
    for (let i = 0; i < 26; i++)
      for (let k = 0; k < 20; k++) {
        const col =
          i === 10 || i === 12 || k === 4 || k === 15
            ? j === 1
              ? 0x2f6b76
              : cream
            : color
        m.quad(
          point(i, k),
          point(i + 1, k),
          point(i + 1, k + 1),
          point(i, k + 1),
          col,
        )
      }
    for (let k = 0; k < 22; k++)
      m.pole(
        pos(k / 23, 0, 0.036),
        pos((k + 1) / 23, 0, 0.036),
        0.004,
        0.004,
        0x8e6847,
        4,
      )
    m.tri(
      pos(0.06, 0, 0.024),
      pos(0.075, 0, 0.196),
      pos(0.18, 0, 0.024),
      0x344246,
    )
  }
}
export function sandSeat(p, along) {
  for (const site of sites) {
    if (p.s < site.start - 2 || p.s > site.start + site.length + 2) continue
    for (const o of site.props) {
      if (o.type !== 'rest') continue
      const a = along(site.start + o.at)
      const x = a.x + o.side * Math.cos(a.angle),
        z = a.z - o.side * Math.sin(a.angle)
      if (Math.hypot(x - p.x, z - p.z) < 1.67)
        return {
          x,
          z,
          angle: a.angle + o.yaw + Math.PI,
          cam: a.angle + o.yaw + Math.PI + 0.26,
          beach: true,
        }
    }
  }
  return null
}
const kits = { parasol, gate, bikes, callbox, rest, boards }
export function districtBlocked(q, r) {
  if (q.d < 5) return false
  for (const site of sites) {
    if (q.s < site.start - r - 3 || q.s > site.start + site.length + r + 3)
      continue
    for (const o of site.props) {
      const u = q.side * q.d - o.side,
        z = o.at + site.start - q.s,
        c = Math.cos(o.yaw),
        s = Math.sin(o.yaw)
      if (
        Math.abs(u * c - z * s) < o.width / 2 + r &&
        Math.abs(u * s + z * c) < o.depth / 2 + r
      )
        return true
    }
  }
  return false
}
export function landmarks(group, start, length, along) {
  const batch = new Batch()
  for (const site of sites) {
    if (start + length <= site.start || start >= site.start + site.length)
      continue
    for (const o of site.props) {
      const at = site.start + o.at
      if (at < start || at >= start + length) continue
      const a = along(at),
        g = new T.Group(),
        m = new Batch()
      g.position.set(
        a.x + o.side * Math.cos(a.angle),
        0,
        a.z - o.side * Math.sin(a.angle),
      )
      g.rotation.y = a.angle + o.yaw
      group.add(g)
      if (o.type === 'parasol') {
        const beach = (group.userData.canopies ??= [])
        let dressed = false
        const fit = (p, height) => {
          const dist = Math.hypot(p.x - g.position.x, p.z - g.position.z)
          g.visible = dist < 120
          if (!g.visible || dressed) return
          g.position.y = height(g.position.x, g.position.z)
          if (dist < 72) {
            dressSand(g, o, height)
            dressed = true
          }
        }
        fit.at = g.position
        beach.push(fit)
      }
      kits[o.type](g, m, o)
      m.mesh(g)
    }
    // Survey stakes, two-sided cat's eyes, inset gutter grates and gravel
    // buildup on both shoulders. Seed per metre so chunk boundaries don't show.
    for (let i = 0; i < site.length; i++) {
      const at = site.start + i
      if (at < start || at >= start + length) continue
      const a = along(at),
        randm = rand(site.seed + i * 479)
      const box = (u, y, z, w, h, d, col) =>
        batch.box(
          a.x + u * Math.cos(a.angle) + z * Math.sin(a.angle),
          y,
          a.z - u * Math.sin(a.angle) + z * Math.cos(a.angle),
          w,
          h,
          d,
          col,
          a.angle,
        )
      for (const s of [-1, 1]) {
        if (i % 12 === 3) {
          box(s * 2.994, 0.021, 0, 0.117, 0.032, 0.113, 0xabc1c8)
          box(s * 2.994, 0.028, 0.056 * s, 0.089, 0.021, 0.014, 0xfff4d2)
          box(s * 2.994, 0.028, -0.056 * s, 0.089, 0.021, 0.014, 0xb5321c)
        }
        for (let j = 0; j < 7; j++) {
          const k = 0.009 + 0.027 * randm()
          box(
            (site.verge - 0.33 + 0.33 * randm()) * s,
            0.005,
            randm(),
            k,
            0.007 + k * 0.39,
            k * 1.63,
            randm() < 0.45 ? 0x615747 : 0xa49683,
          )
        }
        if (i % 31 === 1) {
          box(s * (site.verge - 0.176), 0.007, 0, 0.326, 0.008, 0.852, 0x242427)
          for (let k = -6; k <= 6; k++)
            box(
              s * (site.verge - 0.176),
              0.019,
              k * 0.063,
              0.335,
              0.018,
              0.023,
              0x645d52,
            )
          for (const j of [-1, 1])
            box(
              s * (site.verge - 0.176 + j * 0.147),
              0.021,
              0,
              0.031,
              0.018,
              0.857,
              0x716a60,
            )
        }
      }
    }
  }
  batch.mesh(group, undefined, false)
}
// Fit a woven canopy and folded beach blanket to the same sampled sand
// as the player's feet. Only build the tessellation for a nearby site.
function parasol(g, m, o) {
  const dye = parseInt(o.color, 16),
    cream = 0xffefd3,
    brass = 0xb58952
  const rod = (a, b, r, col) => m.pole(a, b, r, r, col, 8)
  rod([0, -0.4, 0], [0, 2.23, 0], 0.023, brass)
  rod([0, 2.19, 0], [0, 2.26, 0], 0.051, cream)
  for (let i = 0; i < 12; i++) {
    const sample = (t, r, flap = 0) => {
      const a = ((i + t) * Math.PI) / 6
      const billow = Math.sin(Math.PI * t)
      return [
        1.265 * r * Math.cos(a),
        2.215 -
          0.444 * r ** 1.65 +
          0.042 * r * billow -
          flap * (0.065 + 0.042 * billow),
        1.265 * r * Math.sin(a),
      ]
    }
    const dyePanel = i % 2 ? cream : dye
    for (let j = 0; j < 6; j++) {
      const u = j / 6,
        v = (j + 1) / 6,
        r = j / 6,
        s = (j + 1) / 6
      rod(sample(0, r), sample(0, s), 0.008, cream)
      for (let k = 0; k < 8; k++) {
        const a = k / 8,
          b = (k + 1) / 8
        m.quad(sample(u, a), sample(v, a), sample(v, b), sample(u, b), dyePanel)
      }
      m.quad(
        sample(u, 1),
        sample(v, 1),
        sample(v, 1, 1),
        sample(u, 1, 1),
        dyePanel,
      )
      rod(sample(u, 1, 1), sample(v, 1, 1), 0.006, cream)
    }
    rod([0, 1.62, 0], sample(0, 0.55), 0.007, brass)
  }
}
function dressSand(g, o, height) {
  const cloth = new Batch()
  const at = (x, z) => {
    const pos = g.localToWorld(new T.Vector3(x, 0, z))
    return height(pos.x, pos.z) - g.position.y
  }
  const clothPoint = (i, j) => {
    const x = -1.59 + i * 0.09,
      z = -0.46 + j * 0.065
    return [
      x,
      at(x, z) +
        0.024 +
        0.009 * Math.sin(i * 0.93 + j * 0.31) +
        0.004 * Math.cos(j * 1.36),
      z,
    ]
  }
  for (let i = 0; i < 14; i++)
    for (let j = 0; j < 14; j++) {
      const trim = [1, 3, 10, 12].includes(i)
      cloth.quad(
        clothPoint(i, j),
        clothPoint(i, j + 1),
        clothPoint(i + 1, j + 1),
        clothPoint(i + 1, j),
        trim ? 0xfff8e3 : parseInt(o.color, 16),
      )
    }
  const r = rand(Math.floor(o.at * 323))
  for (let j = 0; j < 120; j++) {
    const x = (r() - 0.5) * 6,
      z = (r() - 0.5) * 6
    if (Math.abs(z) < 0.53 && x < 0) continue
    const size = 0.009 + 0.022 * r()
    cloth.pole(
      [x, at(x, z) - 0.006, z],
      [x + 0.008, at(x, z) + size * 0.47, z],
      size,
      size * 0.28,
      [0xd8b37b, 0xe7ddd0, 0xfdefd9, 0x987663][j % 4],
      5,
    )
  }
  cloth.mesh(g)
}
