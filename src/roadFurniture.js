import crossing from './data/pierCrossing.json' with { type: 'json' }
import { opening } from './approaches'
import { hydrant } from './hydrant'
import { surfaces } from './surfaces'
import { planting } from './planting'
import { fixture } from './illumination'
import * as T from 'three'
import { Batch, plane, paint, rand } from './geometry'
import { buildings } from './environment'
import { nearestStop } from './services'
import { approach } from './pier'
import { sign } from './world'
const shield = new T.MeshLambertMaterial({
  alphaTest: 0.4,
  map: paint(384, 416, (c) => {
    c.beginPath()
    c.moveTo(6, 20)
    c.quadraticCurveTo(192, -4, 378, 20)
    c.lineTo(347, 297)
    c.lineTo(192, 404)
    c.lineTo(37, 297)
    c.closePath()
    c.fillStyle = '#00623d'
    c.fill()
    c.lineWidth = 11
    c.strokeStyle = 'white'
    c.stroke()
    c.textAlign = 'center'
    c.fillStyle = '#fff'
    c.font = 'bold 43px Arial'
    c.fillText('CALIFORNIA', 192, 83)
    c.font = 'bold 293px Arial'
    c.fillText('1', 192, 318)
  }),
})
const placard = new T.MeshLambertMaterial({
  map: paint(256, 340, (c) => {
    c.fillStyle = '#f7f4e7'
    c.fillRect(0, 0, 256, 340)
    c.strokeStyle = '#191910'
    c.lineWidth = 7
    c.strokeRect(8, 8, 240, 324)
    c.textAlign = 'center'
    c.fillStyle = '#191910'
    c.font = 'bold 49px Arial'
    c.fillText('SPEED', 128, 70)
    c.fillText('LIMIT', 128, 129)
    c.font = 'bold 162px Arial'
    c.fillText('45', 128, 283)
  }),
})
// Printed on one side of a metal blank.
shield.userData.sign = placard.userData.sign = true
const chrome = 0x90928e,
  coal = 0x343838
