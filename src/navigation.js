import { kitchenPins } from './goldenRoute'
import { streetPins } from './builder/golden'
import { lodges } from './lodges.js'
import chapter from './builder/malibu.json'
import { maneuvers } from './wayfinding'
import { laneGuide } from './townDrive'
import { placesOfInterest } from './stops'
import { network, distanceTo } from './streets.js'
import { along, stops, length } from './coast'
import { brand } from './roadside'
import { nextStop } from './services'
import { streetAt } from './district'

import { districts } from './builder'
const ordered = [...districts.values()].sort((a, b) => a.station - b.station)
export const endpoints = [ordered[0], ordered.at(-1)]
export const places = [
  ...stops.map(([name, s], i) => ({
    name,
    s,
    id:
      i === 0
        ? endpoints[0].id
        : i === stops.length - 1
          ? endpoints[1].id
          : 'route',
    district: i === 0 || i === stops.length - 1,
    x: 3,
    z: 0,
  })),
  ...placesOfInterest,
  ...streetPins().map((q) => ({ ...q, s: districts.get(q.id).station })),
  ...ordered.flatMap((d) =>
    (d.landmarks || []).map(({ name, point: [x, z], pier, finish }) => ({
      id: d.id,
      s: d.station,
      name,
      x,
      z,
      pier,
      finish,
    })),
  ),
  ...chapter.stops
    .filter((q) => q.station && !q.guide)
    .map((q) => ({
      name: q.name,
      id: 'route',
      x: 3,
      z: 0,
      s: q.station,
      outing: q.id,
      pullout: q.pullout,
    })),
  { name: 'Carbon Beach', id: 'route', x: 3, z: 0, s: 16300 },

  ...Array.from(districts.values()).flatMap((d) => [
    ...(d.station > 0 && d.station < length
      ? [
          {
            id: d.id,
            name: d.name,
            excursion: d.excursion,
            keywords:
              d.excursion &&
              [
                d.excursion.road,
                d.excursion.address,
                '101 supercharger EV charge charging inland',
              ].join(' '),
            s: d.station,
            x: d.spawn[0],
            z: d.spawn[1],
            district: true,
          },
        ]
      : []),
    ...d.businesses.map((v) => ({
      id: d.id,
      name: v.retail ? v.banner : v.name,
      address: v.address,
      hotel: v.kind === 'hotel',
      keywords:
        v.precinct ||
        v.address ||
        (v.retail
          ? d.mall.name +
            ' mall shopping ' +
            v.kind +
            ' ' +
            (v.kind === 'barber' ? 'hair salon' : 'clothes clothing') +
            ' delivery'
          : d.mall && !v.parking && v.kind === 'cafe'
            ? 'delivery work'
            : ''),
      s: d.station,
      ...v.door,
      venue: v.uid,
    })),
  ]),
  ...lodges.map(({ uid, name, s }) => ({
    uid,
    name,
    s,
    id: 'route',
    lodge: true,
    service: true,
    keywords: 'motel inn lodging hotel sleep rest room overnight nap',
  })),
  ...kitchenPins,
]
export const distance = (m) =>
  Math.abs(m) < 402
    ? Math.round(Math.abs(m) * 3.281) + ' ft'
    : (Math.abs(m) / 1609.344).toFixed(Math.abs(m) < 16093 ? 1 : 0) + ' mi'
export const region = (id) => districts.get(id)?.name ?? 'Highway 1'

