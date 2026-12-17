// The driving planner owns the turn and the bay. These paths start on
// the driver's side and share the very same entrances as the manual walk.
import { localAt, worldAt, landing } from './boarding.js'
import { strandRoute, strandOut, strandAt } from './strandWalk.js'
import { arrivalWalk } from './arrival.js'
export const gap = (p, q) => Math.hypot(p.x - q.x, p.z - q.z)
const nearest = (points, p) =>
  points.reduce((a, b) => (gap(p, a) < gap(p, b) ? a : b))
export function portGoal(site) {
  return { id: 'route', s: site.approach.n.s, wharf: site.id, name: site.name }
}
export function seafrontInn(shop, p) {
  if (shop?.kind !== 'hotel') return
  const at =
    gap(p, shop.desk) < 1.55 ? 'desk' : gap(p, shop.bed) < 1.65 ? 'bed' : null
  return { v: shop, at }
}
export function promenadePlan(site, p, bay, walkable, goal) {
  const path = [],
    back = goal === 'car',
    end = goal === 'pier'
  const venue = site.shops.find(
    (v) => v.kind === goal || (goal === 'bed' && v.bed),
  )
  const ride = site.park?.rides.find((r) => r.id === goal)
  const sand = strandAt(p)
  const here = !sand && site.at(p)
  const room = here?.shop
  let current = p
  const add = (...points) => {
    for (const q of points) {
      // Short chunks give the local planner room to detour round a planter.
      const from = current
      const count = Math.ceil(gap(current, q) / 38)
      for (let i = 1; i < count; i++)
        path.push({
          x: from.x + ((q.x - from.x) * i) / count,
          z: from.z + ((q.z - from.z) * i) / count,
        })
      path.push(q)
      current = q
    }
  }
  if (room) {
    if (room.bed && room.local(p)[0] > 2.6) add(room.at(3.39, -3.19))
    add(room.interior, room.at(0, 2.6))
  }
  if (sand) {
    const out = strandRoute(sand, p)
    if (back) add(...out)
    else {
      const i = out.findIndex((q) => site.walk.includes(q))
      add(...out.slice(0, i < 0 ? out.length : i + 1))
    }
  }
  if (back) {
    if (!sand) add(...site.route(current, true))
    const branch =
      bay.promenade?.id === site.id
        ? bay.promenade.walk
        : arrivalWalk(site, bay, walkable)
    if (branch) add(...branch.slice(0, -1).reverse())
    add(worldAt(bay, ...landing))
  } else {
    if (!here && !sand) {
      const branch =
        bay.promenade?.id === site.id
          ? bay.promenade.walk
          : arrivalWalk(site, bay, walkable)
      if (branch?.length)
        add(...branch.slice(branch.indexOf(nearest(branch, p))))
    }
    if (end) add(...site.route(current, false))
    else if (ride) {
      const [u] = localAt(site.street, ride)
      const lane = site.boardwalk.path[0][1]
      const [x, z] = localAt(site.street, current)
      if (x > 20 && z > site.plaza[1]) add(site.point(x, lane))
      else {
        const hub = site.point(0, lane)
        const route = site.route(current, 'park')
        if (route.length)
          add(...route.slice(0, route.indexOf(nearest(route, hub)) + 1))
        add(hub)
      }
      add(site.point(u, lane), ride)
    } else {
      // A shop always has a clear approach from the promenade side.
      const [x, z] = localAt(site.street, current)
      const lane =
        site.boardwalk?.path[0][1] ??
        localAt(site.street, site.shops[0].door)[1] + 5
      const hub = nearest(site.walk, site.point(0, lane))
      if (
        here?.wood ||
        sand ||
        z < site.plaza[1] ||
        x < site.plaza[0] ||
        z > site.plaza[3]
      ) {
        const forward = site.route(current, false),
          backward = site.route(current, true)
        const route = forward.includes(hub) ? forward : backward
        if (route.includes(hub)) add(...route.slice(0, route.indexOf(hub) + 1))
        else add(hub)
      } else if (site.park) add(site.point(x, lane))
      if (venue) {
        add(
          site.point(localAt(site.street, venue)[0], lane),
          venue.at(0, 2),
          venue.interior,
        )
        if (goal === 'bed') add(venue.at(3.4, -3.3), venue.bed)
        else add(venue.desk)
      } else if (goal === 'beach') add(...strandOut(site, current))
    }
  }
  return {
    wharf: site,
    goalName: goal,
    back,
    ride,
    venue,
    stops: path,
    path: [],
    retries: 0,
    wait: 0,
  }
}

// The same remaining polyline is used at street scale and in the full map.
// Keep its synthetic goal off the driving itinerary.
export function footLine(g, p) {
  if (!g?.wharf || !g.stops.length) return
  const line = [p.x, p.z]
  let d = 0
  const add = (q) => {
    const leg = Math.hypot(line.at(-2) - q.x, line.at(-1) - q.z)
    if (leg > 0.01) {
      line.push(q.x, q.z)
      d += leg
    }
  }
  g.path.forEach(add)
  g.stops.forEach(add)
  if (!d) return
  const label = g.back
    ? 'Parked car'
    : g.venue?.name ||
      g.ride?.name ||
      (g.goalName === 'beach' ? 'Beach' : g.wharf.name)
  return {
    line,
    d,
    total: d,
    onFoot: true,
    goal: { name: label, id: 'route', s: g.wharf.s },
    street: { name: g.wharf.streetName },
  }
}
