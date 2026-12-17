import { gardenFlat } from './gardenFlat'
import { forecourt } from './courtyard'
import { daylightFloor, plaster, slattedLight } from './roomLight'
import * as T from 'three'
import { Batch, plane, rand } from './geometry'
import { placed, dimensions } from './builder/roomFrame'
import { artwork } from './storefront'
import { milled, swatch } from './textiles'
import { coffeeBar } from './coffeeBar'
import { grove } from './chaparral'
import { RoundedBoxGeometry } from 'three/addons/geometries/RoundedBoxGeometry.js'

export function bespokeRoom(parent, solids, v) {
  const house = new T.Group(),
    room = new T.Group(),
    m = new Batch(),
    r = rand(v.seed)
  house.position.set(v.x, 0, v.z)
  house.rotation.y = v.yaw
  parent.add(house)
  house.add(room)
  const floor = (type, x, z, w, d, y) => {
    const o = plane(room, milled(type, w / 2, d / 2), x, y, z, w, d)
    o.rotation.x = -Math.PI / 2
    if (w > 10) daylightFloor(o.material, v.yaw)
    o.receiveShadow = true
  }
  const kitchen = v.architecture === 'surf-kitchen'
  const white = 0xfff5e5,
    oak = 0xbc8754,
    wood = 0x795036,
    ink = 0x173c48,
    black = 0x242424
  function collide(u, z, w, d, bay) {
    const p = placed(v, u, z),
      s = dimensions(v, w / 2, d / 2)
    solids.push([p.x, p.z, s.w, s.d, bay])
  }
  function box(u, y, z, w, h, d, color, solid = false) {
    m.box(u, y, z, w, h, d, color)
    if (solid) collide(u, z, w, d)
  }
  const milledTexture = (w, d) => ({
    ...swatch('jersey', w * 1.9, d * 1.9),
    normalScale: new T.Vector2(0.28, 0.28),
  })
  function cushion(u, y, z, w, h, d, color, round = 0.07) {
    const o = new T.Mesh(
      new RoundedBoxGeometry(w, h, d, 3, round),
      new T.MeshStandardMaterial({ color, roughness: 0.83 }),
    )
    o.position.set(u, y, z)
    o.castShadow = o.receiveShadow = true
    if (!kitchen) Object.assign(o.material, milledTexture(w, d))
    room.add(o)
  }
  function ring(x, y, z, h, a, b, c) {
    m.pole([x, y, z], [x, y + h, z], a, b, c, 16)
  }
  const bushes = grove(house, r)
  function pot(x, z, size) {
    ring(
      x,
      0.09,
      z,
      size * 0.54,
      size * 0.22,
      size * 0.29,
      kitchen ? 0x6d9383 : 0xc07253,
    )
    ring(x, size * 0.61, z, 0.04, size * 0.29, size * 0.29, wood)
    bushes.at(x, size * 0.55, z, size * 1.12, 0.82, 4)
    collide(x, z, size * 0.52, size * 0.52)
  }
  function picture(x, y, z, w, h, yaw, night = false) {
    const art = artwork(
      'coast-print-' + v.locality + night,
      768,
      480,
      (c, W, H) => {
        const g = c.createLinearGradient(0, 0, 0, H)
        g.addColorStop(0, night ? '#279fd9' : '#a8cdd3')
        g.addColorStop(0.57, night ? '#ff8e6d' : '#ffe3b8')
        g.addColorStop(1, '#075773')
        c.fillStyle = g
        c.fillRect(0, 0, W, H)
        c.fillStyle = '#ffeba8'
        c.beginPath()
        c.arc(510, 186, 72, 0, 7)
        c.fill()
        for (let i = 0; i < 4; i++) {
          c.fillStyle = ['#907b72', '#637475', '#366d6e', '#094955'][i]
          c.beginPath()
          c.moveTo(0, H)
          for (let j = 0; j <= W; j += 4)
            c.lineTo(
              j,
              220 +
                46 * i +
                Math.sin(j * 0.015 + i) * 17 +
                Math.cos(j * 0.022) * 7 -
                95 * Math.cos(j * 0.007 + i),
            )
          c.lineTo(W, H)
          c.fill()
        }
        if (night) {
          c.fillStyle = 'white'
          c.font = 'bold 68px sans-serif'
          c.fillText('PACIFIC', 42, 106)
          c.font = '22px sans-serif'
          c.fillText(v.locality.toUpperCase().split('').join(' '), 46, 146)
        }
      },
    )
    plane(room, art, x, y, z, w, h, yaw)
  }
  const height = kitchen ? (v.court?.buildingHeight ?? 4.25) : 3.02
  box(6, 0.037, 0, 12, 0.14, 16, kitchen ? 0xbeb7aa : wood)
  box(6, height, 0, (v.court?.buildingDepth ?? 12) + 0.51, 0.2, 16.25, white)
  box(
    (v.court?.buildingDepth ?? 12) - 0.04,
    height / 2,
    0,
    0.17,
    height,
    16,
    white,
    true,
  )
  if (!v.court) box(-1.7, -0.015, 0, 3.6, 0.09, 16, 0xc4bca9)
  for (const s of [-1, 1]) {
    box(
      6,
      height / 2,
      7.96 * s,
      v.court?.buildingDepth ?? 12,
      height,
      0.15,
      white,
      true,
    )
    box(0.04, 1.54, 7.3 * s, 0.23, 3.1, 1.35, white, true)
    const glass = new T.Mesh(
      new T.BoxGeometry(0.06, 2.12, 5.52),
      new T.MeshStandardMaterial({
        color: 0x8bb5bf,
        roughness: 0.19,
        transparent: true,
        opacity: 0.19,
        depthWrite: false,
      }),
    )
    glass.position.set(0, 1.9, 3.91 * s)
    house.add(glass)
    collide(0, 3.95 * s, 0.14, 5.57)
    box(-0.09, 0.42, 3.88 * s, 0.16, 0.82, 5.6, white)
    for (let k = 0; k < 5; k++)
      box(-0.13, 1.8, (1.14 + 1.37 * k) * s, 0.12, 2.55, 0.066, ink)
    for (const y of [0.88, 2.83]) box(-0.17, y, 3.88 * s, 0.14, 0.07, 5.6, ink)
    if (!v.court) pot(-1.2, s * 6.22, 1.45)
  }
  const books = (x, y, z, n) => {
    for (let i = 0; i < n; i++) {
      const h = 0.035 * i,
        c = [0x344758, 0xb98064, 0xc5ab78, 0x516a5c][i % 4]
      box(x, y + h + 0.016, z, 0.245, 0.031, 0.34 - i * 0.009, c)
      box(
        x + 0.011,
        y + h + 0.016,
        z,
        0.237,
        0.022,
        0.332 - i * 0.009,
        0xe2d7c2,
      )
    }
  }
  function bouquet(x, y, z) {
    ring(x, y, z, 0.14, 0.078, 0.098, 0xb45e3f)
    ring(x, y + 0.131, z, 0.023, 0.102, 0.103, 0xdf8f62)
    for (let i = 0; i < 14; i++) {
      const a = i * 2.399,
        r = 0.054 + (i % 4) * 0.021,
        h = 0.29 + 0.065 * Math.sin(i * 7.9)
      const tip = [x + r * Math.cos(a), y + h, z + r * Math.sin(a)]
      m.pole([x, y + 0.12, z], tip, 0.013, 0.003, 0x426d43, 4)
      m.pole(
        tip,
        [
          tip[0] + 0.034 * Math.cos(a),
          tip[1] + 0.048,
          tip[2] + 0.038 * Math.sin(a),
        ],
        0.029,
        0.006,
        [0x6a8543, 0xb4c276, 0x47624b, 0xf0c284][i % 4],
        5,
      )
    }
  }
  if (!kitchen) {
    floor('oak', 6, 0, 11.91, 15.9, 0.124)
    // Bedroom, shared living area and an open en suite.
    for (const s of [-1, 1]) {
      box(5.24, 1.51, 4.38 * s, 0.14, 3, 7.15, 0xf0e4cf, true)
      box(5.24, 2.6, 0, 0.18, 0.85, 1.65, white)
      box(5.24, 1.2, s * 0.78, 0.2, 2.25, 0.085, white)
      box(8.55, 1.5, 3.05 * s, 6.53, 3, 0.13, 0xeee5d6, true)
      box(8.55, 0.22, 2.95 * s, 6.53, 0.2, 0.06, white)
    }
    box(10.97, 1.5, -1.25, 0.13, 3, 3.55, white, true)
    box(10.97, 1.5, 2.45, 0.13, 3, 1.11, white, true)
    box(11.23, 0.14, 1.5, 1.46, 0.05, 2.9, 0xd6c5ac)
    for (let j = 0; j < 14; j++)
      box(
        11.84,
        0.23 + 0.19 * j,
        1,
        0.04,
        0.183,
        3,
        j === 9 ? 0x745e4c : 0xf6f5eb,
      )
    box(11.28, 0.62, 0.23, 1, 0.89, 0.55, 0xc3a67e, true)
    box(11.28, 1.09, 0.23, 1.04, 0.07, 0.58, white)
    box(9.82, 1.24, -1.71, 0.1, 2.3, 2.17, 0xf4eee1)
    box(9.8, 0.73, -1.71, 0.18, 1.21, 1.77, 0x483630)
    box(8.73, 0.37, -1.71, 2.08, 0.41, 1.68, wood, true)
    cushion(8.71, 0.61, -1.71, 2.1, 0.29, 1.69, 0xe8ddcf)
    cushion(8.48, 0.78, -1.71, 1.79, 0.18, 1.78, 0xfffaf0)
    for (const side of [-1, 1])
      cushion(9.46, 0.87, -1.71 + side * 0.39, 0.55, 0.24, 0.73, white, 0.11)
    cushion(9.03, 0.882, -1.71, 0.29, 0.045, 1.79, 0x486778, 0.02)
    box(5.7, 0.62, -1.8, 0.67, 1, 1.49, wood, true)
    for (let i = 0; i < 4; i++) {
      box(6.05, 0.28 + 0.24 * i, -1.8, 0.04, 0.23, 1.46, 0x80523b)
      box(6.08, 0.28 + 0.24 * i, -1.8, 0.03, 0.03, 0.35, 0xc2a476)
    }
    box(5.43, 1.68, -1.8, 0.09, 0.81, 1.42, black)

    books(5.75, 1.124, -1.46, 3)
    bouquet(5.83, 1.126, -2.26)
    ring(5.84, 1.13, -1.88, 0.061, 0.064, 0.067, 0xf5dfc2)
    // An overnight bag at the foot of the bed, folded throw and a pair of travel prints.
    cushion(7.46, 0.401, -1.64, 0.37, 0.53, 0.72, 0x355f62, 0.062)
    collide(7.46, -1.64, 0.37, 0.72)
    for (const z of [-1.88, -1.4]) {
      ring(7.47, 0.13, z, 0.058, 0.04, 0.04, black)
      box(7.263, 0.417, z, 0.016, 0.451, 0.037, wood)
      box(7.462, 0.67, z, 0.298, 0.014, 0.038, wood)
      box(7.248, 0.514, z, 0.012, 0.065, 0.049, 0xb78845)
    }
    box(7.278, 0.426, -1.64, 0.022, 0.092, 0.156, 0xb5864c)
    for (const z of [-1.736, -1.544])
      box(7.46, 0.687, z, 0.03, 0.048, 0.028, wood)
    box(7.46, 0.714, -1.64, 0.032, 0.027, 0.218, wood)
    for (let k = 0; k < 17; k++)
      box(
        7.85 + k * 0.021,
        0.882,
        -1.71,
        0.021,
        0.022,
        1.78,
        k % 4 === 0 ? 0xdeb775 : 0xa45c3e,
      )
    for (const z of [-1.976, -1.327]) {
      box(9.758, 1.863, z, 0.045, 0.797, 0.578, wood)
      box(9.731, 1.863, z, 0.017, 0.765, 0.541, white)
      picture(9.71, 1.863, z, 0.45, 0.657, -Math.PI / 2, z < -1.7)
    }
    // A woven runner, with contrasting borders and short tassels.
    const textile = milled('jersey', 3, 6, 0xa76b4d)
    plane(room, textile, 7.09, 0.131, 0, 2.65, 1.21).rotation.x = -Math.PI / 2
    for (const side of [-1, 1]) {
      for (let j = 0; j < 4; j++)
        box(
          7.09,
          0.134,
          side * (0.565 - 0.029 * j),
          2.6,
          0.002,
          j % 2 ? 0.009 : 0.026,
          j % 2 ? 0x724538 : 0xd6b98f,
        )
      for (let k = 0; k < 47; k++)
        box(
          7.09 + side * 1.34,
          0.132,
          -0.56 + k * 0.024,
          0.091,
          0.004,
          0.012,
          0xd7b993,
        )
    }
    for (let i = -3; i <= 3; i++) {
      for (let j = 0; j < 4; j++)
        m.box(
          7.09 + i * 0.37 + Math.cos(j * 1.571) * 0.083,
          0.135,
          Math.sin(j * 1.571) * 0.083,
          0.125,
          0.003,
          0.041,
          0xe4cd9c,
          j * 1.571 + 0.785,
        )
    }
    for (let level = 0; level < 2; level++) {
      const y = 1.19 + level * 0.57
      box(5.48, y, 1.86, 0.35, 0.055, 1.49, wood)
      for (const dz of [-0.56, 0.56])
        box(5.43, y - 0.092, 1.86 + dz, 0.16, 0.19, 0.042, black)
      books(5.52, y + 0.03, 1.47, level + 2)
      if (level) bouquet(5.53, y + 0.03, 2.26)
      else
        for (let i = 0; i < 6; i++)
          box(
            5.54,
            y + 0.166,
            1.86 + i * 0.073,
            0.195,
            0.28 + 0.076 * Math.sin(i),
            0.064,
            [0x3c605d, 0xc98d48, 0x754136][i % 3],
          )
    }
    books(7.33, 0.935, 2.52, 2)
    ring(6.22, 0.928, 2.54, 0.05, 0.145, 0.111, 0x473635)
    ring(6.22, 0.95, 2.54, 0.35, 0.017, 0.017, 0xb3955b)
    ring(6.22, 1.255, 2.54, 0.244, 0.19, 0.122, 0xeee2c2)
    box(6.82, 0.89, 2.49, 1.75, 0.075, 0.77, white, true)
    for (const x of [6.08, 7.55])
      for (const z of [2.19, 2.77]) box(x, 0.49, z, 0.053, 0.8, 0.053, black)
    cushion(6.72, 0.57, 1.76, 0.57, 0.13, 0.51, black)
    cushion(6.72, 0.9, 1.49, 0.57, 0.72, 0.074, black)
    ring(6.72, 0.13, 1.76, 0.43, 0.19, 0.04, black)
    collide(6.72, 1.76, 0.54, 0.51)
    box(6.82, 1.79, 2.95, 2.4, 1.51, 0.055, white)
    box(6.82, 1.78, 2.86, 0.06, 1.44, 0.075, white)
    for (const x of [2.4, 7.9, 11.1])
      ring(x, 2.76, 0, 0.16, 0.27, 0.19, 0xffe6b9)
    box(3, 1.54, -4.24, 4.2, 3, 0.16, 0x425d62, true)
    picture(3, 1.92, -4.14, 1.33, 0.86, 0)
    cushion(3, 0.62, -3.27, 2.87, 0.56, 1.16, 0x858b91)
    collide(3, -3.27, 2.87, 1.16)
    for (const x of [2.12, 3, 3.88])
      cushion(x, 1.08, -3.66, 0.85, 0.69, 0.31, 0x92959a)
    box(3, 0.15, -2.5, 3.4, 0.037, 3.06, 0x718989)
    box(3, 0.53, -1.85, 1.42, 0.09, 0.61, oak, true)
    pot(1.1, 2, 1.2)
    box(-0.23, 2.96, 0, 1.66, 0.18, 4, 0x71463c)
    box(-1.93, 2.76, 0, 0.12, 0.49, 3.43, white)
    box(4.48, 1.27, -0.808, 1.5, 2.29, 0.06, 0xdec49e)
    box(5.17, 1.15, 0.93, 0.07, 0.17, 0.11, white)
    pot(5.87, 2.01, 0.68)
    const address = artwork(v.uid, 512, 160, (c, w, h) => {
      c.fillStyle = '#4b473c'
      c.fillRect(0, 0, w, h)
      c.fillStyle = 'white'
      c.font = 'bold 112px serif'
      c.textAlign = 'center'
      c.fillText(v.address.split(' ')[0], w / 2, 119)
    })
    plane(house, address, -1.994, 2.73, 0, 0.83, 0.26, -Math.PI / 2)
  } else {
    floor('stone', 6, 0, 11.92, 15.92, 0.119)
    for (const side of [-1, 1]) {
      const z = side * 7.81
      box(6, 0.67, z, 11.83, 1.16, 0.08, 0x336668)
      box(6, 1.27, z, 11.92, 0.09, 0.19, oak)
      for (let i = 0; i < 48; i++)
        box(
          0.16 + i * 0.246,
          0.69,
          z - side * 0.051,
          0.034,
          1.08,
          0.035,
          0x234c53,
        )
      for (const u of [2, 5.7, 9.38]) {
        const sign = -side
        box(u, 2.45, z + sign * 0.062, 2.56, 1.69, 0.081, wood)
        box(u, 2.45, z + sign * 0.12, 2.52, 1.63, 0.062, white)
        picture(
          u,
          2.45,
          z + sign * 0.16,
          2.33,
          1.45,
          sign > 0 ? 0 : Math.PI,
          u === 5.7,
        )
      }
      bouquet(8.3, 1.14, 2.39 * side)
      for (let i = 0; i < 3; i++) {
        const z = side * (1.51 + 0.18 * i)
        ring(8.18, 1.14, z, 0.22 + i * 0.037, 0.062, 0.076, 0xf3ead3)
        for (let k = 0; k < 5; k++)
          ring(
            8.18,
            1.3 + 0.037 * i - 0.03 * k,
            z,
            0.011,
            0.081,
            0.081,
            0xc3a98b,
          )
      }
    }
    const bar = new T.Group()
    bar.position.x = -14
    room.add(bar)
    coffeeBar(bar, v, artwork)
    box(8.4, 0.63, 0, 1, 1, 6, oak, true)
    for (let i = 0; i < 57; i++)
      box(7.89, 0.63, -2.94 + i * 0.105, 0.065, 0.95, 0.08, 0xc59966)
    box(11.2, 0.63, 0, 1, 1, 6.2, wood)
    for (let k = -7; k <= 7; k++)
      box(5.9, height - 0.22, k, 12, 0.19, 0.14, white)
    box(
      -0.05,
      (2.82 + height + 0.43) / 2,
      0,
      0.24,
      height + 0.43 - 2.82,
      16,
      white,
    )
    box(-0.1, height + 0.43, 0, 0.45, 0.13, 16.29, 0xe6ddce)
    box(-1.31, 3.02, 0, 2.66, 0.12, 16.21, 0xeeeae0)
    for (let i = -77; i <= 77; i++)
      box(-2.66, 2.96, 0.104 * i, 0.08, 0.23, 0.071, 0xd6dfde)
    const title = artwork(v.uid, 1536, 320, (c, w, h) => {
      c.fillStyle = '#fff9ed'
      c.fillRect(0, 0, w, h)
      c.textAlign = 'center'
      c.fillStyle = v.paint
      c.font = '900 146px Arial'
      c.fillText(v.name.toUpperCase().split('').join(' '), w / 2, 184)
      c.font = 'bold 38px Arial'
      c.fillText(v.locality.toUpperCase().split('').join(' '), w / 2, 266)
    })
    plane(house, title, -0.182, height - 0.13, 0, 4.63, 0.95, -Math.PI / 2)
    for (const s of [-1, 1]) {
      for (const u of v.tables.map((k) => k - 14)) {
        const z = s * 4.8
        box(u, 0.82, z, 1.34, 0.11, 1.27, oak, true)
        floor('oak', u, z, 1.34, 1.27, 0.877)
        const t = u + 0.46
        ring(t, 0.878, z, 0.175, 0.061, 0.042, white)
        for (let i = 0; i < 6; i++)
          m.pole(
            [t, 1.02, z],
            [
              t + Math.cos(i) * 0.068,
              1.14 + r() * 0.08,
              z + Math.sin(i) * 0.066,
            ],
            0.014,
            0.004,
            0x4a7042,
            6,
          )
        ring(t, 0.878, z + 0.2, 0.12, 0.035, 0.035, wood)
        for (const a of [-1, 1])
          for (const b of [-1, 1])
            box(u + a * 0.51, 0.46, z + b * 0.48, 0.06, 0.74, 0.061, wood)
        for (const side of [-1, 1]) {
          const t = z + side
          box(u, 0.52, t, 0.59, 0.09, 0.57, 0xc59865, true)
          for (const k of [-1, 1]) {
            box(u + k * 0.23, 0.55, t + side * 0.24, 0.041, 0.87, 0.047, oak)
            box(u + k * 0.23, 0.32, t - side * 0.22, 0.041, 0.44, 0.047, oak)
          }
          for (let y = 0.75; y < 1.03; y += 0.092)
            box(u, y, t + side * 0.24, 0.54, 0.065, 0.044, oak)
        }
      }
      for (const u of [2, 5, 8]) {
        ring(u, 2.61, s * 4, 1.36, 0.018, 0.018, wood)
        ring(u, 2.28, s * 4, 0.29, 0.44, 0.15, 0xf2c67c)
        for (let j = 0; j < 7; j++)
          ring(
            u,
            2.27 + j * 0.04,
            s * 4,
            0.017,
            0.45 - 0.04 * j,
            0.45 - 0.04 * j,
            0x967043,
          )
        ring(u, 2.21, s * 4, 0.08, 0.1, 0.11, 0xfff6d1)
      }
      picture(4.2, 1.97, 7.84 * s, 3.75, 2.04, s > 0 ? Math.PI : 0)
      pot(1.04, s * 5.7, 1.57)
    }
    const board = artwork(v.uid + '-board', 1024, 512, (c, w, h) => {
      c.fillStyle = '#164456'
      c.fillRect(0, 0, w, h)
      c.fillStyle = 'white'
      c.font = 'bold 53px Arial'
      c.fillText('K I T C H E N    /    C O F F E E', 45, 70)
      c.font = '36px Arial'
      const boardRows =
        v.menu.length > 8
          ? v.menu.filter((row) => row.section === 'Coffee').slice(0, 8)
          : v.menu
      boardRows.forEach((row, i) => {
        c.fillText(row.name, 55, 133 + 47 * i)
        c.fillText('$' + (row.price / 100).toFixed(2), 815, 133 + 47 * i)
      })
    })
    plane(room, board, 11.74, 2.8, 0, 4.5, 2.25, -Math.PI / 2)
    if (!v.court)
      for (const side of [-1, 1]) {
        box(-1.4, 0.8, side * 4.1, 0.92, 0.09, 2.29, oak, true)
        for (const a of [-1, 1]) {
          box(-1.4, 0.42, side * 4.1 + a * 0.94, 0.47, 0.76, 0.087, wood)
          box(-1.4 + a * 0.73, 0.47, side * 4.1, 0.37, 0.082, 2.26, white, true)
          for (const b of [-1, 1])
            box(
              -1.4 + a * 0.73,
              0.24,
              side * 4.1 + b * 0.86,
              0.08,
              0.42,
              0.087,
              white,
            )
        }
        pot(-0.8, side * 2, 1.36)
      }
    for (let i = -9; i <= 9; i++) {
      const x = -2.66,
        z = i * 0.81,
        y = 2.69 + 0.0018 * z * z
      ring(x, y, z, 0.35, 0.009, 0.009, black)
      ring(x, y - 0.09, z, 0.098, 0.06, 0.04, 0xffedbe)
    }
  }
  const pool = artwork('contact-room', 256, 256, (c, w, h) => {
    const g = c.createRadialGradient(w / 2, h / 2, 2, w / 2, h / 2, w / 2)
    g.addColorStop(0, '#160c05af')
    g.addColorStop(1, '#170d0600')
    c.fillStyle = g
    c.fillRect(0, 0, w, h)
  })
  pool.transparent = true
  pool.depthWrite = false
  function shade(x, z, w, d, y = 0.135) {
    const o = plane(room, pool, x, y, z, w, d)
    o.rotation.x = -Math.PI / 2
  }
  if (!kitchen) gardenFlat({ house, room, v, collide, bushes, shade })
  if (v.court) forecourt({ house, v, collide, bushes, shade })
  if (kitchen) {
    for (const side of [-1, 1])
      for (const u of v.tables) shade(u - 14, 4.8 * side, 3.05, 4.5)
    shade(8.4, 0, 4.1, 9.8)
  } else {
    shade(6.71, 2.39, 3.8, 2.11)
    shade(5.79, -1.84, 1.8, 3.5)
    shade(8.71, -1.7, 4, 3.6)
    shade(5.8, -1.7, 2, 3)
    shade(6.82, 2, 2.8, 2.2)
  }
  const light = new T.PointLight(
    0xffda92,
    kitchen ? 26 : 12,
    kitchen ? 9 : 5.5,
    2,
  )
  light.position.set(
    kitchen ? 4.9 : 7.1,
    kitchen ? 2.64 : 2.13,
    kitchen ? 0 : 1.1,
  )
  room.add(light)
  const shell = m.mesh(house, plaster(height))
  if (!kitchen) {
    // One local aperture shared by the rug, floor, bed, walls and desk.
    const sash = new T.Vector4(6.82, 1.8, 2.81, 1.15)
    for (const o of [shell, ...room.children]) {
      if (o === shell || o.material?.isMeshStandardMaterial)
        slattedLight(o, sash)
    }
  }
  bushes.build()
  return room
}
