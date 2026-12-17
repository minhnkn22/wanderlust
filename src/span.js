import * as T from 'three'
import { Batch, rand } from './geometry'
import { nighttime } from './environment'

// Suspension bridges use a local axis along the deck, in metres from the
// southern anchorage. Dimensions and orientation come from the region.
export function suspension(group, spec) {
  if (!spec) return
  const {
    start: [x, z],
    end: [X, Z],
    width: w,
    tower: h,
    clearance: height,
    span,
    color,
  } = spec
  const length = Math.hypot(X - x, Z - z),
    a = (length - span) * 0.5,
    b = length - a,
    sideSpan = spec.sideSpan ?? a,
    anchor = a - sideSpan,
    radius = (spec.cableDiameter ?? 1.58) / 2
  const g = new T.Group(),
    steel = new Batch(),
    beacons = new Batch()
  g.position.set(x, 0, z)
  g.rotation.y = Math.atan2(X - x, Z - z)
  group.add(g)
  const red = new T.Color(color).getHex(),
    dark = 0x892b1a,
    light = 0xe56232
  const y = (t) => height + 8 - 7 * ((t - length * 0.5) / (length * 0.5)) ** 2
  const cable = (t) =>
    t < a
      ? height + 12 + (h - height - 12) * ((t - anchor) / sideSpan) ** 1.55
      : t > b
        ? height +
          12 +
          (h - height - 12) * ((length - anchor - t) / sideSpan) ** 1.55
        : height + 12 + (h - height - 12) * ((2 * (t - a)) / span - 1) ** 2
  const lamps = []
  if (anchor > 0)
    for (const t of [anchor, length - anchor]) {
      const deck = y(t)
      steel.box(0, (deck - 8) / 2, t, w + 9, deck - 8, 41, 0x918681)
      steel.box(0, deck - 6, t, w + 11, 4, 43, 0xb1a292)
      for (const side of [-1, 1]) {
        steel.box(side * (w / 2 - 0.75), deck + 1, t, 6, 14, 26, 0xa89585)
        steel.box(side * (w / 2 - 0.75), deck + 8, t, 6.5, 0.9, 27, 0xcbb398)
      }
    }
  // Split at the anchor saddles and tower heads to preserve the cable peaks.
  const cuts = [anchor, a, b, length - anchor]
  for (let j = 0; j < cuts.length - 1; j++) {
    const lo = cuts[j],
      distance = cuts[j + 1] - lo,
      count = Math.round(distance / 15)
    for (let i = 0; i < count; i++) {
      const t = lo + (distance * i) / count,
        u = lo + (distance * (i + 1)) / count
      for (const side of [-1, 1]) {
        const v = side * (w / 2 - 0.75)
        if (i) steel.pole([v, y(t), t], [v, cable(t), t], 0.09, 0.09, red, 4)
        steel.pole([v, cable(t), t], [v, cable(u), u], radius, radius, red, 8)
        if (i % 8 === 0) lamps.push(v, cable(t) + radius, t)
      }
    }
  }
  for (const t of [a, b]) {
    for (const [Y, H, W, D, col] of [
      [1, 12, 66, 39, 0x817768],
      [10, 11, 52, 31, 0x918f83],
      [17, 4, 46, 26, 0xb0a38a],
    ])
      steel.box(0, Y, t, W, H, D, col)
    for (const side of [-1, 1]) {
      for (let k = 0; k < 7; k++) {
        const level = 19 + ((h - 19) * k) / 7,
          size = 10 - 0.71 * k
        const offset = side * (18 - k * 0.58)
        steel.box(
          offset,
          level + (h - 19) / 14,
          t,
          size,
          (h - 19) / 7 + 0.27,
          size * 1.3,
          red,
        )
        for (let j = -2; j <= 2; j++)
          steel.box(
            offset + j * size * 0.18,
            level + (h - 19) / 14,
            t,
            size * 0.095,
            (h - 19) / 7 + 0.1,
            size * 1.39,
            j === 0 ? light : red,
          )
        steel.box(offset, level, t, size + 0.48, 0.68, size * 1.46, dark)
      }
      beacons.box(side * 14, h + 1, t, 1.7, 2, 1.7, 0xff1909)
    }
    for (const [i, H] of [32, 60, 99, 136, 171, 200, 222].entries()) {
      steel.box(0, H, t, 36 - i, 8 - i * 0.43, 6, red)
      steel.box(0, H + 4 - i * 0.21, t, 37 - i, 0.76, 7, light)
      steel.box(0, H - 4 + i * 0.21, t, 36 - i, 0.7, 7, dark)
    }
  }
  for (let i = 0, n = Math.ceil(length / 15); i < n; i++) {
    const t = (length * i) / n,
      u = (length * (i + 1)) / n,
      m = (t + u) / 2
    steel.box(0, y(m), m, w, 1.32, u - t + 0.2, 0x484649)
    for (const side of [-1, 1]) {
      const v = side * (w * 0.5 - 0.75)
      for (const off of [0, -7])
        steel.box(v, y(m) + off, m, 1.21, 1.32, u - t + 0.28, red)
      const rod = (y1, y2) =>
        steel.pole([v, y1, t], [v, y2, u], 0.43, 0.43, dark, 4)
      rod(y(t) - 7, y(u))
      rod(y(t), y(u) - 7)
      if (spec.roadway) {
        const edge = (side * spec.roadway) / 2
        steel.box(edge, y(m) + 0.9, m, 0.42, 0.53, u - t + 0.02, 0xb0a499)
        steel.box(v, y(m) + 1.29, m, 0.12, 1.31, 0.12, dark)
        steel.pole(
          [v, y(t) + 1.95, t],
          [v, y(u) + 1.95, u],
          0.094,
          0.094,
          red,
          5,
        )
      }
      if (i % 4 === 0) {
        steel.box(v, y(m) + 3, m, 0.21, 6, 0.21, dark)
        beacons.box(v, y(m) + 6, m, 1.45, 1.1, 1.65, 0xffc480)
        lamps.push(v, y(m) + 6, m)
      }
    }
    if ((m < 210 || m > length - 260) && i % 6 === 1)
      steel.box(0, (y(m) - 10) / 2, m, w - 5, y(m) - 4, 7, 0x908379)
  }
  // The approach truss clears the older brick headland building.
  if (spec.arch) {
    const [center, distance, rise] = spec.arch
    for (const f of [-1, 1]) {
      const point = (i, off = 0) => [
        f * (w * 0.5 - 1.66),
        rise * (1 - ((i - 12) / 12) ** 2) + off,
        center + (i / 24 - 0.5) * distance,
      ]
      for (let i = 0; i < 24; i++) {
        for (const h of [0, 4.2])
          steel.pole(point(i, h), point(i + 1, h), 0.81, 0.81, red, 5)
        steel.pole(point(i), point(i + 1, 4.2), 0.48, 0.48, dark, 4)
        steel.pole(point(i, 4.2), point(i + 1), 0.48, 0.48, dark, 4)
        if (i % 2 === 0) {
          const [u, v, t] = point(i, 4.2)
          steel.box(u, (y(t) - 7 + v) / 2, t, 1.32, y(t) - 7 - v, 1.58, red)
          steel.pole(point(i), [-u, v - 4.2, t], 0.49, 0.49, dark, 5)
        }
      }
    }
    for (const f of [-1, 1]) {
      const t = center + (f * distance) / 2
      steel.box(0, 3, t, w + 3, 6, 10, 0x987968)
      steel.box(0, (y(t) - 7) / 2, t, w - 5, y(t) - 7, 4, 0x8d7264)
    }
  }
  const mat = new T.MeshStandardMaterial({
    vertexColors: true,
    side: T.DoubleSide,
    fog: false,
    roughness: 0.77,
  })
  steel.mesh(g, mat, false)
  const lit = new T.MeshBasicMaterial({ vertexColors: true, fog: false })
  beacons.mesh(g, lit, false)
  // Retain sub-pixel lamps at long range in a single additive pass.
  const dots = new T.BufferGeometry()
  dots.setAttribute('position', new T.Float32BufferAttribute(lamps, 3))
  const glow = new T.ShaderMaterial({
    uniforms: { intensity: nighttime },
    depthWrite: false,
    transparent: true,
    blending: T.AdditiveBlending,
    vertexShader: `void main(){
      vec4 eye=modelViewMatrix*vec4(position,1.);
      gl_Position=projectionMatrix*eye;
      gl_PointSize=clamp(6900./max(1.,-eye.z),4.,11.);
    }`,
    fragmentShader: `uniform float intensity;
      void main(){
        float r=length(gl_PointCoord-.5);
        gl_FragColor=vec4(1.,.8,.53,intensity*(.44*exp(-22.*r*r)+exp(-220.*r*r)));
      }`,
  })
  g.add(new T.Points(dots, glow))
  if (spec.headlands) terrainShore(g, spec.headlands)
  else {
    const r = rand(381)
    // Distant shore beyond the bridge.
    const shore = new Batch()
    for (let i = 0; i < 3; i++) {
      let last
      for (let j = -30; j <= 30; j++) {
        const u = j * 102,
          v = length + 210 + i * 270
        const top = [
          u,
          60 +
            i * 57 +
            Math.sin(j * 0.33 + i) * 44 +
            Math.cos(j * 0.61) * 31 +
            r() * 29,
          v + r() * 52,
        ]
        if (last)
          shore.quad(
            last,
            top,
            [u, -32, top[2]],
            [last[0], -32, last[2]],
            [0x364f4d, 0x516673, 0x71808e][i],
          )
        last = top
      }
    }
    shore.mesh(
      g,
      new T.MeshLambertMaterial({
        vertexColors: true,
        side: T.DoubleSide,
        fog: false,
      }),
      false,
    )
  }
  return (p) => {
    const d = Math.hypot(x - p.x, z - p.z)
    g.visible = d < 2000
    mat.emissive.setHex(0x82210f).multiplyScalar(0.24 * nighttime.value)
    lit.visible = nighttime.value > 0.1
  }
}

