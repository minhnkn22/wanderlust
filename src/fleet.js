import * as T from 'three'
import { roofProfile } from './roofProfile.js'
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js'
import { plane, paint } from './geometry'
import { nighttime } from './environment'
import { wet } from './weather'

// The fleet uses three shared chassis. A per-vertex surface ID keeps each
// body to one draw, including the glass, DRLs, brakes and turn signals.
const PAINT = 1,
  GLASS = 2,
  METAL = 3,
  HEAD = 4,
  STOP = 5,
  SIGNAL = 6
const cache = []
const black = 0x17181b,
  alloy = 0x9da2a9
function chassis(type) {
  const suv = type === 1,
    compact = type === 2
  const parts = []
  function add(g, color, id = 0) {
    const n = g.attributes.position.count
    const c = new T.Color(color),
      tints = new Float32Array(n * 3)
    for (let i = 0; i < n; i++) c.toArray(tints, i * 3)
    g.setAttribute('color', new T.BufferAttribute(tints, 3))
    g.setAttribute(
      'part',
      new T.BufferAttribute(new Float32Array(n).fill(id), 1),
    )
    g.deleteAttribute('uv')
    parts.push(g)
  }
  function box(x, y, z, w, h, d, c, id = 0, angle = 0) {
    add(new T.BoxGeometry(w, h, d).rotateY(angle).translate(x, y, z), c, id)
  }
  function panel(u, v, fn, color, id) {
    const g = new T.PlaneGeometry(1, 1, u, v)
    for (let j = 0; j <= v; j++)
      for (let i = 0; i <= u; i++)
        g.attributes.position.setXYZ(j * (u + 1) + i, ...fn(i / u, j / v))
    g.computeVertexNormals()
    add(g, color, id)
  }
  function bead(fn, r, c, id = 0, n = 16) {
    const path = new T.CatmullRomCurve3(
      Array.from({ length: 10 }, (_, i) => new T.Vector3(...fn(i / 9))),
    )
    add(new T.TubeGeometry(path, n, r, 5), c, id)
  }
  const bodyWidth = suv ? 0.965 : compact ? 0.875 : 0.932
  const top = suv ? 1.023 : compact ? 0.895 : 0.925
  const L = suv ? 2.353 : compact ? 2.048 : 2.321
  const a = suv ? 1.431 : compact ? 1.257 : 1.378
  const R = suv ? 0.373 : compact ? 0.323 : 0.347
  const belt = (z) => top + 0.031 * z - 0.041 * Math.max(0, -z - 1.28)
  const side = (z) => bodyWidth - 0.032 * Math.cos(2.04 * z)
  const edge = (z, t) => {
    const h = belt(z),
      y = 0.18 + (h - 0.18) * t
    const arch = Math.hypot(y - R, Math.abs(z) - a)
    const x =
      side(z) -
      0.072 * (1 - t) ** 4 -
      0.056 * t ** 12 -
      0.105 * (1 - T.MathUtils.smoothstep(arch, R - 0.05, R + 0.03))
    return [x, y, z]
  }
  const end = L - 0.347
  const bumper = (s, u, t, offset = 0) => {
    const [w, y] = edge(s * end, t)
    const x = u * w
    return [
      x,
      y,
      s *
        (end +
          Math.sqrt(1 - u ** 4) * (0.347 + offset - 0.023 * (2 * t - 1) ** 6)),
    ]
  }
  for (const s of [-1, 1]) {
    panel(
      54,
      13,
      (u, v) => {
        const [x, y, z] = edge((u * 2 - 1) * end, v)
        return [s * x, y, z]
      },
      0xffffff,
      PAINT,
    )
    panel(
      28,
      12,
      (u, v) => bumper(s, Math.sin((u - 0.5) * Math.PI), v),
      0xffffff,
      PAINT,
    )
    panel(
      20,
      4,
      (u, v) => {
        const [x, y, z] = bumper(s, u * 2 - 1, 1)
        return [
          x,
          y + 0.05 * Math.sin(u * Math.PI) * (1 - v),
          T.MathUtils.lerp(s * end, z, v),
        ]
      },
      0xffffff,
      PAINT,
    )
    for (const z of [-a, a]) {
      bead(
        (t) => {
          const ang = 3.47 * t - 0.16
          return [
            s * side(z),
            R + (R + 0.041) * Math.sin(ang),
            z + (R + 0.041) * Math.cos(ang),
          ]
        },
        0.018,
        suv ? black : 0xffffff,
        suv ? 0 : PAINT,
      )
      const disc = (r, h, dx, col, id) =>
        add(
          new T.CylinderGeometry(r, r, h, 28)
            .rotateZ(1.5708)
            .translate((bodyWidth + dx) * s, R, z),
          col,
          id,
        )
      disc(R, 0.213, -0.074, 0x121214, 0)
      disc(R * 0.723, 0.018, 0.039, 0x38393b, 3)
      disc(R * 0.54, 0.021, 0.043, 0x242326, 3)
      disc(R * 0.16, 0.021, 0.063, alloy, 3)
      const rim = new T.TorusGeometry(0.689 * R, 0.012, 5, 28)
      add(
        rim.rotateY(Math.PI / 2).translate(s * (bodyWidth + 0.055), R, z),
        alloy,
        3,
      )
    }
    box(s * bodyWidth, 0.234, 0, 0.048, 0.117, 2 * a - 0.7, black)
    box(
      s * (bodyWidth + 0.036),
      belt(-0.68) + 0.071,
      -0.68,
      0.198,
      0.102,
      0.156,
      black,
    )
    box(
      s * (bodyWidth + 0.042),
      belt(-0.68) + 0.108,
      -0.684,
      0.193,
      0.059,
      0.163,
      0xffffff,
      PAINT,
    )
    box(
      s * (bodyWidth + 0.045),
      belt(-0.68) + 0.072,
      -0.601,
      0.173,
      0.064,
      0.015,
      alloy,
      METAL,
    )
    for (const z of compact ? [0.352] : [0.076, 1.004]) {
      const h = belt(z)
      box(
        s * (side(z) - 0.005),
        h - 0.112,
        z,
        0.038,
        0.029,
        0.163,
        alloy,
        METAL,
      )
      bead(
        (t) => {
          const [x, y, at] = edge(
            z + 0.152 - 0.075 * Math.sin(t * 3.1),
            0.17 + 0.82 * t,
          )
          return [s * (x + 0.002), y, at]
        },
        0.004,
        black,
      )
    }
  }
  panel(
    32,
    16,
    (u, v) => {
      const z = (2 * u - 1) * end
      return [
        (2 * v - 1) * edge(z, 1)[0],
        belt(z) + 0.05 * Math.sin(v * Math.PI),
        z,
      ]
    },
    0xffffff,
    PAINT,
  )
  // Windshield, curved side daylight openings, pillars and backlight.
  const profile = new T.CatmullRomCurve3(
    (suv
      ? [
          [-1.18, 0.813, 1.02],
          [-0.56, 0.773, 1.569],
          [-0.35, 0.736, 1.68],
          [0.74, 0.737, 1.709],
          [1.59, 0.744, 1.667],
          [1.845, 0.752, 1.614],
          [2.052, 0.81, 1.088],
        ]
      : compact
        ? [
            [-1.15, 0.782, 0.872],
            [-0.52, 0.661, 1.292],
            [-0.1, 0.641, 1.377],
            [0.461, 0.655, 1.371],
            [1.008, 0.68, 1.286],
            [1.518, 0.739, 1.082],
            [1.77, 0.788, 0.943],
          ]
        : [
            [-1.231, 0.803, 0.913],
            [-0.54, 0.693, 1.307],
            [-0.22, 0.682, 1.407],
            [0.456, 0.667, 1.439],
            [0.92, 0.683, 1.374],
            [1.323, 0.738, 1.168],
            [1.685, 0.808, 0.992],
          ]
    ).map((v) => new T.Vector3(...v)),
  )
  function at(t, k) {
    const p = profile.getPoint(t)
    return [p.y * k, p.z + 0.044 * (1 - k * k), p.x]
  }
  panel(28, 10, (t, k) => at(t, 2 * k - 1), 0x192532, GLASS)
  panel(
    16,
    10,
    (t, k) => {
      const p = at(0.276 + t * (suv ? 0.564 : 0.365), 2 * k - 1)
      p[1] += 0.012
      return p
    },
    0xffffff,
    PAINT,
  )
  for (const s of [-1, 1]) {
    const window = (t, v) => {
      const [x, y, z] = at(t, s)
      return [
        T.MathUtils.lerp(x, s * (side(z) - 0.046), v),
        T.MathUtils.lerp(y, belt(z), v),
        z,
      ]
    }
    panel(28, 3, window, 0x1d2733, GLASS)
    bead((t) => at(t, s), 0.034, 0xffffff, PAINT, 28)
    bead((t) => window(t, 1), 0.014, alloy, METAL)
    bead((t) => window((compact ? 0.574 : 0.454) + t * 0.024, t), 0.038, black)
    panel(
      8,
      6,
      (a, v) => {
        const p = window(1 - (1 - a) * (suv ? 0.164 : 0.216 + 0.066 * v), v)
        p[0] += s * 0.009
        return p
      },
      0xffffff,
      PAINT,
    )
    if (suv)
      bead(
        (t) => {
          const [x, y, z] = at(0.324 + t * 0.466, s * 0.91)
          return [x, y + 0.078, z]
        },
        0.026,
        alloy,
        METAL,
      )
    function lamp(end, a, b, y, h, c, id, offset = 0.035) {
      panel(
        12,
        3,
        (u, v) =>
          bumper(end, s * (a + u * (b - a)), y + h * v + 0.025 * u, offset),
        c,
        id,
      )
    }
    for (const i of [-1, 1]) lamp(i, 0.5, 0.975, 0.573, 0.23, black, 0, 0.017)
    lamp(-1, 0.54, 0.908, 0.638, 0.085, 0xfff5eb, HEAD)
    lamp(-1, 0.512, 0.964, 0.782, 0.02, 0xeeecff, HEAD)
    lamp(1, suv ? 0.415 : 0.525, 0.936, 0.66, 0.084, 0xf21814, STOP)
    lamp(1, 0.54, 0.884, 0.762, 0.032, 0xff1d16, STOP)
    for (const i of [-1, 1])
      lamp(i, 0.691, 0.95, 0.59, 0.043, 0xff8708, SIGNAL, 0.041)
    box(s * 0.706, 0.291, L - 0.072, 0.197, 0.034, 0.034, 0x801310)
  }
  panel(
    20,
    3,
    (u, v) => bumper(-1, (u - 0.5) * (1.5 + 0.1 * v), 0.104 + 0.216 * v, 0.022),
    black,
  )
  for (let i = 0; i < 3; i++)
    bead(
      (u) => bumper(-1, (u - 0.5) * 1.43, 0.126 + i * 0.074, 0.031),
      0.006,
      0x686868,
      METAL,
    )
  if (!compact)
    panel(16, 3, (u, v) => bumper(-1, u - 0.5, 0.51 + v * 0.335, 0.016), black)
  box(0, 0.523, L + 0.01, 0.406, 0.167, 0.033, black)
  box(0, 0.523, L + 0.032, 0.372, 0.135, 0.015, 0xf2ede4)
  for (let i = 0; i < 7; i++)
    box((i - 3) * 0.043, 0.514, L + 0.042, 0.024, 0.068, 0.005, 0x304362)
  box(0, 0.279, L - 0.018, 1.19, 0.133, 0.069, black)
  const g = mergeGeometries(parts)
  for (const part of parts) part.dispose()
  return { g, R, a, bodyWidth }
}

