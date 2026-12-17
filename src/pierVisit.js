import { planterLocations, shoreTrail, tableAngle } from './shoreTrail.js'
import { validMenu } from './cafe.js'
const gap = (a, b) => Math.hypot(a.x - b.x, a.z - b.z)
const turn = 2 * Math.PI
// Shared by the animated wheel and the rider. The frame turns but cabins hang plumb.
export function wheelPose(w, seconds, car = 0) {
  const a = turn * (seconds / w.period + car / w.cars),
    u = w.radius * Math.sin(a)
  return {
    x: w.x + u * Math.cos(w.yaw),
    y: w.hub - w.radius * Math.cos(a),
    z: w.z - u * Math.sin(w.yaw),
    a,
  }
}
// The ride camera shares the upper ring's phase and vertical throw.
export function carouselPose(w, age) {
  const a = (turn * age) / w.period,
    r = w.radius - 0.97
  return {
    x: w.x + r * Math.cos(a),
    z: w.z - r * Math.sin(a),
    y: w.height + 0.15 * Math.sin(a * 4),
    a,
  }
}
export function pierVisit(spec, map) {
  const { id, name, extra } = spec
  const [x, z] = spec.carousel?.center ?? map.wheel
  const w = { ...(spec.carousel ?? spec.wheel), x, z }
  const [gx, gz] = w.gate
  if (
    (!spec.carousel &&
      (!Number.isInteger(w.cars) ||
        w.cars < 4 ||
        w.hub <= w.radius ||
        !Number.isFinite(w.yaw))) ||
    ![spec.carousel ? w.height : w.hub, w.radius, w.period].every(
      (n) => Number.isFinite(n) && n > 0,
    ) ||
    ![x, z, gx, gz].every(Number.isFinite)
  )
    throw Error('Invalid wheel layout on ' + id)
  const distinct = (entries) =>
    new Set(entries.map((q) => q.id)).size === entries.length &&
    entries.every((q) => q.id)
  const wheel = {
    id: w.id,
    name: w.name,
    duration: w.period * 2,
    ...(spec.carousel ? { yaw: -Math.PI / 2, pitch: -0.14 } : {}),
  }
  const watch = spec.colony && {
    ...spec.colony,
    label: 'Watch sea lions',
    duration: 45,
    yaw:
      Math.PI +
      Math.atan2(
        spec.colony.center[0] - spec.colony.lookout[0],
        spec.colony.center[1] - spec.colony.lookout[1],
      ),
    pitch: -0.049,
  }
  const allStands = [...spec.shops, ...(extra?.shops ?? [])].map(
    ([x, z, width, depth, trim, name, shop]) => {
      const vendor = shop && {
        ...shop,
        name,
        uid: id + '-' + shop.id,
        kiosk: true,
        side: Math.sign(depth),
        desk: { x: x + (shop.offset ?? 4), z },
      }
      if (vendor && !validMenu(shop.menu))
        throw Error('Invalid pier counter ' + name)
      return { x, z, width, depth, trim, name, vendor }
    },
  )
  const stands = allStands.slice(0, spec.shops.length)
  const vendors = allStands.map((s) => s.vendor).filter(Boolean)
  const allSeats = [...spec.seats, ...(extra?.seats ?? [])].map(
    ([x, z, angle]) => ({
      x,
      z,
      angle,
      cam: angle,
      pier: true,
      sunset: true,
    }),
  )
  const seats = allSeats.slice(0, spec.seats.length)
  const walks = [...spec.walks, ...(extra?.walks ?? [])].map(
    ([key, label, x, z, angle]) => ({
      id: key,
      siteId: id,
      name: label,
      x,
      z,
      angle,
    }),
  )
  if (
    !distinct(walks) ||
    !distinct(vendors) ||
    walks.some((q) => ![q.x, q.z, q.angle].every(Number.isFinite))
  )
    throw Error('Invalid pier walk or counter on ' + id)
  const blocks = []
  const block = (x, z, width, depth) =>
    blocks.push([x - width / 2, x + width / 2, z - depth / 2, z + depth / 2])
  for (const s of allStands)
    block(s.x, s.z + s.depth / 2, s.width, Math.abs(s.depth))
  for (const q of allSeats)
    block(
      q.x,
      q.z,
      q.angle === Math.PI / 2 ? 0.6 : 1.6,
      q.angle === Math.PI / 2 ? 1.6 : 0.6,
    )
  if (spec.carousel) block(x, z, w.radius * 2, w.radius * 2)
  else block(x, z, 15, 10)
  if (spec.trail) block(...spec.trail, 0.32, 0.32)
  const bounds = map.pier.flat(),
    xs = bounds.filter((_, i) => !(i % 2)),
    zs = bounds.filter((_, i) => i % 2)
  const [l, top, r, bottom] = spec.bounds ?? [
    Math.min(...xs),
    Math.min(...zs),
    Math.max(...xs),
    Math.max(...zs),
  ]
  const deckNear = (x, z, d = 0) =>
    x >= l - d && x <= r + d && z >= top - d && z <= bottom + d
  const within = (x, z, [a, b, c, e], d = 0) =>
    x >= a - d && x <= c + d && z >= b - d && z <= e + d
  const near = (x, z, d = 0) =>
    deckNear(x, z, d) || !!(extra && within(x, z, extra.bounds, d))
  const reserve = (x, z) => !!extra?.clear.some((q) => within(x, z, q))
  const table = extra?.turn
  if (extra) {
    for (const [x, z] of planterLocations(extra)) block(x, z, 4.9, 2.44)
    for (const [x, z, width, depth] of extra.buildings)
      block(x, z, depth, width)
    for (const [x, z, r] of [
      extra.fountain,
      extra.sign,
      [...table.center, 4.9],
    ])
      block(x, z, 2 * r, 2 * r)
  }
  const park = {
    turnOffset: 0,
    finish(id, age) {
      if (table && id === table.id && age >= table.duration / 2)
        park.turnOffset = (park.turnOffset + Math.PI) % turn
    },
    rideAt: (p) =>
      table && Math.hypot(p.x - table.gate[0], p.z - table.gate[1]) < 2.6
        ? table
        : Math.hypot(gx - p.x, gz - p.z) < 2.6
          ? wheel
          : watch &&
              Math.hypot(watch.lookout[0] - p.x, watch.lookout[1] - p.z) < 2.85
            ? watch
            : null,
    camera: (id, age, yaw, pitch) => {
      const watching = watch && id === watch.id
      const riding = table && id === table.id
      if (riding) yaw += park.turnOffset + tableAngle(age, table.duration)
      const q = spec.carousel ? carouselPose(w, age) : wheelPose(w, age),
        eye = riding
          ? [table.center[0], 2.56, table.center[1]]
          : watching
            ? [watch.lookout[0], 1.76, watch.lookout[1] + 1.35]
            : [q.x, spec.carousel ? q.y : q.y - 0.45, q.z]
      if (spec.carousel && !watching && !riding) yaw += q.a
      return {
        eye,
        target: [
          eye[0] - Math.sin(yaw) * Math.cos(pitch),
          eye[1] + Math.sin(pitch),
          eye[2] - Math.cos(yaw) * Math.cos(pitch),
        ],
        up: [0, 1, 0],
        fov: watching ? 32 : undefined,
        speed:
          watching || riding
            ? 0
            : (turn * (spec.carousel ? w.radius - 0.97 : w.radius)) / w.period,
      }
    },
  }
  // Visibility graph over the concourse and apron. The normal walking controller
  // handles the last few metres, moving obstacles and the actual door of the car.
  function deckRoute(p, dest, free) {
    const pts = [p, ...spec.lanes.map(([x, z]) => ({ x, z })), dest],
      last = pts.length - 1
    const cost = pts.map(() => Infinity),
      prev = [],
      seen = new Set()
    cost[0] = 0
    while (seen.size < pts.length) {
      let i = -1
      for (let j = 0; j < pts.length; j++)
        if (!seen.has(j) && cost[j] < (cost[i] ?? Infinity)) i = j
      if (i === -1) break
      if (i === last) {
        const path = []
        for (let j = i; j; j = prev[j]) path.unshift(pts[j])
        return path
      }
      seen.add(i)
      const a = pts[i]
      next: for (let j = 1; j < pts.length; j++) {
        if (seen.has(j)) continue
        const b = pts[j],
          d = gap(a, b)
        if (cost[i] + d >= cost[j]) continue
        const n = Math.ceil(d / 0.55)
        for (let k = 1; k <= n; k++)
          if (!free(a.x + ((b.x - a.x) * k) / n, a.z + ((b.z - a.z) * k) / n))
            continue next
        cost[j] = cost[i] + d
        prev[j] = i
      }
    }
    return [dest]
  }
  const trail = extra && shoreTrail(extra)
  function route(p, dest, free) {
    const a = deckNear(p.x, p.z, 28),
      b = deckNear(dest.x, dest.z, 28)
    if (!extra || (a && b)) return deckRoute(p, dest, free)
    if (!a && !b) return trail(p, dest)
    const [x, z] = extra.path[0],
      gate = { x, z }
    return a
      ? [...deckRoute(p, gate, free), ...trail(gate, dest)]
      : [...trail(p, gate), ...deckRoute(gate, dest, free)]
  }
  return {
    id,
    name,
    w,
    extra,
    deckNear,
    reserve,
    allStands,
    outsideSeats: allSeats.slice(seats.length),
    stands,
    seats,
    walks,
    park,
    block,
    near,
    route,
    castAt(p) {
      if (!spec.fishing) return null
      const [edge, start, end, angle] = spec.fishing
      return p.x >= edge && p.x < edge + 4 && p.z >= start && p.z <= end
        ? angle
        : null
    },
    owns: (x, z) =>
      reserve(x, z) || (deckNear(x, z) && x < (spec.frontageLimit ?? Infinity)),
    blocked: (x, z, d) =>
      (near(x, z, 3) || reserve(x, z)) &&
      blocks.some(
        ([a, b, c, e]) => x > a - d && x < b + d && z > c - d && z < e + d,
      ),
    vendor: (p) =>
      vendors.find(
        (v) => v.side * (p.z - v.desk.z) < 0 && gap(p, v.desk) < 2.4,
      ),
    seatAt(p) {
      const seat = allSeats.find((q) => gap(q, p) < 1.75)
      return seat && { ...seat }
    },
    volume: (p) => Math.max(0, 1 - Math.hypot(p.x - x, p.z - z) / 110),
  }
}
