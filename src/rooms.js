import { milled } from './textiles'
// Shared, local-space fit-out. Structural geometry and collision remain with
// the building. Props, baked lighting and moving fronts live in the near LOD.
import * as T from 'three'
import { Batch, plane, paint, rand } from './geometry'

const bronze = 0xc28f52,
  black = 0x211f1c,
  oak = 0x7b4c33,
  paper = 0xf2dec2
const lamps = new T.MeshBasicMaterial({ vertexColors: true })
const maps = new Map()
function art(key, w, h, draw, alpha = false) {
  if (!maps.has(key)) {
    const m = new T.MeshBasicMaterial({
      map: paint(w, h, draw),
      transparent: alpha,
      depthWrite: !alpha,
    })
    maps.set(key, m)
  }
  return maps.get(key)
}
function grain(c, w, h, count) {
  const rng = rand(222)
  for (let i = 0; i < count; i++) {
    c.fillStyle = i % 2 ? '#160d0712' : '#fff2ce16'
    c.fillRect(rng() * w, rng() * h, 1 + rng() * 2, 1 + rng() * 2)
  }
}
function spot(group, x, y, z, w, d, lit = false) {
  const mat = art(
    'spot' + lit,
    128,
    128,
    (c) => {
      const g = c.createRadialGradient(64, 64, 0, 64, 64, 64)
      g.addColorStop(0, lit ? '#ffbd6cb3' : '#160e0ace')
      g.addColorStop(0.44, lit ? '#ffc58048' : '#21130f82')
      g.addColorStop(1, '#26130700')
      c.fillStyle = g
      c.fillRect(0, 0, 128, 128)
    },
    true,
  )
  const o = plane(group, mat, x, y, z, w, d)
  o.rotation.x = -Math.PI / 2
}
function panel(group, x, y, z, w, h, hotel = false) {
  const surface = art('fluted' + hotel, 1024, 256, (c, w, h) => {
    for (let i = 0; i < w; i += 16) {
      const b = c.createLinearGradient(i, 0, i + 16, 0)
      for (const [k, col] of [
        [0, '#271915'],
        [0.19, '#503326'],
        [0.36, hotel ? '#85654a' : '#9a5837'],
        [0.72, hotel ? '#5f4634' : '#774431'],
        [1, '#291911'],
      ])
        b.addColorStop(k, col)
      c.fillStyle = b
      c.fillRect(i, 0, 16, h)
    }
    grain(c, w, h, 32000)
    const shade = c.createLinearGradient(0, 0, 0, h)
    shade.addColorStop(0, '#ffe0adcc')
    shade.addColorStop(0.23, '#ffa75824')
    shade.addColorStop(0.59, '#28130a12')
    shade.addColorStop(1, '#0c0807d9')
    c.fillStyle = shade
    c.fillRect(0, 0, w, h)
  })
  plane(group, surface, x, y, z, w, h, -Math.PI / 2)
}
function print(group, x, y, z, w, h, index, rot) {
  const m = art('coast-print' + index, 768, 512, (c, w, h) => {
    const tones = [
      ['#0c3840', '#e0a268', '#d55930'],
      ['#193c58', '#a3d3c4', '#136672'],
      ['#56313a', '#efa967', '#c44d36'],
    ][index % 3]
    c.fillStyle = '#f4e4c1'
    c.fillRect(0, 0, w, h)
    const g = c.createLinearGradient(0, 0, 0, 440)
    g.addColorStop(0, tones[1])
    g.addColorStop(1, '#ffe09c')
    c.fillStyle = g
    c.fillRect(26, 26, 716, 390)
    c.fillStyle = '#fff1bf'
    c.beginPath()
    c.arc(519, 182, 105, 0, Math.PI * 2)
    c.fill()
    const rng = rand(94 + index)
    for (let i = 0; i < 6; i++) {
      c.fillStyle = i < 2 ? tones[2] : i === 2 ? '#457477' : tones[0]
      c.globalAlpha = 0.52 + i * 0.095
      c.beginPath()
      c.moveTo(26, 416)
      for (let u = 0; u <= 716; u += 2)
        c.lineTo(
          26 + u,
          173 +
            34 * i +
            (57 - 7 * i) * Math.sin(u * 0.006 + i * 1.26 + index) +
            Math.sin(u * 0.033) * 9 +
            rng() * 5,
        )
      c.lineTo(742, 416)
      c.fill()
    }
    c.globalAlpha = 1
    c.fillStyle = '#f2cc96'
    for (let i = 0; i < 335; i++)
      c.fillRect(40 + 650 * rng(), 346 + rng() * 68, rng() * 46, 1.4)
    c.fillStyle = tones[0]
    c.font = 'bold 30px Georgia'
    c.fillText(['POINT DUME', 'SANTA MONICA', 'BIG SUR'][index % 3], 33, 472)
    c.font = 'bold 15px sans-serif'
    c.textAlign = 'right'
    c.fillText('P A C I F I C    C O A S T    /    0' + (index + 1), 726, 470)
    grain(c, w, h, 38000)
  })
  plane(group, m, x, y, z, w, h, rot)
}
function fern(m, x, y, z, s, seed) {
  const r = rand(seed)
  m.pole([x, y, z], [x, y + s * 0.4, z], 0.169 * s, 0.22 * s, paper, 14)
  m.pole([x, y + s * 0.391, z], [x, y + s * 0.401, z], 0.22 * s, 0, black, 14)
  for (let i = 0; i < 30; i++) {
    const a = i * 2.4,
      k = 0.15 + r() * 0.39,
      h = 0.38 + r() * 0.82,
      dx = Math.cos(a) * s,
      dz = Math.sin(a) * s
    const p = [x, y + 0.395 * s, z]
    const col = [0x2a4630, 0x577438, 0x376049, 0x6b853e][i % 4]
    let a1 = p,
      a2 = p
    for (let j = 1; j <= 5; j++) {
      const u = j / 5,
        width = 0.055 * Math.sin(u * Math.PI)
      const py = y + s * (0.4 + h * (u - 0.45 * k * u * u)),
        px = x + dx * k * u * u,
        pz = z + dz * k * u * u
      const b1 = [px + dz * width, py, pz - dx * width],
        b2 = [px - dz * width, py, pz + dx * width]
      m.quad(a1, b1, b2, a2, col)
      a1 = b1
      a2 = b2
    }
  }
}
function lamp(m, b, x, y, z) {
  m.pole([x, y, z], [x, y + 0.023, z], 0.127, 0.132, bronze, 20)
  m.pole([x, y + 0.02, z], [x, y + 0.348, z], 0.019, 0.016, bronze, 12)
  b.pole([x, y + 0.314, z], [x, y + 0.54, z], 0.204, 0.143, 0xffd297, 30)
  m.pole([x, y + 0.536, z], [x, y + 0.55, z], 0.146, 0.146, bronze, 30)
}
function face(group, x, y, z, w, h, line, small, dark = '#173331') {
  const mat = art(line + small + dark, 768, 196, (c, w, h) => {
    c.fillStyle = dark
    c.fillRect(0, 0, w, h)
    c.strokeStyle = '#ddbd80'
    c.lineWidth = 3
    c.strokeRect(9, 9, w - 18, h - 18)
    c.fillStyle = '#f3dfbf'
    c.font = 'bold 63px Georgia'
    c.textAlign = 'center'
    c.fillText(line, w / 2, 100, w - 80)
    c.font = 'bold 26px sans-serif'
    c.fillStyle = '#e7b67f'
    c.fillText(small, w / 2, 153, w - 80)
  })
  plane(group, mat, x, y, z, w, h, -Math.PI / 2)
}
function addCooler(group, m, b) {
  const fronts = []
  const glass = art(
    'chiller',
    256,
    512,
    (c, w, h) => {
      const g = c.createLinearGradient(0, 0, w, h)
      for (const [k, col] of [
        [0, '#beeafd55'],
        [0.26, '#e0f7ff2e'],
        [0.27, '#f0ffff56'],
        [0.35, '#daefff36'],
        [0.36, '#8ab2c62d'],
        [0.72, '#20354140'],
        [1, '#10314595'],
      ])
        g.addColorStop(k, col)
      c.fillStyle = g
      c.fillRect(0, 0, w, h)
      const rng = rand(32)
      for (let i = 0; i < 2100; i++) {
        const x = rng() * w,
          y = rng() * h
        if (x > 31 && x < 224 && y > 41 && y < 437) continue
        c.fillStyle = '#d8f4ff56'
        c.fillRect(x, y, 1, 1.5)
      }
    },
    true,
  )
  m.box(19.97, 1.365, 4.75, 0.056, 2.54, 3.62, 0x143242)
  m.box(19.73, 0.22, 4.75, 0.42, 0.27, 3.64, black)
  for (let i = 0; i < 6; i++)
    m.box(19.506, 0.135 + i * 0.028, 4.75, 0.037, 0.009, 3.51, 0x56595c)
  for (let i = 0; i < 3; i++) {
    const door = new T.Group(),
      f = new Batch()
    group.add(door)
    const z = 3.555 + i * 1.195
    fronts.push({ door, z })
    door.position.set(19.53 - i * 0.029, 0, z)
    for (const s of [-1, 1]) {
      f.box(0, 1.371, s * 0.58, 0.032, 2.133, 0.038, black)
      f.box(0, 1.371 + s * 1.047, 0, 0.037, 0.054, 1.19, black)
    }
    f.box(-0.055, 1.28, 0.493, 0.039, 0.744, 0.034, bronze)
    for (const y of [0.95, 1.61])
      f.box(-0.039, y, 0.493, 0.082, 0.036, 0.035, bronze)
    f.mesh(door, undefined, false)
    plane(door, glass, 0, 1.368, 0, 1.126, 2.036, -Math.PI / 2)
    for (let k = 0; k < 5; k++)
      b.box(19.655, 0.735 + k * 0.403, z, 0.022, 0.014, 1.15, 0xd2f6ff)
  }
  return (u, v, dt) => {
    const active =
      u > 17.62 && u < 20 && v > 2.85 && v < 6.68
        ? Math.max(0, Math.min(2, Math.round((v - 3.555) / 1.195)))
        : -1
    fronts.forEach(({ door, z }, i) => {
      door.position.z = T.MathUtils.damp(
        door.position.z,
        z + (active === i ? (i === 2 ? -1 : 1) * 1.074 : 0),
        5.4,
        dt || 0,
      )
    })
  }
}
export function roadsideRoom(group, k) {
  const m = new Batch(),
    b = new Batch()
  const cooler = addCooler(group, m, b)
  for (const z of [-5.5, -2.8, 2.8, 5.5]) {
    const top = new T.Mesh(
      new T.CylinderGeometry(0.572, 0.573, 0.028, 48),
      milled('walnut', 1, 1, 0xbb8a62, 0.42),
    )
    top.position.set(16, 0.862, z)
    top.receiveShadow = true
    group.add(top)
  }
  const counter = new T.Mesh(
    new T.BoxGeometry(1.076, 0.103, 5.67),
    milled('stone', 2.12, 1, 0xf9e9d5, 0.24),
  )
  counter.position.set(18.957, 1.13, 0)
  counter.receiveShadow = true
  group.add(counter)
  panel(group, 18.528, 0.598, 0, 5.431, 0.903)
  b.box(18.507, 1.055, 0, 0.036, 0.016, 5.448, 0xffdf9a)
  for (const z of [-2.745, 2.745])
    m.box(18.54, 0.604, z, 0.084, 0.943, 0.036, bronze)
  spot(group, 18.48, 0.082, 0, 1.97, 7.95)
  for (const s of [-1, 1]) {
    m.box(19.69, 2.566, s * 4.75, 0.52, 0.359, 3.68, black)
    face(
      group,
      19.419,
      2.562,
      s * 4.75,
      3.61,
      0.392,
      s > 0 ? 'T I D E    /    1.75' : 'S E A   S A L T    /    2.25',
      s > 0
        ? 'C H I L L E D    S P R I N G    W A T E R'
        : 'K E T T L E    C H I P S',
      s > 0 ? '#0c3546' : '#702f20',
    )
    spot(group, 19.445, 0.081, 4.75 * s, 1.51, 4.36)
    for (const y of [0.383, 0.786, 1.189, 1.592, 1.995]) {
      for (let i = -2; i <= 2; i++) {
        const d = s * 4.75 + i * 0.766
        m.box(19.6, y, d, 0.026, 0.058, 0.185, paper)
        m.box(19.584, y + 0.004, d, 0.015, 0.026, 0.105, black)
      }
      b.box(
        19.68,
        y + 0.344,
        s * 4.75,
        0.033,
        0.015,
        3.49,
        s < 0 ? 0xffcd87 : 0xbfe8ef,
      )
    }
    for (const d of [2.8, 5.5]) {
      spot(group, 16, 0.084, d * s, 2.54, 2.81)
      const z = s * d + 0.213
      fern(m, 16, 0.876, z, 0.228, d * 40)
      m.box(16.186, 0.881, z - 0.29, 0.184, 0.012, 0.266, 0xf4dfb3)
      for (let i = 0; i < 7; i++)
        m.box(
          16.187,
          0.889,
          z - 0.38 + i * 0.026,
          0.114,
          0.002,
          0.006,
          0x442b21,
        )
    }
    for (let i = 0; i < 4; i++) {
      const z = s * (2.74 + i * 1.097)
      m.pole([19.25, 3.18, z], [19.25, 2.856, z], 0.01, 0.01, bronze, 8)
      fern(m, 19.25, 2.71, z, 0.379, 43 + i)
    }
    for (let i = 0; i < 3; i++)
      m.box(18.08, 0.18 + i * 0.205, s * 6.709, 5.73, 0.048, 0.069, bronze)
    m.box(20.491, 2.419, 2.738 * s, 0.065, 1.427, 0.05, bronze)
  }
  for (const y of [1.704, 3.13]) m.box(20.51, y, 0, 0.062, 0.041, 5.55, bronze)
  for (let j = 0; j < 3; j++) {
    const z = -0.704 + 0.142 * j
    m.pole([18.665, 1.18, z], [18.665, 1.343, z], 0.054, 0.059, 0x145344, 14)
    for (let i = -3; i <= 3; i++)
      m.pole(
        [18.665, 1.288, z],
        [18.665 + i * 0.012, 1.47 + 0.021 * Math.sin(i), z + i * 0.004],
        0.005,
        0.005,
        paper,
      )
  }
  face(
    group,
    18.425,
    0.621,
    0,
    1.402,
    0.457,
    k === 0 ? 'Moonbucks' : 'Pacific Pantry',
    'M A L I B U    •    C A L I F O R N I A',
  )
  m.box(18.469, 0.621, 0, 0.081, 0.481, 1.438, bronze)
  face(
    group,
    18.59,
    1.35,
    0.941,
    0.498,
    0.203,
    'ORDER HERE',
    'C A R D    •    C A S H',
  )
  m.box(18.61, 1.35, 0.941, 0.035, 0.22, 0.516, black)
  m.mesh(group, undefined, false)
  b.mesh(group, lamps, false)
  return cooler
}
export function waterfrontRoom(group, { kind, tables, name, room, seed }) {
  const m = new Batch(),
    b = new Batch()
  const hotel = kind === 'hotel',
    surf = kind === 'surf'
  const color = { cafe: 0x123e3c, surf: 0x733921, hotel: 0x182535 }[kind]
  // Layered cove around a slatted canopy. Warm pool over the worktop.
  m.box(20, 3.825, 0, 11.48, 0.105, 15.48, color)
  for (let n = 0; n < 66; n++)
    m.box(
      14.43 + n * 0.171,
      3.737,
      0,
      0.091,
      0.102,
      15.52,
      hotel ? 0x583a2a : oak,
    )
  for (const s of [-1, 1]) {
    m.box(20, 3.62, s * 7.27, 11.49, 0.325, 0.96, color)
    b.box(20, 3.634, s * 6.776, 11.5, 0.032, 0.044, 0xffd696)
    m.box(
      20,
      1.81,
      s * 7.695,
      11.85,
      3.419,
      0.112,
      hotel ? 0x263749 : surf ? 0x285854 : 0xddc39c,
    )
    for (let k = 0; k < 3; k++) {
      const x = 16.64 + 3.36 * k
      m.box(x, 2.51, s * 7.563, 2.568, 1.719, 0.074, bronze)
      print(group, x, 2.51, s * 7.512, 2.47, 1.633, k, s > 0 ? Math.PI : 0)
      m.box(x, 3.418, s * 7.381, 1.084, 0.047, 0.131, bronze)
      b.box(x, 3.384, s * 7.361, 0.976, 0.019, 0.047, 0xffe8ba)
      m.box(20.5, 2.744, s * (1.41 + 2.1 * k), 0.278, 0.043, 0.253, bronze)
      b.pole(
        [20.5, 2.732, s * (1.41 + 2.1 * k)],
        [20.5, 2.788, s * (1.41 + 2.1 * k)],
        0.237,
        0.237,
        0xffdf9c,
        16,
      )
    }
    for (const x of [14.46, 18.32, 21.63, 24.93]) {
      m.box(x, 1.78, s * 7.601, 0.148, 3.394, 0.216, oak)
      m.box(x, 1.78, s * 7.478, 0.045, 3.375, 0.036, bronze)
    }
    m.box(25.782, 1.86, s * 4.794, 0.054, 3.532, 3.945, color)
    for (let level = 0; level < 3; level++) {
      const h = 0.947 + level * 0.59,
        z = s * 4.69
      b.box(25.137, h, z, 0.042, 0.015, 3.08, 0xffe8b8)
      if (hotel)
        for (let j = 0; j < 26; j++) {
          const zz = z - 1.456 + j * 0.112
          const ht = 0.208 + 0.139 * Math.abs(Math.sin(j * 37 + level))
          m.box(
            25.086,
            h + 0.1 + ht * 0.5,
            zz,
            0.213,
            ht,
            0.098,
            [0xb48b5d, 0x415765, 0x723e2f, 0x344342, 0xefdbba][(j + level) % 5],
          )
          m.box(24.976, h + 0.164, zz, 0.009, 0.015, 0.074, bronze)
        }
    }
    fern(m, 21.98, 0.125, s * 3.4, 1.468, seed)
    spot(group, 21.97, 0.129, s * 3.4, 2.2, 1.93)
    if (hotel) {
      // Walnut, linen and a woven rug with a brass reading lamp.
      const rug = art('runner', 768, 512, (c, w, h) => {
        c.fillStyle = '#733e30'
        c.fillRect(0, 0, w, h)
        for (let r = 0; r < 4; r++) {
          c.strokeStyle = r % 2 ? '#c49f69' : '#253441'
          c.lineWidth = 5
          c.strokeRect(
            r * 11 + 14,
            r * 11 + 14,
            w - r * 22 - 28,
            h - r * 22 - 28,
          )
        }
        c.fillStyle = '#19323e'
        c.fillRect(60, 60, w - 120, h - 120)
        for (let j = 0; j < 17; j++)
          for (let n = 0; n < 10; n++) {
            c.save()
            c.translate(82 + j * 37, 83 + n * 38)
            c.rotate(0.785)
            c.strokeStyle = '#c9ac76'
            c.lineWidth = 2
            c.strokeRect(-12, -12, 24, 24)
            c.fillStyle = '#aa6245'
            c.fillRect(-6, -6, 12, 12)
            c.restore()
          }
        grain(c, w, h, 50000)
      })
      plane(group, rug, 18, 0.13, s * 4.183, 5.87, 3.91).rotation.x =
        -Math.PI / 2
      spot(group, 18, 0.136, s * 3.19, 3.38, 1.83)
      for (let n = 0; n < 5; n++) {
        m.box(16 + n, 0.606, s * 4.976, 0.976, 0.194, 1.063, 0x9f563b)
        m.box(16 + n, 1.008, s * 5.434, 0.983, 0.632, 0.196, 0xb5784c)
        if (n !== 2)
          m.box(
            16 + n,
            0.923,
            s * 5.139,
            0.515,
            0.454,
            0.218,
            n % 2 ? 0x22434b : 0xf0deba,
            0.144,
          )
      }
      for (const x of [15.606, 20.394])
        m.box(x, 0.73, s * 5, 0.234, 0.343, 1.32, 0x58321c)
      lamp(m, b, 18.831, 0.604, s * 3.22)
      fern(m, 17.924, 0.605, s * 3.152, 0.423, 35)
      for (let k = 0; k < 3; k++)
        m.box(
          17.32,
          0.62 + k * 0.043,
          s * 3.15,
          0.41,
          0.043,
          0.306,
          [paper, color, bronze][k],
          0.097 * k,
        )
    } else if (surf) {
      m.box(17.09, 0.18, s * 4.2, 3.125, 0.128, 1.122, 0x42271f)
      for (let j = 0; j < 3; j++) {
        const x = room.boards[j]
        m.box(x - 0.199, 0.35, s * 4.2, 0.066, 0.214, 0.863, 0x24282a)
        face(
          group,
          x - 0.238,
          0.351,
          s * 4.2,
          0.594,
          0.158,
          ['Pacific', 'Sunset', 'Pearl'][j],
          '0' + (j + 1) + '    /    9′  2″',
          '#273539',
        )
        spot(group, x, 0.128, s * 4.2, 1.56, 1.49)
      }
      for (let k = 0; k < 9; k++)
        for (let l = 0; l < 3; l++) {
          const x = 16 + k,
            y = 0.674 + 0.6 * l
          for (let n = 0; n < 4; n++)
            m.box(
              x,
              y + n * 0.079,
              s * 6.44,
              0.512,
              0.068,
              0.422,
              [0x264446, 0x914730, 0x3b6973, 0xd0a36d, 0xe8cfab][
                (k + n + l) % 5
              ],
            )
          m.box(x, y + 0.12, s * 6.218, 0.074, 0.09, 0.012, paper)
        }
    } else {
      for (const x of tables) {
        spot(group, x, 0.128, s * 4.8, 2.57, 3.879)
        fern(m, x, 0.881, s * 4.8, 0.376, 21)
        for (const a of [-1, 1]) {
          const z = s * 4.8 + a
          m.box(x, 0.673, z, 0.689, 0.078, 0.612, 0x975834)
          m.box(x, 0.944, z + 0.31 * a, 0.61, 0.384, 0.109, 0xc48554)
          m.pole(
            [x, 0.875, z - 0.552 * a],
            [x, 0.891, z - 0.552 * a],
            0.179,
            0.178,
            paper,
            20,
          )
          m.pole(
            [x, 0.891, z - 0.552 * a],
            [x, 0.968, z - 0.552 * a],
            0.057,
            0.075,
            0x195144,
            13,
          )
        }
      }
    }
  }
  b.box(21.771, 1.004, 0, 0.057, 0.026, 6.055, 0xffcb87)
  panel(group, 21.81, 0.571, 0, 5.988, 0.838, hotel)
  spot(group, 21.675, 0.131, 0, 2.62, 8.45)
  m.box(25.75, 2.32, 0, 0.047, 1.5, 5.914, bronze)
  for (const x of [15.11, 20.5, 24.78]) {
    m.box(x, 3.573, 0, 0.206, 0.226, 13.618, color)
    b.box(x - 0.113, 3.529, 0, 0.022, 0.018, 13.53, 0xffd198)
  }
  if (hotel) {
    for (const z of [-2.529, 2.529]) lamp(m, b, 22.236, 1.141, z)
    face(
      group,
      21.758,
      0.611,
      0,
      2.23,
      0.54,
      name,
      'G U E S T     S E R V I C E S',
      '#1b2b39',
    )
    for (let j = -5; j <= 5; j++) {
      for (let k = 0; k < 3; k++)
        m.pole(
          [25.538, 1.111 + k * 0.145, j * 0.318],
          [25.512, 1.039 + k * 0.145, j * 0.318],
          0.013,
          0.019,
          bronze,
          6,
        )
    }
  }
  m.mesh(group, undefined, false)
  b.mesh(group, lamps, false)
}
export function surfArt(j) {
  const tint = ['#12655f', '#d95730', '#f0d49c'][j]
  const mat = art('board' + j, 1024, 1024, (c, w, h) => {
    c.fillStyle = tint
    c.fillRect(0, 0, w, h)
    for (let i = 0; i < 2; i++) {
      const x = 256 + i * 512
      c.fillStyle = j === 2 ? '#87452c' : '#f7e8c5'
      c.fillRect(x - 3, 0, 6, h)
      for (const s of [-1, 1]) c.fillRect(x + s * 135, 0, 6, h)
      c.save()
      c.translate(x, 400)
      c.rotate(0.21)
      for (let l = 0; l < 4; l++) {
        c.fillStyle = ['#153642', '#f4e5bd', '#bf7345', '#edab54'][l]
        c.fillRect(-290, l * 34, 580, 28)
      }
      c.restore()
      c.fillStyle = '#172e34'
      c.beginPath()
      c.arc(x, 320, 74, 0, 6.29)
      c.fill()
      c.fillStyle = '#f7dfb6'
      c.font = 'bold 41px Georgia'
      c.textAlign = 'center'
      c.fillText('BW', x, 337)
    }
    grain(c, w, h, 20800)
  })
  return new T.MeshStandardMaterial({ map: mat.map, roughness: 0.28 })
}

// Shared finishes for district rooms and highway motor lodges.
export { panel as fluting, print as coastalPrint, fern as pottedFern, spot as floorPool }
