import { localIndex } from './blockGraph.js'
import { openNow, onShift } from './localLife.js'
import pack from './builder/coffeehouses.json' with { type: 'json' }
import region from './builder/malibu.json' with { type: 'json' }
import { layoutCoffee } from './builder/coffeehouses.js'
import { townLots } from './townBlocks.js'
import { townNodes, offshoot } from './townNetwork.js'
import { ridge } from './highland.js'
import { project } from './drivePath.js'

if (pack.version !== 1) throw Error('Unsupported coffeehouse layout')
export const coffeeStops = pack.venues.map((venue) => {
  const lot = townLots.find((l) => l.id === venue.lot)
  if (!lot) throw Error('Missing coffeehouse lot ' + venue.lot)
  const v = layoutCoffee(lot, pack.room, venue, region.terrace.menu)
  let best
  for (const n of townNodes) {
    if (Math.abs(n.s - lot.s) > 240) continue
    for (const a of n.arms) {
      const [d, u] = offshoot(n, a, v.x, v.z)
      if (d < 10 || d > a.length + 1) continue
      const diff = Math.abs(u) - a.width / 2
      const alignment = -(a.dz * v.face.s + a.dx * v.face.c) * Math.sign(u)
      if (diff < 0.6 || diff > 21 || alignment < 0.65) continue
      if (!best || diff < best.diff) best = { n, a, d, u, diff, alignment }
    }
  }
  if (!best) throw Error('No accessible street for ' + v.name)
  const { n, a, d, u, diff, alignment } = best
  const s = project(v.x, v.z, n.s, 115).s
  const y = ridge.height(s) + 0.148
  const skew = Math.sign(u) * (a.dx * v.face.s - a.dz * v.face.c)
  const apron = Math.max(1, (diff - 1.86) / alignment)
  // Align the outer edge to the sidewalk, including oblique storefronts.
  const depthAt = (offset) => Math.max(0.9, apron + (offset * skew) / alignment)
  const stop = {
    ...v,
    s,
    y,
    street: a.name,
    approach: { n, a, d, u },
    apron,
    depthAt,
  }
  const guest = venue.regular
  if (guest) {
    const [from, until] = guest.hours
    const local = {
      ...guest,
      id: v.uid + '/guest',
      schedule: [
        { at: v.id, from, until, seat: guest.seat, laptop: guest.laptop },
      ],
    }
    stop.locals = [local]
  }
  return stop
})
export const coffeeLots = new Set(coffeeStops.map((v) => v.lot))
export const coffeeByLot = new Map(coffeeStops.map((v) => [v.lot, v]))
// Same index as streets and parcels. Avoid a scan of the region on every
// footstep, camera probe and terrain vertex.
const nearDoors = localIndex(coffeeStops, (v) => [v.x, v.z, v.x, v.z], 44)
export function coffeeAt(x, z, extra = 0) {
  for (const v of extra > 22 ? coffeeStops : nearDoors(x, z)) {
    if (Math.abs(x - v.x) > 19 + extra || Math.abs(z - v.z) > 19 + extra)
      continue
    const p = v.local(x, z)
    if (
      Math.abs(p.u) > 4.02 + extra ||
      p.v < -7.02 - extra ||
      p.v > 0.02 + extra
    )
      continue
    return { shop: v, ...p }
  }
}

export const coffeeByUid = new Map(coffeeStops.map((v) => [v.uid, v]))
export function coffeeFloor(x, z) {
  const at = coffeeAt(x, z, 12)
  if (at && Math.abs(at.u) <= 4 && at.v >= -7 && at.v <= at.shop.depthAt(at.u))
    return at.shop.y
}
export function coffeeMix(x, z) {
  const a = coffeeAt(x, z, 4)
  if (!a || a.v < -7 || Math.abs(a.u) > 4) return 0
  return (
    Math.max(0, Math.min(1, 0.52 - a.v * (a.v < 0 ? 0.38 : 0.13))) *
    Math.min(1, (4 - Math.abs(a.u)) * 0.95)
  )
}

// Reserve the entry from wall to kerb when furnishing a sidewalk.
export function entryClearance(x, z) {
  const q = coffeeAt(x, z, 17)
  return (
    !!q && Math.abs(q.u) < 3.42 && q.v >= 0 && q.v < q.shop.depthAt(q.u) + 2.05
  )
}

export function residentChair(shop, hour) {
  const guest = shop.locals?.[0]
  const shift = guest && onShift(guest, hour)
  if (shift && openNow(shop, hour)) return shop.seats[shift.seat]
}
