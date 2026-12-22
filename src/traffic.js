// Positions are in road metres. Lane offsets are positive to the right of travel.
export const mainLane = 4.37,
  passingLane = 1.56

// The tail of a queue can still be stopped several seconds into green.
// Allow one green phase for it to clear, then retain the recovery path.
const startTimeout = 3.2
export function stallTimeout(driver) {
  if (!driver.junction || !(driver.cap < 0.22)) return startTimeout
  if (driver.junction.distance < 115) return 12
  // Outside the stop-line hold, a driver waiting to merge can spend
  // both red and green at the tail of the queue. Bound it to one cycle.
  return driver.exit && driver.lane !== mainLane
    ? (driver.junction.period ?? startTimeout)
    : startTimeout
}
// The cap lifts shortly before a released car reaches walking pace. Do not
// charge its queue time against the shorter allowance for pulling away.
// Neither clock restarts until the car moves, so a flickering cap is bounded.
export function stallClock() {
  let queued = 0,
    idle = 0
  return {
    reset() {
      queued = idle = 0
    },
    step(driver, dt) {
      const limit = stallTimeout(driver)
      if (limit > startTimeout) return (queued += dt) > limit
      return (idle += dt) > limit
    },
  }
}
export function resetFlow(a, s, speed = 0) {
  Object.assign(a, {
    d: s,
    speed,
    lane: mainLane,
    target: mainLane,
    signal: 0,
    delay: 0,
    steering: 0,
    junction: null,
  })
}
export function trafficStep(actors, dt, wet) {
  // Front-to-back integration reserves the destination lane for the full manoeuvre.
  actors.sort((a, b) => a.sign - b.sign || (b.d - a.d) * a.sign)
  for (const a of actors) {
    if (a.manual) continue
    const signal = a.junction
    const noPass = a.noPass || (signal && signal.distance < 110)
    const vehicles = actors.filter((b) => a !== b && a.sign === b.sign)
    const dist = (b) => (b.d - a.d) * a.sign
    const occupies = (b, lane) =>
      // Stagger traffic before a hairpin. The inner lane has less
      // usable length than the route centreline through the apex.
      a.single ||
      b.single ||
      ((a.narrow || b.narrow) && Math.abs(dist(b)) < 85) ||
      Math.abs(b.lane - lane) < 2.24 ||
      Math.abs((b.physical ?? b.lane) - lane) < 2.39 ||
      Math.abs(b.target - lane) < 2.24
    const ahead = (lane) =>
      vehicles
        .filter((b) => dist(b) > 0 && occupies(b, lane))
        .sort((b, c) => dist(b) - dist(c))[0]
    const aheadClear = (lane) =>
      vehicles.every((b) => {
        if (!occupies(b, lane)) return true
        const gap = dist(b)
        return gap > 0
          ? gap > Math.max(14, a.speed * 1.45 + (a.speed - b.speed) * 2)
          : -gap > Math.max(13, b.speed * 1.5 + (b.speed - a.speed) * 2)
      })
    const slower = ahead(mainLane)
    const wantsPass =
      slower &&
      slower.speed < a.desired - 1.2 &&
      dist(slower) <
        Math.max(38, a.speed * 2.8 + Math.max(0, a.speed - slower.speed) * 4)
    if (a.target === a.lane) {
      if (a.exit && a.target !== mainLane && aheadClear(mainLane))
        a.target = mainLane
      else if (
        !a.exit &&
        !noPass &&
        a.lane === mainLane &&
        wantsPass &&
        aheadClear(passingLane)
      )
        a.target = passingLane
      else if (
        a.lane === passingLane &&
        (!wantsPass || noPass) &&
        aheadClear(mainLane)
      )
        a.target = mainLane
      if (a.target !== a.lane) {
        a.delay = 0.78
        a.signal = a.target === mainLane ? 1 : -1
      }
    }
    const prev = a.lane
    if (a.target !== a.lane) {
      if (a.delay > 0) a.delay -= dt
      else {
        const d = a.target - a.lane
        const fraction = (a.lane - passingLane) / (mainLane - passingLane)
        a.lane +=
          Math.sign(d) *
          Math.min(
            Math.abs(d),
            dt *
              Math.min(1, a.speed / 7) *
              (0.51 + 1.26 * Math.max(0, Math.sin(fraction * Math.PI))),
          )
        if (Math.abs(a.target - a.lane) < 0.001) {
          a.lane = a.target
          a.signal = 0
        }
      }
    }
    a.steering = -Math.atan2(a.lane - prev, Math.max(5, a.speed) * dt)
    if (a.lane === a.target) a.signal = signal?.turn || 0
    let cap = Math.min(
      a.desired,
      a.footCap ?? Infinity,
      signal?.cap ?? Infinity,
    )
    a.urgent = false
    for (const b of vehicles) {
      const gap = dist(b)
      // Plan headway in the exit lane before the turn starts. A passing
      // driver may have to fall in behind a car or let a follower yield.
      // Only actual lane overlap warrants the hard distance clamp below.
      const merging =
        (a.exit && !a.manual && occupies(b, mainLane)) ||
        (b.exit && !b.manual && (a.lane === mainLane || a.target === mainLane))
      if (
        gap <= 0 ||
        !(
          merging ||
          occupies(b, a.lane) ||
          occupies(b, a.target) ||
          occupies(b, a.physical ?? a.lane)
        )
      )
        continue
      const room = gap - (a.narrow ? 11 : 8)
      const headway = (a.player ? 1.67 : 2.12) + wet * 0.8
      const safe = Math.max(
        0,
        b.speed +
          (room - headway * b.speed) /
            (headway + Math.max(0, a.speed - b.speed) / 7),
      )
      // A fast car can close hundreds of metres before matching a slow
      // leader. Reserve stopping distance even while signalling a pass.
      const closing = Math.max(0, a.speed - b.speed)
      const roomLeft = Math.max(0, room - 0.36 * closing)
      const decel = 5.1 - wet
      if (closing * closing > 2 * (decel + 1) * roomLeft) a.urgent = true
      cap = Math.min(cap, safe, b.speed + Math.sqrt(2 * decel * roomLeft))
    }
    a.cap = cap
    if (a.player) continue
    a.speed = Math.max(
      0,
      a.speed + Math.max(-dt * 6.4, Math.min(dt * 2.2, cap - a.speed)),
    )
    for (const b of vehicles) {
      const gap = dist(b)
      if (gap > 0 && occupies(b, a.lane))
        a.speed = Math.min(a.speed, Math.max(0, (gap - 7.3) / dt))
    }
    a.d += a.speed * a.sign * dt
  }
}
