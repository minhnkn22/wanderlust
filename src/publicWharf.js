import * as T from 'three'
import { Batch, rand } from './geometry.js'
import { railCap, crank, wharfWidth, wharfSections, wharfOffset } from './builder/wharf.js'
import { surface } from './coastProps.js'
import { buildBents, pierPaint } from './pierKit.js'
import { pennant } from './plazaLamps.js'
import { nighttime, buildings } from './environment.js'
import { WallBatch } from './wallBatch.js'

const iron = 0x354049,
  cedar = 0x98765a,
  salt = 0xb59c83,
  tar = 0x48382f
const sides = [-1, 1]

// A weathered deck using the same five-strip scan as Malibu. Local shading
// follows this pier's edges and actual lights, independent of world rotation.
let timber
function boardFinish(scan) {
  if (timber) return timber
  timber = scan.clone()
  timber.onBeforeCompile = (shader) => {
    shader.uniforms.tideNight = nighttime
    shader.vertexShader =
      'attribute vec4 wharfInfo; varying vec3 deckInfo; varying vec2 planks;\n' +
      shader.vertexShader.replace(
        '#include <begin_vertex>',
        `
    #include <begin_vertex>
    deckInfo = wharfInfo.xyz;
    planks = position.xz;
    planks.x -= wharfInfo.w;
   `,
      )
    shader.fragmentShader =
      'varying vec2 planks; varying vec3 deckInfo; uniform float tideNight;\n' +
      shader.fragmentShader.replace(
        '#include <opaque_fragment>',
        `
    float edgeDist = deckInfo.x - abs(planks.x);
    float edgeShade = .64 + .36*smoothstep(.02,.62,edgeDist);
    float boltX=abs(mod(planks.x+.465,.93)-.465);
    float boltY=abs(fract(vMapUv.x*5.)-.5)*.244;
    float aa=max(fwidth(planks.x),fwidth(planks.y));
    float pin=length(vec2(boltX,boltY-.064));
    float detail=1.-smoothstep(.01,.047,aa);
    float head=(1.-smoothstep(.009,.015+aa*.47,pin))*detail;
    float stagger = floor(vMapUv.x*5.)*.93;
    float joint = abs(mod(planks.x+stagger+2.325,4.65)-2.325);
    float split = (1.-smoothstep(.002,.01+aa*.3,joint))*detail;
    float lamp=length(planks-deckInfo.yz);
    outgoingLight+=tideNight*diffuseColor.rgb*vec3(1.75,1.16,.62)*exp(-.137*lamp*lamp);
    outgoingLight*=edgeShade*(1.-.7*head)*(1.-.58*split)*vec3(1.13,1.07,.98);
    #include <opaque_fragment>
   `,
      )
  }
  return timber
}
const glow = new T.MeshBasicMaterial({ color: 0xffedd5 })
glow.onBeforeCompile = (shader) => {
  shader.uniforms.tideNight = nighttime
  shader.fragmentShader =
    'uniform float tideNight;\n' +
    shader.fragmentShader.replace(
      '#include <opaque_fragment>',
      `
   outgoingLight*=mix(vec3(.54),vec3(3.,2.15,1.3),tideNight);
   #include <opaque_fragment>
 `,
    )
}

function planks(group, spec, sections, lamps, random) {
  const m = new Batch(),
    uv = [],
    info = []
  for (let i = 1; i < sections.length; i++) {
    const a = sections[i - 1],
      b = sections[i],
      n = Math.ceil((b.z - a.z) / 0.244)
    const pitch = (b.z - a.z) / n
    for (let k = 0; k < n; k++) {
      const lo = a.z + k * pitch,
        hi = lo + pitch - Math.min(0.005, pitch * 0.03)
      const l = wharfWidth(spec, lo) * 0.5,
        r = wharfWidth(spec, hi) * 0.5
      const lamp =
        lamps[
          Math.min(
            lamps.length - 1,
            Math.floor((lo * lamps.length) / spec.length),
          )
        ]
      const strip = Math.floor(random() * 5),
        phase = random()
      const color = [0xeee8d9, 0xe9dfd0, 0xf6eddc, 0xe0d6ca][
        Math.floor(random() * 4)
      ]
      m.quad([-l, 0, lo], [-r, 0, hi], [r, 0, hi], [l, 0, lo], color)
      for (const [x, t] of [
        [-l, 0],
        [-r, 1],
        [r, 1],
        [-l, 0],
        [r, 1],
        [l, 0],
      ]) {
        uv.push((strip + 0.012 + t * 0.976) / 5, phase + x / 1.82)
        info.push(
          Math.abs(x),
          lamp.x - lamp.side * 1.08,
          lamp.z,
          wharfOffset(spec, t ? hi : lo),
        )
      }
    }
  }
  const deck = m.mesh(group, boardFinish(surface('pier-deck')), false)
  deck.geometry.setAttribute('uv', new T.Float32BufferAttribute(uv, 2))
  deck.geometry.setAttribute('wharfInfo', new T.Float32BufferAttribute(info, 4))
  deck.name = 'Wharf boards'
}

