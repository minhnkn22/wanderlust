import { clearanceHit } from './recovery.js'
// Arcade collision response. A driven car has priority. Other traffic
// can coast away from contact without taking over the player's steering.
export function pushAside(car, other, sign, free) {
  const vx = -Math.sin(car.angle) * sign,
    vz = -Math.cos(car.angle) * sign
  const x = other.x - car.x,
    z = other.z - car.z
  const side = x * vz - z * vx < 0 ? -1 : 1
  const impulse = Math.min(11, Math.abs(car.speed) * 0.56 + 1.8)
  // At the edge of a sidewalk there may be space only along the kerb.
  // Check the full swept path before allowing a lateral displacement.
  for (const [scale, advance] of [
    [side, 0.72],
    [-side, 0.72],
    [0, 0.72],
    [side, 0],
    [-side, 0],
  ]) {
    const ax = vx * advance + vz * scale,
      az = vz * advance - vx * scale
    const q = { ...other }
    for (let d = 0; d < 8; d += 0.12) {
      q.x = other.x + ax * d
      q.z = other.z + az * d
      if (!free(q)) break
      if (clearanceHit(car, q) < -0.025)
        return { ...q, vx: ax * impulse, vz: az * impulse, spin: -scale * 0.37 }
    }
  }
  return null
}
export function slide(q, dt, free) {
  const drag = Math.exp(-2.45 * dt)
  const next = {
    x: q.x + q.vx * dt,
    z: q.z + q.vz * dt,
    angle: q.angle + q.spin * dt,
  }
  if (Math.hypot(q.vx, q.vz) > 0.035 && free(next)) {
    Object.assign(q, next)
    q.vx *= drag
    q.vz *= drag
    q.spin *= drag
  } else q.vx = q.vz = q.spin = 0
}

// Curbside and courtyard vehicles keep their collision proxies and rendered
// positions together. Only displaced props leave the static spatial index.
export function parkedVehicles(query) {
  const moved = new Set()
  const touches = (a, x, z, r) => {
    const dx = x - a.x,
      dz = z - a.z,
      s = Math.sin(a.angle),
      c = Math.cos(a.angle)
    return (
      Math.abs(dx * c - dz * s) < r + 0.99 &&
      Math.abs(dx * s + dz * c) < r + 2.4
    )
  }
  const near = (x, z, r, ignore) => {
    for (const bay of moved)
      if (bay !== ignore && touches(bay, x, z, r)) return true
    return query(x, z, r, (b) =>
      b.bay
        ? b.bay !== ignore && !moved.has(b.bay) && touches(b.bay, x, z, r)
        : x > b.l - r && x < b.u + r && z > b.top - r && z < b.bottom + r,
    )
  }
  function push(car, clear) {
    const hit = (bay) => bay && clearanceHit(car, bay) > 0
    let contact
    for (const bay of moved)
      if (hit(bay)) {
        contact = bay
        break
      }
    if (!contact)
      query(car.x, car.z, 5.6, (b) => {
        if (!hit(b.bay)) return false
        contact = b.bay
        return true
      })
    if (!contact) return false
    const next = pushAside(car, contact, Math.sign(car.speed) || 1, (q) =>
      clear(q, contact),
    )
    if (!next) return false
    Object.assign(contact, { x: next.x, z: next.z })
    moved.add(contact)
    contact.update?.()
    return true
  }
  function bayAt(x, z) {
    for (const bay of moved) if (touches(bay, x, z, 0.38)) return bay
    let found
    query(x, z, 3, ({ bay }) => {
      if (!bay || moved.has(bay) || !touches(bay, x, z, 0.38)) return false
      found = bay
      return true
    })
    return found
  }
  return { near, push, bayAt }
}

// Slide along the actual road tangent on either face of the rail. Dampen
// only the inward velocity and feed a little steering away from the steel.
// The caller still tests kerbs and other solids on the projected path.
export function glideAlongRail(p, yaw, heading, speed, dt, outward, free) {
  const c = Math.cos(yaw),
    s = Math.sin(yaw)
  const tangent = Math.cos(heading - yaw)
  const alignment = Math.cos(p.angle - yaw) < 0 ? -1 : 1
  const roll = speed < 0 ? -1 : 1
  const turn =
    yaw + (alignment < 0 ? Math.PI : 0) - 0.082 * roll * alignment * outward
  const align = (a) =>
    a +
    Math.atan2(Math.sin(turn - a), Math.cos(turn - a)) *
      (1 - Math.exp(-10 * dt))
  const advance = tangent * speed * dt
  const nudge = Math.min(1.15, Math.abs(speed) * 0.32) * dt * outward
  for (const along of [advance, advance * 0.5, 0]) {
    const x = p.x - along * s + nudge * c
    const z = p.z - along * c - nudge * s
    if (free(x, z)) {
      const loss = 0.1 + 7.6 * (1 - tangent * tangent)
      return {
        x,
        z,
        angle: align(p.angle),
        heading: align(heading),
        speed: speed * Math.exp(-loss * dt),
      }
    }
  }
  return null
}

