import { breakAhead } from './roadBreak'
import { fatigue } from './rest'
import { mainLane } from './traffic'
import { performanceRange, maxCruise, mph } from './powertrain'
import { models } from './cars'
import { along, length, project } from './coast'
import { nearestStop, bayX, stopOffset } from './serviceLayout.js'
import { clamp } from 'three/src/math/MathUtils.js'

export function newTrip() {
  return {
    hour: 17.4,
    food: 78,
    water: 68,
    energy: 95,
    comfort: 90,
    tanks: [75, 85, 95, 78],
    limit: 85,
    charging: null,
    density: 2,
    handling: 'arcade',
    signal: 0,
    weather: 0,
    wipers: 0,
    lamps: 0,
    graphics: 0,
    auto: false,
    dir: 1,
    destination: null,
    nav: null,
    breakTime: 0,
    breakAt: null,
    low: '',
    mileage: 0,
  }
}
export const fuelRange = [430000, 350000, 540000, performanceRange]
export function tick(trip, dt, speed, model, walk, clockRate = 1) {
  if (trip.charging) {
    const c = trip.charging
    c.left = Math.max(0, c.left - dt)
    const f = 1 - c.left / c.duration
    trip.tanks[3] = c.from + (100 - c.from) * (1 - (1 - f) ** 1.43)
    if (c.left > 0) trip.hour = (trip.hour + dt / 60) % 24
    if (!c.left) {
      if (!c.attended) trip.charging = null
      trip.tanks[3] = 100
    }
  }
  const distance = Math.abs(speed) * dt
  dt *= clockRate
  trip.hour = (trip.hour + dt / 180) % 24
  if (!trip.sleeping) fatigue(trip, dt, walk, speed)
  const exertion = walk ? 1.3 : 1
  trip.food = Math.max(0, trip.food - (exertion * dt) / 14.4)
  trip.water = Math.max(0, trip.water - (exertion * dt) / 8.1)
  trip.comfort = Math.max(0, trip.comfort - dt / 10.8)
  if (!walk) {
    trip.tanks[model] = Math.max(
      0,
      trip.tanks[model] -
        ((distance * 100) / fuelRange[model]) *
          (1 + Math.max(0, Math.abs(speed) - 30) * 0.018),
    )
    trip.mileage += distance
  }
}
export function service(trip, model, action) {
  if (action === 'fuel') {
    if (model === 3) {
      if (!trip.charging && trip.tanks[model] < 99.99) {
        const from = trip.tanks[model],
          duration = Math.ceil(3 + (100 - from) * 0.36)
        trip.charging = { from, duration, left: duration }
      }
    } else {
      trip.tanks[model] = 100
      trip.hour = (trip.hour + 0.1) % 24
    }
  } else if (action === 'comfort') {
    trip.comfort = 100
    trip.hour = (trip.hour + 0.08) % 24
  } else if (action === 'rescue') {
    trip.tanks[model] = 8
    trip.hour = (trip.hour + 0.5) % 24
  }
}
export function clock(hour) {
  const h = Math.floor(hour)
  return (
    (h % 12 || 12) +
    ':' +
    String(Math.floor((hour - h) * 60)).padStart(2, '0') +
    (h < 12 ? ' AM' : ' PM')
  )
}
export function stationDistance(p) {
  const s = nearestStop(p.s),
    a = along(s)
  return Math.hypot(
    p.x - a.x - stopOffset * Math.cos(a.angle),
    p.z - a.z + stopOffset * Math.sin(a.angle),
  )
}
export function engage(t, p) {
  t.auto = true
  // A stopped car leaving a turnout may have to cross both opposing
  // lanes. Finish the counter-steer before accelerating to cruise speed.
  t.rejoining = Math.abs(p.speed) < 1.5 && project(p.x, p.z, p.s).d > 5.6
  t.thrust = 0
  t.yawRate = 0
  t.breakTime = 0
  t.breakAt = null
  t.dir = t.destination
    ? Math.sign(t.destination.s - p.s) || 1
    : Math.cos(p.angle - along(p.s).angle) > 0
      ? 1
      : -1
}
const delta = (a, b) => Math.atan2(Math.sin(a - b), Math.cos(a - b))
// Sample local curvature in both directions. Back-propagating squared speeds
// gives a braking envelope for every bend, even when a string of opposite
// turns has almost no net heading change. Reuse it for all road users.
const spacing = 4
import { ridge } from './highland.js'
let limits
export function roadLimit(s, dir, wet = 0) {
  if (!limits) {
    const count = Math.ceil(length / spacing) + 1
    const bends = new Float32Array(count)
    let prev = along(-spacing).angle
    for (let i = 0; i < count; i++) {
      const next = along(i * spacing + spacing).angle
      const curve = Math.abs(delta(next, prev)) / (2 * spacing)
      const v2 = Math.max(10, 3.04 * (1 / Math.max(0.0001, curve) - 4.37))
      bends[i] = ridge.active(i * spacing) ? Math.min(v2, 24.58 ** 2) : v2
      if (i) bends[i - 1] = Math.min(bends[i - 1], v2)
      prev = along(i * spacing).angle
    }
    const forward = bends.slice(),
      reverse = bends
    for (let i = count - 2; i >= 0; i--)
      forward[i] = Math.min(forward[i], forward[i + 1] + 5.8 * spacing)
    for (let i = 1; i < count; i++)
      reverse[i] = Math.min(reverse[i], reverse[i - 1] + 5.8 * spacing)
    limits = { forward, reverse }
  }
  const table = dir > 0 ? limits.forward : limits.reverse
  const i = clamp(s / spacing, 0, table.length - 1.001),
    j = Math.floor(i)
  return Math.sqrt(
    (table[j] + (table[j + 1] - table[j]) * (i - j)) * (1 - 0.31 * wet),
  )
}