function structure(m, spec, sections, low) {
  const half = spec.width / 2
  if (!low) buildBents(m, 0, spec.length, half)
  for (let i = 1; i < sections.length; i++) {
    const a = sections[i - 1],
      b = sections[i],
      l = a.width * 0.5,
      r = b.width * 0.5
    // A continuous dark backing keeps slivers of sky out of deck joints.
    for (const y of [-0.034, -0.39]) {
      m.quad([-l, y, a.z], [-r, y, b.z], [r, y, b.z], [l, y, a.z], tar)
    }
    for (const side of sides) {
      m.quad(
        [l * side, 0, a.z],
        [r * side, 0, b.z],
        [r * side, -0.39, b.z],
        [l * side, -0.39, a.z],
        0x6b5141,
      )
    }
  }
  for (const edge of [sections[0], sections.at(-1)])
    m.box(0, -0.204, edge.z, 0.002 + edge.width, 0.392, 0.081, tar)
  // Caps under the main promenade and outriggers at the fishing platforms.
  for (let z = 0; z < spec.length; z += 5) {
    const w = wharfWidth(spec, z) * 0.5
    if (low || w > half + 0.04) m.box(0, -0.635, z, 2 * w, 0.37, 0.342, tar)
    // Even reduced bents need visible columns wherever a swimmer can
    // encounter a support. The high-detail frame already carries them.
    if (low) {
      const n = half > 10 ? 6 : 2
      for (let i = 1; i < n; i++) {
        const x = half * ((2 * i) / n - 1)
        m.pole([x, -8.56, z], [x, -0.791, z], 0.243, 0.213, tar, 5)
      }
    }
    for (const side of sides) {
      const x = side * (half - 0.27)
      m.pole([x, -12, z], [x, -0.65, z], 0.273, 0.237, tar, low ? 5 : 8)
      // Occasional battered piles resist lateral wave loads.
      if (z % 25 === 0 && z > 0)
        m.pole(
          [x + side * 2.38, -11.86, z],
          [x + side * 0.08, -0.72, z],
          0.258,
          0.219,
          tar,
          low ? 5 : 8,
        )
      // A diamond can span several times the trunk width. Keep the last
      // few metres cantilevered and carry the rest on extra pile lines.
      let support = x
      for (let offset = half + 4.25; offset < w - 1.9; offset += 4.55) {
        support = side * offset
        m.pole(
          [support, -12, z],
          [support, -0.65, z],
          0.273,
          0.237,
          tar,
          low ? 5 : 8,
        )
        if (!low)
          m.pole(
            [support, -9.1, z],
            [support, -6.41, z],
            0.299,
            0.286,
            0x302d28,
            8,
          )
      }
      if (low) continue
      m.pole([x, -9.1, z], [x, -6.41, z], 0.299, 0.286, 0x302d28, 8)
      m.box(x, -0.859, z, 0.56, 0.21, 0.57, 0x584b3d)
      if (w > half + 0.4)
        m.pole(
          [support, -3.4, z],
          [side * (w - 0.3), -0.68, z],
          0.18,
          0.17,
          tar,
          6,
        )
      else if (z + 5 < spec.length)
        m.pole([x, -0.91, z], [x, -3.7, z + 5], 0.119, 0.119, 0x605145, 4)
    }
  }
}