// A low sea wall follows the mapped shore, leaving the driving lane free.
export function embankment(m, polys, plan, solids) {
  const bank = plan.suspension?.embankment
  if (!bank) return
  const r = rand(plan.seed)
  for (const edge of polys) {
    for (let i = 2; i < edge.length; i += 2) {
      const x = edge[i - 2],
        z = edge[i - 1],
        dx = edge[i] - x,
        dz = edge[i + 1] - z
      if (z < bank[0] || z > bank[1] || x > bank[2]) continue
      const d = Math.hypot(dx, dz),
        a = Math.atan2(-dz, dx)
      if (d < 0.2 || d > 130) continue
      const center = (t, l) => [
        x + t * dx + (l * dz) / d,
        z + t * dz - (l * dx) / d,
      ]
      const [u, v] = center(0.5, 0.27)
      m.box(u, 0.14, v, d + 0.03, 0.39, 0.67, 0x937e6b, a)
      m.box(u, 0.34, v, d + 0.03, 0.07, 0.73, 0xd7c4b2, a)
      const n = Math.ceil(d / 3.6)
      for (let j = 0; j < n; j++) {
        const [p, q] = center(j / n, 0.27),
          [b, c] = center((j + 1) / n, 0.27)
        m.box(p, 0.61, q, 0.14, 1.02, 0.14, 0x644332, a)
        m.box(p, 1.14, q, 0.17, 0.074, 0.17, 0xb09271, a)
        for (const h of [0.71, 1.03])
          m.pole([p, h, q], [b, h, c], 0.031, 0.031, 0x615d55, 5)
        solids.push(
          [p, q, 0.1, 0.1],
          [
            (p + b) / 2,
            (q + c) / 2,
            Math.abs(p - b) / 2 + 0.23,
            Math.abs(q - c) / 2 + 0.23,
          ],
        )
        for (let k = 0; k < 8; k++) {
          const [cx, cz] = center((j + r()) / n, -0.35 - r() * 1.9)
          const s = 0.25 + r() * 0.76
          m.box(
            cx,
            -0.19,
            cz,
            s,
            s * 0.96,
            s * 0.91,
            [0x5f524f, 0x75675e, 0x79777a, 0x988978][k % 4],
            a + r(),
          )
        }
      }
    }
  }
  for (const [x, z, h] of bank[3]) {
    m.box(x, 0.31, z, h * 0.19, 0.75, h * 0.57, 0xeee9df)
    m.box(x, 0.09, z, h * 0.2, 0.22, h * 0.58, 0x993725)
    m.box(x, h * 0.5, z, 0.11, h, 0.11, 0xc8c6be)
    m.tri([x, 1.3, z], [x, h, z], [x, 1.48, z + h * 0.26], 0xf6f5ef)
    m.tri(
      [x, 1.35, z - 0.2],
      [x, h * 0.83, z - 0.24],
      [x, 1.52, z - h * 0.23],
      0xe5dbbc,
    )
  }
}

