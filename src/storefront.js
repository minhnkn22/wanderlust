import { coffeeBar, menuBoard, espresso } from './coffeeBar'
import { tint } from './glazing'
import { milled } from './textiles'
import { roadsideRoom, waterfrontRoom, surfArt } from './rooms'
import { placeProps } from './coastProps'
import * as T from 'three'
import { Batch, paint, plane, rand } from './geometry'
import { walker } from './walker'

// Signs are drawn once for each branch design, then shared across streamed stops.
const boards = new Map()
export function artwork(id, w, h, draw, cut = false) {
  if (!boards.has(id)) {
    const map = paint(w, h, draw)
    const m = new T.MeshBasicMaterial({
      map,
      alphaTest: cut ? 0.4 : 0,
      side: T.DoubleSide,
    })
    boards.set(id, m)
  }
  return boards.get(id)
}
const cream = '#fff4dc'
const names = [
  'Moonbucks',
  'MacChirp',
  'Coop Fried Chicken',
  'Taco Chime',
  'Crust Hut',
  'Eight Twenty',
  'Swell',
]
const secondary = [
  'STARLIGHT ROASTERY',
  'DRIVE IN',
  'SOUTHERN KITCHEN',
  'BAJA KITCHEN',
  'PIZZA PARLOR',
  'QUICK MARKET',
  'CAR RENTAL',
]
const ink = [
  '#064d38',
  '#bc2019',
  '#bc2027',
  '#482781',
  '#a92329',
  '#056657',
  '#0c3852',
]
const accent = [cream, '#ffca23', cream, '#ffc96a', cream, '#ff962d', '#70f4d8']
function type(c, label, x, y, size, col, max = 1800, font = 'Arial') {
  c.fillStyle = col
  c.font = '900 ' + size + 'px ' + font
  c.textBaseline = 'middle'
  c.textAlign = 'center'
  c.fillText(label, x, y, max)
}
function emblem(c, k, x, y, r) {
  c.save()
  c.translate(x, y)
  c.scale(r / 100, r / 100)
  const col = accent[k]
  function disk(x, y, r, color) {
    c.fillStyle = color
    c.beginPath()
    c.arc(x, y, r, 0, 2 * Math.PI)
    c.fill()
  }
  function stroke(path, width, color = col) {
    c.strokeStyle = color
    c.lineWidth = width
    c.lineCap = 'round'
    c.stroke(new Path2D(path))
  }
  disk(0, 0, 99, col)
  disk(0, 0, 94, ink[k])
  if (k === 0) {
    disk(0, 0, 71, col)
    disk(0, 0, 67, ink[k])
    disk(0, 0, 53, col)
    disk(21, -18, 46, ink[k])
    type(c, '✦', 23, -13, 52, col)
    for (let i = 0; i < 30; i++) {
      c.rotate(Math.PI / 15)
      disk(0, 82, i % 5 ? 1.65 : 4, col)
    }
  } else if (k === 1) {
    stroke('M-66 41 C-59 -77 -27 -82 0 13 C21 -83 54 -76 65 41', 18)
    stroke('M-19 37 Q0 57 20 34', 7, cream)
  } else if (k === 2) {
    c.fillStyle = col
    c.fill(new Path2D('M-57 -45 L57 -45 L44 57 L-44 57Z'))
    type(c, 'CFC', 0, 4, 42, ink[k], 96, 'Georgia')
    stroke('M-34 -28 L34 -28 M-28 35 L28 35', 6, ink[k])
  } else if (k === 3) {
    stroke('M-57 19 L-47 12 Q-40 -58 0 -52 Q40 -56 47 12 L57 19 Z', 12)
    disk(0, 42, 15, col)
    disk(0, -61, 8, col)
  } else if (k === 4) {
    c.fillStyle = col
    c.fill(
      new Path2D('M-78 7 L-49 -30 L-22 -33 L-10 -57 L38 -51 L46 -30 L77 12 Z'),
    )
    type(c, 'HUT', 0, 41, 44, col)
  } else if (k === 5) {
    type(c, '8', 0, -11, 135, col)
    type(c, 'TWENTY', 0, 51, 23, cream)
  } else {
    for (let j = 0; j < 3; j++) {
      stroke('M-62 0 C-20 19 -15 -43 23 -24 Q50 -9 62 -20', 10)
      c.translate(0, 21)
    }
  }
  c.restore()
}
export function logo(k) {
  return artwork('logo' + k, 512, 512, (c) => emblem(c, k, 256, 256, 252), true)
}
function monogram(c, brand, x, y, r) {
  c.fillStyle = brand[1]
  c.strokeStyle = brand[2]
  c.lineWidth = 0.045 * r
  for (const scale of [1, 0.88]) {
    c.beginPath()
    c.arc(x, y, r * scale, 0, Math.PI * 2)
    c.fill()
    c.stroke()
  }
  type(c, brand[5], x, y - r * 0.04, r * 0.85, brand[2], 1.51 * r, 'Georgia')
}
function mark(k, brand) {
  return brand[6]
    ? artwork(
        'monogram/' + brand[0],
        256,
        256,
        (c) => monogram(c, brand, 128, 128, 121),
        true,
      )
    : logo(k)
}
export function billboard(outlet) {
  const k = outlet[6] ? 4 : names.indexOf(outlet[0])
  return artwork('sign' + outlet[0], 1152, 360, (c, w, h) => {
    c.fillStyle = outlet[6] ? outlet[1] : ink[k]
    c.fillRect(0, 0, w, h)
    c.fillStyle = outlet[6] ? outlet[2] : accent[k]
    c.fillRect(0, 341, w, 10)
    outlet[6] ? monogram(c, outlet, 180, 173, 144) : emblem(c, k, 180, 173, 144)
    type(
      c,
      outlet[0],
      716,
      137,
      117,
      k === 1 ? 'white' : outlet[6] ? outlet[2] : accent[k],
      753,
      k === 0 || k === 2 ? 'Georgia' : 'Arial',
    )
    type(c, outlet[3], 716, 249, 38, outlet[6] ? outlet[2] : accent[k], 668)
  })
}
function menu(k, outlet) {
  const meal = outlet[4]
  return artwork('menu' + outlet[0], 1536, 392, (c, w, h) => {
    const paper = c.createLinearGradient(0, 0, w, h)
    paper.addColorStop(0, outlet[6] ? outlet[1] : ink[k])
    paper.addColorStop(1, '#121e20')
    c.fillStyle = paper
    c.fillRect(0, 0, w, h)
    const gold = '#f6cb88'
    c.strokeStyle = '#f7cf8e9e'
    c.lineWidth = 2
    c.strokeRect(14, 14, w - 28, h - 28)
    for (const x of [445, 996]) {
      c.fillStyle = '#ecc9888c'
      c.fillRect(x, 50, 2, 292)
    }
    outlet[6] ? monogram(c, outlet, 233, 134, 86) : emblem(c, k, 233, 134, 86)
    type(c, outlet[0].toUpperCase(), 233, 259, 45, cream, 375, 'Georgia')
    type(
      c,
      (outlet[6] ? outlet[3] : secondary[k]).split('').join(' '),
      233,
      310,
      16,
      gold,
      357,
    )
    type(c, 'T H E   K I T C H E N', 721, 75, 23, gold)
    type(c, meal, 721, 156, 44, cream, 472, 'Georgia')
    type(c, 'Made to order   /   8.75', 721, 227, 28, cream, 428, 'Georgia')
    type(c, 'A L L   D A Y    •    T A K E A W A Y', 721, 315, 16, gold)
    type(c, 'D R I N K S    &    S I D E S', 1250, 75, 23, gold)
    for (const [i, [word, price]] of [
      ['Cold brew', '3.50'],
      ['Spring water', '1.75'],
      ['Sea salt chips', '2.25'],
    ].entries()) {
      c.textAlign = 'left'
      c.font = 'bold 34px Georgia'
      c.fillStyle = cream
      c.fillText(word, 1049, 150 + 75 * i)
      c.textAlign = 'right'
      c.fillText(price, 1464, 150 + 75 * i)
      c.fillStyle = '#f6cb8844'
      c.fillRect(1047, 186 + 75 * i, 416, 1)
    }
  })
}
function mural(k) {
  return artwork('mural' + k, 1024, 512, (c, w, h) => {
    const g = c.createLinearGradient(0, 0, 0, h)
    g.addColorStop(0, k === 6 ? '#147386' : ink[k])
    g.addColorStop(0.68, '#efa66a')
    g.addColorStop(1, '#f7d49c')
    c.fillStyle = g
    c.fillRect(0, 0, w, h)
    c.fillStyle = '#ffdf9c'
    c.beginPath()
    c.arc(757, 242, 118, 0, 7)
    c.fill()
    for (let i = 0; i < 4; i++) {
      c.fillStyle = ['#805954', '#505261', '#304c55', '#143b40'][i]
      c.beginPath()
      c.moveTo(0, h)
      for (let x = 0; x <= w; x += 4)
        c.lineTo(
          x,
          180 +
            i * 62 +
            x * 0.1 +
            Math.sin(x * 0.012 + i * 3.2) * 36 +
            Math.sin(x * 0.056) * 4,
        )
      c.lineTo(w, h)
      c.fill()
    }
    type(c, k === 6 ? 'PACIFIC COAST' : 'M A L I B U', 346, 94, 55, cream, 616)
    type(
      c,
      k === 6 ? '01     /     DRIVE CALIFORNIA' : secondary[k],
      346,
      158,
      23,
      '#ffdb9b',
    )
  })
}
const bronze = 0xaf7d46,
  wood = 0x935536,
  steel = 0x1b252b,
  ivory = 0xf7e7cc
