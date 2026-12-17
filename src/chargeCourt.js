// Side-trip transfers use the two chainages on the main road, never the
// charging station's GPS point. All charging bays share the district frame.
export function chargeCourt(site, station, length) {
  const { first, stalls, pitch, rejoin, kw } = site
  if (
    !Number.isInteger(stalls) ||
    stalls < 1 ||
    stalls > 100 ||
    !(pitch >= 2.6 && pitch <= 5) ||
    !Array.isArray(first) ||
    first.length !== 2 ||
    !first.every(Number.isFinite) ||
    !(kw > 0 && kw <= 1000 && station < rejoin && rejoin < length) ||
    !['road', 'from', 'to', 'address'].every(
      (k) => typeof site[k] === 'string' && site[k].length,
    )
  )
    throw Error('Invalid charging court')
  const bays = Array.from({ length: stalls }, (_, i) => ({
    x: first[0],
    z: first[1] + pitch * i,
    id: i + 1,
  }))
  function near(car) {
    const bay = bays[Math.round((car.z - first[1]) / pitch)]
    return bay && Math.hypot(car.x - bay.x, car.z - bay.z) < 5.1 ? bay : null
  }
  return { bays, near }
}
export function excursionExit(plan, destination) {
  const e = plan.excursion
  if (!e) return plan.station
  return !destination || destination.resume || destination.s >= e.rejoin
    ? e.rejoin
    : plan.station
}