const spokes = paint(128, 128, (c) => {
  c.translate(64, 64)
  for (let j = 0; j < 10; j++) {
    c.rotate(Math.PI / 5)
    c.fillStyle = '#636768'
    c.fillRect(-5, 4, 11, 56)
    c.fillStyle = '#c1c7cb'
    c.fillRect(-4, 5, 4, 54)
  }
})
export function vehicle(type, color, shadow) {
  const { g, R, a, bodyWidth } = (cache[type] ??= chassis(type))
  const controls = { value: new T.Vector2() }
  const active = { value: 1 }
  const mat = new T.MeshStandardMaterial({
    vertexColors: true,
    side: T.DoubleSide,
  })
  mat.onBeforeCompile = (s) => {
    Object.assign(s.uniforms, {
      coat: { value: new T.Color(color) },
      trafficLights: controls,
      movingLight: active,
      ambientNight: nighttime,
      damp: wet,
    })
    s.vertexShader =
      'attribute float part; varying vec2 detail;\n' +
      s.vertexShader.replace(
        '#include <begin_vertex>',
        '#include <begin_vertex>\n detail=vec2(part,position.x);',
      )
    s.fragmentShader =
      'varying vec2 detail; uniform vec3 coat;uniform vec2 trafficLights;uniform float ambientNight,damp,movingLight;\n' +
      s.fragmentShader
        .replace(
          '#include <color_fragment>',
          `
     #include <color_fragment>
     int kind=int(detail.x+.5);
     if(kind==1)diffuseColor.rgb*=coat;
     if(kind==6)diffuseColor.rgb*=.08;
   `,
        )
        .replace(
          '#include <roughnessmap_fragment>',
          `
     #include <roughnessmap_fragment>
     roughnessFactor=kind==2?.086:kind==1?.216:kind==3?.32:.68;
   `,
        )
        .replace(
          '#include <metalnessmap_fragment>',
          `
     #include <metalnessmap_fragment>
     metalnessFactor=kind==2?.69:kind==1?.29:kind==3?.63:.04;
   `,
        )
        .replace(
          '#include <opaque_fragment>',
          `
     if(kind==2)outgoingLight*=1.51;
     if(kind==4)outgoingLight+=movingLight*vec3(1.,.96,.91)*(.57+5.3*max(ambientNight,damp*.57));
     if(kind==5)outgoingLight+=movingLight*vec3(1.,.009,.004)*(.29+.68*ambientNight+3.4*trafficLights.x);
     if(kind==6&&trafficLights.y*detail.y>.01)outgoingLight=vec3(5.8,1.63,.01);
     #include <opaque_fragment>
   `,
        )
  }
  const root = new T.Mesh(g, mat)
  root.castShadow = root.receiveShadow = true
  plane(root, shadow, 0, 0.042, 0, 3.7, 6.23).rotation.x = -Math.PI / 2
  const wheels = []
  const alloy = new T.MeshStandardMaterial({
    map: spokes,
    metalness: 0.42,
    roughness: 0.32,
    alphaTest: 0.55,
    side: T.DoubleSide,
  })
  for (const side of [-1, 1])
    for (const z of [-a, a])
      wheels.push(
        plane(
          root,
          alloy,
          side * (bodyWidth + 0.062),
          R,
          z,
          R * 1.386,
          R * 1.386,
          (side * Math.PI) / 2,
        ),
      )
  let previous = 0,
    braking = 0,
    roll = 0
  return {
    root,
    roof: (cache[type].roof ??= roofProfile(root)),
    animate(car, dt, t, distance) {
      active.value = car.parked ? 0 : 1
      const deceleration = (previous - car.speed) / Math.max(0.001, dt)
      previous = car.speed
      braking = deceleration > 1.12 ? 0.29 : Math.max(0, braking - dt)
      root.userData.braking = braking > 0
      controls.value.set(
        braking > 0 ? 1 : 0,
        t % 0.78 < 0.425 ? car.signal || 0 : 0,
      )
      roll -= (car.speed * dt) / R
      for (const w of wheels) {
        w.visible = distance < 58
        if (w.visible) w.rotation.z = roll * Math.sign(w.position.x)
      }
    },
  }
}
