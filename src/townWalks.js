// The verge owns pavement, lamps and tree wells. This layer fits the narrow
// curb strip, in the same six-metre slabs, without advancing the grove RNG.
import { rand, tau } from './geometry.js'

// Street character follows the frontage pack's alcove family. Each row
// contains a district banner palette, bin finish and weighted prop choices.
const finishes = {
  arcade: {
    sky: 0x8a3340,
    sun: 0xffcd59,
    hill: 0xe77639,
    base: 0x3e4542,
    items: ['pot', 'pot', 'bin', 'box', 'pot', 'rack'],
  },
  marquee: {
    sky: 0x22496e,
    sun: 0xf8d075,
    hill: 0xda6440,
    base: 0x2b515e,
    items: ['bin', 'rack', 'pot', 'box', 'rack', 'bin'],
  },
  deck: {
    sky: 0x166577,
    sun: 0xffce7b,
    hill: 0x68abad,
    base: 0x22505b,
    items: ['rack', 'bin', 'pot', 'rack', 'pot'],
  },
  bay: {
    sky: 0x46526c,
    sun: 0xffdf95,
    hill: 0xb15739,
    base: 0x344241,
    items: ['bin', 'rack', 'box', 'rack'],
  },
  studio: {
    sky: 0x265f62,
    sun: 0xffae56,
    hill: 0x88bc94,
    base: 0x344538,
    items: ['rack', 'box', 'rack', 'bin', 'pot'],
  },
}

// Adjacent blocks cannot put two ground props within 18 nominal metres.
// Coordinates and orientation come from the current street, not a city ID.
export function walkPlan(s, side, style) {
  const palette = style && (style.walk ?? finishes[style.alcove])
  if (!palette) return null
  const block = Math.floor(s / 24)
  const seed = Math.imul(block, 0x6c8e9cf5) ^ Math.imul(side, 0x5bd1e995)
  const draw = rand(seed)
  const place = block * 24 + (draw() < 0.5 ? 6 : 12)
  const item =
    s === place && draw() < 0.84
      ? palette.items[Math.floor(draw() * palette.items.length)]
      : null
  const lamp = s % 48 === (side < 0 ? 24 : 0)
  const well = s % 18 === 0
  const banner = lamp && !well && draw() < style.trade + 0.4
  if (!banner && !item && !well) return null
  return { palette, banner, well, item, seed, at: 0.4 + draw() * 0.2 }
}

// Fit the banner exactly to furnishEdge's mast and keep its hem above 4.8 m.
// Sun, foothills and wave are woven into the face, never floating decals.
function pennant(m, a, side, palette) {
  const p = (u, y) => a(side * (7.54 - u), y)
  for (const y of [4.93, 6.66]) {
    m.pole(p(0, y - 0.07), p(0, y + 0.07), 0.12, 0.12, 0x454b4b)
    m.pole(p(0, y), p(1.04, y), 0.036, 0.031, 0x828587, 5)
  }
  let last
  for (let i = 0; i <= 10; i++) {
    const t = i / 10,
      u = 0.12 + t * 0.86
    const crest = 5.46 + 0.25 * t + 0.105 * Math.sin(t * tau)
    const disc = Math.sqrt(Math.max(0, 0.295 ** 2 - (u - 0.55) ** 2))
    const col = [
      4.94,
      5.03,
      5.16 + 0.15 * t,
      crest,
      5.94 - disc,
      5.94 + disc,
      6.648,
    ]
    const inks = [
      palette.sun,
      palette.base,
      palette.hill,
      palette.sky,
      palette.sun,
      palette.sky,
    ]
    if (last)
      for (let j = 0; j < inks.length; j++) {
        // Close the two tips of the disk with triangles, omitting empty spans.
        const v = p(last.u, last.col[j]),
          w = p(u, col[j + 1])
        if (col[j] < col[j + 1]) m.tri(v, p(u, col[j]), w, inks[j])
        if (last.col[j] < last.col[j + 1])
          m.tri(v, w, p(last.u, last.col[j + 1]), inks[j])
      }
    last = { col, u }
  }
}

