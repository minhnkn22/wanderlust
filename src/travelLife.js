// A stack has at most one opened portion and a FIFO of labelled items.
const portions = { coffee: 'sips', meal: 'bites', water: 'ml' }
export function moveStack(from, to, k) {
  if (!from[k]) return false
  const field = portions[k]
  const opened = (p) =>
    field && p[field] && !(field === 'sips' && p[field] === 3)
  if (opened(from) && opened(to)) return false
  const queue = (p) =>
    Array.from({ length: p[k] || 0 }, (_, i) => p.servings?.[k]?.[i] ?? null)
  const next = opened(from)
    ? [...queue(from), ...queue(to)]
    : [...queue(to), ...queue(from)]
  to.servings ??= {}
  to.servings[k] = next
  if (field) {
    if (opened(from) || !to[field]) to[field] = from[field] || 0
    from[field] = 0
  }
  to[k] = next.length
  from[k] = 0
  if (from.servings) from.servings[k] = []
  if (from.held === k) from.held = null
  return true
}
export function curb(zone, car) {
  if (!zone) return false
  const {
    start: [x, z],
    end: [u, v],
    width,
  } = zone
  const dx = u - x,
    dz = v - z,
    t = ((car.x - x) * dx + (car.z - z) * dz) / (dx * dx + dz * dz)
  const offset = Math.hypot(car.x - x - t * dx, car.z - z - t * dz)
  return t >= 0 && t <= 1 && offset >= width * 0.52 && offset <= width
}
export function timeLeft(pack, hour, id, model, car) {
  const m = pack.meter
  if (
    !m ||
    m.id !== id ||
    m.model !== model ||
    Math.hypot(m.x - car.x, m.z - car.z) > 3
  )
    return 0
  return Math.max(0, Math.ceil(60 - 60 * ((24 + hour - m.hour) % 24)))
}
export function payMeter(pack, hour, plan, model, car) {
  const zone = plan?.parking
  if (
    !curb(zone, car) ||
    timeLeft(pack, hour, plan.id, model, car) ||
    pack.cash < zone.rate
  )
    return false
  pack.cash -= zone.rate
  pack.meter = { hour, id: plan.id, model, x: car.x, z: car.z }
  return true
}
