import { milled } from './textiles'
import * as T from 'three'
import { paint, plane, Batch } from './geometry'
import { nighttime } from './environment'

const bronze = 0x45342a,
  cane = 0xc18a53,
  cream = 0xffefcf
const bulbs = new T.MeshBasicMaterial({
  color: new T.Color(2.93, 1.51, 0.48),
  side: T.DoubleSide,
})
const boards = new Map()
function lettering(v) {
  if (boards.has(v.uid)) return boards.get(v.uid)
  const tex = paint(1536, 224, (c, w, h) => {
    c.fillStyle = v.paint
    c.fillRect(0, 0, w, h)
    c.strokeStyle = c.fillStyle = '#ffebc1'
    c.lineWidth = 3
    c.strokeRect(10, 10, w - 20, h - 20)
    c.lineWidth = 1
    c.strokeRect(17, 17, w - 34, h - 34)
    c.textAlign = 'center'
    c.textBaseline = 'middle'
    c.font =
      v.kind === 'surf' ? 'italic 900 142px Arial' : 'bold 138px Georgia, serif'
    c.fillText(v.banner, w / 2, h * 0.534, 1100)
    for (const x of [121, w - 121]) {
      c.save()
      c.translate(x, 116)
      for (let i = -5; i <= 5; i++) {
        c.save()
        c.rotate(i * 0.292)
        c.fillRect(-1.5, -65, 3, i % 2 ? 16 : 23)
        c.restore()
      }
      c.beginPath()
      c.arc(0, 0, 34, Math.PI, 2 * Math.PI)
      c.fill()
      for (let j = 0; j < 4; j++)
        c.fillRect(-53 + j * 6, 9 + 10 * j, 106 - 12 * j, 3)
      c.restore()
    }
  })
  const mat = new T.MeshStandardMaterial({
    map: tex,
    emissiveMap: tex,
    emissive: 0xffce8e,
    emissiveIntensity: 0.47,
    roughness: 0.51,
  })
  boards.set(v.uid, mat)
  return mat
}
export function marquee(group, m, v) {
  const z = v.z
  const mat = lettering(v)
  const face = plane(group, mat, 11.835, 3.56, z, 6.8, 1, -Math.PI / 2)
  face.receiveShadow = true
  face.onBeforeRender = () => {
    mat.emissiveIntensity = 0.19 + nighttime.value * 1.47
  }
  for (const s of [-1, 1]) {
    m.box(11.87, 3.56 + s * 0.532, z, 0.28, 0.057, 6.97, 0xb7905d)
    m.box(11.87, 3.56, z + s * 3.444, 0.28, 1.1, 0.071, 0xb7905d)
  }
  const lamps = new Batch()
  for (let j = -2; j <= 2; j++) {
    const p = z + j * 1.39
    m.pole([11.89, 4.04, p], [11.55, 4.25, p], 0.021, 0.021, bronze)
    m.pole([11.55, 4.25, p], [11.41, 4.13, p], 0.021, 0.021, bronze)
    m.pole([11.41, 4.13, p], [11.41, 4.038, p], 0.044, 0.124, bronze, 12)
    lamps.pole([11.41, 4.04, p], [11.41, 4.021, p], 0.108, 0.089, cream, 12)
  }
  for (let j = -12; j <= 12; j++) {
    const h = (i) => 2.845 - 0.17 * Math.abs(Math.sin((i * Math.PI) / 6))
    const z0 = z + j * 0.607
    if (j < 12)
      m.pole(
        [11.79, h(j), z0],
        [11.79, h(j + 1), z0 + 0.607],
        0.009,
        0.009,
        bronze,
        4,
      )
    m.pole([11.79, h(j), z0], [11.79, h(j) - 0.066, z0], 0.022, 0.022, bronze)
    lamps.pole(
      [11.79, h(j) - 0.059, z0],
      [11.79, h(j) - 0.127, z0],
      0.028,
      0.052,
      cream,
    )
    lamps.pole(
      [11.79, h(j) - 0.127, z0],
      [11.79, h(j) - 0.171, z0],
      0.052,
      0.021,
      cream,
    )
  }
  lamps.mesh(group, bulbs, false)
}
const teak = milled('walnut', 1.5, 1.5, 0xf9dcbc, 0.42)
const linen = new T.MeshStandardMaterial({
  side: T.DoubleSide,
  vertexColors: true,
  roughness: 0.89,
})
linen.onBeforeCompile = (s) => {
  s.vertexShader =
    'varying vec3 canopy;\n' +
    s.vertexShader.replace(
      '#include <begin_vertex>',
      '#include <begin_vertex>\n canopy=position;',
    )
  s.fragmentShader =
    'varying vec3 canopy;\n' +
    s.fragmentShader.replace(
      '#include <opaque_fragment>',
      `
 float weave=sin(canopy.x*510.)*sin((canopy.z+canopy.y)*530.);
 float fade=1.-smoothstep(.002,.008,length(fwidth(canopy)));
 outgoingLight=outgoingLight*(1.+weave*.116*fade)+diffuseColor.rgb*vec3(.084,.072,.064);
 #include <opaque_fragment>`,
    )
}
export function patio(m, solids, table, group) {
  const { x, y, z, accent, seats } = table
  const at = (u, h, v) => [x + u, y + h, z + v]
  const pole = (a, b, r, s, c, n) => m.pole(at(...a), at(...b), r, s, c, n)
  solids.push([x, z, 0.39, 0.39])
  pole([0, 0, 0], [0, 0.04, 0], 0.31, 0.29, bronze, 20)
  pole([0, 0.035, 0], [0, 2.6, 0], 0.037, 0.031, bronze, 12)
  pole([0, 0.752, 0], [0, 0.79, 0], 0.46, 0.46, cane, 32)
  const top = new T.Mesh(new T.CylinderGeometry(0.448, 0.448, 0.025, 48), teak)
  top.position.set(...at(0, 0.789, 0))
  top.receiveShadow = true
  group.add(top)
  // A ceramic bud vase, espresso cup and saucer. Keep the pole clear.
  const pot = [
    [-0.144, 0.804, 0.086],
    [-0.144, 0.897, 0.086],
    [-0.144, 0.935, 0.086],
  ]
  pole(pot[0], pot[1], 0.049, 0.058, 0xd0815c, 15)
  pole(pot[1], pot[2], 0.058, 0.028, 0xaf5b39, 15)
  for (let k = 0; k < 9; k++) {
    const a = 2.4 * k,
      u = Math.cos(a),
      v = Math.sin(a),
      h = 1.02 + 0.08 * Math.sin(k)
    pole(
      pot[2],
      [-0.144 + u * 0.061, h, 0.086 + v * 0.061],
      0.004,
      0.002,
      0x415630,
      4,
    )
    pole(
      [-0.144 + u * 0.061, h, 0.086 + v * 0.061],
      [-0.144 + u * 0.082, h + 0.04, 0.086 + v * 0.082],
      0.015,
      0.004,
      k % 3 ? 0xffc348 : 0xff7a32,
      5,
    )
  }
  pole([-0.093, 0.803, -0.257], [-0.093, 0.82, -0.257], 0.089, 0.101, cream, 21)
  pole(
    [-0.093, 0.821, -0.257],
    [-0.093, 0.903, -0.257],
    0.038,
    0.056,
    0x1e5451,
    17,
  )
  pole(
    [-0.093, 0.903, -0.257],
    [-0.093, 0.909, -0.257],
    0.056,
    0.056,
    cream,
    17,
  )
  const disc = (h, r, color) => {
    for (let k = 0; k < 18; k++) {
      const p = (i) =>
        at(
          -0.093 + r * Math.cos((i * Math.PI) / 9),
          h,
          -0.257 + r * Math.sin((i * Math.PI) / 9),
        )
      m.tri(at(-0.093, h, -0.257), p(k + 1), p(k), color)
    }
  }
  disc(0.82, 0.1, cream)
  disc(0.908, 0.054, 0x844426)
  disc(0.909, 0.035, 0xd29c60)
  const cloth = new Batch()
  for (const chair of seats) {
    const d = chair.z - z,
      s = Math.sign(d)
    solids.push([chair.x, chair.z, 0.25, 0.25])
    for (const k of [-1, 1]) {
      for (const j of [-1, 1])
        pole(
          [k * 0.206, 0, d + j * 0.215],
          [k * 0.172, 0.474, d + j * 0.15],
          0.018,
          0.016,
          bronze,
        )
      pole(
        [k * 0.19, 0.41, d + s * 0.188],
        [k * 0.19, 0.942, d + s * 0.26],
        0.021,
        0.021,
        cane,
      )
    }
    for (let n = 0; n < 6; n++)
      m.box(...at(0, 0.466, d + (n - 2.5) * 0.071), 0.457, 0.039, 0.064, cane)
    // Curved woven backrest and contrasting cane borders.
    for (let row = 0; row < 14; row++) {
      const pt = (i, j) => {
        const u = (i - 6) / 6
        const v = row + j
        return at(
          u * 0.186,
          0.644 + 0.019 * v,
          d + s * (0.219 + 0.003 * v + 0.047 * (1 - u * u)),
        )
      }
      for (let i = 0; i < 12; i++)
        m.quad(
          pt(i, 0),
          pt(i + 1, 0),
          pt(i + 1, 0.965),
          pt(i, 0.965),
          (i + row) % 6 < 3 ? accent : cream,
        )
    }
    for (const h of [0.645, 0.91])
      pole(
        [-0.193, h, d + s * (0.22 + (h - 0.645) * 0.15)],
        [0.193, h, d + s * (0.22 + (h - 0.645) * 0.15)],
        0.022,
        0.022,
        cane,
      )
  }
  // Scalloped canvas, seams, radial ribs and alternating panels.
  const point = (i, r, h) =>
    at(Math.cos((i * Math.PI) / 16) * r, h, Math.sin((i * Math.PI) / 16) * r)
  for (let i = 0; i < 32; i++) {
    const color = i % 4 < 2 ? cream : accent
    const skirt = (j) => 2.031 - 0.07 * Math.sin(((j % 4) * Math.PI) / 4)
    const a = point(i, 1.04, 2.122),
      b = point(i + 1, 1.04, 2.122)
    const inner = (j) =>
      point(j, 0.63, 2.342 - 0.037 * Math.sin(((j % 4) * Math.PI) / 4))
    cloth.tri(at(0, 2.586, 0), inner(i), inner(i + 1), color)
    cloth.quad(inner(i), inner(i + 1), b, a, color)
    cloth.quad(
      a,
      b,
      point(i + 1, 1.04, skirt(i + 1)),
      point(i, 1.04, skirt(i)),
      color,
    )
    m.pole(
      point(i, 1.04, skirt(i)),
      point(i + 1, 1.04, skirt(i + 1)),
      0.007,
      0.007,
      cream,
      4,
    )
    if (i % 4 === 0) {
      const bend = point(i, 0.63, 2.308)
      m.pole(at(0, 2.535, 0), bend, 0.012, 0.01, cane)
      m.pole(bend, a, 0.01, 0.009, cane)
      m.pole(at(0, 2.02, 0), bend, 0.008, 0.008, bronze)
    }
  }
  cloth.mesh(group, linen)
  pole([0, 2.569, 0], [0, 2.654, 0], 0.053, 0.036, bronze)
}