// Continuous pressure-treated rails include a scuff board and wide cap.
// Distances are measured along each sloping edge so posts stay evenly spaced.
function rail(m, ax, az, bx, bz, low, end = false) {
  const dx = bx - ax,
    dz = bz - az,
    length = Math.hypot(dx, dz)
  const angle = Math.atan2(dx, dz),
    x = (ax + bx) * 0.5,
    z = (az + bz) * 0.5
  const bar = (h, w, H, color) =>
    m.box(x, h, z, w, H, length + 0.018, color, angle)
  bar(0.093, 0.169, 0.18, 0x746252)
  for (const y of [0.302, 0.507, 0.714, 0.922]) bar(y, 0.069, 0.09, cedar)
  bar(railCap.y, 0.219, railCap.height, salt)
  if (!low) bar(0.987, 0.151, 0.031, 0x634e3c)
  const count = Math.ceil(length / 2.45)
  for (let i = 0; i < count + (end ? 1 : 0); i++) {
    const u = ax + (dx * i) / count,
      v = az + (dz * i) / count
    m.box(u, 0.489, v, 0.152, 1.014, 0.155, cedar, angle)
    if (low) continue
    m.box(u, 0.149, v, 0.178, 0.268, 0.186, iron, angle)
    // The ends of a galvanized through bolt catch light from either side.
    m.box(u, 0.874, v, 0.174, 0.039, 0.041, 0x8d958d, angle)
  }
}

function lantern(m, light, { x, z, side }, low) {
  m.pole([x, 0.02, z], [x, 4.15, z], 0.087, 0.051, iron, 8)
  m.box(x, 1.184, z, 0.178, 0.21, 0.178, iron)
  const head = x - side * 1.08
  m.box(x - side * 0.49, 4.037, z, 1.22, 0.063, 0.092, iron)
  m.box(head, 3.938, z, 0.353, 0.137, 0.233, iron)
  light.box(head, 3.858, z, 0.282, 0.044, 0.195, 0xffdf9d)
  if (!low) m.pole([x, 3.661, z], [head, 4.046, z], 0.023, 0.023, iron, 5)
  if (low) return
  // The same promenade banner faces the open water, above the rail.
  pennant(m, (u, h, v) => [x + u * side, h, z + v], true, 2.02, 0.79)
}

function bench(m, { x, z, angle }, low) {
  // The sitting character faces local -Z. Distance to backrest is positive.
  const c = Math.cos(angle),
    s = Math.sin(angle)
  const part = (u, h, v, w, H, d, color) =>
    m.box(x + c * u + s * v, h, z - s * u + c * v, w, H, d, color, angle)
  for (const k of sides) {
    const u = k * 0.764
    part(u, 0.024, 0, 0.14, 0.048, 0.503, iron)
    part(u, 0.236, 0, 0.077, 0.393, 0.086, iron)
    part(u, 0.381, 0, 0.079, 0.069, 0.515, iron)
    part(u, 0.647, 0.234, 0.077, 0.563, 0.072, iron)
    if (!low)
      for (const v of [-0.19, 0.19])
        part(u, 0.06, v, 0.055, 0.025, 0.055, 0x98988a)
  }
  const n = low ? 1 : 4
  for (let i = 0; i < n; i++)
    part(
      0,
      0.442,
      -0.26 + (0.47 * (i + 0.5)) / n,
      2,
      0.056,
      0.47 / n - 0.008,
      i % 2 ? 0x915e3e : 0xa7744f,
    )
  for (let i = 0; i < 3; i++)
    part(
      0,
      0.603 + i * 0.131,
      0.181,
      2,
      0.119,
      0.05,
      i % 2 ? 0xa7744f : 0x98694b,
    )
  if (!low) part(0, 0.86, 0.149, 0.267, 0.076, 0.018, 0xae955e)
}

// Mount rings on existing posts along the straight promenade. Keep the
// shelter just outside the cap, facing the path and the landward approach.
function rescueStations(m, spec, sections, lamps, low) {
  const posts = []
  for (let i = 1; i < sections.length; i++) {
    const a = sections[i - 1],
      b = sections[i]
    if (Math.max(a.width, b.width) > spec.width + 0.001) continue
    const n = Math.ceil((b.z - a.z) / 2.45)
    for (let k = 0; k <= n; k++) posts.push(a.z + ((b.z - a.z) * k) / n)
  }
  let previous = -Infinity,
    side = 1
  for (let target = 15; target < spec.length - 5; target += 61) {
    const blocked = (q) => q.side === side
    const z = posts
      .filter(
        (z) =>
          z > 5 &&
          z < spec.length - 3 &&
          z > previous + 37 &&
          Math.abs(z - target) < 23 &&
          !lamps.some((q) => blocked(q) && Math.abs(q.z - z) < 1.2) &&
          !spec.fishing?.some((q) => blocked(q) && Math.abs(q.z - z) < 1.5) &&
          !spec.benches?.some(
            (q) => Math.sign(q.x) === side && Math.abs(q.z - z) < 1.4,
          ),
      )
      .sort((a, b) => Math.abs(a - target) - Math.abs(b - target))[0]
    if (z === undefined) continue
    rescueRing(m, side, spec.width * 0.5, z, low)
    side *= -1
    previous = z
  }
}