// Short radial sweeps for pots, lips, liners and the tapered waste lid.
function turned(m, point, sections, sides = 10) {
  for (let k = 1; k < sections.length; k++) {
    const [h, r] = sections[k - 1],
      [y, b, color] = sections[k]
    for (let i = 0; i < sides; i++) {
      const at = (j, height, radius) =>
        point(
          radius * Math.cos((j * tau) / sides),
          height,
          radius * Math.sin((j * tau) / sides),
        )
      const p = at(i, h, r),
        q = at(i + 1, h, r)
      if (b) m.quad(p, q, at(i + 1, y, b), at(i, y, b), color)
      else m.tri(p, q, point(0, y, 0), color)
    }
  }
}

function planter(m, point, palette, draw) {
  const clay = draw() < 0.53
  const body = clay ? 0xc0764f : 0xbab4a4
  const rim = clay ? 0xe19464 : 0xd9d0bc
  turned(m, point, [
    [-0.05, 0.25],
    [0.09, 0.27, 0x706456],
    [0.484, 0.385, body],
    [0.523, 0.405, rim],
    [0.56, 0.405, body],
    [0.56, 0.344, rim],
    [0.52, 0.334, 0x855d42],
    [0.52, 0, 0x463429],
  ])
  // Fold the leaves about a central ridge. The crown grows upright in the
  // middle, shorter and wider towards the outside.
  for (let i = 0; i < 17; i++) {
    const a = i * 2.4 + draw() * 0.25
    const c = Math.cos(a),
      s = Math.sin(a)
    const p = (r, h, d = 0) => point(r * c + d * s, h, r * s - d * c)
    const spread = i / 17
    const length = 0.11 + 0.32 * spread
    const top = 0.97 - 0.25 * spread + 0.115 * draw()
    const base = p(0.055, 0.52)
    const tip = p(length, top)
    const fold = p(length * 0.67, 0.75)
    for (const side of [-1, 1]) {
      const end = p(length * 0.49, 0.62, side * 0.084)
      const blade = side === 1 ? 0x75915f : 0x44684d
      m.tri(base, end, fold, blade)
      m.tri(fold, end, tip, blade)
    }
  }
  for (let i = 0; i < 7; i++) {
    const a = i * 2.4,
      y = 0.81 + draw() * 0.22
    const x = 0.28 * Math.sin(a),
      z = 0.28 * Math.cos(a)
    m.quad(
      point(x * 0.8 - 0.025, 0.61, z * 0.8),
      point(x * 0.8 + 0.025, 0.61, z * 0.8),
      point(x + 0.02, y, z),
      point(x - 0.02, y, z),
      0x62743b,
    )
    const color = i % 3 === 1 ? palette.sun : 0xe56339
    const peak = point(x, y + 0.057, z)
    const petal = (j) =>
      point(
        x + 0.071 * Math.sin((j * tau) / 5),
        y,
        z + 0.071 * Math.cos((j * tau) / 5),
      )
    for (let j = 0; j < 5; j++) m.tri(petal(j), peak, petal(j + 1), color)
  }
}

function slatBin(m, point, palette) {
  turned(m, point, [
    [-0.04, 0.28],
    [0.09, 0.31, 0x35383a],
    [0.79, 0.31, 0x202522],
    [0.85, 0.348, palette.base],
    [0.92, 0.29, palette.base],
    [0.96, 0.18, 0x525b55],
    [0.96, 0, 0x151a19],
  ])
  for (let i = 0; i < 15; i++) {
    const p = (f, y) =>
      point(
        0.333 * Math.sin(((i + f) * tau) / 15),
        y,
        0.333 * Math.cos(((i + f) * tau) / 15),
      )
    m.quad(
      p(0, 0.08),
      p(0.73, 0.08),
      p(0.73, 0.84),
      p(0, 0.84),
      i % 3 ? palette.base : 0x4c574f,
    )
  }
}

