// Local storefront insert, X right, +Z out. The floor belongs to the room.
// The door leaves fold against the sidelights, leaving the aisle open.
import * as T from 'three'
import { money } from './goods.js'
import { Batch, paint, rand } from './geometry.js'
import { milled } from './textiles.js'

const enamel = new T.MeshStandardMaterial({
  vertexColors: true,
  roughness: 0.32,
  metalness: 0.21,
  side: T.DoubleSide,
})
const timber = milled('walnut', 1.4, 1)
timber.vertexColors = true
const clear = new T.MeshStandardMaterial({
  color: 0xc8e3ed,
  roughness: 0.078,
  metalness: 0.32,
  side: T.DoubleSide,
  transparent: true,
  depthWrite: false,
  opacity: 0.115,
  forceSinglePass: true,
})
// Keep real diners visible head-on, pick up more of the sky in passing.
clear.onBeforeCompile = (shader) => {
  shader.fragmentShader = shader.fragmentShader.replace(
    '#include <opaque_fragment>',
    `
    float grazing = 1. - abs(dot(normalize(vViewPosition), normal));
    diffuseColor.a += .42 * pow(clamp(grazing,0.,1.), 3.);
    #include <opaque_fragment>
  `,
  )
}
const brass = 0xd7af6a,
  edge = 0xf0d196,
  dark = 0x24302d,
  cream = 0xfff2d7
const materials = new Map()
const main = [0, 0, 1024, 160],
  sub = [0, 160, 1024, 64],
  logo = [0, 234, 258, 258],
  menu = [288, 234, 660, 263],
  bulb = [980, 268, 24, 24]

// Alpha-cut layers on a single atlas. Reuse the print and illumination
// across unloads. Text and prices come from the same menu as the table.
function type(spec) {
  const items = (spec.menu ?? [])
    .filter((row) => row?.name && Number.isSafeInteger(row.price))
    .slice(0, 3)
    .map(({ name, price }) => [name, price])
  const subtitle = spec.subtitle ?? 'Coffee & Kitchen'
  const key = JSON.stringify([spec.name, subtitle, items])
  if (materials.has(key)) return materials.get(key)
  const map = paint(1024, 512, (c) => {
    c.textAlign = 'center'
    c.fillStyle = c.strokeStyle = 'white'
    c.font = 'italic bold 146px Georgia,serif'
    c.fillText(spec.name, 512, 121, 720)
    // Coffee branches wrap each side of the wordmark.
    for (const dir of [-1, 1]) {
      c.save()
      c.translate(512 + dir * 390, 103)
      c.scale(dir, 1)
      c.beginPath()
      c.moveTo(0, 8)
      c.bezierCurveTo(46, 4, 75, -23, 88, -52)
      c.lineWidth = 3
      c.stroke()
      for (const [x, y, angle] of [
        [40, 5, 0.18],
        [36, -8, -1.25],
        [84, -19, -0.19],
        [63, -34, -1.27],
        [87, -51, -0.76],
      ]) {
        c.save()
        c.translate(x, y)
        c.rotate(angle)
        c.beginPath()
        c.moveTo(0, 0)
        c.quadraticCurveTo(19, -16, 33, 0)
        c.quadraticCurveTo(17, 11, 0, 0)
        c.fill()
        c.restore()
      }
      c.restore()
    }
    c.font = 'bold 35px Arial,sans-serif'
    c.fillText(Array.from(subtitle.toUpperCase()).join(' '), 512, 202, 815)
    c.fillRect(...bulb)
    // A ceramic demitasse and three curls of steam inside the sun.
    c.save()
    c.translate(129, 363)
    c.lineWidth = 6
    c.beginPath()
    c.arc(0, 0, 112, 0, Math.PI * 2)
    c.stroke()
    c.lineWidth = 8
    c.lineCap = 'round'
    c.beginPath()
    c.arc(44, 6, 18, -Math.PI * 0.6, Math.PI * 0.61)
    c.stroke()
    c.beginPath()
    c.arc(-6, -10, 56, 0, Math.PI)
    c.fill()
    for (let j = -1; j <= 1; j++) {
      c.beginPath()
      c.moveTo(j * 24 - 6, -27)
      c.bezierCurveTo(
        j * 24 + 11,
        -44,
        j * 24 - 25,
        -46,
        j * 24 - 7,
        -69 + Math.abs(j) * 10,
      )
      c.stroke()
    }
    c.fillRect(-69, 49, 126, 8)
    c.restore()
    c.lineWidth = 2
    c.strokeRect(303, 243, 630, 243)
    c.font = 'bold 38px Georgia,serif'
    c.fillText(spec.name, 618, 291, 556)
    c.fillRect(331, 307, 575, 2)
    c.font = 'bold 35px Arial,sans-serif'
    items.forEach(([name, cents], i) => {
      c.textAlign = 'left'
      c.fillText(name, 335, 359 + i * 50, 429)
      c.textAlign = 'right'
      c.fillText(money(cents), 898, 359 + i * 50, 113)
    })
  })
  const material = new T.MeshLambertMaterial({
    map,
    vertexColors: true,
    alphaTest: 0.38,
    side: T.DoubleSide,
  })
  // Retain the colour of each layer at night, including the dark relief.
  material.onBeforeCompile = (shader) => {
    shader.fragmentShader = shader.fragmentShader.replace(
      '#include <opaque_fragment>',
      'outgoingLight += diffuseColor.rgb * vec3(.55,.46,.36);\n#include <opaque_fragment>',
    )
  }
  materials.set(key, material)
  return material
}

