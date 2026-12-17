import { edges, blockAt, localIndex } from './blockGraph.js'
import { project } from './drivePath.js'
import { lotHit } from './townBlocks.js'
import { stationIndex, townNodes, branchAt, curbOffset } from './townNetwork.js'
import { parkedVehicles } from './rightOfWay.js'

// Parallel bays on wide sections beyond the crosswalk. Local station and
// side determine the seed so adding a town doesn't reshuffle its neighbours.
export function curbLots(nodes, clear) {
  const bays = []
  for (const n of [...nodes].sort((a, b) => a.s - b.s)) {
    for (const a of n.arms) {
      const offset = curbOffset(a, n.block)
      if (offset == null) continue
      for (const sign of [-1, 1]) {
        let seed =
          (Math.round(100 * n.s) + Math.floor(a.angle * 1024) + sign * 1553) >>>
          0
        const random = () =>
          (seed = (Math.imul(seed, 1664525) + 1013904223) >>> 0) / 4294967296
        const u = sign * offset,
          angle = a.angle + (sign < 0 ? Math.PI : 0)
        for (
          let d = 19 + random() * 9;
          d < a.length - (n.block ? 18 : 4);
          d += 8 + random() * 9
        ) {
          if (random() < 0.44) continue
          const x = n.x + a.dx * d - a.dz * u,
            z = n.z + a.dz * d + a.dx * u
          const s = n.block ? n.s + ((a.to.s - n.s) * d) / a.length : n.s
          if (![-2, 0, 2].every((k) => clear(x + a.dx * k, z + a.dz * k, s)))
            continue
          if (
            bays.some(
              (b) =>
                Math.abs(b.s - s) < 240 && (b.x - x) ** 2 + (b.z - z) ** 2 < 33,
            )
          )
            continue
          const bay = { s, x, z, angle, salt: seed }
          if (n.block) bay.block = a.id
          bays.push(bay)
        }
      }
    }
  }
  return bays
}
function space(x, z, s) {
  const p = project(x, z, s, 150)
  return p.d > 12 && (p.side > 0 || p.coast > p.d + 4) && !lotHit(x, z, 1.45, s)
}
// Reuse the seeded parallel-bay layout. The 18 m end margin keeps the
// bumper more than 15 m from either junction, including the gate seam.
export function blockLots(links, clear = space) {
  return curbLots(
    links.map((edge) => ({
      x: edge.from.x,
      z: edge.from.z,
      s: edge.from.s,
      block: true,
      arms: [edge],
    })),
    clear,
  )
}
export function townParking() {
  const arms = curbLots(townNodes, space)
  const blocks = blockLots(edges)
  const nearBays = stationIndex(arms)
  const bounds = ({ x, z }) => [x, z, x, z]
  const nearbyBlocks = localIndex(blocks, bounds, 120)
  // Collision queries also run ahead of the streamed view during Auto.
  const obstacles = localIndex([...arms, ...blocks], bounds, 7)
  const cars = parkedVehicles((x, z, r, visit) =>
    obstacles(x, z).some((bay) => visit({ bay })),
  )
  return {
    parkedBlocked: cars.near,
    bayAt: cars.bayAt,
    pushCar: (car) =>
      cars.push(
        car,
        (q, except) =>
          (!!branchAt(q.s, q.x, q.z, 1.5) || !!blockAt(q.x, q.z, 1.5)) &&
          space(q.x, q.z, q.s) &&
          !cars.near(q.x, q.z, 1.3, except),
      ),
    nearby(s, x, z) {
      const active = nearBays(s)
      return x == null ? active : active.concat(nearbyBlocks(x, z))
    },
  }
}
