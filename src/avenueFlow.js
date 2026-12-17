import { lanePath, pose } from './townDrive.js'
import { clearanceHit } from './recovery.js'
import { yieldSpeed } from './foot.js'
const gap = (a, b) => Math.hypot(a.x - b.x, a.z - b.z)
const brake = (metres, decel = 3.5) =>
  Math.min(
    Math.max(0, metres) * 1.6,
    Math.sqrt(2 * decel * Math.max(0, metres)),
  )
const diff = (theta) => Math.atan2(Math.sin(theta), Math.cos(theta))
export const crossingLine = (width) => width * 0.5 + 2.25
export const stopBar = (width) => crossingLine(width) + 1.85
export function intersection(spec) {
  const { widths, bearing, center, offset } = spec
  const [x, z] = center,
    c = Math.cos(bearing),
    s = Math.sin(bearing)
  const extent = widths[0] * 0.5 + 1.1
  const world = (u, v) => ({ x: x + c * u + s * v, z: z - s * u + c * v })
  const line = crossingLine(widths[1])
  const cycle = 30 + Math.ceil((2 * extent) / 1.43)
  const node = {
    ...spec,
    x,
    z,
    c,
    s,
    world,
    cycle,
    line,
    extent,
    update(clock, occupied = []) {
      node.time = clock
      const t = (clock + offset) % cycle
      const phase =
        t < 11
          ? 0
          : t < 13
            ? 1
            : t < 14.5
              ? 2
              : t < 24
                ? 3
                : t < 26
                  ? 4
                  : t < 28
                    ? 5
                    : 6
      const lap = Math.floor((clock + offset) / cycle)
      // Do not start a walk through an occupied intersection. A blocked
      // cycle stays all-red until the next green, without teleporting a walker.
      if (node.lastLap !== lap) {
        // A skipped walk leaves the person waiting on the original curb.
        if (node.lastLap === undefined) node.direction = lap % 2 ? 1 : -1
        else if (!node.skip) node.direction *= -1
        node.lastLap = lap
        node.skip = false
      }
      if (phase === 6 && node.lap !== lap) {
        node.lap = lap
        node.skip = occupied.some(
          (q) =>
            Math.abs((q.x - x) * c - (q.z - z) * s) < extent + 1.9 &&
            Math.abs((q.x - x) * s + (q.z - z) * c - line) < 3.3,
        )
      }
      node.lights = [
        phase === 0 ? 'green' : phase === 1 ? 'amber' : 'red',
        phase === 3 ? 'green' : phase === 4 ? 'amber' : 'red',
      ]
      node.walk = phase === 6 && !node.skip
      const u = Math.min(2 * extent, node.walk ? (t - 28) * 1.43 : 0)
      node.crossing = node.walk && u < 2 * extent
      node.meters = u
      node.seconds = Math.max(0, Math.ceil((2 * extent - u) / 1.43))
      node.person = world((u - extent) * node.direction, line)
    },
    approach(q) {
      const dx = q.x - x,
        dz = q.z - z
      const range = Math.max(45, (q.speed || 0) ** 2 / 7 + 8)
      if (Math.abs(dx) > range + 16 || Math.abs(dz) > range + 16) return
      const u = dx * c - dz * s,
        v = dx * s + dz * c
      const dir = q.angle - bearing,
        cos = Math.cos(dir),
        sin = Math.sin(dir)
      const axis = Math.abs(cos) >= Math.abs(sin) ? 0 : 1
      const lateral = Math.abs(axis ? v : u)
      if (lateral > widths[axis] / 2 + 1.2) return
      const distance =
        (axis ? u * Math.sign(sin) : v * Math.sign(cos)) -
        stopBar(widths[1 - axis]) -
        2.8
      if (distance < -1.05 || distance > range) return
      const lamp = node.lights[axis]
      if (
        lamp === 'green' ||
        (lamp === 'amber' && distance < (q.speed || 0) ** 2 / 8 + 0.3)
      )
        return
      return {
        distance,
        axis,
        lamp,
        street: spec.roads[1 - axis],
        cap: brake(distance),
      }
    },
  }
  node.update(0)
  return node
}