function rescueRing(m, side, half, z, low) {
  const angle = -side * 1.973
  const c = Math.cos(angle),
    s = Math.sin(angle)
  const x = side * (half + 0.065)
  const at = (u, h, d) => [x + u * c + s * d, h, z - u * s + c * d]
  const box = (u, h, d, w, H, D, color) =>
    m.box(...at(u, h, d), w, H, D, color, angle)
  const white = 0xfff2d9,
    blue = 0x1c4355,
    red = 0xf34518
  m.box(side * (half - 0.103), 1.148, z, 0.137, 0.37, 0.133, iron)
  m.box(side * (half - 0.043), 1.183, z, 0.31, 0.093, 0.137, iron)
  box(0, 1.586, -0.059, 0.885, 0.916, 0.076, blue)
  box(0, 1.576, -0.011, 0.837, 0.861, 0.023, 0x3e6470)
  box(0, 2.04, 0.032, 0.946, 0.053, 0.287, white)
  for (const k of sides) box(0.438 * k, 1.582, 0.008, 0.031, 0.887, 0.191, blue)
  // Four reflective tape bands interrupt the orange foam. A loose rope
  // bows out between the taped sections, clear of the central opening.
  const n = low ? 16 : 32,
    cross = low ? 5 : 7
  const point = (i, j, rope) => {
    const a = (2 * Math.PI * i) / n,
      b = (2 * Math.PI * j) / cross
    const r = rope ? 0.35 + 0.06 * Math.cos(2 * a) ** 2 : 0.282
    const radius = rope ? 0.009 : 0.083
    return at(
      (r + radius * Math.cos(b)) * Math.cos(a),
      1.574 + (r + radius * Math.cos(b)) * Math.sin(a),
      0.095 + radius * Math.sin(b),
    )
  }
  for (const rope of low ? [false] : [false, true]) {
    for (let i = 0; i < n; i++) {
      const tape = Math.abs(((i + 0.5) % (n / 4)) - n / 8) < 1.1
      for (let j = 0; j < cross; j++)
        m.quad(
          point(i, j, rope),
          point(i + 1, j, rope),
          point(i + 1, j + 1, rope),
          point(i, j + 1, rope),
          rope ? 0xd5c9ad : tape ? white : red,
        )
    }
  }
  box(0, 1.574, 0.009, 0.057, 0.22, 0.012, white)
  box(0, 1.574, 0.012, 0.22, 0.057, 0.012, white)
}

