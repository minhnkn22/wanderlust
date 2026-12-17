import { configure } from './cafe.js'
// Pure daily schedules. Minutes on the local clock, metres in the district frame.
export const openNow = (v, hour) =>
  !v.hours || (hour * 60 >= v.hours[0] && hour * 60 < v.hours[1])
export const hoursLabel = (v) =>
  v.hours
    ?.map(
      (m) =>
        (Math.floor(m / 60) % 12 || 12) +
        ':' +
        String(m % 60).padStart(2, '0') +
        (m >= 720 ? ' pm' : ' am'),
    )
    .join(' – ')
export function rememberOrder(pack, v, rows, tip) {
  if (!v.uid) return
  const cards = (pack.cafes ??= {})
  cards[v.uid] = {
    orders: (cards[v.uid]?.orders || 0) + 1,
    items: rows.map((r) => r.id),
    picks: rows.map((r) => r.selected ?? null),
    tip,
  }
}
// The receipt, rather than the remaining inventory, marks a meal stop.
// Existing saves already retain the venue ledger, including takeaway orders.
export function advanceMealStop(trip, pack, next) {
  const pin = trip.destination
  if (
    !pin?.onward ||
    !(pack.cafes?.[pin.venue]?.orders > (pin.ordersBefore ?? 0))
  )
    return false
  trip.destination = next
  trip.nav = null
  return true
}
export function usual(pack, v) {
  const last = pack.cafes?.[v.uid]
  if (
    !last ||
    !Array.isArray(last.items) ||
    last.items.length < 1 ||
    last.items.length > 4
  )
    return
  const rows = last.items.map((id, i) =>
    last.picks?.[i]
      ? configure(
          v.menu.find((r) => r.id === id),
          last.picks[i],
        )
      : v.menu.find((r) => r.id === id),
  )
  if (rows.every(Boolean)) return { rows, orders: last.orders }
}
export function onShift(person, hour) {
  return person.schedule.find((s) => hour * 60 >= s.from && hour * 60 < s.until)
}
export function regularAt(plan, seat, hour) {
  if (!seat?.table) return
  return plan.locals?.find((person) => {
    const s = onShift(person, hour)
    const v = plan.venues.find((v) => v.id === s?.at)
    const target = v?.seats[s?.seat]
    return (
      target &&
      openNow(v, hour) &&
      v.uid === seat.table.uid &&
      Math.hypot(target.x - seat.x, target.z - seat.z) < 0.3
    )
  })
}
// Walking derives from the clock, so leaving a district and returning never
// restarts a route. Slow at each turnaround and dwell before heading back.
export function stroll(s, hour) {
  const [x, z] = s.path[0],
    [a, b] = s.path[1],
    d = Math.hypot(x - a, z - b)
  const speed = s.run ? 2.82 : 1.18,
    duration = d / speed + 0.7
  const time = Math.max(0, (hour - s.from / 60) * 180),
    leg = Math.floor(time / (duration + 2.5))
  const t = Math.min(duration, time - leg * (duration + 2.5)),
    sign = leg % 2 ? -1 : 1
  const ramp = Math.min(0.7, t, duration - t)
  const u =
    t < 0.7
      ? (t * t) / 1.4
      : t > duration - 0.7
        ? d / speed - (duration - t) ** 2 / 1.4
        : t - 0.35
  const progress = sign === 1 ? (u * speed) / d : 1 - (u * speed) / d
  return {
    x: x + (a - x) * progress,
    z: z + (b - z) * progress,
    yaw: Math.atan2((a - x) * sign, (b - z) * sign),
    meters: u * speed + leg * d,
    speed: (speed * ramp) / 0.7,
  }
}
export function greetLocal(visits, plan, local, hour) {
  const key = plan.id + '/local/' + local.id
  const n = Number(visits[key]) || 0
  visits[key] = n + 1
  const scene = onShift(local, hour)
  return (
    (n === 0
      ? 'Hi, I’m ' + local.name + '. '
      : n === 1
        ? 'Hey, you again! '
        : '') + (n % 2 ? local.tip : scene?.line || local.tip)
  )
}