const panes = new T.MeshStandardMaterial({
  color: 0xadf7ec,
  transparent: true,
  opacity: 0.13,
  metalness: 0.63,
  roughness: 0.12,
  side: T.DoubleSide,
  depthWrite: false,
})
panes.onBeforeCompile = tint
function doors(parent, center, w) {
  const leaves = []
  for (const s of [-1, 1]) {
    const leaf = new T.Group(),
      m = new Batch()
    parent.add(leaf)
    for (const dir of [-1, 1]) {
      m.box(0, 1.34, dir * (w * 0.5 - 0.02), 0.057, 2.55, 0.04, steel)
      m.box(0, 1.34 + dir * 1.244, 0, 0.06, 0.072, w, steel)
    }
    m.box(0, 0.93, 0, 0.043, 0.032, w, ivory)
    m.box(0, 0.845, 0, 0.042, 0.012, w, ivory)
    m.box(-0.064, 1.14, -s * (w * 0.5 - 0.14), 0.039, 0.61, 0.03, bronze)
    plane(leaf, panes, 0, 1.33, 0, w, 2.5, -Math.PI / 2)
    m.mesh(leaf)
    leaves.push(leaf)
  }
  let opening = 0
  return (u, v, dt) => {
    const to = Math.abs(u - 14.7) < 3.88 && Math.abs(v - center) < 2.26 ? 1 : 0
    opening = T.MathUtils.damp(opening, to, to ? 9 : 4, dt)
    for (const [i, leaf] of leaves.entries())
      leaf.position.set(
        14.59 - 0.048 * i,
        0,
        center + (i * 2 - 1) * w * (0.5 + opening),
      )
  }
}
function desk(shop, m, b) {
  const z = -10.42,
    k = 6,
    blue = 0x113d50
  m.box(18, 0.018, z, 6.7, 0.1, 6.9, 0x817e75)
  m.box(21, 1.86, z, 0.25, 3.7, 6.9, blue)
  m.box(17.85, 1.76, -13.84, 6.66, 3.53, 0.19, blue)
  m.box(17.76, 3.48, z, 7.3, 0.24, 7.08, steel)
  m.box(14.35, 3.13, z, 0.48, 1.08, 6.85, blue)
  b.box(14.09, 2.67, z, 0.04, 0.042, 6.83, 0x73fff0)
  for (const side of [-1, 1]) {
    m.box(14.77, 0.37, z + side * 2.31, 0.24, 0.74, 2, blue)
    for (const j of [1.31, 2.4, 3.34])
      m.box(14.77, 1.56, z + side * j, 0.112, 3.14, 0.074, steel)
    plane(shop, panes, 14.78, 1.68, z + side * 2.31, 1.96, 1.9, -Math.PI / 2)
    for (let j = 0; j < 5; j++)
      m.box(14.51, 1.58, z + side * (2.83 + 0.122 * j), 0.13, 3.16, 0.073, wood)
  }
  plane(shop, logo(k), 14.061, 3.17, z - 2.22, 0.89, 0.89, -Math.PI / 2)
  plane(
    shop,
    artwork('rental', 1024, 164, (c) => {
      c.fillStyle = ink[k]
      c.fillRect(0, 0, 1024, 164)
      type(c, 'SWELL', 265, 88, 123, cream, 470)
      type(c, 'CAR  RENTAL', 753, 85, 57, accent[k], 423)
    }),
    14.062,
    3.17,
    z + 0.49,
    4.34,
    0.71,
    -Math.PI / 2,
  )
  plane(shop, mural(6), 20.848, 1.99, z - 0.63, 4.38, 2.19, -Math.PI / 2)
  for (let j = 0; j < 19; j++)
    m.box(17.77, 3.31, z + (j - 9) * 0.35, 6.34, 0.14, 0.109, wood)
  for (const x of [16.15, 19.23]) b.box(x, 3.19, z, 0.06, 0.066, 5.89, 0xe2ffff)
  m.box(18.98, 0.607, z, 0.78, 1.065, 5.05, blue)
  m.box(18.96, 1.164, z, 0.972, 0.088, 5.17, ivory)
  for (let i = -21; i <= 21; i++)
    m.box(18.565, 0.615, z + i * 0.115, 0.053, 1.052, 0.071, wood)
  plane(shop, logo(k), 18.52, 0.62, z, 0.78, 0.78, -Math.PI / 2)
  m.box(18.98, 1.433, z + 0.95, 0.076, 0.435, 0.677, steel)
  m.box(18.95, 1.275, z + 0.95, 0.324, 0.14, 0.32, steel)
  m.box(18.72, 1.24, z - 0.87, 0.26, 0.065, 0.44, 0x33383a)
  for (let i = 0; i < 3; i++)
    m.box(18.75, 1.282, z - 1 + i * 0.13, 0.111, 0.036, 0.061, 0xd8be89)
  // Numbered key fobs, with brass hooks and a mint return slot.
  m.box(20.782, 1.866, z + 2.34, 0.132, 2, 1.17, steel)
  for (let row = 0; row < 5; row++)
    for (let i = -1; i <= 1; i++) {
      const d = z + 2.34 + i * 0.32,
        y = 1.28 + row * 0.31
      m.box(20.67, y, d, 0.097, 0.067, 0.034, bronze)
      m.box(20.633, y - 0.076, d, 0.039, 0.116, 0.083, i ? 0x63dbbf : ivory)
    }
  for (const i of [-1, 1])
    m.box(10.83 + 1.57 * i, 0.022, z, 0.074, 0.018, 6.23, ivory)
  m.box(10.83, 0.022, z - 3.08, 3.24, 0.018, 0.085, ivory)
  m.box(13.72, 0.94, z - 2.62, 0.06, 1.88, 0.064, steel)
  m.box(13.72, 1.852, z - 2.62, 0.11, 0.685, 0.91, blue)
  plane(
    shop,
    artwork('bay', 304, 218, (c) => {
      c.fillStyle = ink[k]
      c.fillRect(0, 0, 304, 218)
      type(c, 'PICKUP', 152, 44, 41, accent[k])
      type(c, '01', 152, 144, 121, cream)
    }),
    13.645,
    1.852,
    z - 2.62,
    0.89,
    0.66,
    -Math.PI / 2,
  )
  const agent = walker(0xffd7ba, 0x185076)
  agent.root.position.set(19.77, 0.077, z + 0.21)
  agent.root.rotation.y = -Math.PI / 2
  shop.add(agent.root)
  return agent
}
const floors = []
function floor(k, large = false) {
  const wood = k === 0 || k === 4
  const key = k + (large ? 10 : 0)
  return (floors[key] ??= wood
    ? milled('oak', large ? 7 : 6, large ? 6 : 3, 0xdecfc6, 0.44)
    : milled('stone', 6, large ? 5 : 3, 0xfaeeda, 0.6))
}
function displayBar(group, k) {
  const m = new Batch(),
    b = new Batch()
  const metal = 0x68635d
  const pastries = []
  // Backlit pastry vitrine with a pair of trays.
  m.box(18.94, 1.218, -1.95, 0.658, 0.094, 1.18, steel)
  for (const z of [-2.5, -1.4])
    for (const x of [18.65, 19.19])
      m.box(x, 1.54, z, 0.024, 0.59, 0.024, bronze)
  plane(group, panes, 18.63, 1.54, -1.95, 1.096, 0.56, -Math.PI / 2)
  m.box(18.92, 1.838, -1.95, 0.62, 0.04, 1.166, steel)
  for (let i = 0; i < 2; i++) {
    const y = 1.281 + i * 0.269
    m.box(18.94, y, -1.95, 0.511, 0.019, 1.024, ivory)
    b.box(18.7, y + 0.228, -1.95, 0.032, 0.019, 1.03, 0xffd6a8)
    for (let j = 0; j < 4; j++)
      for (let d = 0; d < 2; d++) {
        const x = 18.82 + d * 0.202,
          z = -2.341 + j * 0.252
        if (k === 0 && i === 1) {
          pastries.push([
            x,
            y + 0.011,
            z,
            Math.PI / 2 + 0.16 * Math.sin(12 * j + 7 * d),
          ])
          continue
        }
        m.pole(
          [x, y, z],
          [x, y + 0.089, z],
          0.064,
          0.093,
          i ? 0xb16d34 : 0x864627,
          14,
        )
        m.pole(
          [x, y + 0.089, z],
          [x, y + 0.137, z],
          0.093,
          0.022,
          i ? 0xdaa463 : 0x45281d,
          14,
        )
        for (let l = -1; l <= 1; l++)
          m.box(
            x - 0.032,
            y + 0.118,
            z + 0.026 * l,
            0.046,
            0.014,
            0.013,
            0xe6b277,
          )
      }
  }
  // Group heads, steam wand, stacked cups and grinder.
  if (pastries.length) placeProps(group, 'cafe-pastry', pastries)
  espresso(m, b, 19.63, 1.154, 1.918, k === 0 ? 0x244539 : 0x9a372a)
  m.box(18.668, 1.23, 0.333, 0.21, 0.068, 0.28, 0x302821)
  for (let i = 0; i < 9; i++)
    m.box(18.664, 1.27 + i * 0.003, 0.33, 0.176, 0.003, 0.19, 0xe7d7bd)
  for (let i = -1; i <= 1; i++) {
    const z = 0.931 + 0.143 * i
    for (let j = 0; j < 4; j++)
      b.box(
        18.65,
        1.309 - 0.017 * j,
        z,
        0.009,
        0.01,
        0.093,
        j === 3 ? 0x1c746a : 0x35687a,
      )
  }
  // Shallow subway tiles behind the worktop and fluted brass trim.
  for (let i = -7; i <= 7; i++) {
    m.box(20.6, 1.28 + i * 0.148, 0, 0.037, 0.014, 5.59, 0x573b27)
    for (let j = -8; j <= 8; j++)
      m.box(
        20.602,
        1.352 + i * 0.148,
        j * 0.312 + (i % 2) * 0.156,
        0.036,
        0.137,
        0.01,
        0x412615,
      )
  }
  for (let i = 0; i < 6; i++)
    m.box(18.552, 0.13 + i * 0.183, 0, 0.018, 0.011, 5.31, 0x673f22)
  b.box(18.515, 1.059, 0, 0.052, 0.027, 5.55, 0xffba67)
  m.box(18.514, 0.136, 0, 0.053, 0.076, 5.56, bronze)
  m.mesh(group)
  b.mesh(group, new T.MeshBasicMaterial({ vertexColors: true }), false)
}
export function buildBranch(shop, brand, m, b) {
  const k = brand[6] ? 4 : names.indexOf(brand[0])
  const deep = new T.Color(brand[6] ? brand[1] : ink[k]),
    punch = new T.Color(brand[6] ? brand[2] : accent[k])
  const side = desk(shop, m, b)
  const coffee = k === 0
  const centerDoors = doors(shop, 0, 1.396),
    hireDoors = doors(shop, -10.42, 1.31)
  const near = new T.Group()
  shop.add(near)
  const ground = plane(
    near,
    floor(k),
    17.94,
    0.076,
    0,
    13.59,
    6.18,
    -Math.PI / 2,
  )
  ground.rotation.order = 'YXZ'
  ground.rotation.x = -Math.PI / 2
  ground.receiveShadow = true
  plane(shop, menu(k, brand), 20.54, 2.416, 0, 5.41, 1.38, -Math.PI / 2)
  for (const s of [-1, 1]) {
    const z = s * 6.784
    plane(
      near,
      mural(brand[6] ? 6 : k),
      17.742,
      2.047,
      z,
      4.42,
      2.21,
      s === 1 ? Math.PI : 0,
    )
    for (const h of [0.921, 3.17])
      m.box(17.742, h, z, 4.56, 0.046, 0.077, bronze)
  }
  displayBar(near, k)
  const cool = roadsideRoom(near, k)
  // Different silhouettes, trim systems, awnings and colour bands per chain.
  const fascia = coffee ? 0x123b31 : k === 2 ? 0xfbefe1 : deep
  m.box(14.236, 3.232, 0, 1.222, 1.044, 13.96, fascia)
  m.box(14.052, 3.806, 0, 1.65, 0.144, 14.24, steel)
  m.box(14.052, 2.737, 0, 1.65, 0.094, 14.24, steel)
  b.box(13.293, 2.689, 0, 0.076, 0.03, 13.95, k === 1 ? 0xffae23 : 0xffd397)
  // Recessed entrance lights, ribbed walk-off mat and brushed threshold.
  // Leave both sliding leaves free to travel behind the trim.
  m.box(13.85, 0.01, 0, 1.28, 0.012, 2.62, 0x29292a)
  for (let j = -7; j <= 7; j++) {
    const x = 13.83 + j * 0.076
    m.quad(
      [x, 0.019, -1.23],
      [x, 0.019, 1.23],
      [x + 0.039, 0.019, 1.23],
      [x + 0.039, 0.019, -1.23],
      0x514d45,
    )
  }
  m.box(14.61, 0.028, 0, 0.28, 0.046, 2.7, 0x91877b)
  m.box(14.36, 2.63, 0, 0.27, 0.112, 3.03, steel)
  m.box(14.21, 2.63, 0, 0.08, 0.079, 0.26, 0x141619)
  // The approach-side end wall is exposed above the asphalt return.
  // Wrap the shop colours and carry its existing window badge around.
  m.box(18, 0.29, 7.004, 6.49, 0.48, 0.03, fascia)
  m.box(18, 3.13, 7.004, 6.49, 0.36, 0.03, fascia)
  m.box(18, 2.922, 7.008, 6.49, 0.056, 0.03, bronze)
  for (let j = 0; j < 12; j++)
    m.box(
      14.87 + j * 0.139,
      1.74,
      7.011,
      0.085,
      2.39,
      0.056,
      coffee ? wood : deep,
    )
  plane(shop, mark(k, brand), 18.85, 1.79, 7.017, 1.66, 1.66)
  for (const s of [-1, 1]) {
    m.box(14.38, 1.33, s * 1.455, 0.085, 2.62, 0.11, bronze)
    b.box(14.33, 1.59, s * 1.455, 0.017, 1.88, 0.029, 0xffcf90)
    m.box(13.72, 2.679, s * 0.96, 0.32, 0.061, 0.32, steel)
    b.box(13.72, 2.645, s * 0.96, 0.228, 0.015, 0.228, 0xffe3b5)
    for (let j = 0; j < 10; j++) {
      const z = s * (5.57 + j * 0.141)
      m.box(
        14.531,
        1.415,
        z,
        0.193,
        2.708,
        0.081,
        coffee ? wood : k === 2 ? deep : punch,
      )
    }
    for (let j = 0; j < 26; j++) {
      const z = s * (1.44 + j * 0.155)
      m.box(14.626, 0.458, z, 0.09, 0.757, 0.142, coffee ? wood : deep)
    }
    if (k === 2 || k === 5) {
      for (let j = 0; j < 12; j++)
        m.box(
          13.603,
          3.249,
          s * (3.38 + j * 0.31),
          0.064,
          0.929,
          0.239,
          k === 2 ? deep : j % 2 ? punch : ivory,
        )
    } else if (k === 1) {
      for (let j = 0; j < 20; j++) {
        const pt = (t) => [
          13.532,
          2.935 + 0.615 * Math.sin(t * Math.PI),
          s * (4.61 + t * 1.67),
        ]
        m.pole(pt(j / 20), pt((j + 1) / 20), 0.076, 0.076, punch, 10)
      }
    } else if (k === 4) {
      for (let j = 0; j < 32; j++) {
        const z = s * (3.43 + j * 0.11)
        m.pole([13.12, 2.76, z], [13.83, 3.62, z], 0.081, 0.081, 0xa82820, 9)
      }
    } else {
      for (let j = 0; j < 18; j++)
        m.box(
          13.572,
          3.243,
          s * (3.437 + j * 0.198),
          0.1,
          0.84,
          0.076,
          coffee ? wood : punch,
        )
    }
    // Printed window graphics, brass sill, pendant globes.
    m.box(14.552, 0.93, s * 3.525, 0.208, 0.055, 4.33, bronze)
    plane(
      shop,
      mark(k, brand),
      14.49,
      1.784,
      s * 3.94,
      0.837,
      0.837,
      -Math.PI / 2,
    )
    for (let j = 0; j < 3; j++) {
      const x = 15.842,
        z = s * (2.09 + j * 1.675)
      m.pole([x, 3.325, z], [x, 2.49, z], 0.011, 0.011, steel)
      m.pole([x, 2.435, z], [x, 2.589, z], 0.215, 0.037, bronze, 18)
      b.pole([x, 2.354, z], [x, 2.444, z], 0.057, 0.087, 0xffdfae, 14)
    }
  }
  const cutLogo = artwork(
    'wordmark' + brand[0],
    1536,
    251,
    (c, w, h) => {
      type(
        c,
        brand[0].toUpperCase(),
        w / 2,
        87,
        141,
        k === 2
          ? brand[6]
            ? brand[1]
            : ink[k]
          : k === 1
            ? brand[6]
              ? brand[2]
              : accent[k]
            : cream,
        1442,
        coffee ? 'Georgia' : 'Arial',
      )
      type(
        c,
        (brand[6] ? brand[3] : secondary[k]).split('').join(' '),
        w / 2,
        204,
        39,
        k === 2
          ? brand[6]
            ? brand[1]
            : ink[k]
          : brand[6]
            ? brand[2]
            : accent[k],
        1294,
      )
    },
    true,
  )
  plane(shop, cutLogo, 13.586, 3.237, 0.538, 5.014, 0.82, -Math.PI / 2)
  plane(shop, mark(k, brand), 13.22, 3.23, -2.656, 1.095, 1.095, -Math.PI / 2)
  // The canopy is also the high-speed identification sign.
  m.box(7.189, 4.284, 0, 0.133, 0.569, 19.21, deep)
  plane(shop, cutLogo, 7.109, 4.3, 0, 3.26, 0.527, -Math.PI / 2)
  for (const s of [-1, 1]) {
    m.box(11.73, 4.237, s * 9.626, 9.11, 0.733, 0.117, deep)
    plane(
      shop,
      cutLogo,
      11.64,
      4.249,
      s * 9.701,
      4.22,
      0.675,
      s < 0 ? Math.PI : 0,
    )
    plane(
      shop,
      mark(k, brand),
      11.64 - s * 2.779,
      4.23,
      s * 9.748,
      1.296,
      1.296,
      s < 0 ? Math.PI : 0,
    )
    b.box(11.733, 3.909, s * 9.708, 9.118, 0.029, 0.029, 0xffcf84)
  }
  for (let j = 0; j < 18; j++)
    m.box(11.68, 4.018, -8.79 + j * 1.028, 8.66, 0.09, 0.062, 0x544736)
  const r = rand(96 + k)
  for (let j = 0; j < 70; j++) {
    const z = -6.7 + j * 0.193
    const h = 0.108 + r() * 0.23
    m.pole(
      [14.118, 3.872, z],
      [14.075 + r() * 0.14, 3.88 + h, z + 0.116],
      0.066,
      0.026,
      j % 3 ? 0x46562e : 0x6f7a45,
    )
  }
  return (time, d, u, v, dt) => {
    near.visible = d < 42
    side.root.visible = d < 56
    if (d > 58) return
    side.pose(time + 0.76, 0, 0)
    side.root.rotation.y = -Math.PI / 2 + 0.16 * Math.sin(time * 0.86)
    cool(u, v, dt)
    centerDoors(u, v, dt)
    hireDoors(u, v, dt)
  }
}