function routeTo(data, goal) {
  const { nodes, segments } = network(data),
    cost = new Float64Array(nodes.length).fill(Infinity)
  const via = [],
    queue = []
  function add(n, d, next) {
    if (cost[n.i] <= d) return
    cost[n.i] = d
    via[n.i] = next
    queue.push(n)
  }
  for (const n of nodes) {
    const d = distanceTo(n, goal)
    if (d < 64) add(n, d * 2, null)
  }
  if (!queue.length) {
    const n = nodes.reduce((a, b) =>
      distanceTo(a, goal) < distanceTo(b, goal) ? a : b,
    )
    add(n, distanceTo(n, goal), null)
  }
  for (let j = 0; j < queue.length; j++) {
    const n = queue[j]
    for (const [v, d] of n.edges) add(v, cost[n.i] + d, n)
  }
  return (p) => {
    let best = Infinity,
      link = null,
      foot = null
    for (const { a, b, dx, dz } of segments) {
      const t = Math.min(
        1,
        Math.max(
          0,
          ((p.x - a.x) * dx + (p.z - a.z) * dz) / (dx * dx + dz * dz),
        ),
      )
      const q = { x: a.x + dx * t, z: a.z + dz * t }
      const gap = distanceTo(q, p)
      if (gap > best / 12) continue
      for (const n of [a, b]) {
        const score = gap * 12 + distanceTo(q, n) + cost[n.i]
        if (score < best) {
          best = score
          link = n
          foot = q
        }
      }
    }
    const line = [p.x, p.z]
    if (foot && distanceTo(p, goal) > 34) {
      line.push(foot.x, foot.z)
      while (link) {
        line.push(link.x, link.z)
        link = via[link.i]
      }
    }
    line.push(goal.x, goal.z)
    return line
  }
}
// Approach the marked crossing on foot. Keep the delivery destination
// stable even when the player checks the map from another district.
function parcelPath(plan, p, goal) {
  const line = [p.x, p.z]
  const { edge, opposite, z } = plan.street.across
  const dir = goal.x < opposite ? -1 : 1
  const start = dir < 0 ? edge + 1.03 : opposite - 1.03
  const exit = dir < 0 ? opposite - 1.03 : edge + 1.03
  const from = plan.locate(p.x, p.z)
  if (from?.inside && from.venue.uid !== goal.venue)
    line.push(from.venue.door.x, from.venue.z)
  if ((start - p.x) * dir > 1) line.push(start, z)
  if ((exit - p.x) * dir > 0.85) line.push(exit, z)
  line.push(goal.x, goal.z)
  return line
}
export function directions(area, p, target, walking = false) {
  if (!target) return null
  if (area.id === 'route') {
    const district = districts.get(target.id)
    const delta = target.s - p.s,
      dir = Math.sign(delta) || 1
    const turn = Math.cos(p.angle - along(p.s).angle) * dir < 0
    const line = []
    for (let m = 0; m < Math.min(Math.abs(delta), 4400); m += 6) {
      const a = along(p.s + m * dir)
      line.push(a.x, a.z)
      if (m >= 490) m += 18
    }
    if (Math.abs(delta) < 4400) {
      const end = along(target.s)
      line.push(end.x, end.z)
      if (district?.junction)
        line.push(
          end.x + 25 * Math.cos(end.angle),
          end.z - 25 * Math.sin(end.angle),
        )
    }
    return {
      d: Math.abs(delta),
      line,
      turn,
      instruction: turn
        ? 'Turn around'
        : district?.junction && Math.abs(delta) < 185
          ? (dir > 0 ? 'Right' : 'Left') + ' · ' + district.road
          : dir > 0
            ? 'North on Highway 1'
            : 'South on Highway 1',
    }
  }
  const goal =
    target.id === area.id
      ? target
      : area.plan.junction || { x: area.data.entry[0], z: area.data.entry[1] }
  const cacheKey =
    (walking ? 'foot' : 'drive') +
    goal.x +
    '-' +
    goal.z +
    JSON.stringify(goal.scenic ?? null)
  if (area.goalKey !== cacheKey) {
    area.goalKey = cacheKey
    area.route = walking
      ? routeTo(area.data, goal)
      : laneGuide(
          area.data,
          goal === target ? goal : null,
          area.plan.junction,
          area.plan.region.drivingSide === 'left' ? -1 : 1,
        )
  }
  const line =
    goal.delivery && area.plan.street
      ? parcelPath(area.plan, p, goal)
      : area.route(p)
  let d = 0,
    instruction =
      goal === target ? 'Continue to destination' : 'Join Highway 1',
    turn = 0
  for (let j = 2; j < line.length; j += 2) {
    const dx = line[j] - line[j - 2],
      dz = line[j + 1] - line[j - 1]
    d += Math.hypot(dx, dz)
    if (!turn && Math.hypot(line[j] - p.x, line[j + 1] - p.z) > 13) {
      const theta = Math.atan2(p.x - line[j], p.z - line[j + 1]) - p.angle
      turn = Math.atan2(Math.sin(theta), Math.cos(theta))
      const street = streetAt(line[j], line[j + 1], area.data.labels).name
      if (d > 8)
        instruction =
          (Math.abs(turn) > 2.45
            ? 'Turn around'
            : Math.abs(turn) < 0.42
              ? 'Continue'
              : turn > 0
                ? 'Left'
                : 'Right') +
          ' · ' +
          street
    }
  }
  if (goal.delivery)
    instruction =
      line.length > 4
        ? 'Follow the crossing · ' + goal.name
        : 'Deliver at the counter · ' + goal.name
  if (goal !== target && d < 23)
    instruction = area.plan.junction
      ? (target.s < area.plan.station ? 'Left' : 'Right') +
        ' · ' +
        area.plan.junction.route
      : 'Continue onto ' + (area.plan.gateway?.route || 'Highway 1')
  return { d, line, instruction, turn: Math.abs(turn) > 2.45 }
}
export function serviceTarget(p) {
  const dir = Math.cos(p.angle - along(p.s).angle) > 0 ? 1 : -1
  let s = nextStop(p.s, dir)
  if (s < 0 || s > length) s = nextStop(p.s, -dir)
  return { name: brand(s)[0] + ' · EV & Fuel', s, id: 'route', service: true }
}

