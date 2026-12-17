import { paintTown, streetGuide } from './townChart'
import { parks } from './reserves'
import { along, points, stops, length } from './coast'
import { junction } from './junction'
import { districts, geography } from './builder'
import { townPath } from './townDrive'
import { fitView } from './wayfinding'

// Generalized background at the edges of the playable corridor.
const margins = [...districts.values()].find((d) => d.region.chartMargins)
  ?.region.chartMargins
let coastline
const frame = (plan) => junction(plan, along(plan.station))
const startOf = (plan) =>
  plan.junction || { x: plan.gateway.center[0], z: plan.gateway.center[1] }
let arrival
// Carry the local line and next district's driving leg into the road frame.
export function itineraryLine(world, p, nav, entrance) {
  // Transfers have no physical junction in the coastal coordinate frame.
  if (world.plan?.excursion)
    return {
      line: nav?.line?.length ? nav.line : [p.x, p.z, ...world.data.entry],
      local: true,
    }
  if (nav?.onFoot || nav?.byway) return { line: nav.line, local: false }
  const goal = nav?.goal
  if (goal && world.id !== 'route' && world.id === goal.id)
    return { line: nav.line, local: true }
  const line = [],
    start = world.plan?.station ?? entrance ?? p.s,
    end = goal?.s ?? length
  if (world.plan && goal) {
    const link = frame(world.plan)
    for (let i = 0; i < nav.line.length; i += 4) {
      const q = link.global({ x: nav.line[i], z: nav.line[i + 1] })
      line.push(q.x, q.z)
    }
  }
  const a = along(start),
    b = along(end)
  line.push(a.x, a.z)
  const sign = Math.sign(end - start)
  for (let i = 0; i < points.length; i++) {
    const [x, z, , s] = points[sign > 0 ? i : points.length - i - 1]
    if (!goal || (sign * (s - start) > 0 && sign * (end - s) > 0))
      line.push(x, z)
  }
  line.push(b.x, b.z)
  const plan = districts.get(goal?.id)
  if (plan && !plan.excursion) {
    const key = goal.id + '/' + goal.x + '/' + goal.z
    if (arrival?.key !== key) {
      const link = frame(plan),
        entry = { ...startOf(plan), angle: 0 },
        tail = []
      const path = townPath(
        geography[goal.id],
        entry,
        goal,
        plan.junction,
        plan.region.drivingSide === 'left' ? -1 : 1,
      )
      for (let i = 0; i < path.length; i += 6) {
        const q = link.global(path[i])
        tail.push(q.x, q.z)
      }
      const to = link.global(goal)
      tail.push(to.x, to.z)
      arrival = { key, tail }
    }
    line.push(...arrival.tail)
  }
  return { line, local: false }
}
export function chart(c, w, h, world, p, nav, day, big, zoom, lens, guide) {
  const active =
    !nav?.onFoot && world.id === 'route'
      ? (guide ?? streetGuide(p, nav?.goal))
      : undefined
  const { line, local } = itineraryLine(world, p, nav, active?.station)
  const focus = local || !world.plan ? p : frame(world.plan).global(p)
  const view = fitView(
    active?.line ? [...line, ...active.line] : line,
    w,
    h,
    Math.min(w * 0.19, h * 0.21, big ? 98 : 68),
  )
  const k = lens ? view.k * lens.factor : Math.max(view.k, zoom || 0)
  const blend = lens ? 1 : Math.min(1, view.k / k)
  const cx = focus.x + (view.x - focus.x) * blend - (lens?.x || 0) / k,
    cz = focus.z + (view.z - focus.z) * blend - (lens?.y || 0) / k
  const project = (x, z) => [(x - cx) * k + w / 2, (z - cz) * k + h / 2]
  const path = (poly, color, width) => {
    c.beginPath()
    for (let i = 0; i < poly.length; i += 2)
      c.lineTo(...project(poly[i], poly[i + 1]))
    if (width) {
      c.strokeStyle = color
      c.lineWidth = width
      c.stroke()
    } else {
      c.fillStyle = color
      c.fill()
    }
  }
  c.lineCap = c.lineJoin = 'round'
  const sea = day ? '#95d9ed' : '#103550',
    land = day ? '#deebd9' : '#213d38'
  if (local) {
    for (const seaPoly of world.data.sea) path(seaPoly, sea)
    for (const park of world.data.grass) path(park, land)
    for (const [width, poly] of world.data.roads)
      if (
        width >= 8 &&
        Math.abs(poly[0] - cx) < w / k + 370 &&
        Math.abs(poly[1] - cz) < h / k + 370
      )
        path(poly, day ? '#fff' : '#475462', Math.max(0.7, width * k * 0.73))
  } else {
    c.fillStyle = sea
    c.fillRect(0, 0, w, h)
    const coast = (coastline ??= points.flatMap(([x, z]) => [x, z]))
    path(
      [
        1e6,
        1e6,
        ...(margins?.before || []),
        ...coast,
        ...(margins?.after || []),
        -1e6,
        -1e6,
        1e6,
        -1e6,
      ],
      land,
    )
    if (k >= 0.065) {
      c.save()
      c.translate(w / 2, h / 2)
      c.scale(k, k)
      c.translate(-cx, -cz)
      // The continental overview uses the road as the generalized ocean
      // edge. At street zoom extend it to the route's shoreline clearance
      // so the blocks west of an inland arterial do not sit in the sea.
      c.strokeStyle = land
      for (let i = 1; i < points.length; i++) {
        const [x, z, d] = points[i - 1],
          [u, v, e] = points[i]
        const margin = Math.max(d, e, 32)
        if (
          Math.min(x, u) > cx + w / (2 * k) + margin ||
          Math.max(x, u) < cx - w / (2 * k) - margin ||
          Math.min(z, v) > cz + h / (2 * k) + margin ||
          Math.max(z, v) < cz - h / (2 * k) - margin
        )
          continue
        const steps = Math.max(1, Math.ceil(Math.abs(d - e) / 45))
        for (let j = 0; j < steps; j++) {
          const low = j / steps,
            high = (j + 1) / steps
          c.beginPath()
          c.moveTo(x + (u - x) * low, z + (v - z) * low)
          c.lineTo(x + (u - x) * high, z + (v - z) * high)
          c.lineWidth = 2 * Math.max(32, d + (e - d) * (e > d ? low : high))
          c.stroke()
        }
      }
      paintTown(
        c,
        {
          x: cx,
          z: cz,
          cx: w / 2,
          cy: h / 2,
          w,
          h,
          angle: 0,
          day,
          scale: k,
          reach: Math.hypot(w, h) / (2 * k),
        },
        active,
      )
      c.restore()
    }
    path(coast, day ? '#fff' : '#647789', 5)
    for (const park of parks)
      if (k > 0.024) path(park.path.flat(), day ? '#128776' : '#5ce2d0', 3)
  }
  const color = day ? '#1267ef' : '#42d9ff'
  if (nav) {
    // Keep the local approach connected even below street-detail zoom.
    const route = k < 0.065 && active?.line ? [...active.line, ...line] : line
    path(route, day ? '#ffffff' : '#0c1d33', big ? 11 : 10)
    path(route, color, big ? 7 : 6)
  }
  const used = []
  const pin = (x, z, name, goal) => {
    const [u, v] = project(x, z)
    if (goal && (u < 0 || u > w || v < 0 || v > h)) return
    if (!goal && (u < 8 || u > w - 8 || v < 25 || v > h - 50)) return
    c.font = (goal ? '700 ' : '600 ') + (big ? 16 : 17) + 'px Inter, sans-serif'
    const max = w - 35,
      tw = Math.min(max, c.measureText(name).width)
    const l = Math.max(
      10,
      Math.min(w - tw - 10, u + tw + 22 > w ? u - tw - 14 : u + 14),
    )
    const y = v + (goal ? -20 : 6)
    if (
      used.some(
        ([a, b, d]) =>
          Math.abs(b - y) < 28 && l < a + d + 12 && l + tw + 12 > a,
      )
    )
      return
    used.push([l, y, tw])
    c.beginPath()
    c.arc(u, v, goal ? 9 : 4, 0, 7)
    c.fillStyle = goal ? '#ff634a' : color
    c.fill()
    c.lineWidth = 3
    c.strokeStyle = day ? 'white' : '#172239'
    c.stroke()
    c.lineWidth = 5
    c.strokeText(name, l, y, max)
    c.fillStyle = day ? '#162b42' : '#fff'
    c.fillText(name, l, y, max)
  }
  if (nav) pin(line.at(-2), line.at(-1), nav.goal.name, true)
  if (local) {
    for (const [name, pts] of world.data.labels)
      if (used.length < (big ? 16 : 7) && pts.length >= 4)
        pin(pts[0], pts[1], name, false)
  } else
    for (const [name, s] of stops) {
      const q = along(s)
      pin(q.x, q.z, name, false)
    }
  const [u, v] = project(focus.x, focus.z)
  c.beginPath()
  c.arc(u, v, 11, 0, 7)
  c.fillStyle = color
  c.fill()
  c.lineWidth = 4
  c.strokeStyle = 'white'
  c.stroke()
  return k
}