// The shore-side geometry sits within the rail margin. The flexible upper
// blank bends out to sea. These are static props attached to the deck.
function fishingGear(m, spec, { side, z }, low) {
  if (Math.abs(side) !== 1 || !(z > 1 && z < spec.length - 1))
    throw Error('Invalid wharf fishing station')
  const half = wharfWidth(spec, z) * 0.5
  const pt = (d, h, u = 0) => [side * (half + d), h, z + u]
  const graphite = 0x242f37,
    cork = 0xc2905a,
    brass = 0xd4b06b,
    linen = 0xe6e0cf
  // Vary the tip load and cast direction above the reel. Keep hand
  // contact independent of the pose of the free end of the rod.
  const variation = rand(
    Math.imul(Math.round(z * 100), 37271) ^ (spec.seed ?? 0),
  )
  const flex = variation() - 0.5,
    drift = variation() - 0.5
  const shaft = (t) => {
    const bend = Math.max(0, t - 0.24) ** 2
    return pt(
      -0.238 + t * (1.36 + 0.72 * t) + flex * bend,
      0.897 + 2.97 * t - 0.82 * t * t - flex * 1.48 * bend,
      0.175 * t + drift * 2 * bend,
    )
  }
  const segment = (a, b, r, R, tone) =>
    m.pole(shaft(a), shaft(b), r, R, tone, 6)
  function piece(d, h, u, w, H, D, tone) {
    m.box(...pt(d, h, u), w, H, D, tone)
  }
  piece(-0.158, 1.074, 0, 0.191, 0.039, 0.134, iron)
  segment(0, 0.074, 0.041, 0.035, iron)
  segment(0.074, 0.206, 0.032, 0.027, cork)
  segment(0.206, 0.24, 0.03, 0.021, graphite)
  const n = low ? 4 : 11
  for (let i = 0; i < n; i++) {
    const a = 0.24 + (0.76 * i) / n,
      b = 0.24 + (0.76 * (i + 1)) / n
    segment(
      a,
      b,
      0.022 - 0.014 * a,
      0.022 - 0.014 * b,
      i === n - 1 ? 0xe66128 : graphite,
    )
  }
  if (!low) {
    for (const t of [0.184, 0.26, 0.5, 0.75, 0.91]) {
      segment(t, t + 0.013, 0.026 - 0.015 * t, 0.026 - 0.015 * t, brass)
    }
    // Brass axle, wound line and reel flanges.
    for (const k of sides)
      m.pole(
        pt(-0.107, 1.189, 0.07 * k),
        pt(-0.107, 1.189, 0.087 * k),
        0.079,
        0.079,
        brass,
        10,
      )
    m.pole(
      pt(-0.107, 1.189, -0.071),
      pt(-0.107, 1.189, 0.071),
      0.056,
      0.056,
      linen,
      10,
    )
    m.pole(
      pt(-0.107, 1.189, 0.094),
      pt(-crank.inset, crank.y, crank.start),
      0.012,
      0.012,
      iron,
      5,
    )
    m.pole(
      pt(-crank.inset, crank.y, crank.start),
      pt(-crank.inset, crank.y, crank.end),
      0.018,
      0.016,
      cork,
      6,
    )
    m.pole(
      shaft(1),
      pt(2.92 + flex, -7.8, 0.33 + drift * 3),
      0.0031,
      0.0022,
      0x93aea8,
      4,
    )
  }
  // Stay on the straight cap when the socket is next to a diamond.
  const offset =
    Math.abs(wharfWidth(spec, z - 0.9) * 0.5 - half) > 0.015 ? 0.64 : -0.64
  piece(-0.111, 1.159, offset, 0.241, 0.18, 0.458, 0x2e6770)
  piece(-0.111, 1.256, offset, 0.25, 0.054, 0.48, linen)
  if (low) return
  for (const k of sides) {
    piece(-0.241, 1.223, offset + 0.153 * k, 0.024, 0.079, 0.04, brass)
    piece(-0.111, 1.313, offset + 0.087 * k, 0.026, 0.062, 0.026, graphite)
  }
  piece(-0.111, 1.344, offset, 0.031, 0.022, 0.193, graphite)
}

