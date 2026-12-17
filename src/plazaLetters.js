import * as T from 'three'
import { Batch, tau } from './geometry.js'

// Original channel-letter templates. 100 units cap height, top left origin.
// Each point is an endpoint or a quadratic control and endpoint. The insert
// and the metal return share an outline, including the open counters.
const glyphs = {
  N: {
    width: 49,
    outline: '0,100 0,0 15,0 34,54 34,0 49,0 49,100 34,100 15,46 15,100',
    inlay: ['7.5,93 7.5,15', '7.5,15 41.5,85', '41.5,85 41.5,7'],
  },
  T: {
    width: 44,
    shoe: 16,
    hatch: 22,
    center: 22,
    outline: '0,0 44,0 44,15 30,15 30,100 14,100 14,15 0,15',
    inlay: ['6,7.5 38,7.5', '22,7.5 22,93'],
  },
  R: {
    width: 44,
    outline:
      '0,100 0,0 24,0 43,0,43,19 43,38 43,48,36,52 44,56,44,66 44,100 28,100 28,66 28,60,22,60 15,60 15,100',
    holes: ['15,15 15,45 21,45 27,45,27,39 27,21 27,15,21,15'],
    inlay: [
      '7.5,93 7.5,7.5 23,7.5 35,7.5,35,19 35,39 35,52.5,23,52.5 7.5,52.5',
      '23,52.5 36,52.5,36,66 36,93',
    ],
  },
  U: {
    width: 44,
    outline:
      '0,0 16,0 16,78 16,85,22,85 28,85,28,78 28,0 44,0 44,79 44,100,22,100 0,100,0,79',
    inlay: ['8,7 8,79 8,92.5,22,92.5 36,92.5,36,79 36,7'],
  },
  Z: {
    width: 42,
    hatch: 9,
    outline: '0,0 42,0 42,14 16,85 42,85 42,100 0,100 0,86 26,15 0,15',
    inlay: ['6,7.5 35,7.5 7,92.5 36,92.5'],
  },
  P: {
    width: 44,
    shoe: 16,
    outline: '0,0 26,0 44,0,44,18 44,44 44,61,26,61 16,61 16,100 0,100',
    holes: ['16,15 16,46 23,46 28,46,28,41 28,20 28,15,23,15'],
    inlay: ['8,93 8,8 25,8 36,8,36,19 36,43 36,53,25,53 8,53'],
  },
  I: { width: 16, outline: '0,0 16,0 16,100 0,100', inlay: ['8,7 8,93'] },
  S: {
    width: 34,
    hatch: 26.5,
    outline:
      '34,0 34,15 20,15 15,15,15,20 15,42 24,42 34,42,34,53 34,83 34,100,17,100 0,100 0,85 14,85 19,85,19,80 19,57 10,57 0,57,0,47 0,17 0,0,17,0',
    inlay: [
      '28,8 18,8 7.5,8,7.5,19 7.5,47 7.5,49.5,10,49.5 24,49.5 26.5,49.5,26.5,52 26.5,81 26.5,92,16,92 6,92',
    ],
  },
  M: {
    width: 66,
    outline:
      '0,0 14,0 14,4 18,0,24,0 30,0,34,6 38,0,48,0 66,0,66,19 66,100 51,100 51,21 51,15,45.75,15 40.5,15,40.5,21 40.5,100 25.5,100 25.5,21 25.5,15,20.25,15 15,15,15,21 15,100 0,100',
    inlay: [
      '7.5,93 7.5,20 7.5,7,20,7 33,7,33,20 33,93',
      '33,20 33,7,46,7 58.5,7,58.5,20 58.5,93',
    ],
  },
  O: {
    width: 44,
    outline: '22,0 44,0,44,21 44,79 44,100,22,100 0,100,0,79 0,21 0,0,22,0',
    holes: [
      '22,15 16,15,16,22 16,78 16,85,22,85 28,85,28,78 28,22 28,15,22,15',
    ],
    inlay: [
      '22,7.5 36,7.5,36,21 36,79 36,92.5,22,92.5 8,92.5,8,79 8,21 8,7.5,22,7.5',
    ],
  },
  B: {
    width: 43,
    outline:
      '0,0 24,0 42,0,42,18 42,36 42,45,35,49 43,53,43,63 43,81 43,100,24,100 0,100',
    holes: [
      '15,15 15,42 21,42 27,42,27,36 27,21 27,15,21,15',
      '15,57 15,85 22,85 28,85,28,79 28,63 28,57,22,57',
    ],
    inlay: [
      '7.5,49.5 7.5,7.5 23,7.5 34.5,7.5,34.5,19 34.5,36 34.5,49.5,22,49.5 7.5,49.5 7.5,92.5 24,92.5 35.5,92.5,35.5,81 35.5,63 35.5,49.5,22,49.5',
    ],
  },
  E: {
    width: 32,
    outline:
      '32,0 32,15 21,15 15,15,15,21 15,42 31,42 31,57 15,57 15,85 32,85 32,100 0,100 0,18 0,0,18,0',
    inlay: [
      '26,7.5 20,7.5 7.5,7.5,7.5,20 7.5,92.5 26,92.5',
      '7.5,49.5 25,49.5',
    ],
  },
  A: {
    width: 42,
    outline: '0,100 0,21 0,0,21,0 42,0,42,21 42,100 27,100 27,57 15,57 15,100',
    holes: ['15,42 27,42 27,21 27,15,21,15 15,15,15,21'],
    inlay: [
      '7.5,93 7.5,21 7.5,7.5,21,7.5 34.5,7.5,34.5,21 34.5,93',
      '7.5,49.5 34.5,49.5',
    ],
  },
  C: {
    width: 32,
    outline:
      '32,0 32,15 21,15 15,15,15,21 15,79 15,85,21,85 32,85 32,100 19,100 0,100,0,81 0,19 0,0,19,0',
    inlay: ['26,7.5 19,7.5 7.5,7.5,7.5,20 7.5,80 7.5,92.5,19,92.5 26,92.5'],
  },
  H: {
    width: 42,
    outline:
      '0,0 15,0 15,42 27,42 27,0 42,0 42,100 27,100 27,57 15,57 15,100 0,100',
    inlay: ['7.5,7 7.5,93', '34.5,7 34.5,93', '7.5,49.5 34.5,49.5'],
  },
}

