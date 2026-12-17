// Street hardware for a single-ended tram line, in metres. +X follows the rails.
import * as T from 'three'
import { Batch, paint, plane, rand, tau } from './geometry.js'
import { sign } from './world.js'
import { grove } from './chaparral.js'
import { planterLocations, tableAngle } from './shoreTrail.js'
const brass = 0xe3a340,
  red = 0x922e28,
  cream = 0xffefc7,
  ink = 0x172932,
  oak = 0x894825,
  green = 0x1b493e,
  glass = 0x243946
const glow = new T.MeshBasicMaterial({ vertexColors: true, side: T.DoubleSide })
function panel(group, x, y, z, w, h, yaw, draw, n = 512, height = n) {
  const map = paint(n, height, (c) => {
    c.scale(n / 512, height / 512)
    draw(c)
  })
  return plane(
    group,
    new T.MeshBasicMaterial({
      map,
      transparent: true,
      alphaTest: 0.21,
      side: T.DoubleSide,
    }),
    x,
    y,
    z,
    w,
    h,
    yaw,
  )
}
function turntable(group, m, light, spec, park) {
  const [x, z] = spec.center
  const swivel = new T.Group(),
    car = new Batch(),
    lamps = new Batch()
  swivel.position.set(x, 0, z)
  group.add(swivel)
  for (let j = 0; j < 64; j++) {
    const a = (tau * j) / 64,
      b = (tau * (j + 1)) / 64
    const pt = (u, d, h) => [x + d * Math.cos(u), h, z + d * Math.sin(u)]
    m.quad(
      pt(a, 5.1, 0.046),
      pt(a, 7.85, 0.046),
      pt(b, 7.85, 0.046),
      pt(b, 5.1, 0.046),
      j % 2 ? 0xa58771 : 0xcfa887,
    )
    m.quad(
      pt(a, 5, 0.05),
      pt(a, 5.3, 0.05),
      pt(b, 5.3, 0.05),
      pt(b, 5, 0.05),
      ink,
    )
    if (j % 4 === 0 && Math.abs(Math.sin(a)) > 0.26) {
      m.pole(pt(a, 6.23, 0.04), pt(a, 6.23, 0.91), 0.091, 0.069, green)
      for (let k = 0; k < 4; k++) {
        if ((j === 12 || j === 40 || j === 20 || j === 52) && k === 0) break
        const pin = (t) =>
          pt(
            a + (tau * t) / 64,
            6.23,
            0.85 - 0.28 * Math.sin((Math.PI * t) / 4),
          )
        m.pole(pin(k), pin(k + 1), 0.024, 0.024, ink, 4)
      }
    }
  }
  for (let i = -19; i <= 19; i++)
    car.box(
      0,
      0.087,
      i * 0.25,
      2 * Math.sqrt(25 - i * i * 0.0625),
      0.11,
      0.243,
      [0x83563a, 0x91654a, 0x9a704b][(i + 21) % 3],
    )
  for (const f of [-1, 1]) {
    m.box(x + 24, 0.047, z + f * 0.55, 38, 0.032, 0.105, ink)
    car.box(0, 0.161, f * 0.55, 9.9, 0.066, 0.1, ink)
    car.box(0, 0.37, f * 0.74, 7.52, 0.28, 0.41, ink)
    car.box(0, 0.56, f * 1.28, 8.5, 0.095, 0.38, oak)
    car.box(-2.2, 1.15, f * 1.08, 4.29, 0.91, 0.11, red)
    car.box(-2.2, 1.56, f * 1.09, 4.41, 0.115, 0.143, brass)
    car.box(-2.2, 1.03, f * 1.14, 4.23, 0.06, 0.044, brass)
    car.box(-2.2, 2.2, f * 1.07, 4.21, 1.13, 0.063, glass)
    for (let j = 0; j <= 5; j++)
      car.box(-4.29 + j * 0.85, 2.22, f * 1.07, 0.07, 1.32, 0.112, cream)
    for (let j = 0; j < 4; j++) {
      car.box(2.12, 0.93, f * (0.52 + j * 0.129), 4, 0.058, 0.121, oak)
      car.box(2.12, 1 + j * 0.112, f * 0.445, 4, 0.102, 0.072, oak)
    }
    for (let j = 0; j < 4; j++)
      car.pole(
        [0.14 + j * 1.31, 0.62, f * 1.082],
        [0.14 + j * 1.31, 2.99, f * 1.082],
        0.041,
        0.041,
        brass,
      )
    car.box(f * 4.41, 1.17, 0, 0.155, 1.04, 2.34, f > 0 ? cream : red)
    car.box(f * 4.48, 1.63, 0, 0.144, 0.134, 2.33, oak)
    car.box(f * 4.38, 2.9, 0, 0.145, 0.22, 2.52, red)
    for (const side of [-1, 1])
      car.box(f * 4.36, 2.25, side * 1.06, 0.126, 1.28, 0.144, oak)
    car.pole([f * 4.46, 1.18, 0], [f * 4.62, 1.18, 0], 0.207, 0.198, brass, 16)
    lamps.pole([f * 4.62, 1.18, 0], [f * 4.65, 1.18, 0], 0.167, 0, 0xffdf92, 16)
    sign(
      swivel,
      'POWELL & HYDE',
      f * 4.46,
      2.68,
      0,
      1.85,
      0.36,
      '#612228',
      '#fff0bf',
      (f * Math.PI) / 2,
    )
    sign(
      swivel,
      '19',
      -2.17,
      1.28,
      f * 1.151,
      0.58,
      0.418,
      '#912823',
      '#ffde90',
      f > 0 ? 0 : Math.PI,
    )
  }
  car.box(0, 0.662, 0, 8.94, 0.21, 2.28, ink)
  car.box(0, 2.98, 0, 9.58, 0.14, 2.61, oak)
  car.box(0, 3.09, 0, 9.6, 0.098, 2.65, cream)
  car.box(0, 3.26, 0, 8.52, 0.28, 1.57, red)
  car.box(0, 3.45, 0, 8.87, 0.12, 1.84, oak)
  car.box(0, 3.54, 0, 8.41, 0.078, 1.54, brass)
  for (let j = 0; j < 10; j++)
    for (const f of [-1, 1])
      car.box(-3.78 + 0.83 * j, 3.266, 0.792 * f, 0.72, 0.186, 0.046, glass)
  car.mesh(swivel)
  lamps.mesh(swivel, glow, false)
  sign(
    group,
    spec.name.toUpperCase(),
    x - 5,
    3.33,
    z + 6.34,
    3.52,
    0.55,
    '#692224',
    '#fff2cf',
    0.68,
  )
  m.pole([x - 5, 0, z + 6.34], [x - 5, 3.65, z + 6.34], 0.062, 0.056, ink)
  let active = false
  return (ride, cue) => {
    if (ride?.id === spec.id) {
      if (!active) {
        cue?.('bell')
        active = true
      }
      swivel.rotation.y = park.turnOffset + tableAngle(ride.age, ride.duration)
    } else {
      swivel.rotation.y = park.turnOffset
      active = false
    }
  }
}
function wheelSign(group, m, [x, z, r]) {
  const yaw = 0.75,
    mid = 4.22
  for (let i = 0; i < 12; i++) {
    const a = (i * tau) / 12
    const pt = (d) => [
      x + d * Math.cos(a) * Math.cos(yaw),
      mid + d * Math.sin(a),
      z - d * Math.cos(a) * Math.sin(yaw),
    ]
    m.pole(pt(0), pt(r + 0.64), 0.099, 0.125, oak)
    m.pole(pt(r + 0.54), pt(r + 0.76), 0.18, 0.074, brass)
  }
  for (const side of [-1, 1]) {
    m.box(x + side, 0.91, z - 0.54, 0.35, 2.36, 0.39, oak)
  }
  panel(group, x + 0.114, mid, z + 0.12, 2 * r, 2 * r, yaw, (c) => {
    c.translate(256, 256)
    const disk = (r, col) => {
      c.beginPath()
      c.arc(0, 0, r, 0, tau)
      c.fillStyle = col
      c.fill()
    }
    disk(255, '#57251b')
    disk(240, '#dfa545')
    disk(229, '#283641')
    disk(166, '#efc881')
    disk(158, '#fff1c3')
    c.fillStyle = '#fff1c3'
    c.font = 'bold 40px Georgia'
    c.textAlign = 'center'
    c.textBaseline = 'middle'
    for (const [line, dir] of [
      ['FISHERMAN’S WHARF', 1],
      ['SAN FRANCISCO', -1],
    ]) {
      const k = dir === 1 ? 0.159 : 0.156
      for (let j = 0; j < line.length; j++) {
        c.save()
        c.rotate((j - (line.length - 1) / 2) * dir * k)
        c.fillText(line[j], 0, -dir * 197)
        c.restore()
      }
    }
    c.fillStyle = c.strokeStyle = '#b32d24'
    c.lineWidth = 12
    c.beginPath()
    c.ellipse(0, 0, 75, 48, 0, 0, tau)
    c.fill()
    for (const f of [-1, 1]) {
      c.save()
      c.scale(f, 1)
      for (let i = 0; i < 4; i++) {
        c.beginPath()
        c.moveTo(43, 10 + i * 7)
        c.lineTo(116 - i * 16, 12 + i * 18)
        c.lineTo(119 - i * 19, 47 + i * 20)
        c.stroke()
      }
      c.beginPath()
      c.moveTo(55, -8)
      c.lineTo(111, -36)
      c.lineTo(91, -70)
      c.stroke()
      c.beginPath()
      c.arc(76, -78, 29, 0.55, 5.25)
      c.lineTo(76, -78)
      c.fill()
      c.restore()
    }
  })
}
function clock(c) {
  c.translate(256, 256)
  for (const [r, col] of [
    [254, '#573526'],
    [235, '#f4c97c'],
    [220, '#ffefcd'],
  ]) {
    c.fillStyle = col
    c.beginPath()
    c.arc(0, 0, r, 0, tau)
    c.fill()
  }
  c.fillStyle = '#292321'
  for (let j = 0; j < 60; j++) {
    c.rotate(tau / 60)
    c.fillRect(-4, 171, j % 5 ? 5 : 12, j % 5 ? 13 : 37)
  }
  c.rotate(0.95)
  c.fillRect(-7, -116, 14, 143)
  c.rotate(-2)
  c.fillRect(-6, -161, 12, 186)
}
// Brick courses use a shared repeating tile. Window reveals, muntins, ledges
// and projecting eaves keep their depth when viewed from the adjacent sidewalk.
function masonry() {
  const rng = rand(519)
  const map = paint(512, 512, (c) => {
    c.fillStyle = '#ae9581'
    c.fillRect(0, 0, 512, 512)
    for (let j = 0; j < 32; j++)
      for (let k = -1; k < 12; k++) {
        c.fillStyle = [
          '#943e2c',
          '#a95338',
          '#ad573f',
          '#8f4536',
          '#9d4930',
          '#aa5542',
        ][Math.floor(rng() * 6)]
        c.fillRect(((k + (j % 2) * 0.5) * 512) / 12, j * 16, 41.7, 15)
      }
    for (let j = 0; j < 22000; j++) {
      c.fillStyle = rng() > 0.55 ? '#370f0c19' : '#eedbbf1c'
      c.fillRect(rng() * 512, rng() * 512, rng() * 3, 1.4)
    }
  })
  map.wrapS = map.wrapT = T.RepeatWrapping
  return new T.MeshStandardMaterial({ map, roughness: 0.89 })
}
function mill(group, m, lit, brick, [x, z, w, d, h, style]) {
  const fort = style === 'fort',
    tower = style === 'tower',
    base = tower ? 23 : h
  const body = new T.BoxGeometry(d, base, w)
  const pos = body.attributes.position,
    n = body.attributes.normal,
    v = body.attributes.uv
  for (let i = 0; i < v.count; i++)
    v.setXY(
      i,
      (Math.abs(n.getX(i)) > 0.5 ? pos.getZ(i) : pos.getX(i)) / 3.4,
      (Math.abs(n.getY(i)) > 0.5 ? pos.getZ(i) : pos.getY(i)) / 3.4,
    )
  const shell = new T.Mesh(body, brick)
  shell.position.set(x, base / 2, z)
  shell.castShadow = shell.receiveShadow = true
  group.add(shell)
  for (const f of [-1, 1]) {
    for (const axis of [0, 1]) {
      const width = axis ? d : w,
        depth = axis ? w : d
      const frame = (u, y, off, b, s, t, col) =>
        axis
          ? m.box(x + u, y, z + f * (depth * 0.5 + off), b, s, t, col)
          : m.box(x + f * (depth * 0.5 + off), y, z + u, t, s, b, col)
      const bays = Math.max(2, Math.floor(width / (fort ? 4.9 : 3.62))),
        pitch = width / bays
      const levels = fort ? 3 : Math.max(2, Math.round(base / 4.4))
      for (let l = 0; l < levels; l++) {
        const bottom = (l * (base - 0.62)) / levels,
          high = (base - 0.62) / levels
        frame(
          0,
          bottom + 0.26,
          0.066,
          width + 0.22,
          0.16,
          0.22,
          fort ? 0x63382b : 0xc08a64,
        )
        if (tower && l > 2) continue
        for (let k = 0; k < bays; k++) {
          const a = -width / 2 + (k + 0.5) * pitch,
            b = pitch * (fort ? 0.6 : 0.66),
            y = bottom + high * 0.525
          frame(a, y, 0.031, b, high * 0.571, 0.12, fort ? 0x241f1d : glass)
          frame(
            a,
            y - high * 0.31,
            0.138,
            b + 0.38,
            0.173,
            0.37,
            fort ? 0x764734 : 0xe9bb8b,
          )
          frame(a, y + high * 0.31, 0.117, b + 0.34, 0.188, 0.256, 0xc47851)
          if (!fort) {
            frame(a, y + 0.39, 0.13, b, 0.096, 0.094, 0xad9e86)
            frame(a, y, 0.13, 0.083, high * 0.58, 0.094, 0xad9e86)
            frame(a - pitch * 0.5, y, 0.044, 0.28, high - 0.22, 0.296, 0x8c4535)
          } else {
            frame(a, y - 0.58, 0.135, b + 0.02, 1.23, 0.23, 0x844532)
            for (const f of [-1, 1])
              frame(
                a + f * b * 0.44,
                y + 0.4,
                0.167,
                0.28,
                1.39,
                0.22,
                0x543224,
              )
          }
        }
      }
      for (const [y, t, col] of [
        [base - 0.64, 0.22, 0x744331],
        [base - 0.33, 0.28, 0xa76e51],
        [base, 0.21, cream],
      ])
        frame(0, y, 0.103, width + 0.53, t, 0.47, col)
    }
  }
  if (tower) {
    for (const k of [-1, 1]) {
      panel(
        group,
        x + k * (d * 0.5 + 0.35),
        18.43,
        z,
        5.85,
        5.85,
        (k * Math.PI) / 2,
        clock,
      )
      panel(
        group,
        x,
        18.43,
        z + k * (w * 0.5 + 0.35),
        5.85,
        5.85,
        k > 0 ? 0 : Math.PI,
        clock,
      )
    }
    m.box(x, 23.72, z, d + 1.1, 1.15, w + 1.1, oak)
    for (let j = 0; j < 4; j++)
      m.box(x, 24.4 + 0.59 * j, z, d + 2 - j * 3, 0.73, w + 2 - j * 3, green)
    m.pole([x, 26, z], [x, 33, z], 0.13, 0.08, brass)
    m.tri([x, 33, z], [x, 31.45, z], [x + 0.59, 32, z + 3.52], red)
  }
}
function marquee(group, m, lit, x, y, z, title) {
  const facade = x - 1.4
  for (let i = -6; i <= 6; i++) {
    const u = z + i * 5.1
    m.box(facade, y + 3.92, u, 0.145, 8.91, 0.142, green)
    m.pole([facade, y + 7.8, u], [x + 6, y, u], 0.084, 0.084, green, 4)
    if (i === 6) continue
    for (let j = 0; j < 2; j++)
      for (const f of [-1, 1])
        m.pole(
          [facade, y + j * 4 + 0.15, u + (f > 0 ? 0 : 5.1)],
          [facade, y + j * 4 + 4, u + (f > 0 ? 5.1 : 0)],
          0.056,
          0.056,
          green,
          4,
        )
  }
  for (const b of [0.41, 2.18, 4.81, 7.81])
    m.box(facade, y + b, z, 0.162, 0.166, 62, green)
  panel(
    group,
    facade - 0.27,
    y + 5,
    z,
    61,
    6.23,
    -Math.PI / 2,
    (c) => {
      c.scale(0.1, 1)
      c.textAlign = 'center'
      c.textBaseline = 'middle'
      c.font = 'bold 486px Georgia'
      c.strokeStyle = '#47171c'
      c.lineWidth = 27
      c.strokeText(title, 2560, 263, 4850)
      c.strokeStyle = '#f64a37'
      c.lineWidth = 15
      c.strokeText(title, 2560, 263, 4850)
      c.strokeStyle = '#ffdeb5'
      c.lineWidth = 3
      c.strokeText(title, 2560, 263, 4850)
    },
    2048,
    256,
  )
  for (let j = -42; j <= 42; j++)
    lit.box(
      facade - 0.13,
      y + 0.51,
      z + j * 0.724,
      0.16,
      0.165,
      0.136,
      0xffcb72,
    )
}
function counter(group, m, lit, s, brick, ice = false) {
  const { x, z, width: w, depth: d, trim, name, vendor } = s
  const h = ice ? 11.8 : 5.6
  if (ice)
    mill(group, m, lit, brick, [x, z + d / 2, Math.abs(d), w, h, 'service'])
  else {
    m.box(x, h / 2, z + d / 2, w, h, -d, 0xddd1b8)
    const wall = x + w / 2,
      mid = z + d / 2
    m.box(x, h, mid, w + 0.41, 0.27, -d + 0.4, green)
    m.box(wall + 0.06, 0.53, mid, 0.18, 1.05, -d, red)
    for (let j = 0; j < 6; j++) {
      const Z = z + ((j + 0.5) * d) / 6
      m.box(wall + 0.08, 2.19, Z, 0.19, 2.52, -d / 6 - 0.39, green)
      m.box(wall + 0.19, 2.19, Z, 0.06, 2.24, -d / 6 - 0.65, glass)
      for (const a of [-1, 1])
        m.box(wall + 0.24, 2.19, Z + a * 0.53, 0.06, 2.28, 0.06, cream)
      m.box(wall + 0.24, 2.72, Z, 0.06, 0.058, -d / 6 - 0.56, cream)
      m.box(wall + 0.23, 0.97, Z, 0.38, 0.16, -d / 6 - 0.32, cream)
      for (let i = 0; i < 8; i++) {
        const v = Z + ((i - 3.5) * d) / 48
        m.box(wall + 0.47, 3.54, v, 1.07, 0.25, -d / 48, i % 2 ? cream : red)
      }
    }
    sign(
      group,
      'FRESH  SEAFOOD',
      wall + 0.16,
      4.52,
      mid,
      10.55,
      1.61,
      '#153931',
      '#fff7cf',
      Math.PI / 2,
    )
  }
  m.box(x, 1.97, z + 0.193, w, 3.91, 0.56, ice ? 0x523129 : 0xf8c798)
  for (let j = -1; j <= 1; j++) {
    const u = x + j * (w / 3)
    m.box(u, 1.97, z + 0.51, w / 3 - 0.39, 2.81, 0.078, 0x29242a)
    m.box(u, 0.57, z + 0.582, w / 3 - 0.29, 0.95, 0.187, trim)
    m.box(u, 1, z + 0.688, w / 3 - 0.21, 0.155, 0.58, cream)
    for (let k = -2; k <= 2; k++) {
      const v = u + (k * (w / 3 - 0.49)) / 5
      if (Math.abs(v - x) < 0.81) continue
      m.box(v, 1.245, z + 0.654, 0.84, 0.26, 0.32, 0x604134)
      for (let n = -2; n <= 2; n++)
        m.pole(
          [v + n * 0.15, 1.362, z + 0.69],
          [v + n * 0.15, 1.59, z + 0.69],
          0.087,
          0.066,
          [cream, brass, 0xb03620][(k + n + 6) % 3],
          6,
        )
    }
  }
  // Leave an open well at the staff position.
  m.box(x, 1.95, z + 0.592, 1.72, 1.74, 0.082, 0x271a19)
  const count = Math.ceil(w / 0.47)
  for (let i = 0; i < count; i++) {
    const u = x - w / 2 + (w * i) / count,
      v = u + w / count
    const tone = i % 2 ? cream : trim
    m.quad(
      [u, 3.95, z + 0.14],
      [v, 3.95, z + 0.14],
      [v, 3.03, z + 2.63],
      [u, 3.03, z + 2.63],
      tone,
    )
    m.box((u + v) / 2, 2.94, z + 2.64, w / count, 0.24, 0.044, tone)
    lit.box((u + v) / 2, 2.84, z + 2.69, 0.066, 0.064, 0.063, 0xffc65e)
  }
  const width = ice ? 10.5 : 8.5
  m.box(x, 4.27, z + 0.291, width + 0.33, 1.66, 0.55, brass)
  sign(
    group,
    name,
    x,
    4.31,
    z + 0.58,
    width,
    1.48,
    ice ? '#163551' : '#93241d',
    '#fff5d4',
    0,
  )
  sign(
    group,
    ice ? 'HOT FUDGE SUNDAES' : 'DUNGENESS CRAB',
    x,
    2.451,
    z + 1.17,
    4.36,
    0.57,
    '#241e1d',
    '#fff2c7',
    0,
  )
}
function courtyard(group, m, lit, spec) {
  const [x, z, r] = spec.fountain
  const seed = rand(500)
  // Terracotta paving divided into scored panels, a two-tier pool and bronze jets.
  for (let j = 0; j < 30; j++)
    for (let k = 0; k < 25; k++) {
      const a = x - 47 + j * 2,
        b = z - 25 + k * 2
      m.quad(
        [a, 0.028, b],
        [a + 1.994, 0.028, b],
        [a + 1.994, 0.028, b + 1.994],
        [a, 0.028, b + 1.994],
        [0xb37863, 0xbf836a, 0xc18c78][Math.floor(seed() * 3)],
      )
    }
  for (let i = 0; i < 4; i++) {
    const y = 0.18 + i * 0.3,
      R = r - i * 0.179
    m.pole([x, y - 0.14, z], [x, y + 0.12, z], R, R, 0xb0745b, 32)
    m.pole([x, y + 0.12, z], [x, y + 0.16, z], R, R - 0.24, 0xefd4b3, 32)
  }
  m.pole([x, 1.206, z], [x, 1.207, z], r - 0.714, 0, 0x3e949e, 32)
  const water = new Batch()
  for (let j = 0; j < 8; j++) {
    const a = (tau * j) / 8,
      pt = (u) => [
        x + Math.cos(a) * (0.31 + u * 1.86),
        1.25 + 3.7 * u * (1 - u),
        z + Math.sin(a) * (0.31 + u * 1.86),
      ]
    for (let k = 0; k < 14; k++)
      water.pole(pt(k / 14), pt((k + 1) / 14), 0.027, 0.032, 0xb3ebf5, 5)
    const v = x + 0.68 * Math.cos(a),
      b = z + 0.68 * Math.sin(a)
    m.pole([v, 1.17, b], [v, 1.59, b], 0.232, 0.082, 0x387169)
  }
  m.pole([x, 1.15, z], [x, 2.78, z], 0.48, 0.12, 0x2e6359, 16)
  m.pole([x, 2.18, z], [x, 2.45, z], 0.24, 0.91, 0x468777, 21)
  m.pole([x, 2.45, z], [x, 2.52, z], 0.91, 0.11, 0x71b8bd, 21)
  const spray = water.mesh(group, glow, false)
  const trees = grove(group, rand(913))
  for (const [u, Z] of planterLocations(spec)) {
    trees.at(u, 0.77, Z, 5.2 + seed() * 1.6, 0.95, 2)
    m.box(u, 0.35, Z, 4.73, 0.72, 2.3, 0x8e503b)
    m.box(u, 0.74, Z, 4.9, 0.11, 2.44, cream)
    for (let n = 0; n < 67; n++) {
      const a = u + seed() * 4.42 - 2.21,
        b = Z + seed() * 1.95 - 0.97,
        h = 0.94 + seed() * 0.51
      m.pole([a, 0.74, b], [a, h, b], 0.163, 0.19, 0x31542d, 5)
      m.pole(
        [a, h, b],
        [a, h + 0.11, b],
        0.082,
        0.134,
        [0xff5070, 0xffde71, 0xb82846][n % 3],
        5,
      )
    }
  }
  trees.build()
  for (let j = 0; j < 3; j++) {
    const X = x - 39 + j * 18
    const at = (n) => [
      X,
      6.8 - 1.57 * Math.sin((Math.PI * n) / 50),
      z - 27 + n * 1.08,
    ]
    for (let k = 0; k < 50; k++) {
      m.pole(at(k), at(k + 1), 0.018, 0.019, ink, 4)
      const [u, h, v] = at(k)
      lit.pole([u, h - 0.16, v], [u, h, v], 0.089, 0.068, 0xffdd88)
    }
  }
  return (t) => {
    spray.position.y = 0.025 * Math.sin(t * 4)
  }
}
// A moored sloop or a sail on the open water. Only sample verified water.
function yacht(m, x, z, h, sail) {
  const a = h / 12,
    b = a * 4.15
  for (const f of [-1, 1]) {
    m.quad(
      [x, 1 * a, z + b],
      [x + f * 1.23 * a, 1 * a, z + b * 0.45],
      [x + f * 0.88 * a, 0.03, z + b * 0.41],
      [x, 0.05, z + b * 0.91],
      cream,
    )
    m.quad(
      [x + f * 1.23 * a, a, z + b * 0.45],
      [x + f * 1.08 * a, a, z - b],
      [x + f * 0.86 * a, 0.02, z - b],
      [x + f * 0.88 * a, 0.03, z + b * 0.41],
      0xefeade,
    )
    m.pole([x, a + h, z], [x + f * a, a, z - b * 0.69], 0.014, 0.014, ink, 4)
  }
  m.box(x, a, z - b * 0.25, 2.21 * a, 0.084 * a, b * 1.51, cream)
  m.box(x, 1.28 * a, z - 0.21 * b, 1.69 * a, 0.62 * a, b * 0.75, 0x364c63)
  m.box(x, 1.68 * a, z - 0.21 * b, 1.73 * a, 0.14 * a, b * 0.79, cream)
  m.pole([x, 1.55 * a, z], [x, h + a, z], 0.064, 0.037, 0xc5bca9)
  m.pole([x, 2.26 * a, z], [x, 2.26 * a, z - b * 0.87], 0.063, 0.07, ink)
  if (sail) {
    m.tri(
      [x, 2.37 * a, z],
      [x, h + a, z],
      [x - 0.25 * a, 2.37 * a, z - b],
      cream,
    )
    m.tri(
      [x, 2.34 * a, z + 0.22],
      [x, h * 0.93, z],
      [x + 0.26 * a, 1.31 * a, z + b],
      0xe6e7da,
    )
  } else
    m.pole(
      [x, a * 2.33, z],
      [x, a * 2.33, z - b * 0.9],
      0.134,
      0.115,
      0x244164,
      5,
    )
}
function fleet(parent, plan, map, inside) {
  const water = map.sea.filter((poly) =>
    poly.some((q, i) => i % 2 && q > plan.start),
  )
  const docks = map.pier.filter((poly) =>
    poly.some((q, i) => i % 2 && q > plan.start),
  )
  const clear = (x, z) =>
    water.some((p) => inside(x, z, p)) && !docks.some((p) => inside(x, z, p))
  const m = new Batch(),
    r = rand(877)
  const slips = []
  for (let x = plan.min; x < plan.max; x += 3.85)
    for (let z = plan.start; z < plan.end; z += 2.59) {
      if (
        r() < 0.16 ||
        (slips.at(-1)?.[0] === x && z - slips.at(-1)[1] < 10.4) ||
        ![0, -3.95, 3.95, -2, 2].every(
          (d) =>
            clear(x, z + d) && clear(x + 1.05, z + d) && clear(x - 1.05, z + d),
        )
      )
        continue
      if (
        !docks.some(
          (p) =>
            inside(x, z - 5.24, p) ||
            inside(x, z + 5.24, p) ||
            inside(x - 2.31, z, p) ||
            inside(x + 2.31, z, p),
        )
      )
        continue
      slips.push([x, z])
      yacht(m, x, z, 9 + r() * 2.25, false)
    }
  const hulls = m.mesh(parent)
  if (hulls) hulls.name = 'Moored boats · ' + slips.length
  const craft = []
  for (const [x, z, h] of plan.offshore) {
    if (!clear(x, z)) continue
    yacht(m, 0, 0, h, true)
    const boat = m.mesh(parent, undefined, false)
    boat.position.set(x, 0, z)
    craft.push(boat)
  }
  const flags = []
  for (const [x, z] of plan.wind) {
    m.pole([x, 0, z], [x, 8, z], 0.085, 0.052, 0xc7cfcc)
    m.mesh(parent)
    for (let j = 0; j < 6; j++)
      m.pole(
        [0.66 * j, 0, 0],
        [0.66 * (j + 1), 0, 0],
        0.48 - 0.059 * j,
        0.421 - 0.059 * j,
        j % 2 ? cream : 0xf56422,
        11,
      )
    const sock = m.mesh(parent)
    sock.position.set(x, 8, z)
    flags.push(sock)
  }
  return (t) => {
    craft.forEach((boat, i) => {
      boat.rotation.z = 0.069 * Math.sin(i * 1.4 + t * 0.8)
      boat.position.y = 0.07 * Math.sin(t + i)
    })
    flags.forEach((sock, i) => {
      sock.rotation.z = -0.21 + 0.09 * Math.sin(t * 1.9 + i)
      sock.rotation.y = 0.57 + 0.22 * Math.sin(t * 0.72 + i)
    })
  }
}
export function waterfrontScenery(parent, site, map, inside) {
  const spec = site.extra,
    brick = masonry()
  const section = (x, z, d) => {
    const group = new T.Group()
    parent.add(group)
    entries.push({ x, z, d, group })
    return group
  }
  const entries = [],
    m = new Batch(),
    lit = new Batch()
  const draw = (group) => {
    m.mesh(group)
    lit.mesh(group, glow, false)
  }
  const [market, cafe] = [spec.marketId, spec.parlorId].map((id) =>
    site.allStands.find((a) => a.vendor?.id === id),
  )
  const shed = section(market.x, market.z, 295)
  wheelSign(shed, m, spec.sign)
  counter(shed, m, lit, market, brick)
  draw(shed)
  const rails = section(...spec.turn.center, 250)
  const spin = turntable(rails, m, lit, spec.turn, site.park)
  draw(rails)
  const square = section(cafe.x, cafe.z, 465)
  counter(square, m, lit, cafe, brick, true)
  const garden = section(...spec.fountain.slice(0, 2), 115)
  draw(square)
  const animate = courtyard(garden, m, lit, spec)
  draw(garden)
  for (const building of spec.buildings) {
    if (building[5] === 'fort') continue
    mill(square, m, lit, brick, building)
    if (building[5] === 'factory')
      marquee(
        square,
        m,
        lit,
        building[0] - building[3] / 2,
        building[4],
        building[1],
        spec.letters,
      )
  }
  // The masonry shells and canopies already cast shadows. Skip the tiny trim.
  m.mesh(square, undefined, false)
  lit.mesh(square, glow, false)
  const fort = spec.buildings.find((b) => b[5] === 'fort')
  const headland = section(fort[0], fort[1], 1350)
  mill(headland, m, lit, brick, fort)
  draw(headland)
  const bay = section(
    spec.fleet.min,
    (spec.fleet.start + spec.fleet.wind.at(-1)[1]) * 0.5,
    (spec.fleet.wind.at(-1)[1] - spec.fleet.start) * 0.5 + 680,
  )
  const sails = fleet(bay, spec.fleet, map, inside)
  // Short sections leave frequent openings between the path and the marina.
  const [wall, start, end] = spec.fleet.quay
  const quay = section(wall, (start + end) / 2, (end - start) / 2 + 330)
  for (let z = start; z < end - 16; z += 21) {
    for (let j = 0; j <= 6; j++) {
      const v = z + j * 2.6
      m.box(wall, 0.53, v, 0.126, 1.09, 0.14, green)
      m.box(wall, 1.085, v, 0.15, 0.082, 0.16, cream)
      if (j === 6) continue
      for (const y of [0.28, 0.65, 1.025])
        m.box(wall, y, v + 1.3, 0.082, 0.063, 2.61, green)
    }
    m.box(wall + 0.1, 0.54, z - 0.58, 0.39, 1.09, 0.4, cream)
    m.box(wall + 0.1, 1.13, z - 0.58, 0.42, 0.17, 0.44, 0x32617b)
    m.pole([wall - 0.5, 0, z], [wall - 0.5, 1.7, z], 0.145, 0.12, 0x433e34)
    m.pole([wall - 0.5, 1.7, z], [wall - 0.5, 1.94, z], 0.124, 0.017, cream)
  }
  m.mesh(quay)
  const [edge, from, to] = spec.fleet.meadow
  const field = section(edge, (from + to) * 0.5, (to - from) * 0.5 + 370)
  const grass = grove(field, rand(734)),
    noise = rand(77)
  // Low grasses along the former airfield. Keep sight lines to the truss open.
  for (let z = from; z < to; z += 4) {
    const x = edge + 1.74 * Math.sin((z - from) * 0.048)
    for (let j = 0; j < 9; j++) {
      grass.at(
        x + noise() * 2,
        0.01,
        z + noise() * 3.9,
        0.34 + noise() * 0.53,
        1.12,
        4,
      )
    }
    if ((z - from) % 16 === 0) {
      m.pole([x + 3, 0, z], [x + 3, 0.96, z], 0.092, 0.09, oak, 7)
      m.pole([x + 3, 0.76, z], [x + 3, 0.88, z], 0.095, 0.095, cream, 7)
    }
  }
  grass.build()
  // A pair of bright delta kites, pivoting about the hold point.
  m.mesh(field)
  const kites = []
  for (const [i, u] of [0.57, 0.65].entries()) {
    const height = 20 + i * 6,
      center = [-12, height, 7]
    m.pole([0, 0.95, 0], center, 0.012, 0.009, ink, 3)
    m.pole([0, 0, 0], [0, 1, 0], 0.044, 0.045, oak)
    for (const side of [-1, 1]) {
      m.tri(
        [-12, height + 1.62, 7],
        [-12, height - 0.8, 7 + 2.32 * side],
        center,
        side === 1 ? 0xeb4f31 : 0xffbc3a,
      )
      m.tri(
        [-12, height + 1.62, 7],
        [-12, height - 0.8, 7 + 1.28 * side],
        center,
        side === 1 ? cream : 0x28497a,
      )
    }
    const at = (j) => [
      -12 - j * 0.15,
      height - 0.21 * j,
      7 + 0.45 * Math.sin(j * 0.37),
    ]
    for (let j = 0; j < 25; j++)
      m.pole(at(j), at(j + 1), 0.058, 0.048, j % 6 < 3 ? cream : red, 4)
    const kite = m.mesh(field, undefined, false)
    kite.position.set(edge - 25 - i * 7, 0, from + u * (to - from))
    kites.push(kite)
  }
  m.mesh(field)
  return (p, t, ride, cue) => {
    for (const { x, z, d, group } of entries)
      group.visible = Math.hypot(x - p.x, z - p.z) < d
    if (rails.visible) spin(ride, cue)
    if (garden.visible) animate(t)
    if (bay.visible) sails(t)
    if (field.visible)
      kites.forEach(
        (q, i) => (q.rotation.y = 0.21 * Math.sin(0.85 * t + i * 1.52)),
      )
  }
}
