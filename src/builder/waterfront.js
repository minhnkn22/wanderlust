import { picnicSeats, picnicSize } from './picnic.js'
// Survey coordinates stay in metres. Only the adapter resolves map node IDs,
// road elevations and menu items. Same frames for render, movement and chart.
import { worldAt, localAt } from '../boarding.js'
import { layoutLink } from './waterfrontLink.js'
import { wharfWidth, wharfOffset } from './wharf.js'
import { plazaGardenSeats } from './gardenSeats.js'
const clamp = (x, a, b) => Math.min(b, Math.max(a, x))
const frame = (base, x, z, angle = 0) => ({
  ...worldAt(base, x, z),
  angle: base.angle + angle,
})
export function layoutWaterfront(data, anchor, menu) {
  const {
    level,
    plaza: [left, start, right, end],
    landing: [half, apron],
    spec,
    alley,
  } = data
  if (!(
    left < 0 &&
    right > 0 &&
    end > start &&
    start > 10 &&
    alley > 2 &&
    half > spec.width / 2 &&
    spec.length > data.strand
  ))
    throw Error('Invalid waterfront geometry for ' + data.id)
  const street = {
    ...anchor,
    ...(data.link
      ? { ...worldAt(anchor, ...data.link.origin), y: level - 0.15 }
      : {}),
    angle: anchor.angle + data.angle,
  }
  const deck = frame(anchor, ...data.deck)
  const point = (x, z) => worldAt(street, x, z)
  const pier = (x, z) => worldAt(deck, x + wharfOffset(spec, z), z)
  const link =
    data.link && layoutLink(data.link, anchor, { ...point(0, 2), y: level })
  const boardwalk = data.boardwalk && {
    ...data.boardwalk,
    ...frame(street, data.boardwalk.u, data.boardwalk.v),
  }

  const grade = (v) =>
    level + (street.y + 0.15 - level) * clamp((start - v) / (start - 10), 0, 1)
  const letters = {
    ...data.letters,
    ...frame(deck, data.letters.x, data.letters.z),
  }
  const gardens = data.gardens.map(([u, v, width, length], i) => ({
    ...frame(street, u, v),
    width,
    length,
    seed: 387 + i * 59,
  }))
  const shades = data.shades.map(([x, z]) => frame(deck, x, z))
  const collision = []
  const seats = []
  const obstacle = (q, w, d) => collision.push({ q, w: w / 2, d: d / 2 })
  const chair = (f, { x, z, angle }, bench) => {
    const q = frame(f, x, z, angle)
    seats.push({ ...q, pier: true, sunset: true, cam: q.angle + 1.04 })
    if (bench) obstacle(q, 2.06, 0.61)
  }
  obstacle(letters, letters.width, 0.48)
  shades.forEach((q) => obstacle(q, 0.5, 0.5))
  for (const g of gardens) {
    obstacle(g, g.width, g.length)
    for (const s of plazaGardenSeats(g)) chair(g, s, false)
  }
  for (const h of spec.halls ?? []) {
    // A rigid footprint requires a straight section of deck.
    const lo = h.z - h.length / 2,
      hi = h.z + h.length / 2
    if (
      !(h.width > 2 && h.length > 2 && h.height > 3.4) ||
      [
        lo,
        hi,
        ...(spec.profile ?? []).map(([z]) => z).filter((z) => lo < z && z < hi),
      ].some(
        (z) =>
          wharfWidth(spec, z) / 2 < Math.abs(h.x) + h.width / 2 + 0.8 ||
          wharfOffset(spec, z) !== wharfOffset(spec, h.z),
      )
    )
      throw Error('Invalid waterfront hall at ' + h.z)
    obstacle(
      frame(deck, h.x + wharfOffset(spec, h.z), h.z),
      h.width + 0.1,
      h.length + 0.1,
    )
  }
  for (const b of spec.benches) chair(deck, b, true)
  for (const table of spec.picnics || []) {
    const base = frame(deck, table.x, table.z, table.angle || 0)
    obstacle(base, picnicSize.width, picnicSize.length)
    for (const [i, b] of picnicSeats().entries()) {
      if (table.guests?.includes(i)) continue
      chair(base, b, false)
      seats.at(-1).picnic = true
    }
  }
  for (const rod of spec.fishing || []) {
    const x = rod.side * (wharfWidth(spec, rod.z) / 2 - 0.21)
    obstacle(frame(deck, x, rod.z - 0.43), 0.45, 1.26)
  }
  const vendors = data.vendors.map((v, i) => {
    const q = frame(deck, v.x, v.z, Math.PI / 2)
    obstacle(q, 6.64, 2.8)
    const dishes = v.offer.map((id) => menu.find((r) => r.id === id))
    if (!dishes.every(Boolean)) throw Error('Missing menu at ' + v.name)
    return {
      ...v,
      ...q,
      uid: data.id + '-kiosk-' + i,
      kiosk: true,
      menu: dishes,
      window: worldAt(q, 0, 2.04),
    }
  })
  const lamps = []
  function lamp(u, v, angle) {
    const q = frame(street, u, v, angle)
    if (v > end - 3 && Math.abs(localAt(deck, q)[0]) < half + 1) return
    if (
      gardens.some((g) => {
        const [x, z] = localAt(g, q)
        return (
          Math.abs(x) < g.width / 2 + 0.3 && Math.abs(z) < g.length / 2 + 0.3
        )
      })
    )
      return
    obstacle(q, 0.42, 0.42)
    lamps.push({ x: u, y: grade(v) - level, z: v, angle })
  }
  for (const side of [-1, 1]) {
    for (let v = 16; v < start; v += 14)
      lamp(side * (alley / 2 - 1.03), v, side === 1 ? Math.PI : 0)
    for (let u = left + 4; u < right; u += data.lampSpacing || 16)
      lamp(
        u,
        side === 1 ? start + 5 : end - 2,
        side === 1 ? -Math.PI / 2 : Math.PI / 2,
      )
  }
  const walk = data.walk.map(([x, z]) => point(x, z))
  // Keep even long city blocks inside the pedestrian planner's direct
  // sweep radius. Existing promenade waypoints are preserved exactly.
  function legs(points) {
    const path = []
    for (let i = 1; i < points.length; i++) {
      const a = points[i - 1],
        b = points[i]
      const n = Math.ceil(Math.hypot(b.x - a.x, b.z - a.z) / 38)
      for (let j = 0; j < n; j++)
        path.push({
          x: a.x + ((b.x - a.x) * j) / n,
          z: a.z + ((b.z - a.z) * j) / n,
        })
    }
    const { x, z } = points.at(-1)
    return [...path, { x, z }]
  }
  if (link) walk.unshift(...legs(link.points))
  const parkPath =
    boardwalk && legs(boardwalk.path.map(([u, v]) => point(u, v)))
  const fork =
    parkPath &&
    walk.findIndex(
      (p) => Math.abs(localAt(street, p)[1] - boardwalk.path[0][1]) < 0.1,
    )
  if (parkPath && fork < 0) throw Error('Boardwalk needs a promenade junction')
  const parkRoute = parkPath ? [...walk.slice(0, fork + 1), ...parkPath] : null
  const parkStop = parkRoute?.findIndex(
    (p) => Math.abs(localAt(street, p)[0] - boardwalk.u) < 0.1,
  )
  if (parkRoute && parkStop < 0) throw Error('Missing boardwalk stop')
  for (const z of [-31, -11, 4]) walk.push(pier(0, z))
  for (let z = 23; z < spec.length - 6; z += 20) walk.push(pier(0, z))
  walk.push(pier(0, spec.length - 2))
  function trace(walk, p, back) {
    let dist = Infinity,
      index = 0
    for (let i = 0; i < walk.length - 1; i++) {
      const a = walk[i],
        dx = walk[i + 1].x - a.x,
        dz = walk[i + 1].z - a.z
      const t = clamp(
        ((p.x - a.x) * dx + (p.z - a.z) * dz) / (dx * dx + dz * dz),
        0,
        1,
      )
      const gap = Math.hypot(p.x - a.x - t * dx, p.z - a.z - t * dz)
      if (gap < dist) {
        dist = gap
        index = i + t
      }
    }
    return back
      ? walk.slice(0, Math.floor(index) + 1).reverse()
      : walk.slice(Math.ceil(index))
  }
  function route(p, back) {
    if (!parkPath) return trace(walk, p, back)
    const [u, v] = localAt(street, p)
    const east = u > 20 && v > start && v < end
    if (back === 'park') {
      if (east && u > boardwalk.u)
        return trace(parkRoute.slice(parkStop), p, true)
      if (v > boardwalk.path[0][1] && !east)
        return [
          ...trace(walk.slice(fork), p, true),
          ...parkRoute.slice(fork + 1, parkStop + 1),
        ]
      return trace(parkRoute.slice(0, parkStop + 1), p, false)
    }
    if (!east) return trace(walk, p, back)
    return back
      ? trace(parkRoute, p, true)
      : [...trace(parkRoute.slice(fork), p, true), ...walk.slice(fork + 1)]
  }
  const blocks = (p, r) =>
    collision.some(({ q, w, d }) => {
      if (Math.abs(p.x - q.x) > w + d + r || Math.abs(p.z - q.z) > w + d + r)
        return false
      const [x, z] = localAt(q, p)
      return Math.abs(x) < w + r && Math.abs(z) < d + r
    })
  function at(p) {
    const [u, v] = localAt(street, p)
    const lane = v < 2 && link?.locate(p)
    if (v < 2 && !lane) return
    const [raw, z] = localAt(deck, p)
    const x = raw - wharfOffset(spec, z)
    const wood =
      z >= 0 && z < spec.length && Math.abs(x) < wharfWidth(spec, z) / 2
    const inPlaza = (r) =>
      (u > left + r && u < right - r && v > start + r && v < end - r) ||
      (Math.abs(x) < half - r && z > -apron + r && z <= -r) ||
      (Math.abs(u) < alley / 2 - r && v < start + 2)
    const inside = (r) =>
      lane
        ? lane.station === 0 || lane.distance < link.half - r
        : v >= 2 &&
          (inPlaza(r) ||
            (z >= -1 &&
              z < spec.length - r &&
              Math.abs(x) < wharfWidth(spec, Math.max(z, 0)) / 2 - r * 1.46))
    if (!inside(0)) return
    return {
      site,
      u,
      v,
      x,
      z,
      wood,
      lane,
      shop: site.shops?.find((q) => q.contains(p)),
      height: lane ? lane.height : grade(v),
      volume: lane ? 0.04 : clamp((z + 105) / (105 + data.strand), 0.04, 1),
      pass: (r) =>
        inside(r) &&
        !blocks(p, r) &&
        !site.park?.blocks(p, r) &&
        !site.shops?.some((q) => !q.pass(p, r)),
      seat: () => {
        let closest = 1.52,
          result
        for (const q of seats) {
          const d = Math.hypot(q.x - p.x, q.z - p.z)
          if (d < closest) {
            result = q
            closest = d
          }
        }
        return result
      },
      vendor: () =>
        vendors.find(
          (q) => Math.hypot(p.x - q.window.x, p.z - q.window.z) < 1.62,
        ),
      cast:
        wood &&
        z > data.strand + 7 &&
        wharfWidth(spec, z) / 2 - Math.abs(x) < 2.6
          ? deck.angle - (Math.sign(x) * Math.PI) / 2
          : null,
    }
  }
  const site = {
    ...data,
    lamps,
    link,
    boardwalk,
    parkPath,
    streetName: data.street,
    s: anchor.s,
    street,
    deck,
    letters,
    shades,
    gardens,
    vendors,
    seats,
    walk,
    route,
    at,
    grade,
    point,
    pier,
  }
  return site
}