// Indexed DEM in the bridge frame. Submerge sea samples, preserving inlets.
function terrainShore(group, { grid: [x, z, w, h, step], samples }) {
  const vertices = [],
    colors = [],
    faces = []
  const shade = new T.Color(),
    dark = new T.Color(0x415560),
    light = new T.Color(0x9e9878)
  for (let j = 0; j < h; j++)
    for (let i = 0; i < w; i++) {
      // Ease the cut edges into the water so the finite survey cannot
      // expose an open underside from an oblique view along the bay.
      const edge = Math.min(i,j,w-1-i,h-1-j)
      const y = samples[j][i] * T.MathUtils.smoothstep(edge,0,4),
        k = j * w + i
      vertices.push(x + step * i, y || -8, z + step * j)
      shade.copy(dark).lerp(light, Math.min(1, y / 310))
      shade.multiplyScalar(0.96 + 0.04 * Math.sin(i * 7 + j * 5))
      colors.push(shade.r, shade.g, shade.b)
      if (
        i &&
        j &&
        (y || samples[j - 1][i] || samples[j][i - 1] || samples[j - 1][i - 1])
      )
        faces.push(k - w - 1, k - 1, k, k, k - w, k - w - 1)
    }
  const geometry = new T.BufferGeometry()
  geometry.setAttribute('position', new T.Float32BufferAttribute(vertices, 3))
  geometry.setAttribute('color', new T.Float32BufferAttribute(colors, 3))
  geometry.setIndex(faces)
  geometry.computeVertexNormals()
  group.add(
    new T.Mesh(
      geometry,
      new T.MeshLambertMaterial({
        vertexColors: true,
        fog: false,
        emissive: 0x101825,
      }),
    ),
  )
}
