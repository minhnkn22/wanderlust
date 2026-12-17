// Station metres, +x inland, +z towards the beginning of the drive.
// A motor lodge has its own driveway. It never doubles as a fuel station.
import content from './builder/motorLodges.json' with { type: 'json' }
import { nearestStop } from './serviceLayout.js'
import { localAt, worldAt } from './boarding.js'

export function compileLodges({ version, sites, palettes }) {
  if (version !== 1 || !sites.length) throw Error('Invalid motor lodge pack')
  const ids = new Set()
  const sorted = [...sites].sort((a, b) => a[2] - b[2])
  return sorted.map(([key, name, s, palette], i) => {
    if (
      !/^[a-z0-9-]+$/.test(key) ||
      !name ||
      ids.has(key) ||
      !Number.isInteger(s) ||
      s < 600 ||
      s % 6 ||
      (i && s - sorted[i - 1][2] < 180) ||
      Math.abs(s - nearestStop(s)) < 180 ||
      palettes[palette]?.length !== 3 ||
      !palettes[palette].every((v) => /^#[a-f0-9]{6}$/i.test(v))
    )
      throw Error('Invalid motor lodge ' + key)
    ids.add(key)
    return {
      uid: 'lodge/' + key,
      name,
      s,
      palette: palettes[palette],
      lodge: true,
      service: true,
    }
  })
}
export const lodges = compileLodges(content)
export function nearestLodge(s) {
  let lo = 0,
    hi = lodges.length - 1
  while (lo < hi) {
    const mid = (lo + hi) >> 1
    if (s > (lodges[mid].s + lodges[mid + 1].s) * 0.5) lo = mid + 1
    else hi = mid
  }
  return lodges[lo]
}
// Both pads need a level grade, clear approach and displaced ground cover.
export function nearestPad(s) {
  const pump = nearestStop(s),
    motel = nearestLodge(s).s
  return Math.abs(pump - s) < Math.abs(motel - s) ? pump : motel
}

export const lodgePlan = {
  entry: [14, 0],
  desk: [17.7, 0],
  room: [14, 5],
  bed: [17.7, 5],
  front: 15,
  rear: 21.7,
  half: 12.5,
  opening: 1.05,
  counter: [19, 0, 0.9, 3.1],
  mattress: [19.84, 5, 2.35, 1.93],
  pylon: [11.6, 13.65, 0.4, 0.4],
}
export function lodgePoint(a, [u, v]) {
  return worldAt(a, u, v)
}
export function lodgeAt(p, a) {
  const [x, z] = localAt(a, p)
  for (const key of ['desk', 'bed']) {
    const [u, v] = lodgePlan[key]
    if (Math.hypot(x - u, z - v) < 1.3) return key
  }
  return null
}

function padPosition(p, along) {
  const site = nearestLodge(p.s)
  return Math.abs(site.s - p.s) < 22 ? localAt(along(site.s), p) : null
}
export function lodgeInside(p, along) {
  const loc = padPosition(p, along)
  return (
    !!loc &&
    loc[0] > lodgePlan.front &&
    loc[0] < lodgePlan.rear &&
    Math.abs(loc[1]) < lodgePlan.half
  )
}
export function lodgeFloor(p, along, ground = 0) {
  const loc = padPosition(p, along)
  if (!loc) return
  const [x, z] = loc
  if (x < 4 || x > 23 || Math.abs(z) > 16) return
  // Blend to the unpaved shoulder over one metre at the outer edge.
  const skirt = Math.max(x - 22, Math.abs(z) - 15, 0)
  if (skirt > 0) return skirt * ground
  const rise = Math.min(
    1,
    Math.max(0, (x - 12.7) / 0.3),
    Math.max(0, (13.3 - Math.abs(z)) / 0.3),
  )
  return 0.05 * rise
}
export function blockedLodge(x, z, s, r, along) {
  const loc = padPosition({ x, z, s }, along)
  if (!loc) return false
  const [u, v] = loc
  const hit = ([a, b, w, d]) =>
    Math.abs(u - a) < w / 2 + r && Math.abs(v - b) < d / 2 + r
  const { front, rear, half, opening, pylon, counter, mattress } = lodgePlan
  if (hit(pylon)) return true
  if (r > 0.5) return u > 13 - r && Math.abs(v) < half + 0.5 + r
  if (u < front - 0.1 - r || u > rear + 0.1 + r || Math.abs(v) > half + 0.1 + r)
    return false
  const offset = Math.min(
    Math.abs(v - lodgePlan.entry[1]),
    Math.abs(v - lodgePlan.room[1]),
  )
  if (offset > 2.4 - r || u > rear - 0.1 - r) return true
  if (u < front + 0.1 + r && offset > opening - r) return true
  return (
    hit(counter) ||
    hit(mattress) ||
    (v < 2.5 && u > 19 - r) ||
    (v > 2.5 && u > 18.68 - r && offset > 1.15 - r)
  )
}