function awning(wall, trim, light, side, accent) {
  const L = side * 2.595,
    w = 2.48,
    n = 13,
    pitch = w / n
  const canvas = new T.Color(accent).lerp(new T.Color(0xf4e3bd), 0.045)
  const cloth = 0xf8e9c9
  const corner = (x, t, sag) => [
    x,
    3.1 - 0.425 * t - 0.042 * t * (1 - t) - sag,
    0.084 + t * 1.03,
  ]
  wall.box(L, 3.09, 0.087, w + 0.04, 0.105, 0.144, dark)
  for (const dir of [-1, 1]) {
    const x = L + dir * (w * 0.5 - 0.027)
    trim.pole([x, 2.418, 0.09], [x, 2.656, 1.091], 0.016, 0.016, brass)
    trim.pole([x, 3.087, 0.082], [x, 2.656, 1.091], 0.019, 0.019, dark)
    wall.tri(corner(x, 0, 0), corner(x, 1, 0), [x, 2.646, 0.086], canvas)
    for (const y of [2.45, 3.05])
      trim.box(x, y, 0.099, 0.059, 0.119, 0.059, brass)
  }
  trim.pole(
    [L - w / 2, 2.653, 1.085],
    [L + w / 2, 2.653, 1.085],
    0.019,
    0.019,
    dark,
  )
  for (let i = 0; i < n; i++) {
    const x0 = L - w / 2 + pitch * i
    const color = i % 2 ? cloth : canvas
    const pt = (u, t) =>
      corner(x0 + pitch * u, t, 0.012 * Math.sin(Math.PI * u) * t)
    // Sewn seams and a bound, scalloped hem in the same fabric.
    const hanging = (u, h) => [
      x0 + pitch * u,
      2.558 - 0.067 * Math.sin(u * Math.PI) + h,
      1.115,
    ]
    for (let j = 0; j < 6; j++) {
      const a = j / 6,
        b = (j + 1) / 6
      wall.quad(pt(a, 0), pt(a, 1), pt(b, 1), pt(b, 0), color)
      wall.quad(pt(a, 1), hanging(a, 0.011), hanging(b, 0.011), pt(b, 1), color)
      wall.quad(
        hanging(a, 0.011),
        hanging(a, 0),
        hanging(b, 0),
        hanging(b, 0.011),
        edge,
      )
    }
  }
  // The lamps mount on the transverse tie between the two support arms.
  trim.pole(
    [L - w / 2 + 0.026, 2.526, 0.54],
    [L + w / 2 - 0.026, 2.526, 0.54],
    0.018,
    0.018,
    brass,
  )
  for (const u of [-0.72, 0.72]) {
    const x = L + u
    trim.box(x, 2.501, 0.541, 0.177, 0.046, 0.129, dark)
    light(x, 2.473, 0.594, 0.128, 0.035, bulb, 0xffdf9e)
  }
}