// When another car is pinned to a kerb, steer the player's nose into any
// open space instead of pinning both cars at zero throttle. Test the swept
// path against the pinned vehicle too, so a nudge can never swap their sides.
export function easePast(last, speed, obstacle, dt, clear) {
  const c = Math.cos(last.angle),
    s = Math.sin(last.angle)
  const away =
    (last.x - obstacle.x) * c - (last.z - obstacle.z) * s >= 0 ? 1 : -1
  const distance = Math.min(0.32, Math.abs(speed) * dt)
  const sign = Math.sign(speed)
  for (const side of [away, -away]) {
    for (const slide of [0.49, 0.94, 1]) {
      const across = distance * side * slide
      const forward = sign * distance * Math.sqrt(1 - slide * slide)
      const x = last.x + c * across - s * forward
      const z = last.z - s * across - c * forward
      const angle =
        slide === 1
          ? last.angle
          : last.angle - sign * side * Math.min(0.018, distance * 0.12)
      const next = { x, z, angle }
      const mid = {
        x: (last.x + x) * 0.5,
        z: (last.z + z) * 0.5,
        angle: (last.angle + angle) * 0.5,
      }
      if (clearanceHit(next, obstacle) > 0 || clearanceHit(mid, obstacle) > 0)
        continue
      if (!clear(next) || !clear(mid)) continue
      return { ...next, speed: speed * Math.exp(-dt * (slide === 1 ? 5 : 1.6)) }
    }
  }
  return null
}

// For unmapped kerbs, walls and compound corners, search in travel space.
// Try only glancing departures. A square hit must still stop the car.
// Heading is signed before reversing, so the same arcs work in either gear.
export function brushPast(p, heading, speed, dt, steer, free) {
  const v = Math.abs(speed)
  if (v < 1.2 || dt <= 0) return null
  const first = Math.sign(steer) || 1
  for (const deflection of [0.12, 0.27, 0.46, 0.69, 0.92]) {
    const distance = speed * dt * Math.cos(deflection)
    for (const side of [first, -first]) {
      const delta = side * deflection
      const direction = heading + delta
      const dx = -Math.sin(direction) * distance
      const dz = -Math.cos(direction) * distance
      const x = p.x + dx,
        z = p.z + dz
      if (!free(x, z) || !free(p.x + dx * 0.5, p.z + dz * 0.5)) continue
      const change = delta * -Math.expm1(-14 * dt)
      return {
        x,
        z,
        angle: p.angle + change,
        heading: heading + change,
        speed: speed * Math.exp(-dt * (0.36 + 8 * Math.sin(delta) ** 2)),
      }
    }
  }
  return null
}

// Resolve the closing component along the shallowest overlap axis. Keep the
// existing clearance search for crowded junctions. The player's impulse is
// deliberately limited so another vehicle cannot tow or reverse the player.
export function impactResponse(a, b, massA, massB, travel = a.angle) {
  const n = {}
  if (clearanceHit(a, b, n) <= 0) return null
  const bx = b.vx ?? -Math.sin(b.angle) * (b.speed || 0)
  const bz = b.vz ?? -Math.cos(b.angle) * (b.speed || 0)
  const fx = -Math.sin(travel),
    fz = -Math.cos(travel)
  const closing = Math.max(
    0,
    (fx * a.speed - bx) * n.x + (fz * a.speed - bz) * n.z,
  )
  const impulse = (1.1 * closing) / (1 / massA + 1 / massB)
  const kick = Math.min(17, impulse / massB)
  const leverage = ((b.x - a.x) * n.z - (b.z - a.z) * n.x) * 0.5
  const normal = fx * n.x + fz * n.z
  const loss = Math.min(
    Math.abs(a.speed) * 0.26,
    ((Math.max(0, Math.sign(a.speed) * normal) * impulse) / massA) * 0.48,
  )
  const carry = Math.min(0.45, 10 / Math.max(1, Math.hypot(bx, bz)))
  return {
    closing,
    speed: a.speed - Math.sign(a.speed) * loss,
    vx: bx * carry + n.x * kick,
    vz: bz * carry + n.z * kick,
    spin: Math.max(-2.4, Math.min(2.4, leverage * kick * 0.36)),
    yaw: Math.max(-0.44, Math.min(0.44, ((leverage * impulse) / massA) * 0.09)),
  }
}