// Smaller waterfront branches reuse the same material palette with
// separate guest services, board merchandising and an espresso bar.
export function waterfront(parent, m, venue) {
  const { z, paint: theme, banner, kind, accent } = venue
  const i = { cafe: 0, surf: 1, hotel: 2 }[kind]
  const group = new T.Group()
  parent.add(group)
  group.position.z = z
  const interior = new T.Group()
  group.add(interior)
  waterfrontRoom(interior, venue)
  if (kind === 'cafe') coffeeBar(interior, venue, artwork)
  const floorMesh = plane(
    group,
    floor([0, 4, 6][i], true),
    20,
    0.122,
    0,
    15.56,
    11.72,
    -Math.PI / 2,
  )
  floorMesh.rotation.order = 'YXZ'
  floorMesh.rotation.x = -Math.PI / 2
  floorMesh.receiveShadow = true
  const board = artwork('town/' + venue.uid, 1536, 390, (c, w, h) => {
    if (kind === 'cafe') return menuBoard(c, w, h, venue)
    c.fillStyle = theme
    c.fillRect(0, 0, w, h)
    type(c, banner, 768, 90, 92, cream, 1280, i === 2 ? 'Georgia' : 'Arial')
    c.fillStyle = '#ffedba'
    c.fillRect(90, 169, w - 180, 3)
    for (let j = 0; j < 3; j++) {
      const x = 300 + j * 470
      type(
        c,
        [
          ['On the bar', 'In the cooler', 'Kitchen'],
          ['PACIFIC', 'SUNSET', 'PEARL'],
          ['PENTHOUSE', 'OCEAN VIEW', 'CITY VIEW'],
        ][i][j],
        x,
        239,
        37,
        '#fdd59e',
        413,
      )
      type(
        c,
        [
          ['Espresso', 'Spring water', 'Lunch'],
          ['Glacier blue', 'Canyon red', 'Coast white'],
          ['08 · 10', '04 · 07', '01 · 03'],
        ][i][j],
        x,
        311,
        42,
        cream,
      )
    }
  })
  plane(group, board, 25.723, 2.324, 0, 5.78, 1.39, -Math.PI / 2)
  for (let s of [-1, 1]) {
    if (venue.architecture === "twin-bay") break
    plane(group, panes, 13.992, 1.67, s * 4.49, 6.85, 1.93, -Math.PI / 2)
    // Sewn valance and a rolled hem below the canopy. End bays close
    // against the frame while the central doorway stays unobstructed.
    for (let n = 0; n < 16; n++) {
      const d = z + s * (0.252 + 0.487 * n)
      const cloth = n % 2 ? ivory : accent
      const point = (i, h) => [11.843, h, d + 0.487 * (i / 6 - 0.5)]
      const hem = (i) => point(i, 2.923 - 0.087 * Math.sin((Math.PI * i) / 6))
      for (let i = 0; i < 6; i++) {
        m.quad(point(i, 3.12), point(i + 1, 3.12), hem(i + 1), hem(i), cloth)
        m.quad(
          hem(i),
          hem(i + 1),
          point(i + 1, hem(i + 1)[1] - 0.014),
          point(i, hem(i)[1] - 0.014),
          ivory,
        )
      }
    }
    for (let n = 0; n < 16; n++)
      m.box(
        13.066,
        3.067,
        z + s * (0.252 + 0.487 * n),
        2.423,
        0.17,
        0.479,
        n % 2 ? ivory : accent,
      )
    for (let j = 0; j < 6; j++)
      m.box(13.771, 1.81, z + s * (7.012 + 0.138 * j), 0.229, 3.38, 0.082, wood)
    m.box(13.821, 0.72, z + s * 4.06, 0.43, 0.106, 6.28, wood)
    for (let j = 0; j < 5; j++) {
      const d = z + s * (1.32 + j * 1.39)
      m.pole([12.12, 2.88, d], [12.12, 2.98, d], 0.045, 0.045, bronze, 9)
      m.pole([12.12, 2.764, d], [12.12, 2.887, d], 0.09, 0.052, ivory, 10)
    }
  }
  for (let j = 0; j < 44; j++)
    m.box(
      21.878,
      0.552,
      z - 2.94 + j * 0.136,
      0.074,
      0.952,
      0.101,
      i === 2 ? bronze : wood,
    )
  if (i === 2) {
    m.box(22.24, 1.18, z - 0.977, 0.28, 0.058, 0.324, steel)
    m.pole(
      [22.24, 1.21, z - 0.977],
      [22.24, 1.317, z - 0.977],
      0.104,
      0.061,
      bronze,
      18,
    )
    m.pole(
      [22.24, 1.317, z - 0.977],
      [22.24, 1.344, z - 0.977],
      0.024,
      0.024,
      bronze,
      12,
    )
    for (let j = -6; j <= 6; j++) {
      m.box(25.68, 1.228, z + j * 0.318, 0.213, 0.647, 0.284, wood)
      for (let k = 0; k < 4; k++)
        m.box(25.561, 1 + k * 0.138, z + j * 0.318, 0.025, 0.112, 0.244, steel)
    }
  } else if (i === 1) {
    for (const side of [-1, 1])
      for (let j = 0; j < 3; j++) {
        const x = 16 + j * 1.1
        const board = new T.Mesh(new T.SphereGeometry(1, 24, 32), coatSurf(j))
        board.position.set(x, 1.39, side * 4.2)
        board.scale.set(0.149, 1.375, 0.387)
        board.rotation.z = -0.08
        board.rotation.y = Math.PI / 2
        group.add(board)
        m.box(x - 0.152, 1.52, z + side * 4.2, 0.018, 2.11, 0.038, ivory)
      }
  }
  return interior
}
const boardsurf = [0, 1, 2].map(surfArt)
function coatSurf(i) {
  return boardsurf[i]
}
