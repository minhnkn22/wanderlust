// Cars use the centre of the branch. Foot traffic keeps to the strip
// between the tree wells and the parking lane, outside the crossing.
import { branchAt, townNodes, stationIndex } from './townNetwork.js'
import { lotHit } from './townBlocks.js'
import { project } from './drivePath.js'
import { blockAt, deckLevel, edges, localIndex } from './blockGraph.js'

export function sidewalkPaths(nodes, clear) {
  const paths = []
  for (const n of nodes)
    for (const [i, a] of n.arms.entries()) {
      for (const side of [-1, 1]) {
        const seed = Math.floor(n.s) + i * 73 + (side + 1) * 21
        const u = side * (a.width / 2 + 0.63)
        const x = n.x - a.dz * u,
          z = n.z + a.dx * u
        let start, end
        for (let d = 12; d < Math.min(a.length - 2, 53); d++) {
          if (!clear(x + a.dx * d, z + a.dz * d, n.s)) {
            if (start) break
            continue
          }
          start ??= d
          end = d
        }
        if (!start || end - start < 9) continue
        paths.push({
          s: n.s,
          n,
          a,
          x,
          z,
          u,
          start,
          end,
          seed,
          id: n.id + '-' + i + '-' + side,
        })
      }
    }
  return paths
}
export const nearbyPaths = stationIndex(
  sidewalkPaths(townNodes, (x, z, s) => {
    const p = project(x, z, s, 155)
    return (
      p.d > 9.6 && (p.side > 0 || p.coast > p.d + 3) && !lotHit(x, z, 0.57, s)
    )
  }),
)

// Give directions to a road that is reachable through this neighbourhood.
// Carry the gate name inland along the shortest connected streets.
function gatesFor(graph) {
  const gates = new Map(),
    queue = []
  for (const e of graph)
    for (const n of [e.from, e.to])
      if (n.gate && !gates.has(n)) {
        gates.set(n, { street: n.gate.n.street, distance: n.gate.a.length })
        queue.push(n)
      }
  for (let i = 0; i < queue.length; i++) {
    const n = queue[i],
      gate = gates.get(n)
    for (const e of n.edges) {
      const next = e.from === n ? e.to : e.from
      const distance = gate.distance + e.length
      const old = gates.get(next)
      if (
        old &&
        (distance > old.distance ||
          (distance === old.distance && old.street <= gate.street))
      )
        continue
      gates.set(next, { street: gate.street, distance })
      queue.push(next)
    }
  }
  return gates
}

// The outer metre belongs to street furniture. Leave at least .6 m to
// either side of the walker, and keep each turn clear of crossings.
export function blockWalks(a, main, clear) {
  const paths = []
  if (!a.name || !main) return paths
  const n = a.from
  for (const side of [-1, 1]) {
    const u = side * (a.width * 0.5 + 1.71)
    const x = n.x - a.dz * u,
      z = n.z + a.dx * u
    let start
    const finish = (end) => {
      if (start !== undefined && end - start >= 11) {
        const id = 'walk-' + a.id + '-' + side + '-' + start
        let hash = 0
        for (const c of id) hash = (Math.imul(hash, 31) + c.charCodeAt(0)) >>> 0
        const s = n.s + ((a.to.s - n.s) * (start + end) * 0.5) / a.length
        paths.push({
          n,
          a,
          u,
          x,
          z,
          id,
          seed: hash % 100000,
          s,
          start,
          end,
          main,
        })
      }
      start = undefined
    }
    for (let d = 14; d <= a.length - 14; d++) {
      const s = n.s + ((a.to.s - n.s) * d) / a.length
      if (!clear(x + d * a.dx, z + d * a.dz, s)) finish(d - 1)
      else {
        start ??= d
        if (d - start >= 80) {
          finish(d)
          d += 4
        }
      }
    }
    finish(Math.floor(a.length - 14))
  }
  return paths
}

const mainRoads = gatesFor(edges)
const blocks = localIndex(
  edges,
  ({ from: a, to: b }) => [
    Math.min(a.x, b.x),
    Math.min(a.z, b.z),
    Math.max(a.x, b.x),
    Math.max(a.z, b.z),
  ],
  100,
)
const walks = new Map()
function available(x, z, s) {
  if (blockAt(x, z, 1.65) || branchAt(s, x, z, 2.4) || lotHit(x, z, 1.28, s))
    return false
  const p = project(x, z, s, 540)
  return p.d > 13 && (p.side > 0 || p.d + 2 < p.coast)
}

// Query in world space. A return leg inland can be close to a street
// whose start station is well outside the current highway bucket.
export function localWalks(x, z) {
  const paths = []
  for (const a of blocks(x, z)) {
    if (!walks.has(a)) {
      const f = mainRoads.get(a.from),
        t = mainRoads.get(a.to)
      const nearest = !t || f?.distance <= t.distance ? f : t
      walks.set(a, blockWalks(a, nearest?.street, available))
    }
    paths.push(...walks.get(a))
  }
  return paths
}

// A half-second ease at both ends of a walk, followed by a pause while
// turning. Compute travel in metres so feet, posture and speed agree.
export function strollAt(path, seconds) {
  const { a, start, end, seed, x, z } = path
  const v = 1.13 + (seed % 23) * 0.012,
    L = end - start,
    ramp = 0.5
  const duration = L / v + ramp,
    leg = duration + 2.2
  const t = (seconds + seed * 1.237) % (2 * leg)
  const back = t >= leg
  const u = t % leg
  const until = Math.max(0, duration - u)
  const speed = v * Math.min(1, u / ramp, until / ramp)
  const distance =
    u < ramp
      ? (v * u * u) / (2 * ramp)
      : until < ramp
        ? L - (v * until * until) / (2 * ramp)
        : v * (u - ramp * 0.5)
  const d = back ? end - distance : start + distance
  const turn = Math.max(0, Math.min(1, (u - duration - 0.52) / 1.13))
  const angle =
    a.angle + (back ? 0 : Math.PI) + Math.PI * turn * turn * (3 - 2 * turn)
  return {
    x: x + d * a.dx,
    z: z + d * a.dz,
    angle,
    y: path.main ? deckLevel(a, d) + 0.12 : undefined,
    speed,
    travel: (back ? L : 0) + distance,
  }
}
