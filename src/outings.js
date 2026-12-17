// Shared between chapter navigation, equipment and discovery.
export function resolveStops(chapter, places) {
  const ids = new Set()
  return chapter.stops.map((q) => {
    if (ids.has(q.id)) throw Error('Duplicate excursion ' + q.id)
    ids.add(q.id)
    const target = places.find((p) =>
      q.venue
        ? p.venue === q.venue
        : q.district
          ? p.district && p.id === q.district
          : p.outing === q.id,
    )
    if (!target || !Number.isFinite(target.s))
      throw Error('Missing destination ' + q.id)
    return { ...q, target }
  })
}
export function discovered(stop, area, p) {
  const q = stop.target
  return (
    q.id === area &&
    (area === 'route'
      ? Math.abs(p.s - q.s) < 32
      : stop.district || Math.hypot(p.x - q.x, p.z - q.z) < 19)
  )
}
export function lure(t, cast) {
  const age = t - cast.time
  if (age < 1) return 'casting'
  if (age < cast.delay) return 'waiting'
  if (age < cast.delay + (cast.window ?? 1.65)) return 'bite'
  return 'missed'
}
export function casting(t, random, species) {
  return {
    time: t,
    delay: 3 + random() * 6,
    fish: species[Math.floor(random() * species.length)],
  }
}
export function boardPace(phase, effort) {
  const swell = Math.max(0, Math.cos(phase - 0.5))
  return (effort ? 3.05 : 1.38) + swell * swell * 4.8
}