// The same two shadow-free light slots follow the nearest occupied frontage.
// The far windows use emissive room probes instead of additional spotlights.
const soft = paint(128, 128, (c) => {
  const g = c.createRadialGradient(64, 64, 0, 64, 64, 64)
  g.addColorStop(0, '#fff')
  g.addColorStop(0.26, '#fff9')
  g.addColorStop(0.71, '#fff2')
  g.addColorStop(1, '#fff0')
  c.fillStyle = g
  c.fillRect(0, 0, 128, 128)
})
export function shopLights(group, plan) {
  const key = new T.PointLight(0xffc489, 0, 8, 1.72),
    counter = new T.PointLight(0xffd7a3, 0, 8, 1.78)
  group.add(key, counter)
  const wash = new T.MeshBasicMaterial({
    map: soft,
    color: 0xff9748,
    depthWrite: false,
    transparent: true,
    blending: T.AdditiveBlending,
  })
  const lit = []
  for (const v of plan.venues) {
    for (const d of [-3.35, 0, 3.35]) {
      const x = v.x - 1.6,
        z = v.z + d,
        y = plan.street.ground(x, z)
      if (y < 0.09) continue
      const o = plane(group, wash, x, y + 0.009, z, 4.62, 6.5)
      o.rotation.x = -Math.PI / 2
      lit.push(o)
    }
  }
  return (p) => {
    const distance = (v) => Math.hypot(v.x - p.x, v.z - p.z)
    const v = plan.businesses.reduce((a, b) =>
      distance(a) < distance(b) ? a : b,
    )
    const night = nighttime.value
    wash.opacity = night * 0.31
    for (const mesh of lit) mesh.visible = night > 0.015
    key.position.set(v.x + (v.retail ? -2.1 : -1.21), 2.62, v.z)
    counter.position.set(
      v.counter.x + (v.retail ? 1.35 : -1.36),
      3.04,
      v.z - 0.75,
    )
    const fade = 1 - T.MathUtils.smoothstep(distance(v), 14, 28)
    key.intensity = fade * ((v.retail ? 4.1 : 0.64) + night * 10.7)
    counter.intensity = fade * (4.8 + night * 12.4)
  }
}
