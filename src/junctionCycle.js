import { project } from './drivePath.js'
import plan from './builder/cornerSignals.json' with { type: 'json' }

// Times are elapsed simulation seconds, independent of the day/night multiplier.
// A straight-through road has two green entries together. At a turning route
// each entry follows the lamp for its own direction of approach.
export const barDistance = 13
const carMargin = 3.3
const period = 34
const half = period / 2
const tau = Math.PI * 2

export function controlIndex(pack) {
  const records = new Map()
  if (pack.version !== 1) throw Error('Unknown junction control version')
  for (const { id, offset, evidence } of pack.sites) {
    if (!id || records.has(id) || !Number.isFinite(offset) || !evidence)
      throw Error('Invalid junction control ' + id)
    records.set(id, offset)
  }
  return records
}
const records = controlIndex(plan)
export const isControlled = (node) => records.has(node.id)

// 12 seconds of green, 3.5 seconds of yellow, then 1.5 seconds all-red.
// Retain the numeric lamp order of signalStreet's physical stack.
export function phase(time, axis, offset) {
  const pos = (((time + offset + axis * half) % period) + period) % period
  return pos < 12 ? 2 : pos < 15.5 ? 1 : 0
}

export function controlFrame(node, index = records, projectToRoute = project) {
  const legs = [...node.entries, ...node.arms]
  const start = node.entries.find((p) => p.dir === 1)
  if (
    !start ||
    !node.entries.some((p) => p.dir === -1) ||
    legs.length !== 4 ||
    !index.has(node.id)
  )
    throw Error('Need two route legs and two side streets at ' + node.id)
  const approaches = legs.map((leg) => {
    // Street names describe the intersecting roadway at the sign.
    const angle = leg.angle
    const yaw = angle + Math.PI
    const axis = Math.abs(Math.cos(angle - start.angle)) > 0.707 ? 0 : 1
    const sin = Math.sin(yaw),
      cos = Math.cos(yaw)
    const right = legs.reduce((best, v) =>
      Math.sin(v.angle - angle) > Math.sin(best.angle - angle) ? v : best,
    )
    const forward = legs.reduce((best, v) =>
      Math.cos(angle - v.angle) < Math.cos(angle - best.angle) ? v : best,
    )
    // A skewed side street and a rounded turn both move the shared corner.
    // Place the pole on the outside bisector and keep it off the drive lanes.
    const vx = -Math.sin(right.angle) - Math.sin(forward.angle)
    const vz = -Math.cos(right.angle) - Math.cos(forward.angle)
    const dist = Math.abs(
      vx * Math.cos(right.angle) - vz * Math.sin(right.angle),
    )
    const scale = (Math.max(forward.width, right.width) / 2 + 1.42) / dist
    let dx = scale * vx,
      dz = scale * vz
    for (let k = 0; k < 20; k++) {
      if (projectToRoute(node.x + dx, node.z + dz, node.s).d >= 7.12) break
      dx += vx * 0.375
      dz += vz * 0.375
    }
    const u = cos * dx - sin * dz
    const depth = -sin * dx - cos * dz
    const plane = (x, z) => [cos * x + sin * z, -sin * x + cos * z]
    return {
      dir: leg.dir,
      axis,
      yaw,
      plane,
      base: [node.x + dx, node.z + dz],
      u,
      depth,
      label: right.name || node.cross,
    }
  })
  if (approaches.filter((v) => v.axis === 1).length !== 2)
    throw Error('Unpaired signal legs at ' + node.id)
  const inbound = approaches.filter((a) => a.dir).sort((a, b) => b.dir - a.dir)
  return { node, offset: index.get(node.id), approaches, inbound }
}

// Independent of streamed meshes. Intersections need to be known hundreds
// of metres ahead at high speed, and must keep cycling while out of sight.
export function roadControls(nodes, index = records) {
  const sites = nodes
    .filter((n) => index.has(n.id))
    .map((n) => controlFrame(n, index))
    .sort((a, b) => a.node.s - b.node.s)
  return (actor, time, wet = 0) => {
    const { d, sign, speed } = actor
    const stop = barDistance + carMargin
    let i = 0,
      j = sites.length
    const limit = d + sign * barDistance
    while (i < j) {
      const k = (i + j) >> 1
      if (sites[k].node.s < limit) i = k + 1
      else j = k
    }
    const site = sites[sign === 1 ? i : i - 1]
    if (!site) return null
    const distance = (site.node.s - d) * sign - stop
    if (distance > 1120) return null
    const leg = site.inbound[sign > 0 ? 0 : 1]
    const lamp = phase(time, leg.axis, site.offset)
    const room = Math.max(0, distance)
    // The speed envelope includes response time of the cruise controller
    // and is valid while the lamp is green. This keeps the amber dilemma
    // zone shorter than one cycle's clearance interval.
    const braking = 2.95 - 0.65 * wet
    const coast = Math.sqrt(17 * 17 + 2 * braking * Math.max(0, room - 66))
    const amberClear =
      lamp === 1 && speed > 1 && room < (speed * speed) / 8 + speed * 0.45
    const hold = lamp !== 2 && !amberClear
    const lag = 0.84 * braking
    const cap = hold
      ? Math.min(coast, Math.sqrt(lag * lag + 2 * braking * room) - lag)
      : coast
    const out = site.inbound[sign > 0 ? 1 : 0]
    const angle = (out.yaw - Math.PI - leg.yaw) % tau
    const turning = Math.abs(Math.cos(angle)) < 0.74
    return {
      distance,
      period,
      cap,
      hold,
      lamp,
      label: leg.label,
      turn: turning && distance < 50 ? -Math.sign(Math.sin(angle)) : 0,
    }
  }
}
