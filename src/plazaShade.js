import * as T from 'three'
import { Batch, tau } from './geometry.js'

// Street side −Z, rising away toward +Z. Three structural profiles share
// endpoints so that the tensioners always bridge the membrane and the hooks.
const white = 0xf1f0ea,
  nickel = 0x868b90,
  steel = 0x63686b
function tip(u, t) {
  return [
    u * (3.23 - 0.35 * Math.sin(t * Math.PI)),
    4.68 -
      0.14 * Math.sin(t * Math.PI) -
      (1 - Math.abs(u) ** 1.02) * (0.18 + 2.35 * (1 - t) ** 3),
    -1.29 * u * u * (1 - t) + (1.63 + 0.21 * u * u) * t,
  ]
}
function spar(u, t) {
  return [
    u * 3.44,
    (t ? 3.89 : 3.22) + (t ? 0.85 : 1.52) * Math.abs(u) ** 2.6,
    t ? 1.69 + 0.19 * u * u : 0.42 - 1.77 * u * u,
  ]
}

// Sweep a continuous bow so the joins stay closed from below.
function bow(batch, curve, steps, radius) {
  const tube = new T.TubeGeometry(curve, steps, 1, 8)
  const { position, normal } = tube.attributes
  const points = Array.from({ length: position.count }, (_, i) => {
    const s = Math.floor(i / 9) / steps
    return new T.Vector3()
      .fromBufferAttribute(position, i)
      .addScaledVector(
        new T.Vector3().fromBufferAttribute(normal, i),
        radius(s) - 1,
      )
      .toArray()
  })
  const indices = tube.index.array
  for (let i = 0; i < indices.length; i += 3)
    batch.tri(
      points[indices[i]],
      points[indices[i + 1]],
      points[indices[i + 2]],
      white,
    )
  tube.dispose()
}

function build() {
  const group = new T.Group(),
    frame = new Batch()
  // Tapered mast with flanged base, anchor nuts, collar and bent spine.
  const collar = (base, top, r, s, color) =>
    frame.pole([0, base, 0], [0, top, 0], r, s, color, 18)
  collar(0, 0.04, 0.22, 0.22, steel)
  collar(0.04, 0.06, 0.22, 0.12, nickel)
  collar(0.06, 0.19, 0.128, 0.115, white)
  collar(0.19, 0.215, 0.122, 0.122, nickel)
  collar(0.215, 1.97, 0.115, 0.096, white)
  for (let i = 0; i < 8; i++) {
    const angle = (tau * i) / 8
    frame.box(
      0.178 * Math.cos(angle),
      0.061,
      0.178 * Math.sin(angle),
      0.031,
      0.023,
      0.031,
      nickel,
      angle,
    )
  }
  const bend = new T.CatmullRomCurve3([
    new T.Vector3(0, 1.93, 0),
    new T.Vector3(0, 2.64, 0.122),
    new T.Vector3(...spar(0, 0)),
    new T.Vector3(0, 3.73, 1.04),
    new T.Vector3(...spar(0, 1)),
  ])
  bow(frame, bend, 16, (s) => 0.1 - 0.02 * s)
  for (const t of [0, 1]) {
    const points = Array.from(
      { length: 13 },
      (_, i) => new T.Vector3(...spar(i / 6 - 1, t)),
    )
    bow(
      frame,
      new T.CatmullRomCurve3(points),
      24,
      (s) => 0.081 - 0.034 * Math.abs(2 * s - 1),
    )
    for (const u of [-1, 1]) {
      const pin = spar(u, t),
        corner = tip(u, t)
      frame.pole(pin, corner, 0.019, 0.019, steel)
      frame.pole(
        pin,
        pin.map((v, k) => (v + corner[k]) / 2),
        0.032,
        0.032,
        nickel,
      )
      frame.box(...pin, 0.076, 0.093, 0.088, white)
      frame.box(...corner, 0.065, 0.055, 0.078, nickel)
    }
  }
  // Inverted tension sail. The low edge drains to the stem. Welded hems
  // follow the same smooth pattern as the broad fabric panels.
  const edge = (a, b) => frame.pole(a, b, 0.013, 0.013, 0xd1d0c7, 5)
  const cloth = new T.PlaneGeometry(2, 1, 32, 12)
  const { position } = cloth.attributes
  const colors = []
  for (let i = 0; i < position.count; i++) {
    const u = position.getX(i),
      t = 0.5 + position.getY(i)
    const p = tip(u, t)
    position.setXYZ(i, ...p)
    const seam = (i % 33) % 4 === 0
    const ao = T.MathUtils.smoothstep(p[1], 2.15, 4.51)
    colors.push(
      ...new T.Color(seam ? 0xf4f3ec : 0xf9f8ef)
        .multiplyScalar(0.77 + 0.23 * ao)
        .toArray(),
    )
  }
  cloth.computeVertexNormals()
  cloth.setAttribute('color', new T.Float32BufferAttribute(colors, 3))
  for (const t of [0, 1])
    for (let i = -16; i < 16; i++) edge(tip(i / 16, t), tip((i + 1) / 16, t))
  for (const u of [-1, 1])
    for (let j = 0; j < 12; j++) edge(tip(u, j / 12), tip(u, (j + 1) / 12))
  const enamel = new T.MeshStandardMaterial({
    vertexColors: true,
    roughness: 0.42,
    metalness: 0.19,
    side: T.DoubleSide,
  })
  const canvas = new T.MeshStandardMaterial({
    vertexColors: true,
    roughness: 0.86,
    emissive: 0x18191c,
    side: T.DoubleSide,
  })
  frame.mesh(group, enamel).name = 'Canopy · mast and bows'
  const sail = new T.Mesh(cloth, canvas)
  sail.name = 'Canopy · sail'
  sail.castShadow = sail.receiveShadow = true
  group.add(sail)
  return group
}

let shared
export function plazaShade(group) {
  shared ??= build()
  const copy = shared.clone()
  group.add(copy)
  return copy
}
