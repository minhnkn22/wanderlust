// Deck-local metres. The long boards run along X. Set the parent at
// ground level and use the same frame for seats and meal service.
import * as T from 'three'
import { picnicSize, picnicSeats } from './builder/picnic.js'
import { Batch, rand, tau } from './geometry.js'
import { milled, swatch } from './textiles.js'
import { nighttime } from './environment.js'
import { seaWind, seconds } from './weather.js'

const sides = [-1, 1],
  brass = 0xc19659,
  zinc = 0x8f998f,
  rail = 0x315454,
  linen = 0xfff5dc
const wood = milled('walnut', 1.5, 1.5, 0xffe8cf, 0.47)
wood.vertexColors = true
wood.side = T.DoubleSide
const fittings = new T.MeshStandardMaterial({
  vertexColors: true,
  side: T.DoubleSide,
  metalness: 0.28,
  roughness: 0.4,
})
const canvas = new T.MeshStandardMaterial({
  vertexColors: true,
  side: T.DoubleSide,
  roughness: 0.91,
  normalMap: swatch('jersey', 3.45, 3.6).normalMap,
  normalScale: new T.Vector2(0.22, 0.22),
})
const shade = new T.MeshBasicMaterial({
  color: 0x201313,
  transparent: true,
  depthWrite: false,
  vertexColors: true,
  side: T.DoubleSide,
  forceSinglePass: true,
})

// Use a warm ring under the canopy to light the fabric, timber and small
// lenses at dusk. No dynamic light or per-table shader variant.
for (const mat of [wood, canvas, fittings]) {
  const cloth = mat === canvas
  mat.customProgramCacheKey = () => (cloth ? 'picnic-cloth' : 'picnic-frame')
  mat.onBeforeCompile = (s) => {
    s.uniforms.evening = nighttime
    s.uniforms.breeze = seaWind
    s.uniforms.clock = seconds
    s.vertexShader =
      'varying vec3 island; uniform float clock,breeze;\n' +
      s.vertexShader.replace(
        '#include <begin_vertex>',
        `#include <begin_vertex>
      island=position;
      ${
        cloth
          ? `float loose=1.-smoothstep(2.13,2.33,position.y);
      float air=sin(clock*2.62+position.x*3.+position.z*2.);
      transformed.xz+=loose*(.012+.027*breeze)*air*vec2(.67,.41);`
          : ''
      }`,
      )
    s.fragmentShader =
      'varying vec3 island; uniform float evening;\n' +
      s.fragmentShader.replace(
        '#include <opaque_fragment>',
        `
        float radius=length(island.xz);
        vec3 amber=vec3(1.,.56,.21);
        float pool=exp(-1.45*radius*radius)*smoothstep(.42,.81,island.y);
        outgoingLight+=diffuseColor.rgb*amber*evening*pool*.54;
        ${
          cloth
            ? `outgoingLight+=diffuseColor.rgb*(.038+.11*(1.-evening));
        outgoingLight+=amber*evening*.13*exp(-6.*abs(radius-1.05))*diffuseColor.rgb;`
            : `
        float bulb=step(2.20,island.y)*step(island.y,2.52)*step(.85,radius)*step(radius,1.12)*step(.75,vColor.r);
        outgoingLight+=bulb*evening*amber*3.2;`
        }
        #include <opaque_fragment>`,
      )
  }
}

