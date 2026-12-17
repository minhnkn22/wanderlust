// Counter-local frame in metres. Staff face -X. Clear the centre for handoff.
import * as T from 'three'
import { Batch, plane, rand } from './geometry'
import { placeProps } from './coastProps'
import { milled } from './textiles'
import { goods, money } from './goods'
const brass = 0xc79759,
  ink = 0x232225,
  paper = 0xffefd9
const chrome = new T.MeshStandardMaterial({
  vertexColors: true,
  roughness: 0.23,
  metalness: 0.64,
  side: T.DoubleSide,
})
const glass = new T.MeshStandardMaterial({
  color: 0xbcdedf,
  roughness: 0.09,
  metalness: 0.35,
  transparent: true,
  opacity: 0.135,
  depthWrite: false,
  side: T.DoubleSide,
})
const led = new T.MeshBasicMaterial({ vertexColors: true })
const marble = milled('stone', 2, 0.5, 0xf6e9d9, 0.29)
const walnut = milled('walnut', 3, 0.7, 0xfde6d4)

export function menuBoard(c, w, h, venue) {
  const rows = venue.choices.filter((a) => a.type === 'order')
  c.fillStyle = '#182e2b'
  c.fillRect(0, 0, w, h)
  const rng = rand(4712)
  for (let i = 0; i < 6000; i++) {
    c.fillStyle = i % 2 ? '#0000000c' : '#fff0d10c'
    c.fillRect(rng() * w, rng() * h, 1 + rng() * 8, 2)
  }
  c.strokeStyle = '#d5b57b'
  c.lineWidth = 3
  c.strokeRect(12, 12, w - 24, h - 24)
  c.fillStyle = '#fff0ce'
  c.textAlign = 'center'
  c.font = 'italic bold 112px Georgia,serif'
  c.fillText(venue.name, w / 2, 137, w * 0.64)
  for (const x of [200, w - 200]) {
    c.save()
    c.translate(x, 115)
    for (let j = -7; j <= 7; j++) {
      c.save()
      c.rotate((j * Math.PI) / 16)
      c.fillRect(-1, -68, 3, j % 2 ? 16 : 24)
      c.restore()
    }
    c.beginPath()
    c.arc(0, 0, 31, Math.PI, 2 * Math.PI)
    c.fill()
    for (let j = 0; j < 4; j++)
      c.fillRect(-58 + j * 7, 8 + j * 9, 116 - j * 14, 3)
    c.restore()
  }
  c.fillStyle = '#d5b57b'
  c.fillRect(64, 179, w - 128, 2)
  rows.forEach(({ item }, i) => {
    const x = (w * (i + 0.5)) / rows.length,
      [title, cost] = goods[item]
    c.font = 'bold 46px Georgia,serif'
    c.fillStyle = '#fff2dc'
    c.fillText(title, x, 258, w / rows.length - 55)
    c.font = 'bold 35px Arial'
    c.fillStyle = '#d5b57b'
    c.fillText(money(cost), x, 323)
  })
}