function trace(points, path = new T.Path()) {
  points.split(' ').forEach((point, i) => {
    const [x, y, endX, endY] = point.split(',').map(Number)
    if (!i) path.moveTo(x, 100 - y)
    else if (endX === undefined) path.lineTo(x, 100 - y)
    else path.quadraticCurveTo(x, 100 - y, endX, 100 - endY)
  })
  return path
}

const cap = 2.134,
  foot = 0.022,
  trim = 2.35,
  gap = 17,
  halfDepth = 0.21
const sy = (cap - foot) / (100 + 2 * trim)
const halfFace = halfDepth - 0.013
const body = new T.MeshStandardMaterial({
  vertexColors: true,
  roughness: 0.36,
  metalness: 0.26,
  side: T.DoubleSide,
})
const claret = 0xa43037
const leds = [0x69ccff, 0xd287ff, 0xff86c5, 0xd687ff]
const samples = 6

// A constant-width enamel line follows each bend in the diffuser.
function stripe(batch, points, at) {
  const path = trace(points).getPoints(samples)
  let prev
  for (let i = 0; i < path.length; i++) {
    const p = path[i],
      t = path[i + 1] || p,
      s = path[i - 1] || p
    const before = p.clone().sub(s).normalize(),
      after = t.clone().sub(p).normalize()
    const n = before.clone().add(after).normalize()
    const f = 1.26 / Math.max(0.7, n.dot(i ? before : after))
    const edge = [-f, f].map((w) =>
      at(p.x + n.y * w, p.y - n.x * w, halfDepth + 0.003),
    )
    if (prev) batch.quad(prev[0], prev[1], edge[1], edge[0], claret)
    prev = edge
  }
}

function channel(frame, faces, glyph, at, light) {
  const shape = trace(glyph.outline, new T.Shape())
  for (const hole of glyph.holes || []) shape.holes.push(trace(hole))
  const geo = new T.ExtrudeGeometry(shape, {
    depth: 2 * halfFace,
    bevelSize: trim,
    bevelThickness: halfDepth - halfFace,
    bevelSegments: 2,
    curveSegments: samples,
  })
  const p = geo.attributes.position
  const vertex = (i) => at(p.getX(i), p.getY(i), p.getZ(i) - halfFace)
  for (let i = 0; i < p.count; i += 3) {
    const a = vertex(i),
      b = vertex(i + 1),
      c = vertex(i + 2)
    const cap = i < geo.groups[0].count
    if (cap && a[2] < 0) faces.tri(a, b, c, light)
    else frame.tri(a, b, c, cap ? 0x952730 : claret)
  }
  geo.dispose()
  for (const points of glyph.inlay) stripe(frame, points, at)

  // Flush dark shoe, removable service hatch and four captive screws on the
  // back. No continuous plinth across the openings between letters.
  const shoe = glyph.shoe ?? glyph.width,
    anchor = at(glyph.center ?? shoe / 2, 0, 0)[0]
  const span = Math.abs(at(shoe, 0, 0)[0] - at(0, 0, 0)[0])
  frame.box(anchor, foot / 2, 0, span, foot, 0.32, 0x3c2828)
  const x = at(glyph.hatch ?? 7.5, 0, 0)[0],
    scale = Math.min(1, span / shoe / 0.022)
  frame.box(x, 0.45, 0.212, 0.204 * scale, 0.282, 0.006, 0x681e25)
  frame.box(x, 0.45, 0.216, 0.194 * scale, 0.272, 0.004, claret)
  for (const dx of [-0.082, 0.082])
    for (const y of [0.331, 0.569]) {
      frame.box(x + dx * scale, y, 0.219, 0.014 * scale, 0.014, 0.002, 0xc1a69c)
    }
}