// Compare swept travel lanes before vehicles enter an unsignalled junction.
// A driver already entering the crossing keeps priority. The player's route
// breaks close ties, so cross traffic waits back instead of blocking the turn.
function projected(v, path, d, limit) {
  const samples = [v]
  for (let offset = 2; offset <= limit; offset += 2) {
    if (d + offset >= path.at(-1).d) break
    samples.push(pose(path, d + offset))
  }
  return samples
}
function approachSpeed(v, q, forecast) {
  if (gap(v, q) > 33 || Math.cos(v.angle - q.angle) > 0.83) return Infinity
  const other = forecast.get(q)
  if (!other) return Infinity
  const own = forecast.get(v)
  for (let a = 1; a < own.length; a++) {
    for (let b = 0; b < other.length; b++) {
      const dx = own[a].x - other[b].x,
        dz = own[a].z - other[b].z
      if (dx * dx + dz * dz > 25 || clearanceHit(own[a], other[b]) <= 0)
        continue
      // The order of the forecast is stable. Never have two moving
      // vehicles brake for each other in the middle of an intersection.
      if (a + 1 < b) return Infinity
      if (b && a <= b + 1 && v.rank < (q.rank ?? -1)) return Infinity
      return brake(2 * a - 3.4)
    }
  }
  return Infinity
}
export function avenueFlow(spec, lines) {
  const nodes = spec.intersections.map(intersection)
  const paths = lines.map(({ chain }) =>
    lanePath(chain.map(([x, z, w]) => ({ x: x / 100, z: z / 100, w }))),
  )
  // Sampling the lane once keeps candidate lookup local even on long drives.
  const cells = new Map()
  for (const [i, path] of paths.entries()) {
    // Leave the continuation clear of new arrivals.
    const cutoff = path.at(-1).d - Math.max(185, lines[i].runout + 18)
    for (let d = 15; d < cutoff; d += 19) {
      const q = pose(path, d),
        key = Math.floor(q.x / 95) + '/' + Math.floor(q.z / 95)
      if (!cells.has(key)) cells.set(key, [])
      cells.get(key).push({ ...q, path, d })
    }
  }
  let clock = 0,
    retry = 0,
    active = false,
    rotation = 0
  const fleet = []
  function stop(q) {
    let best
    for (const n of nodes) {
      const a = n.approach(q)
      if (a && (!best || a.distance < best.distance)) best = a
    }
    return best
  }
  function clear() {
    fleet.length = 0
    active = false
    retry = 0
  }
  function refill(focus, count, clearance, car) {
    const i = Math.floor(focus.x / 95),
      j = Math.floor(focus.z / 95)
    const options = []
    for (let a = i - 2; a <= i + 2; a++)
      for (let b = j - 2; b <= j + 2; b++) {
        for (const q of cells.get(a + '/' + b) || []) {
          const distance = gap(focus, q)
          if (
            distance < (active ? 89 : 24) ||
            distance > 169 ||
            gap(car, q) < 9
          )
            continue
          // Keep terminating routes out of the arrival zone. A car at the
          // last sample has no outgoing lane on which to clear the junction.
          if (
            gap(q.path.at(-1), focus) < 105 ||
            nodes.some((n) => gap(n, q) < 20)
          )
            continue
          const toward =
            ((q.x - focus.x) * Math.sin(q.angle) +
              (q.z - focus.z) * Math.cos(q.angle)) /
            distance
          if (active && toward < 0.26) continue
          const rank =
            distance + Math.sin(q.d * 0.038 + rotation) * 17 - toward * 12
          options.push({ q, rank })
        }
      }
    options.sort((a, b) => a.rank - b.rank)
    for (const { q } of options) {
      if (fleet.filter(Boolean).length >= count) break
      if (
        fleet.some(
          (b) =>
            b &&
            (gap(b, q) < 13 || (b.path === q.path && Math.abs(q.d - b.d) < 46)),
        )
      )
        continue
      if (!clearance(q)) continue
      const speed = Math.min(6, stop(q)?.cap ?? Infinity)
      const a = {
        ...q,
        speed,
        signal: 0,
        delay: 0,
        desired: 8.6 + 1.85 * Math.sin(q.d),
      }
      const slot = fleet.findIndex((b) => !b)
      if (slot < 0) fleet.push(a)
      else fleet[slot] = a
    }
    rotation += 0.37
  }
  function update(
    dt,
    focus,
    car,
    density,
    walking,
    rain,
    clearance = () => true,
    plan,
  ) {
    clock += dt
    const count = density === 0 ? 0 : density === 1 ? 4 : 10
    if (fleet.length > count) fleet.length = count
    const occupied = [car, ...fleet.filter(Boolean)]
    for (const n of nodes) n.update(clock, occupied)
    retry -= dt
    if (retry <= 0) {
      retry = 0.62
      if (count) refill(focus, count, clearance, car)
      active = true
    }
    const forecast = new Map()
    if (plan && !plan.rescue && !walking && car.speed > 0.5 && !stop(car))
      forecast.set(car, projected(car, plan.path, plan.d, 18))
    for (const [rank, v] of fleet.entries()) {
      if (!v || stop(v)) continue
      v.rank = rank
      forecast.set(v, projected(v, v.path, v.d, 18))
    }
    for (let i = 0; i < fleet.length; i++) {
      const v = fleet[i]
      if (!v) continue
      v.beforeD = v.d
      const end = v.path.at(-1).d
      if (
        gap(focus, v) > 198 ||
        ((v.d >= end - 0.3 || v.delay > 10) && gap(focus, v) > 58)
      ) {
        fleet[i] = null
        continue
      }
      const wait = stop(v)
      let target = Math.min(
        v.desired * (1 - 0.24 * rain),
        wait?.cap ?? Infinity,
        brake(end - v.d),
      )
      const bend = diff(pose(v.path, v.d + 10).angle - v.angle)
      v.signal = Math.abs(bend) > 0.42 ? -Math.sign(bend) : 0
      if (Math.abs(bend) > 0.28) target = Math.min(target, 4.2)
      const s = Math.sin(v.angle),
        c = Math.cos(v.angle)
      for (const q of occupied) {
        if (q === v) continue
        if (forecast.has(v))
          target = Math.min(target, approachSpeed(v, q, forecast))
        const dx = v.x - q.x,
          dz = v.z - q.z,
          forward = s * dx + c * dz
        if (forward <= 0 || forward > 35) continue
        const side = Math.abs(dx * c - dz * s)
        if (side < 2.24) {
          // Break mutual yielding on unsignalled bends. Actual overlap is
          // still checked on the predicted pose below.
          if (
            q !== car &&
            Math.cos(q.angle - v.angle) < 0.68 &&
            Math.abs(dx * Math.cos(q.angle) - dz * Math.sin(q.angle)) < 2.24 &&
            fleet.indexOf(q) > i
          )
            continue
          const following = Math.cos(q.angle - v.angle) > 0.68
          target = Math.min(
            target,
            brake(forward - 6.4 - (following ? v.speed * 0.67 : 0)),
          )
        }
      }
      if (walking)
        target = Math.min(
          target,
          yieldSpeed(
            (v.x - focus.x) * s + (v.z - focus.z) * c,
            (v.x - focus.x) * c - (v.z - focus.z) * s,
            rain,
          ),
        )
      let speed = Math.max(
        0,
        v.speed + Math.min(2.1 * dt, Math.max(-6.8 * dt, target - v.speed)),
      )
      const d = Math.min(end, v.d + speed * dt),
        next = pose(v.path, d)
      if (
        speed > 0 &&
        (occupied.some((q) => q !== v && clearanceHit(q, next) > 0) ||
          (walking && gap(focus, next) < 2.95) ||
          nodes.some((n) => n.crossing && gap(n.person, next) < 3) ||
          !clearance(next))
      )
        speed = 0
      if (speed > 0) Object.assign(v, next, { d })
      v.speed = speed
      v.delay = speed < 0.1 && !wait ? v.delay + dt : 0
    }
  }
  return {
    nodes,
    paths,
    fleet,
    stop,
    update,
    clear,
    get clock() {
      return clock
    },
    blocks(x, z, r, from) {
      return nodes.some(
        (n) =>
          n.crossing &&
          Math.hypot(x - n.person.x, z - n.person.z) <
            (r > 0.5 ? 2.75 : r + 0.28) &&
          Math.hypot(x - n.person.x, z - n.person.z) <=
            gap(n.person, from) + 1e-7,
      )
    },
  }
}