function blade(trim, ink, side, accent) {
  const x = side * 3.9,
    y = 2.6,
    z = 1.34
  trim.box(x, 2.97, 0.086, 0.119, 0.34, 0.076, dark)
  trim.pole([x, 3.07, 0.09], [x, 3.07, 1.662], 0.025, 0.025, dark)
  trim.pole([x, 2.836, 0.09], [x, 3.067, 0.58], 0.019, 0.019, brass)
  for (const k of [-1, 1])
    trim.box(x, 2.977, z + 0.121 * k, 0.021, 0.183, 0.021, brass)
  for (const [r, d, c] of [
    [0.282, 0.061, brass],
    [0.268, 0.072, accent],
  ]) {
    trim.pole([x - d, y, z], [x + d, y, z], r, r, c, 32)
  }
  for (const k of [-1, 1]) {
    const a = x + k * 0.073
    trim.pole([x + k * 0.061, y, z], [a, y, z], 0.282, 0.268, edge, 32)
    for (let i = 0; i < 32; i++) {
      const point = (t) => [
        a,
        y + 0.268 * Math.cos((t * Math.PI) / 16),
        z + 0.268 * Math.sin((t * Math.PI) / 16),
      ]
      trim.tri([a, y, z], point(i), point(i + 1), accent)
    }
    ink(x + 0.075 * k, y, z, 0.505, 0.505, logo, cream, k * Math.PI * 0.5)
  }
}