function top(group, frame, r, low) {
  const boards = new Batch()
  const uv = []
  const half = picnicSize.width / 2
  const supports = half - 0.24
  // Rounded shoulders leave a narrow glint along the hand-worn edges.
  function slab(z, y, width) {
    const d = width / 2,
      base = y - 0.062
    const offset = r() * 2
    const timber = new T.Color().setScalar(1.03 + 0.43 * r())
    const section = [
      [-d, base],
      [-d, y - 0.009],
      [-d + 0.009, y],
      [d - 0.009, y],
      [d, y - 0.009],
      [d, base],
    ]
    const p = (x, i) => [x, section[i][1], z + section[i][0]]
    const start = boards.p.length
    for (let i = 0; i < section.length; i++) {
      const j = (i + 1) % section.length
      boards.quad(p(-half, i), p(half, i), p(half, j), p(-half, j), timber)
    }
    for (let j = start; j < boards.p.length; j += 3) {
      uv.push(
        offset + (boards.p[j + 2] + boards.p[j + 1]) * 0.58,
        boards.p[j] * 0.45,
      )
    }
    for (const side of sides) {
      const x = side * half
      const end = boards.p.length
      for (let i = 1; i < 5; i++)
        boards.tri(p(x, 0), p(x, i), p(x, i + 1), 0xe8c6aa)
      for (let j = end; j < boards.p.length; j += 3)
        uv.push(boards.p[j + 1], boards.p[j + 2] + offset)
      if (!low) {
        const pin = side * supports
        for (let i = 0; i < 6; i++) {
          const at = (k) => [
            pin + 0.009 * Math.cos((k * tau) / 6),
            y + 0.0008,
            z + 0.009 * Math.sin((k * tau) / 6),
          ]
          frame.tri(
            [pin, y + 0.0013, z],
            at(i),
            at(i + 1),
            i > 2 ? zinc : 0x604f3f,
          )
        }
      }
    }
  }
  for (let i = -2; i <= 2; i++) slab(i * 0.171, 0.79, 0.166)
  const seats = picnicSeats()
  for (const z of new Set(seats.map((a) => a.z))) {
    const width = (picnicSize.length - 2 * Math.abs(z)) / 3
    for (const k of [-1, 0, 1]) slab(z + k * width, 0.47, width - 0.008)
  }
  const item = boards.mesh(group, wood)
  item.geometry.setAttribute('uv', new T.Float32BufferAttribute(uv, 2))
  item.name = 'Slatted picnic table'
  // Anchored galvanised trestles sit outside the knee spaces.
  for (const s of sides) {
    const x = s * supports
    frame.box(x, 0.694, 0, 0.086, 0.068, 0.802, rail)
    frame.box(x, 0.367, 0, 0.085, 0.082, 1.765, rail)
    for (const t of sides) {
      const z = t * 0.715
      frame.box(x, 0.013, z, 0.175, 0.026, 0.211, rail)
      frame.pole([x, 0.032, z], [x, 0.68, t * 0.225], 0.05, 0.045, rail, 8)
      frame.pole(
        [x, 0.38, t * 0.822],
        [x, 0.153, t * 0.614],
        0.022,
        0.022,
        zinc,
        6,
      )
      if (low) continue
      for (const k of sides) {
        frame.box(x + k * 0.062, 0.032, z, 0.019, 0.017, 0.021, zinc)
        frame.pole(
          [x, 0.365, t * 0.445],
          [x + 0.056 * k, 0.365, t * 0.445],
          0.018,
          0.018,
          brass,
          6,
        )
      }
    }
  }
  frame.box(0, 0.362, 0, picnicSize.width - 0.48, 0.071, 0.089, rail)
}

function umbrella(group, frame, seed, low) {
  const sail = new Batch(),
    uv = []
  const color = [0xc74e35, 0x148585, 0xe4a12b, 0x28678f][Math.abs(seed) % 4]
  const n = 10
  const segments = low ? 3 : 6
  const spoke = (a, r) => [
    Math.cos(a) * r * 1.554,
    2.854 - 0.51 * r ** 1.52,
    Math.sin(a) * r * 1.554,
  ]
  const stem = (a, b, u, v, c) =>
    frame.pole([0, a, 0], [0, b, 0], u, v, c, low ? 8 : 14)
  stem(0, 0.055, 0.215, 0.204, rail)
  stem(0.055, 0.08, 0.204, 0.049, zinc)
  stem(0.078, 2.916, 0.031, 0.025, 0x9b6843)
  for (const h of [0.79, 1.92, 2.818]) {
    stem(h, h + 0.024, 0.062, 0.057, brass)
    stem(h + 0.024, h + 0.031, 0.057, 0.026, brass)
  }
  stem(2.892, 2.939, 0.074, 0.038, brass)
  stem(2.939, 2.95, 0.038, 0.0001, zinc)
  const yaw = (seed % 19) * 0.019
  for (let i = 0; i < n; i++) {
    const start = yaw + (i * tau) / n
    const dye = i % 2 ? linen : color
    function sample(u, r, hem = 0) {
      const a = spoke(start, r),
        b = spoke(start + tau / n, r)
      const arch = Math.sin(Math.PI * u)
      const tension = 0.029 * arch * r
      const t = 0.044 * (1 - T.MathUtils.smoothstep(r, 0.18, 0.33))
      return [
        a[0] + (b[0] - a[0]) * u,
        a[1] + t + tension - hem * (0.126 + arch * 0.078),
        a[2] + (b[2] - a[2]) * u,
      ]
    }
    // Rolled edges and scallops terminate at each rib. Keep the bottom
    // hem above standing head height, even near a corner of the deck.
    for (let j = 0; j < segments; j++) {
      const u = j / segments,
        v = (j + 1) / segments
      const band = (a, b, c, ha = 0, hb = 0) => {
        const first = sail.p.length
        const p = sample(u, a, ha),
          q = sample(v, a, ha),
          r = sample(v, b, hb),
          s = sample(u, b, hb)
        if (a === 0) sail.tri(p, r, s, c)
        else sail.quad(p, q, r, s, c)
        for (let k = first; k < sail.p.length; k += 3) {
          const x = sail.p[k],
            y = sail.p[k + 1],
            z = sail.p[k + 2]
          uv.push(x * 0.66 + 0.14 * y, z * 0.66 + 0.47 * y)
        }
      }
      const cuts = low
        ? [0, 0.28, 0.58, 1]
        : [0, 0.12, 0.24, 0.31, 0.445, 0.615, 0.77, 0.913, 0.934, 0.976, 1]
      for (let k = 1; k < cuts.length; k++)
        band(cuts[k - 1], cuts[k], k === 8 ? (i % 2 ? color : linen) : dye)
      band(1, 1, dye, 0, 0.91)
      band(1, 1, 0xffefd2, 0.91, 1)
    }
    const rib = (r) => {
      const [x, y, z] = sample(0, r)
      return [x, y - 0.013, z]
    }
    const rings = low
      ? [0, 0.28, 0.58, 1]
      : [0, 0.12, 0.24, 0.31, 0.445, 0.615, 0.77, 1]
    for (let j = 1; j < rings.length; j++)
      frame.pole(rib(rings[j - 1]), rib(rings[j]), 0.012, 0.009, zinc, 4)
    frame.pole([0, 1.942, 0], rib(0.47), 0.008, 0.009, brass, 5)
    if (!low) {
      const [x, y, z] = rib(0.65)
      frame.pole([x, y, z], [x, y - 0.117, z], 0.009, 0.013, rail, 5)
      frame.pole(
        [x, y - 0.117, z],
        [x, y - 0.154, z],
        0.013,
        0.026,
        0xffeca4,
        7,
      )
      frame.pole(
        [x, y - 0.154, z],
        [x, y - 0.176, z],
        0.026,
        0.005,
        0xfff7d3,
        7,
      )
    }
  }
  const cloth = sail.mesh(group, canvas)
  cloth.geometry.setAttribute('uv', new T.Float32BufferAttribute(uv, 2))
  cloth.name = 'Striped café parasol'
}