// Fish houses, tackle shops and dining rooms share a deck-local footprint
// with collision. Weatherboards face the ocean and glazing faces the lane.
// One extra batch, no additional textures, even with several facades.
function hallRow(group, spec, low) {
  const halls = new WallBatch()
  const trim = 0xf3e6ca
  for (const {
    x,
    z,
    width,
    length,
    height,
    wall,
    awning,
    roof,
  } of spec.halls) {
    const side = x < 0 ? 1 : -1
    const point = (u, v, h) => [x + side * u, h, z + v]
    const w = width / 2,
      d = length / 2,
      rise = 0.25 * w
    const face = [
      [w, -d],
      [w, d],
      [-w, d],
      [-w, -d],
    ]
    const seed = Math.round(z * 101 + spec.seed) % 30000
    for (let k = 0; k < 4; k++) {
      const a = face[k],
        b = face[(k + 1) % 4]
      const bays = Math.max(2, Math.round((k % 2 ? width : length) / 3.18))
      halls.wall(
        point(...a, 0),
        point(...a, height),
        point(...b, height),
        point(...b, 0),
        { family: k ? 'board' : 'sash', wall, seed },
        bays,
        1,
        k,
      )
      halls.box(...point(...a, height * 0.5), 0.123, height, 0.123, trim)
    }
    for (const k of sides) {
      halls.tri(
        point(-w, d * k, height),
        point(w, d * k, height),
        point(0, d * k, height + rise),
        wall,
      )
      halls.quad(
        point(0, -d - 0.38, height + rise),
        point(k * (w + 0.42), -d - 0.38, height - 0.105),
        point(k * (w + 0.42), d + 0.38, height - 0.105),
        point(0, d + 0.38, height + rise),
        roof,
      )
      halls.box(
        ...point(k * (w + 0.42), 0, height - 0.16),
        0.13,
        0.17,
        length + 0.8,
        trim,
      )
      if (!low) {
        for (const sign of sides)
          halls.pole(
            point(0, d * k + k * 0.37, height + rise),
            point(sign * (w + 0.42), d * k + k * 0.37, height - 0.105),
            0.081,
            0.081,
            trim,
            4,
          )
        halls.box(
          ...point(0, d * k + k * 0.025, height + rise * 0.34),
          1.08,
          0.33,
          0.08,
          roof,
        )
        for (let i = 0; i < 3; i++)
          halls.box(
            ...point(
              0,
              d * k + k * 0.09,
              height + rise * 0.34 - 0.131 + i * 0.13,
            ),
            1.28,
            0.046,
            0.079,
            trim,
          )
      }
    }
    halls.box(...point(0, 0, height + rise), 0.17, 0.14, length + 0.86, roof)
    const n = Math.max(1, Math.round(length / 6.4))
    for (let i = 0; i < n; i++) {
      const left = -d + (i * length) / n + 0.12,
        right = left + length / n - 0.24
      const drop = height * 0.794
      halls.quad(
        point(w, left, drop),
        point(w, right, drop),
        point(w + 1.17, right, drop - 0.35),
        point(w + 1.17, left, drop - 0.35),
        awning,
      )
      halls.quad(
        point(w + 1.17, left, drop - 0.35),
        point(w + 1.17, right, drop - 0.35),
        point(w + 1.17, right, drop - 0.49),
        point(w + 1.17, left, drop - 0.49),
        awning,
      )
      if (low) continue
      for (const v of [left + 0.09, right - 0.16]) {
        halls.quad(
          point(w, v, drop + 0.01),
          point(w, v + 0.07, drop + 0.01),
          point(w + 1.17, v + 0.07, drop - 0.34),
          point(w + 1.17, v, drop - 0.34),
          trim,
        )
        halls.pole(
          point(w, v, drop - 0.73),
          point(w + 1.15, v, drop - 0.4),
          0.027,
          0.027,
          iron,
          4,
        )
      }
    }
    if (!low) {
      halls.box(
        ...point(-w * 0.5, d * 0.6, height + rise * 0.7),
        0.8,
        rise,
        0.61,
        iron,
      )
      halls.box(
        ...point(-w * 0.5, d * 0.6, height + rise * 1.2),
        0.94,
        0.11,
        0.75,
        trim,
      )
    }
  }
  halls.mesh(group, buildings).name = 'Wharf halls'
}

// The caller places and rotates the entire local frame, including halls.
export function publicWharf(group, spec, low = spec.low ?? false) {
  const first = group.children.length
  const sections = wharfSections(spec)
  const m = new Batch(),
    light = new Batch()
  if (spec.halls?.length) hallRow(group, spec, low)
  structure(m, spec, sections, low)
  for (const side of sides)
    for (let i = 1; i < sections.length; i++) {
      const a = sections[i - 1],
        b = sections[i]
      rail(
        m,
        side * (a.width * 0.5 - railCap.inset),
        a.z,
        side * (b.width * 0.5 - railCap.inset),
        b.z,
        low,
      )
    }
  const end = sections.at(-1)
  rail(
    m,
    -end.width * 0.5 + 0.103,
    end.z - 0.1,
    end.width * 0.5 - 0.103,
    end.z - 0.1,
    low,
    true,
  )
  const count = Math.max(1, Math.round(spec.length / 18.5))
  const lamps = Array.from({ length: count }, (_, i) => {
    const side = i % 2 ? 1 : -1,
      z = (spec.length * (i + 0.5)) / count
    return { side, x: side * (wharfWidth(spec, z) * 0.5 - 0.103), z }
  })
  for (const lamp of lamps) lantern(m, light, lamp, low)
  rescueStations(m, spec, sections, lamps, low)
  for (const rod of spec.fishing ?? []) fishingGear(m, spec, rod, low)
  for (const seat of spec.benches ?? []) bench(m, seat, low)
  planks(group, spec, sections, lamps, rand(spec.seed ?? 58412))
  m.mesh(group, pierPaint(surface('pier-deck'))).name = 'Wharf frame'
  light.mesh(group, glow, false).name = 'Wharf light housings'
  // The approach, timber, structure and handrails share the survey bend.
  // Keep the old straight builders in their own frame until the last step.
  if (spec.profile)
    for (const mesh of group.children.slice(first)) {
      const geo = mesh.geometry,
        points = geo.attributes.position
      for (let i = 0; i < points.count; i++) {
        const delta = wharfOffset(spec, points.getZ(i))
        points.setX(i, points.getX(i) + delta)
      }
      geo.computeVertexNormals()
    }
}