function newsBox(box, palette, draw) {
  const color = draw() < 0.55 ? palette.sky : 0x32588b
  // Hinged paper dispenser. The glass, handle and coin return face the walk.
  box(0, 0.12, 0, 0.4, 0.306, 0.47, 0x4b4a43)
  box(0, 0.261, 0, 0.443, 0.062, 0.49, 0x292e32)
  box(0, 0.669, 0, 0.49, 0.77, 0.584, color)
  box(0.251, 0.664, 0, 0.045, 0.548, 0.462, 0x263333)
  box(0.278, 0.636, 0, 0.022, 0.396, 0.352, 0xc7bca4)
  box(0.302, 0.727, 0, 0.03, 0.102, 0.272, 0x484b4b)
  box(0.295, 0.899, 0.135, 0.066, 0.103, 0.117, 0xaaaa9c)
  box(0.295, 0.899, -0.084, 0.07, 0.048, 0.216, 0x777b79)
  box(0, 1.048, 0, 0.575, 0.073, 0.627, color)
  box(0, 1.09, 0, 0.532, 0.032, 0.582, 0x5c6765)
}

// Parallel inverted-U bicycle rack, with an arced crown and baseplates.
function bikeHoop(m, point, palette) {
  const r = 0.335,
    tube = 0.037
  let p = point(0, 0.023, -r)
  for (let i = 0; i <= 7; i++) {
    const u = (Math.PI * i) / 7
    const q = point(0, 0.552 + r * Math.sin(u), -r * Math.cos(u))
    m.pole(p, q, tube, tube, palette.sky, 6)
    p = q
  }
  m.pole(p, point(0, 0.023, r), tube, tube, palette.sky, 6)
  for (const j of [-r, r]) {
    m.pole(point(0, -0.056, j), point(0, 0.057, j), 0.108, 0.078, 0x343839, 6)
    m.pole(point(0, 0.377, j), point(0, 0.478, j), 0.044, 0.044, palette.sun, 6)
  }
}

const footprint = { rack: 0.45, pot: 0.42, box: 0.445, bin: 0.35 }
export function townWalk(m, a, b, side, s, angle, style) {
  const plan = walkPlan(s, side, style)
  if (!plan) return null
  const { palette, at, banner, well, item } = plan
  if (banner) pennant(m, a, side, palette)
  if (well) {
    // Bars sit on each side of the existing tree well. Leave the centre
    // open for the scanned trunk and align the grate with the paving slab.
    const p = (x, t) => {
      const start = a(side * x, 0.108)
      const end = b(side * x, 0.108)
      return start.map((v, i) => v + (end[i] - v) * t)
    }
    for (const x of [9.5, 10.72]) {
      for (let i = 0; i < 8; i++) {
        const t = -0.127 + i * 0.032
        m.quad(
          p(x, t),
          p(x + 0.26, t),
          p(x + 0.26, t + 0.019),
          p(x, t + 0.019),
          0x4d4940,
        )
      }
    }
  }
  if (!item) return null
  const from = a(side * 7.647, 0.086),
    to = b(side * 7.647, 0.086)
  const span = Math.hypot(to[0] - from[0], to[2] - from[2])
  if (span < 4.8 || span > 7.4 || Math.abs(from[1] - to[1]) > 0.45) return null
  const [x, y, z] = from.map((v, i) => v + (to[i] - v) * at)
  const c = Math.cos(angle),
    v = Math.sin(angle)
  const point = (u, h, d) => [
    x + u * side * c - d * v,
    y + h,
    z - u * side * v - d * c,
  ]
  const box = (u, h, d, w, height, depth, color) =>
    m.box(...point(u, h, d), w, height, depth, color, angle)
  if (item === 'pot') planter(m, point, palette, rand(plan.seed ^ 163))
  else if (item === 'bin') slatBin(m, point, palette)
  else if (item === 'box') newsBox(box, palette, rand(plan.seed ^ 927))
  else if (item === 'rack') bikeHoop(m, point, palette)
  else throw Error('Unknown street fixture ' + item)
  return { x, z, radius: footprint[item] }
}