// Cruise follows the route in metres. Approach turns using the angle change
// ahead, blend onto the lane, then brake for destinations and service bays.
export function cruise(t, p, dt, model, driver) {
  if (t.breakTime > 0) {
    t.breakTime -= dt
    if (t.breakTime <= 0) {
      if (t.breakAt === 'end') t.dir *= -1
      t.breakAt = null
      return 'resume'
    }
    return
  }
  const dir = t.dir,
    here = along(p.s)
  t.breakAt = breakAhead(
    t,
    p.s,
    model,
    t.destination?.s ?? (dir > 0 ? length : 0),
  )
  const target = t.breakAt ?? t.destination?.s ?? (dir > 0 ? length : 0)
  const remain = (target - p.s) * dir
  const cap = Math.min(
    driver?.cap ?? Infinity,
    Math.min(t.limit ?? 85, maxCruise(models[model])) * mph,
    models[model].top,
    roadLimit(p.s, dir, t.rain || 0),
    Math.sqrt(4.25 * Math.max(0, remain - 0.42)),
  )
  // The cruise controller owns throttle and steering only. The car keeps
  // the actual position, speed and heading it entered with. No lane warp.
  const travelAngle = here.angle + (dir < 0 ? Math.PI : 0)
  const lateral =
    (p.x - here.x) * Math.cos(travelAngle) -
    (p.z - here.z) * Math.sin(travelAngle)
  const lookout =
    !t.breakAt && (t.destination?.vista || t.destination?.pullout < 0)
  const pullingOver = t.breakAt || t.destination?.service || lookout
  // Only leave the carriageway inside the gap at the service plaza.
  const approach = clamp((31 - remain) / 26, 0, 1)
  const lane = ridge.centre(
    p.s,
    Math.max(
      driver?.lane ?? mainLane,
      1.56 + 0.19 * clamp((16 - cap) / 9, 0, 1),
    ),
  )
  const goal = pullingOver
    ? lane +
      ((lookout ? (t.destination.pullout ?? -9.6) : bayX) * dir - lane) *
        approach *
        approach *
        (3 - 2 * approach)
    : lane
  const error = goal - lateral
  const headingError = Math.abs(delta(travelAngle, p.angle))
  if (
    t.rejoining &&
    (approach > 0 || (Math.abs(error) < 0.35 && headingError < 0.12))
  )
    t.rejoining = false
  const uTurn = headingError > 1.18
  t.signal =
    pullingOver && remain < 86
      ? lookout
        ? -dir
        : dir
      : driver?.signal || (Math.abs(error) > 1.55 ? Math.sign(error) : 0)
  const limit = uTurn
    ? Math.min(cap, 4.4)
    : t.rejoining
      ? Math.min(cap, 6.4)
      : pullingOver && (lookout || dir < 0) && remain < 31
        ? Math.min(cap, 5.8)
        : cap
  const accel = model === 3 ? Math.min(4.2, 140 / Math.max(p.speed, 1)) : 2.7
  const targetA = clamp((limit - p.speed) * 2, driver?.urgent ? -9 : -6, accel)
  // Permit immediate braking for a traffic cap, ease normal pedal changes.
  const jerk = driver?.urgent ? 64 : limit < p.speed - 2 ? 20 : 5
  t.thrust += clamp(targetA - t.thrust, -jerk * dt, jerk * dt)
  if (remain < 3 && p.speed > 2) t.thrust = Math.min(t.thrust, -0.45 * p.speed)
  const before = p.speed
  p.speed += t.thrust * dt
  if ((before - limit) * (p.speed - limit) <= 0) {
    p.speed = limit
    t.thrust = 0
  }
  const ds = (before + p.speed) * 0.5 * dt
  const speed = Math.abs(p.speed)
  // Pure pursuit on the actual offset lane. Use the chord to the
  // target, so a steering correction decays as its lateral error closes.
  const lead = clamp(speed * 0.62, t.rejoining ? 7.5 : 4.15, 32)
  const preview = along(p.s + dir * lead)
  const roadYaw = preview.angle + (dir < 0 ? Math.PI : 0)
  const aim =
    goal - Math.tan(driver?.steering || 0) * Math.min(lead, speed * 0.32)
  const dx = preview.x + aim * Math.cos(roadYaw) - p.x
  const dz = preview.z - aim * Math.sin(roadYaw) - p.z
  const lateralTarget = dx * Math.cos(p.angle) - dz * Math.sin(p.angle)
  const k = (-2 * lateralTarget) / Math.max(1, dx * dx + dz * dz)
  const yawCap = Math.min(speed / 4.4, 7.4 / Math.max(speed, 0.1))
  const request = clamp(
    uTurn ? Math.sign(delta(travelAngle, p.angle)) * yawCap : k * speed,
    -yawCap,
    yawCap,
  )
  t.yawRate += (request - t.yawRate) * (1 - Math.exp(-dt * 17))
  const mid = p.angle + t.yawRate * dt * 0.5
  p.angle += t.yawRate * dt
  p.x -= Math.sin(mid) * ds
  p.z -= Math.cos(mid) * ds
  p.s = clamp(project(p.x, p.z, p.s).s, 0, length)
  if (remain < 0.55) {
    p.speed = 0
    if (t.breakAt) {
      // The road controller stops here. The pedestrian controller owns
      // every transaction, including connecting and returning the lead.
      t.auto = false
      return 'service'
    }
    if (t.destination) {
      t.auto = false
      return 'arrive'
    }
    t.breakAt = 'end'
    t.breakTime = 2
    return 'turn'
  }
}
