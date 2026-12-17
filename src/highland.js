// Road chainage is measured in metres on the existing horizontal alignment.
// Datum, lane centres, rails and terrain are shared by rendering and simulation.
import cfg from './builder/bigSur.json' with { type: 'json' }
import pack from './data/highland.json' with { type: 'json' }
import { nearestVista } from './stops.js'
import { nearestPad } from './lodges.js'
import relief from './data/relief.json' with { type: 'json' }
import bluffs from './data/bluffs.json' with { type: 'json' }
import { reliefGrid } from './reliefGrid.js'
const mix = (a, b, t) => a + (b - a) * t
function ease(t) {
  t = Math.max(0, Math.min(1, t))
  return t * t * (3 - 2 * t)
}
export function corridor(
  config,
  data,
  stop = nearestPad,
  vista = nearestVista,
  routeHeight,
  survey,
) {
  const {
    span: [start, end],
    lane,
    shoulder,
    blend,
  } = config
  const { step, tiles, profile, access, bridges, buildings } = data
  if (
    data.id !== config.id ||
    data.version !== 1 ||
    step * (profile.length - 1) !== end - start ||
    !(lane > 2.5 && shoulder > 0 && blend > 0)
  )
    throw Error('Invalid highway pack')
  const strength = (s) => ease(Math.min(s - start, end - s) / blend)
  const active = (s, pad = 0) => s > start - pad && s < end + pad
  const width = (s) => mix(6.38, lane + shoulder, strength(s))
  const centre = (s, w = 4.37) => mix(w, lane * 0.5 + 0.07, strength(s))
  // A standalone corridor uses its own datum. On a connected drive, the
  // same continuous profile must drive the road, its cuts and its guardrails.
  const standalone =
    !routeHeight &&
    roadBed(
      {
        profile: profile.map((y) => y * 2),
        length: end - start,
        spacing: step,
      },
      [],
      (u) =>
        Math.abs(stop(start + u) - start - u) < 58 || !!vista(start + u, 58),
    )
  const height =
    routeHeight || ((s) => (s < start || s > end ? 0 : standalone(s - start)))
  const grade = (s) => (height(s + 6) - height(s - 6)) / 12
  const value = (i, j) =>
    tiles[(i >> 4) + ':' + (j >> 4)]?.[(i & 15) + 16 * (j & 15)] ?? -10
  function baseTerrain(x, z) {
    const a = x / step,
      b = z / step,
      i = Math.floor(a),
      j = Math.floor(b)
    const pair = (k) => mix(value(i, k) >> 1, value(i + 1, k) >> 1, a - i)
    return mix(pair(j), pair(j + 1), b - j)
  }
  const terrain = survey
    ? (x, z) => survey.height(x, z, baseTerrain(x, z))
    : baseTerrain
  const forest = (x, z) => value(Math.round(x / step), Math.round(z / step)) & 1
  const bridge = (s) => bridges.find(([a, b]) => s >= a && s < b)
  const entrances = new Map()
  for (const row of access)
    for (
      let k = Math.floor((row[0] - 16) / 6);
      k <= Math.floor((row[0] + 16) / 6);
      k++
    )
      entrances.set(k * 2 + (row[1] > 0 ? 1 : 0), row)
  const entrance = (s, side) =>
    entrances.get(Math.floor(s / 6) * 2 + (side > 0 ? 1 : 0))
  function bay(s, side) {
    return side > 0 ? Math.abs(s - stop(s)) < 32 : !!vista(s, 32)
  }
  function guard(s, side) {
    const t = Math.floor(s / 6) * 6 + 3
    return !bay(t, side) && (!!bridge(t) || (side < 0 && !entrance(t, side)))
  }
  function surface(x, z, q, legacy, factor = strength(q.s)) {
    const s = q.s,
      d = q.d,
      h = height(s)
    if (!factor) return legacy
    let apron = 12
    if (q.side > 0) apron += 25 * ease((54 - Math.abs(stop(s) - s)) / 24)
    else {
      const v = vista(s, 245)
      if (v) {
        const offset = Math.abs(v.s - s)
        // Preserve the 18 m deep boardwalk and its 23 m tapered parking
        // bay. Outside the pad let the measured ravine meet the approach.
        // Broader trail clearings retain their original flat footprint.
        const extra =
          (v.bluff ? 75 : 21) * ease((245 - offset) / (v.bluff ? 70 : 190))
        apron +=
          v.bluff || v.trail || !survey
            ? extra
            : mix(extra, 8.75 * ease((37 - offset) / 18), survey.blend(x, z))
      }
    }
    const span = bridge(s)
    let drop = span ? Math.min(1, (s - span[0]) / 16, (span[1] - s) / 16) : 0
    if (drop) {
      // A pullout beside the abutment needs a level shoulder, yet a hard
      // switch at its last metre created a wall across half the canyon.
      const away = (pad) =>
        pad == null ? 1 : ease((Math.abs(pad - s) - 32) / 22)
      drop *= mix(
        away(vista(s, 54)?.s),
        away(stop(s)),
        ease((q.side * d + 6) / 12),
      )
    }
    const y = terrain(x, z)
    const bed = mix(h - 0.22, Math.min(h - 2, y), drop)
    const terrainBlend = ease((d - apron) / 25)
    const near = mix(legacy, h - 0.22, ease((apron + 10 - d) / 10))
    return mix(near, mix(bed, y, terrainBlend), factor)
  }
  // Tile number in the atlas is ordered numerically by x, then z.
  const blocks = Object.keys(tiles)
    .map((key) => key.split(':').map(Number))
    .sort(([a, b], [c, d]) => a - c || b - d)
  const atlas = new Map(blocks.map(([i, j], k) => [i + ':' + j, k]))
  function textureFrame(x, z) {
    const i = Math.floor(x / 320),
      j = Math.floor(z / 320)
    const k = atlas.get(i + ':' + j)
    if (k === undefined) return null
    const columns = 42,
      stride = 33
    const w = columns * stride,
      h = Math.ceil(blocks.length / columns) * stride
    return [
      ((k % columns) * stride + 0.5 + (x - i * 320) / 10) / w,
      1 - (Math.floor(k / columns) * stride + 0.5 + (z - j * 320) / 10) / h,
      0.1 / w,
      -0.1 / h,
    ]
  }
  return {
    textureFrame,
    active,
    strength,
    width,
    centre,
    height,
    grade,
    terrain,
    baseTerrain,
    survey,
    forest,
    bridge,
    entrance,
    bay,
    guard,
    surface,
    buildings,
  }
}
import { roadBed } from './roadSurvey.js'
import { alignDeck } from './alignment.js'
import refined from './data/refined.json' with { type: 'json' }
import profile from './data/coastal.json' with { type: 'json' }
import region from './builder/passage.json' with { type: 'json' }
import { parks } from './reserves.js'
const deck = roadBed(
  alignDeck(profile, refined),
  [...region.flat, ...parks.map((r) => [r.station - 1100, r.station + 1100])],
  (s) => Math.abs(s - nearestPad(s)) < 58 || !!nearestVista(s, 58),
  {
    start: cfg.span[0],
    end: cfg.span[1],
    step: pack.step,
    blend: cfg.blend,
    heights: pack.profile,
  },
)
if (relief.corridor !== cfg.id || relief.version !== 1)
  throw Error('Unknown highland survey')
export const ridge = corridor(
  cfg,
  pack,
  nearestPad,
  nearestVista,
  deck,
  reliefGrid(
    { ...bluffs, sites: [...bluffs.sites, ...relief.sites] },
    region.id,
  ),
)
export const highlandStart = cfg.preview