function service(frame) {
  // A shared napkin dispenser, salt and pepper. The centre of each
  // place setting stays empty for food and drinks from the active stalls.
  frame.box(-0.172, 0.863, 0, 0.138, 0.146, 0.12, zinc)
  frame.box(-0.172, 0.939, 0, 0.142, 0.011, 0.124, rail)
  frame.box(-0.172, 0.945, 0, 0.107, 0.006, 0.019, 0x343532)
  frame.quad(
    [-0.218, 0.944, 0],
    [-0.125, 0.944, 0],
    [-0.122, 0.987, 0.012],
    [-0.218, 0.977, 0.017],
    linen,
  )
  frame.box(0.175, 0.802, 0, 0.176, 0.024, 0.094, rail)
  for (const side of sides) {
    const x = 0.175 + side * 0.04
    frame.pole(
      [x, 0.812, 0],
      [x, 0.901, 0],
      0.031,
      0.028,
      side === 1 ? linen : 0x623e26,
      9,
    )
    frame.pole([x, 0.901, 0], [x, 0.93, 0], 0.03, 0.017, zinc, 9)
    frame.pole([x, 0.93, 0], [x, 0.931, 0], 0.017, 0.001, brass, 9)
  }
}

function contact(group) {
  const pos = [],
    color = []
  function pool(x, z, w, d, opacity) {
    const edge = (i) => [
      x + Math.cos((i * tau) / 20) * w,
      0.006,
      z + Math.sin((i * tau) / 20) * d,
    ]
    for (let i = 0; i < 20; i++) {
      pos.push(x, 0.006, z, ...edge(i), ...edge(i + 1))
      color.push(1, 1, 1, opacity, 1, 1, 1, 0, 1, 1, 1, 0)
    }
  }
  pool(0, 0, 1.12, 0.93, 0.42)
  for (const s of sides)
    for (const t of sides) pool(s * 0.88, t * 0.715, 0.231, 0.208, 0.76)
  const g = new T.BufferGeometry()
  g.setAttribute('position', new T.Float32BufferAttribute(pos, 3))
  g.setAttribute('color', new T.Float32BufferAttribute(color, 4))
  const mesh = new T.Mesh(g, shade)
  mesh.name = 'Table contact'
  group.add(mesh)
}
export function plazaPicnic(group, seed = 1, low = false) {
  const frame = new Batch()
  top(group, frame, rand(seed), low)
  umbrella(group, frame, seed, low)
  if (!low) service(frame)
  frame.mesh(group, fittings).name = 'Café trestles and hardware'
  contact(group)
}