export function furniture(group, start, along) {
  if (start < 13500 || start > 20400) return
  const finishes = surfaces(),
    garden = planting(group, start + 23)
  const m = new Batch(),
    r = rand(start + 114)
  for (let s = start; s < start + 288; s += 6) {
    if (opening(s)) continue
    const a = along(s),
      c = Math.cos(a.angle),
      v = Math.sin(a.angle)
    const pt = (x, y, z = 0) => [a.x + c * x + v * z, y, a.z - v * x + c * z]
    const box = (x, y, z, w, h, d, color) =>
      m.box(...pt(x, y, z), w, h, d, color, a.angle)
    const block = (mat, x, y, z, w, h, d, tone = 0xffffff) =>
      mat.box(...pt(x, y, z), w, h, d, tone, a.angle)
    const pole = (x, b, h, rad, col, z = 0) =>
      m.pole(pt(x, b, z), pt(x, h, z), rad, rad * 0.89, col)
    const town = s >= 15480 && s <= 18030
    if (Math.abs(s - nearestStop(s)) < 30) continue
    if (town) {
      // Sidewalk expansion joints, recessed storm drains and driveway cuts.
      for (const side of [-1, 1]) {
        if (side < 0 && approach(s)) continue
        const apron = s % 30 === 0
        const edge = side * 6.56
        for (let k = -1; k <= 1; k++) {
          const lo = apron && k !== -1,
            hi = apron && k !== 1
          finishes.concrete.slab(
            along,
            s + 2 * k,
            side * 7.818,
            2.33,
            lo ? 0.022 : 0.104,
            hi ? 0.022 : 0.104,
            r() > 0.5 ? 0xf1e5d7 : 0xfaf3eb,
          )
          finishes.concrete.slab(
            along,
            s + 2 * k,
            side * 6.51,
            0.276,
            lo ? 0.019 : 0.119,
            hi ? 0.019 : 0.119,
            s % 72 === 0 ? 0xaa4939 : 0xf2e8d9,
            1.989,
          )
        }
        if (s % 48 === 12) {
          box(edge - side * 0.318, 0.013, 0, 0.38, 0.023, 1.17, coal)
          for (let j = -5; j <= 5; j++)
            box(
              edge - side * 0.318,
              0.031,
              j * 0.098,
              0.38,
              0.026,
              0.031,
              chrome,
            )
        }
      }
    }
    // Cut-stone base, cap and alternating cedar privacy screens.
    if ((s >= 15276 && s <= 15402) || (town && s % 144 <= 48 && !approach(s))) {
      const x = town ? 10.1 : 18.74
      const pale = Math.floor(s / 144) % 2
      block(
        pale ? finishes.coral : finishes.stone,
        x,
        0.47,
        0,
        0.48,
        1.33,
        6.08,
        0xfdf5ec,
      )
      if (s % 18 !== 0) {
        const seed = rand(s + 765)
        const h = 1.15 + seed() * 0.68
        const z = -1.65 + seed() * 3.3
        garden.at(...pt(x - 0.47, -0.17, z), h + 0.24, 0.67, 4)
        garden.cascade(
          pt(x - 0.205, h, z),
          a.angle - Math.PI / 2,
          1.37 + seed() * 2.4,
          h - 0.12,
          Math.floor(s / 72) % 3,
        )
      }
      for (let j = 0; j < 5; j++) {
        const h = 0.42 + Math.sin(s * 11 + j) ** 2 * 0.54
        garden.at(...pt(x - 0.65, -0.14, 1.21 * (j - 2)), h, 0.81, 4)
      }
      box(x, 1.14, 0, 0.59, 0.12, 6.1, 0xd4c0a2)
      for (let k = -1; k <= 1; k++) {
        box(x - 0.13, 1.13, 2 * k - 1, 0.27, 2.64, 0.162, 0x403b34)
        for (let j = 0; j < 9; j++)
          block(
            finishes.cedar,
            x - 0.131,
            1.279 + j * 0.14,
            2 * k,
            0.088,
            0.117,
            1.96,
            j % 3 === 0 ? 0xacbec3 : 0x8cadba,
          )
        box(x - 0.27, 0.87, 2 * k, 0.043, 0.125, 0.32, coal)
        box(x - 0.297, 0.831, 2 * k, 0.017, 0.041, 0.268, 0xdb845f)
      }
    }
    if (s % 96 === 0) {
      // Transformer, junction box, service brackets and wire loops.
      const x = 9
      box(x, 5.46, 0, 0.19, 0.126, 1.46, coal)
      pole(x, 5.51, 6.43, 0.294, 0x89948f, 0.48)
      for (let j = 0; j < 3; j++)
        pole(x, 5.58 + j * 0.39, 5.63 + j * 0.39, 0.316, chrome, 0.48)
      for (const z of [-0.38, 0.27, 0.66]) {
        pole(x, 6.45, 6.74, 0.061, coal, z)
        m.pole(pt(x, 6.69, z), pt(x - 0.64, 8.81, 0), 0.016, 0.016, 0x322730, 4)
      }
      for (let j = 0; j < 4; j++)
        box(x - 0.121, 1.23 + j * 0.095, 0.012, 0.041, 0.034, 0.082, 0xffcb45)
      box(9.53, 0.467, 1.23, 0.68, 1.16, 0.96, 0x6a7b71)
      box(9.53, 1.065, 1.23, 0.739, 0.067, 1.015, 0x4a6058)
      for (let j = 0; j < 5; j++)
        box(9.18, 0.65 + j * 0.059, 1.23, 0.027, 0.019, 0.65, coal)
    }
    if (s % 132 === 0 && town)
      hydrant(group, pt(7.08, s % 30 === 0 ? 0.022 : 0.104), a.angle)
    if (
      s === 15360 ||
      s === 16920 ||
      s === 17844 ||
      s === 14520 ||
      s % 552 === 0
    ) {
      const route = s === 15360 || s === 16920 || s === 14520
      pole(7.49, -0.15, 2.91, 0.048, chrome)
      plane(
        group,
        route ? shield : placard,
        ...pt(7.49, 2.33, 0.059),
        1.04,
        route ? 1.14 : 1.38,
        a.angle,
      )
      if (route)
        sign(
          group,
          'NORTH',
          ...pt(7.49, 3.123, 0.059),
          1.17,
          0.297,
          '#135940',
          '#ffffff',
          a.angle,
        )
    }
    if (s === crossing.station) {
      for (let j = -7; j <= 7; j++)
        box(j * 0.81, 0.038, 0, 0.43, 0.017, 3.61, 0xeae8cf)
      for (const side of [-1, 1]) {
        const x = side * crossing.offset
        pole(x, -0.2, crossing.top, crossing.radius, chrome)
        m.pole(pt(x, 5.82, 0), pt(x * 0.15, 5.82, 0), 0.089, 0.051, chrome)
        m.pole(pt(x, 5.21, 0), pt(x * 0.53, 5.82, 0), 0.046, 0.026, chrome)
        const angle = a.angle + (side < 0 ? Math.PI : 0)
        sign(
          group,
          'MALIBU PIER',
          ...pt(x * 0.64, 5.25, 0.11 * side),
          3.18,
          0.67,
          '#105745',
          '#fff',
          angle,
        )
        box(x * 0.26, 5.51, 0, 0.36, 0.71, 0.25, coal)
        for (let k = 0; k < 2; k++)
          box(
            x * 0.26,
            5.36 + 0.33 * k,
            side * 0.14,
            0.21,
            0.217,
            0.048,
            0xfca72c,
          )
      }
    }
    if ((town || (s >= 15100 && s < 15500)) && s % 48 === 24) {
      pole(8.56, 0.05, 6.81, 0.089, chrome)
      m.pole(pt(8.56, 6.74), pt(6.07, 7.81), 0.075, 0.045, chrome)
      box(5.88, 7.78, 0, 0.91, 0.16, 0.42, coal)
      box(5.87, 7.69, 0, 0.79, 0.044, 0.39, 0xdb845f)
      fixture(group, pt(5.87, 7.69), a.angle, s % 144 === 72)
      box(8.56, 0.316, 0, 0.27, 0.68, 0.27, chrome)
      for (const y of [0.7, 1.3, 6.53]) pole(8.56, y, y + 0.09, 0.102, coal)
      if (town && s % 96 === 24 && !approach(s)) {
        pole(-8.62, 0, 6.8, 0.091, chrome, -21)
        m.pole(pt(-8.62, 6.74, -21), pt(-6.07, 7.81, -21), 0.075, 0.045, chrome)
        box(-5.88, 7.78, -21, 0.91, 0.16, 0.42, coal)
        box(-5.87, 7.69, -21, 0.79, 0.044, 0.39, 0xdb845f)
        fixture(group, pt(-5.87, 7.69, -21), a.angle, true)
      }
    }
  }
  finishes.build(group)
  garden.build()
  m.mesh(group, buildings)
}