export function guideRoute(n, area, p, target, walking, recovery) {
  if (!n || !target) return
  n.goal = target
  const local = target.id === area.id
  n.total =
    n.d +
    (local || area.id === 'route' ? 0 : Math.abs(target.s - area.plan.station))
  const finish = { kind: 'arrive', d: n.d, label: target.name }
  if (recovery) {
    n.next = { kind: 'uturn', d: 0, label: 'Finding a clear lane' }
    return
  }
  if (area.id === 'route') {
    const plan = districts.get(target.id)
    n.next = n.turn
      ? { kind: 'uturn', d: 0, label: 'Turn around' }
      : plan?.excursion
        ? {
            kind: 'straight',
            d: n.d,
            label: 'Transfer · ' + plan.excursion.road,
          }
        : plan?.junction
          ? {
              kind: target.s > p.s ? 'right' : 'left',
              d: n.d,
              label: plan.road,
            }
          : plan
            ? { kind: 'straight', d: n.d, label: plan.name }
            : finish
    if (n.d > 1800 && !n.turn) {
      const north = target.s > p.s
      const waypoint = (north ? stops : [...stops].reverse()).find(([, s]) =>
        north
          ? s > p.s + 400 && s < target.s - 300
          : s < p.s - 400 && s > target.s + 300,
      )
      if (waypoint)
        n.next = {
          kind: 'straight',
          d: Math.abs(waypoint[1] - p.s),
          label: 'Hwy 1 ' + (north ? 'N' : 'S') + ' · ' + waypoint[0],
        }
    }
    return
  }
  const turns = maneuvers(n.line, p.angle)
  const describe = (cue) => {
    if (!cue.after) return { ...cue, label: 'Turn around' }
    const road = streetAt(cue.after.x, cue.after.z, area.data.labels)
    return {
      ...cue,
      label:
        road.d < 400
          ? road.name
          : cue.kind === 'left'
            ? 'Turn left'
            : 'Turn right',
    }
  }
  const exit = local
    ? finish
    : {
        kind: area.plan.junction
          ? target.s < area.plan.station
            ? 'left'
            : 'right'
          : 'straight',
        d: n.d,
        label:
          area.plan.gateway?.route || area.plan.junction?.route || 'Highway 1',
      }
  n.next = turns.length && n.d > 18 ? describe(turns[0]) : exit
  if (turns[1] && turns[1].d - turns[0].d < 160) n.then = describe(turns[1])
  if (walking && n.d < 45) {
    n.next = exit
    n.then = null
  }
  if (target.delivery) n.next = { ...n.next, label: n.instruction }
}