export function coffeeFront(group, spec) {
  const wall = new Batch(),
    trim = new Batch(),
    wood = new Batch(),
    glass = new Batch(),
    letters = new Batch(),
    uv = []
  const { accent } = spec
  const walnut = new T.Color(spec.wood).lerp(new T.Color(0xfff1dc), 0.63)
  const grain = rand(197)
  const ink = (x, y, z, w, h, rect, color, angle = 0) => {
    const [u, v, W, H] = rect,
      l = (u + 2) / 1024,
      r = (u + W - 2) / 1024,
      b = 1 - (v + H - 2) / 512,
      t = 1 - (v + 2) / 512
    const p = (i, j) => [
      x + (Math.cos(angle) * i * w) / 2,
      y + (j * h) / 2,
      z - (Math.sin(angle) * i * w) / 2,
    ]
    letters.quad(p(-1, -1), p(1, -1), p(1, 1), p(-1, 1), color)
    uv.push(l, b, r, b, r, t, l, b, r, t, l, t)
  }
  function pane(x, y, z, w, h) {
    const l = x - w / 2,
      r = x + w / 2,
      a = y - h / 2,
      b = y + h / 2
    glass.quad([l, a, z], [r, a, z], [r, b, z], [l, b, z], 0xffffff)
  }
  wall.box(0, 2.943, 0, 8, 0.594, 0.173, accent)
  trim.box(0, 3.196, 0.041, 8, 0.073, 0.243, brass)
  trim.box(0, 2.66, 0.092, 8, 0.037, 0.117, edge)
  // Timber shopfront and hopper windows above the entry.
  for (let i = -4; i <= 4; i++) {
    const x = (i * 1.047) / 4
    wood.box(x, 2.46, 0.016, 0.028, 0.339, 0.115, walnut)
  }
  pane(0, 2.463, -0.009, 2.084, 0.333)
  for (const y of [2.32, 2.618])
    wood.box(0, y, 0.003, 2.11, 0.069, 0.164, walnut)
  for (const side of [-1, 1]) {
    const x = side * 2.52
    awning(wall, trim, ink, side, accent)
    // Under the deep sill, glazed fluted zellige with tinted mortar.
    wall.box(x, 0.1925, 0.004, 2.938, 0.385, 0.14, 0x847765)
    for (let i = 0; i < 23; i++)
      for (let j = 0; j < 2; j++) {
        const tile = new T.Color(accent).multiplyScalar(0.8 + grain() * 0.53)
        trim.box(
          x + (i - 11) * 0.123,
          0.102 + j * 0.166,
          0.087,
          0.118,
          0.16,
          0.027 + grain() * 0.007,
          tile,
        )
      }
    wall.box(x, 0.393, 0.036, 2.938, 0.069, 0.285, 0xe1d4bc)
    trim.box(x, 0.35, 0.099, 2.938, 0.016, 0.035, brass)
    wood.box(x, 2.286, 0.017, 2.938, 0.072, 0.138, walnut)
    for (const u of [1.12, 2.081, 3.932]) {
      wood.box(
        side * u,
        1.326,
        0,
        u === 2.081 ? 0.052 : 0.135,
        2.652,
        0.167,
        walnut,
      )
      trim.box(side * u, 1.36, 0.09, 0.012, 2.57, 0.018, brass)
    }
    for (const u of [1.61, 2.54, 3.014, 3.48])
      wood.box(side * u, 2.48, 0.013, 0.027, 0.304, 0.104, walnut)
    pane(side * 2.515, 2.469, -0.004, 2.785, 0.317)
    pane(side * 3.0, 1.345, 0.009, 1.829, 1.835)
    pane(side * 1.593, 1.345, 0.009, 0.978, 1.835)
    // Folding leaves against the inner faces of the sidelights.
    const center = side * 1.574
    for (const u of [1.092, 2.068])
      wood.box(side * u, 1.14, -0.155, 0.076, 2.26, 0.065, walnut)
    for (const [y, h] of [
      [0.12, 0.219],
      [0.786, 0.082],
      [2.227, 0.106],
    ])
      wood.box(center, y, -0.155, 1.044, h, 0.065, walnut)
    trim.box(center, 0.106, -0.119, 0.931, 0.154, 0.017, brass)
    pane(center, 1.21, -0.156, 0.923, 1.998)
    for (const y of [0.321, 1.175, 2.098])
      trim.pole(
        [side * 1.069, y - 0.066, -0.09],
        [side * 1.069, y + 0.066, -0.09],
        0.014,
        0.014,
        brass,
      )
    for (const y of [0.887, 1.265])
      trim.box(1.995 * side, y, -0.225, 0.036, 0.036, 0.119, brass)
    trim.pole(
      [side * 1.995, 0.864, -0.27],
      [side * 1.995, 1.288, -0.27],
      0.017,
      0.017,
      brass,
      12,
    )
    ink(
      side * 3.012,
      1.378,
      0.018,
      side < 0 ? 0.47 : 1.015,
      side < 0 ? 0.47 : 0.417,
      side < 0 ? logo : menu,
      cream,
    )
  }
  // Letter faces step out from the fascia on warm metal returns.
  for (const [depth, y, col] of [
    [0.092, 2.976, 0x181f1d],
    [0.108, 2.99, brass],
    [0.124, 3.0, cream],
  ])
    ink(0, y, depth, 2.376, 0.384, main, col)
  ink(0, 2.752, 0.115, 1.63, 0.112, sub, edge)
  blade(trim, ink, 1, accent)
  wall.mesh(group)
  trim.mesh(group, enamel)
  const grainUV = []
  for (let i = 0; i < wood.p.length; i += 3) {
    grainUV.push(wood.p[i] + wood.p[i + 2], wood.p[i + 1] - wood.p[i + 2])
  }
  wood
    .mesh(group, timber)
    .geometry.setAttribute('uv', new T.Float32BufferAttribute(grainUV, 2))
  letters
    .mesh(group, type(spec), false)
    .geometry.setAttribute('uv', new T.Float32BufferAttribute(uv, 2))
  glass.mesh(group, clear, false)
}