// The pump, group heads and warming tray share one fixture between
// roadside branches and town rooms. Origin is the centre of its base.
export function espresso(m, b, x, y, z, color) {
  const box = (u, h, v, w, t, l, c) => m.box(x + u, y + h, z + v, w, t, l, c)
  const rod = (a, d, r, s, c, n = 10) =>
    m.pole(
      [a[0] + x, a[1] + y, a[2] + z],
      [d[0] + x, d[1] + y, d[2] + z],
      r,
      s,
      c,
      n,
    )
  box(0, 0.066, 0, 0.95, 0.13, 1.47, ink)
  box(0.22, 0.365, 0, 0.54, 0.66, 1.22, color)
  box(-0.093, 0.585, 0, 0.53, 0.206, 1.26, brass)
  box(-0.361, 0.588, 0, 0.021, 0.149, 1.21, ink)
  box(0.038, 0.699, 0, 0.907, 0.027, 1.31, ink)
  for (const k of [-1, 1]) {
    box(0.01, 0.371, k * 0.632, 0.81, 0.594, 0.061, color)
    box(0.012, 0.648, k * 0.665, 0.785, 0.027, 0.013, brass)
    rod(
      [-0.34, 0.736, k * 0.612],
      [0.34, 0.736, k * 0.612],
      0.011,
      0.011,
      brass,
    )
    for (const a of [-1, 1])
      rod(
        [a * 0.32, 0.69, k * 0.612],
        [a * 0.32, 0.736, k * 0.612],
        0.009,
        0.009,
        brass,
      )
  }
  for (let i = -13; i <= 13; i++)
    box(-0.247, 0.134, i * 0.046, 0.444, 0.01, 0.021, 0x9d9ca1)
  for (let i = -1; i <= 1; i++) {
    const v = i * 0.375
    rod([-0.204, 0.409, v], [-0.204, 0.493, v], 0.075, 0.093, 0xd7d0c8, 16)
    rod([-0.204, 0.391, v], [-0.204, 0.41, v], 0.074, 0.076, ink)
    rod([-0.204, 0.405, v], [-0.423, 0.376, v + 0.071], 0.016, 0.024, ink)
    rod([-0.204, 0.142, v], [-0.204, 0.246, v], 0.052, 0.066, paper, 16)
    rod([-0.204, 0.246, v], [-0.204, 0.249, v], 0.062, 0.062, 0x4d2a18, 16)
    for (const u of [-0.21, 0.043, 0.284]) {
      rod([u, 0.714, v], [u, 0.819, v], 0.071, 0.057, paper, 12)
      rod([u, 0.818, v], [u, 0.823, v], 0.056, 0.056, paper, 12)
      rod([u, 0.779, v + 0.061], [u, 0.785, v + 0.091], 0.014, 0.014, paper)
    }
    for (let a = -2; a <= 2; a++)
      b.box(
        x - 0.374,
        y + 0.592,
        z + v + a * 0.053,
        0.007,
        0.022,
        0.026,
        a === 1 ? 0x9ff5dc : 0xffd79c,
      )
  }
  rod([-0.32, 0.487, -0.574], [-0.422, 0.372, -0.587], 0.016, 0.013, 0xdead6c)
  rod([-0.422, 0.372, -0.587], [-0.441, 0.201, -0.473], 0.013, 0.011, 0xeeeeee)
}
export function coffeeBar(parent, venue, artwork) {
  const group = new T.Group()
  group.name = 'Coffee bar'
  parent.add(group)
  group.position.set(22.4, 1.14, 0)
  const m = new Batch(),
    b = new Batch(),
    metal = new Batch(),
    panes = new Batch()
  espresso(metal, b, 0, 0.015, -1.795, 0x1a4940)
  const top = new T.Mesh(new T.BoxGeometry(1.21, 0.05, 6.21), marble)
  top.position.y = -0.01
  top.receiveShadow = true
  group.add(top)
  const worktop = new T.Mesh(new T.BoxGeometry(0.76, 0.096, 5.84), walnut)
  worktop.position.set(2.74, -0.061, 0)
  group.add(worktop)
  // Tall glazed tile and contrasting grout behind the worktop.
  for (let i = 0; i < 5; i++)
    for (let j = 0; j < 34; j++)
      m.box(
        3.371,
        0.066 + i * 0.127,
        (j - 16.5) * 0.17,
        0.033,
        0.12,
        0.163,
        [0x265044, 0x305b4f, 0x31534a][(i * 7 + j) % 3],
      )
  // A brass-framed display with walnut tray and scanned viennoiserie.
  const z = 2.51
  m.box(-0.12, 0.063, z, 0.673, 0.096, 0.955, 0x623721)
  for (const s of [-1, 1]) {
    const d = z + s * 0.462
    for (const x of [-0.439, 0.202])
      metal.box(x, 0.311, d, 0.022, 0.491, 0.021, brass)
    metal.box(-0.12, 0.552, d, 0.669, 0.021, 0.028, brass)
    panes.quad(
      [-0.438, 0.109, d],
      [0.207, 0.109, d],
      [0.207, 0.54, d],
      [-0.438, 0.54, d],
      paper,
    )
    metal.box(-0.12 + s * 0.32, 0.552, z, 0.026, 0.02, 0.935, brass)
  }
  panes.quad(
    [-0.436, 0.105, z - 0.46],
    [-0.436, 0.105, z + 0.46],
    [-0.436, 0.548, z + 0.46],
    [-0.436, 0.548, z - 0.46],
    paper,
  )
  panes.quad(
    [-0.436, 0.547, z - 0.46],
    [-0.436, 0.547, z + 0.46],
    [0.199, 0.547, z + 0.46],
    [0.199, 0.547, z - 0.46],
    paper,
  )
  b.box(-0.417, 0.537, z, 0.015, 0.013, 0.89, 0xffdf97)
  const tray = []
  for (let k = 0; k < 2; k++) {
    const y = 0.108 + k * 0.211
    m.box(-0.124, y, z, 0.569, 0.012, 0.871, paper)
    for (let j = -1; j <= 1; j++)
      tray.push([
        -0.19 + 0.07 * Math.sin(k + j),
        y + 0.008,
        z + j * 0.264,
        1.42 + 0.38 * Math.sin(8 * j + k),
      ])
  }
  placeProps(group, 'cafe-pastry', tray)
  // Paper cups with collars and rolled rims.
  for (let k = 0; k < 3; k++) {
    const z = -0.839 + k * 0.185
    const h = 0.164 + (k + 2) * 0.021
    // Open lip with a recessed, shaded interior in the top cup.
    for (let j = 0; j < 14; j++) {
      const p = (i) => [
        -0.26 + 0.063 * Math.cos((i * Math.PI) / 7),
        h,
        z + 0.063 * Math.sin((i * Math.PI) / 7),
      ]
      m.tri([-0.26, h - 0.036, z], p(j + 1), p(j), 0xb08467)
    }
    for (let j = 0; j <= k + 2; j++) {
      const y = 0.015 + j * 0.021
      m.pole([-0.26, y, z], [-0.26, y + 0.141, z], 0.044, 0.064, paper, 14)
      m.pole(
        [-0.26, y + 0.141, z],
        [-0.26, y + 0.149, z],
        0.066,
        0.066,
        venue.accent,
        14,
      )
    }
  }
  for (let side of [-1, 1]) {
    for (let j = 0; j < 6; j++) {
      const d = side * (0.63 + j * 0.333)
      const tone = j % 2 ? 0x93522f : 0xe3bd87
      m.box(2.68, 0.14, d, 0.222, 0.295, 0.224, tone)
      for (const s of [-1, 1]) {
        m.quad(
          [2.68 + s * 0.11, 0.287, d - 0.112],
          [2.68 + s * 0.11, 0.287, d + 0.112],
          [2.68 + s * 0.034, 0.346, d + 0.102],
          [2.68 + s * 0.034, 0.346, d - 0.102],
          tone,
        )
        m.quad(
          [2.57, 0.287, d + s * 0.112],
          [2.79, 0.287, d + s * 0.112],
          [2.714, 0.346, d + s * 0.102],
          [2.646, 0.346, d + s * 0.102],
          tone,
        )
      }
      m.box(2.68, 0.353, d, 0.072, 0.022, 0.213, 0x754b31)
      m.box(2.56, 0.172, d, 0.012, 0.126, 0.173, j % 2 ? paper : venue.accent)
    }
  }
  // Print the house mark on the folded bags in one draw.
  const stamp = artwork('roaster/' + venue.uid, 320, 220, (c, w, h) => {
    c.fillStyle = '#f3deb4'
    c.fillRect(0, 0, w, h)
    c.fillStyle = venue.paint
    c.textAlign = 'center'
    c.beginPath()
    c.arc(160, 83, 45, Math.PI, 2 * Math.PI)
    c.fill()
    for (let j = 0; j < 3; j++)
      c.fillRect(100 + j * 9, 91 + 10 * j, 120 - j * 18, 6)
    c.font = 'italic bold 41px Georgia,serif'
    c.fillText(venue.name, 160, 175, 285)
  })
  const labels = new T.InstancedMesh(
    new T.PlaneGeometry(0.168, 0.119),
    stamp,
    12,
  )
  const matrix = new T.Matrix4().makeRotationY(-Math.PI / 2)
  for (let j = 0; j < 12; j++) {
    matrix.setPosition(
      2.553,
      0.172,
      (j < 6 ? 1 : -1) * (0.63 + (j % 6) * 0.333),
    )
    labels.setMatrixAt(j, matrix)
  }
  group.add(labels)
  const screen = artwork('till/' + venue.uid, 640, 348, (c, w, h) => {
    c.fillStyle = '#122222'
    c.fillRect(0, 0, w, h)
    c.textAlign = 'center'
    c.fillStyle = '#f1d19d'
    c.font = 'italic bold 63px Georgia,serif'
    c.fillText(venue.name, w / 2, 99, 566)
    c.font = '29px Arial'
    c.fillText(venue.staff, w / 2, 157)
    for (let i = 0; i < 3; i++) {
      c.beginPath()
      c.strokeStyle = '#f1d19d'
      c.lineWidth = 7
      c.arc(w / 2, 261, 20 + i * 20, -1.07, 1.07)
      c.stroke()
    }
  })
  plane(group, screen, -0.33, 0.26, 1.6, 0.635, 0.364, -Math.PI / 2)
  metal.mesh(group, chrome, false)
  b.mesh(group, led, false)
  panes.mesh(group, glass, false)
  m.mesh(group, undefined, false)
}