// Soft pavement spill from each case. No new light/shadow passes.
function glow(spill, x, y, width, color) {
  const ring = (u, a) => [
    x + Math.cos(a) * (width / 2 + 0.65) * u,
    0.012,
    y - Math.sin(a) * 1.42 * u,
  ]
  for (let i = 0; i < 20; i++) {
    const a = (tau * i) / 20,
      b = (tau * (i + 1)) / 20
    spill.tri(ring(0, 0), ring(1, a), ring(1, b), color)
    spill.c.fill(0, spill.c.length - 6)
  }
}

export function plazaLetters(group, { title, width = 13 }) {
  const text = title.trim().toUpperCase().replace(/\s+/g, ' ')
  if (
    !text ||
    [...text].some((ch) => ch !== ' ' && !glyphs[ch]) ||
    !Number.isFinite(width) ||
    width <= 0
  ) {
    throw new Error('Invalid channel letter layout: ' + title)
  }
  const frame = new Batch(),
    faces = new Batch(),
    spill = new Batch()
  const lengths = [...text].map((ch) => glyphs[ch]?.width ?? 15)
  const sx =
    width / (lengths.reduce((sum, n) => sum + n + gap, 0) - gap + 2 * trim)
  let cursor = trim,
    index = 0
  for (const ch of text) {
    const glyph = glyphs[ch]
    if (glyph) {
      // Looking from −Z towards +Z, screen right is local −X.
      const at = (x, y, z) => [
        width / 2 - (cursor + x) * sx,
        foot + (y + trim) * sy,
        -z,
      ]
      const light = leds[index++ % leds.length]
      channel(frame, faces, glyph, at, light)
      glow(spill, at(glyph.width / 2, 0, 0)[0], -0.46, glyph.width * sx, light)
    }
    cursor += (glyph?.width ?? 15) + gap
  }
  frame.mesh(group, body).name = 'Channel letters · enamel'
  const diffuser = new T.MeshBasicMaterial({
    vertexColors: true,
    toneMapped: false,
  })
  const panels = faces.mesh(group, diffuser, false)
  panels.name = 'Channel letters · diffusers'
  const emission = new T.MeshBasicMaterial({
    vertexColors: true,
    depthWrite: false,
    transparent: true,
    blending: T.AdditiveBlending,
  })
  const ground = spill.mesh(group, emission, false)
  ground.name = 'Channel letters · reflected light'
  ground.raycast = () => {}
  const day = new T.Color(0xf96879),
    night = new T.Color(0xffffff)
  const hues = panels.geometry.attributes.color
  const original = hues.array.slice()
  const energy = Float32Array.from({ length: hues.count }, (_, i) => {
    const y = panels.geometry.attributes.position.getY(i) / cap
    return 0.86 + 0.14 * y
  })
  const hue = new T.Color()
  let prior
  const update = (hour) => {
    const f =
      1 -
      T.MathUtils.smoothstep(hour, 5.5, 6.8) +
      T.MathUtils.smoothstep(hour, 17.3, 18.9)
    if (f === prior) return
    prior = f
    for (let i = 0; i < hues.count; i++) {
      hue
        .fromArray(original, i * 3)
        .lerp(day, (1 - f) * (0.16 + 0.78 * f))
        .lerp(night, 0.045)
        .multiplyScalar(energy[i])
      hues.setXYZ(i, hue.r, hue.g, hue.b)
    }
    hues.needsUpdate = true
    ground.visible = f > 0.01
    emission.opacity = 0.34 * f
  }
  update(12)
  return update
}
