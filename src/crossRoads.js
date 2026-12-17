import { entryClearance } from './coffeeStops.js'
import { blockAt } from './blockGraph.js'
import { Batch } from './geometry.js'
import { pavement } from './environment.js'
import { paving } from './world.js'
import { nearNodes, branchAt } from './townNetwork.js'
import { isControlled, barDistance } from './junctionCycle.js'
import { mountSignals } from './cornerSignals.js'
import { project } from './drivePath.js'
import { lotHit } from './townBlocks.js'
import { ridge } from './highland.js'

const ivory = 0xe5e3d6,
  yellow = 0xf4b73c
// Absolute heights shared with the contact query, even where the primary
// road changes direction. Side roads inherit the grade at their foot.
export function crossGrade(node, x, z) {
  return ridge.height(project(x, z, node.s, 115).s)
}
export function armLevel(p, x, z) {
  const t = branchAt(p.s, x, z, 2.25)
  if (!t) return null
  const { n, a, d, u } = t
  const curb = d > 9.3 && Math.abs(u) > a.width * 0.5
  return crossGrade(n, x, z) + (curb ? 0.122 : 0.018)
}
function paintCrossing(n, tar, m, trees, solids) {
  const lit = isControlled(n)
  const road = (row, w) => {
    for (let i = -w + 0.54; i < w - 0.26; i += 0.94)
      row(i, i + 0.4, 8.5, 11.62, 0.048, ivory)
    row(-w + 0.22, -0.16, barDistance - 0.16, barDistance + 0.16, 0.044, ivory)
  }
  // Positive local distance runs out from the intersection in each arm.
  // On a right-hand road the approaching lane is the negative half.
  for (const [i, a] of [...n.arms, ...n.entries].entries()) {
    const xdir = -Math.sin(a.angle),
      zdir = -Math.cos(a.angle),
      w = a.width * 0.5
    const pt = (u, t, h) => {
      const x = n.x + t * xdir - u * zdir,
        z = n.z + t * zdir + u * xdir
      return [x, crossGrade(n, x, z) + h, z]
    }
    const strip = (l, r, t1, t2, h, color, batch = m) => {
      batch.quad(pt(l, t1, h), pt(l, t2, h), pt(r, t2, h), pt(r, t1, h), color)
    }
    if (a.dir) {
      if (lit) road(strip, w)
      // At a corner the centreline stays rounded for steering. Carry the
      // intersection pavement out to the *straight* approach as well.
      if (n.entries[0].angle !== n.entries[1].angle && n.bend) {
        strip(-w, w, 0, 9, 0.013 + i * 0.002, 0xffffff, tar)
        strip(-w, w, 9, 20, 0.013 + i * 0.002, 0xffffff, tar)
      }
      continue
    }
    for (let d = 0; d < a.length; d += 4) {
      const t = Math.min(a.length, d + 4)
      for (let k = 0; k < 3; k++)
        strip(
          -w + (2 * w * k) / 3,
          -w + (2 * w * (k + 1)) / 3,
          d,
          t,
          0.019 + 0.003 * i,
          0xffffff,
          tar,
        )
      if (d < 8) continue
      for (const dir of [-1, 1]) {
        const u = w * dir
        const start = Math.max(9.2, d)
        const p = (t, h) => pt(u, t, h)
        m.quad(
          p(start, -0.03),
          p(t, -0.03),
          p(t, 0.132),
          p(start, 0.132),
          0x95918a,
        )
        strip(u, u + 0.22 * dir, start, t, 0.132, d < 16 ? 0xb74636 : 0xc6bfb4)
        strip(
          u + 0.22 * dir,
          u + 2.25 * dir,
          start,
          t,
          0.122,
          d % 12 === 0 ? 0xb7b1a6 : 0xbdb9af,
        )
        // Aprons extend the pavement under recessed shopfronts. Two
        // expansion joints and small per-slab variations break up the run.
        strip(u + 2.25 * dir, u + 5.4 * dir, start, t, 0.065, 0xb7b0a4)
        strip(
          u + 5.4 * dir,
          u + 11 * dir,
          start,
          t,
          -0.048 - i * 0.005,
          0x938e84,
        )
        strip(
          u + 0.22 * dir,
          u + 5.4 * dir,
          start,
          start + 0.034,
          0.124,
          0x989182,
        )
        if (d >= (lit ? 26 : 16) && (d + (dir === 1 ? 4 : 0)) % 12 === 0) {
          const well = u + 1.39 * dir
          const [x, y, z] = pt(well, d + 1.63, 0)
          const pos = project(x, z, n.s, 140)
          if (
            pos.d > 13 &&
            !blockAt(x, z, 1.1) &&
            !lotHit(x, z, 2, n.s) &&
            !entryClearance(x, z) &&
            !(pos.side < 0 && pos.coast < pos.d + 3)
          ) {
            strip(well - 0.72, well + 0.72, d + 0.88, d + 2.38, 0.128, 0x544e43)
            for (let j = 0; j < 5; j++)
              strip(
                well - 0.67,
                well + 0.67,
                d + 0.97 + 0.29 * j,
                d + 1.11 + 0.29 * j,
                0.131,
                0x383834,
              )
            const seed = Math.floor(n.s) + d + dir
            trees.at(
              x,
              y - 0.16,
              z,
              5.65 + (seed % 13) * 0.237,
              0.85 + (seed % 11) * 0.018,
              seed % 3,
            )
            solids.push({ x, z, radius: 0.19 })
          }
        }
        if (d >= 16) {
          const median = a.median ? 0.71 : 0
          strip(
            dir * (0.06 + median),
            dir * (0.18 + median),
            d,
            t,
            0.04,
            yellow,
          )
          if (w > 5.8 && d % 12 === 0)
            strip(3.28 * dir, 3.41 * dir, d, Math.min(t, d + 2.65), 0.04, ivory)
        }
      }
      if (a.median && d >= 16) {
        strip(-0.62, 0.62, d, t, 0.168, 0xc7bdaa)
        strip(-0.49, 0.49, d, t, 0.17, 0x76614a)
        if (d % 8 === 0) {
          trees.at(...pt(0, d + 0.6, 0.07), 0.82, 0.82, 4)
          for (let j = 0; j < 4; j++)
            trees.at(
              ...pt(0.24 * ((j % 2) - 0.5), d + 0.52 + j * 0.94, 0.11),
              0.48,
              0.85,
              5,
            )
        }
      }
    }
    if (lit) road(strip, w)
    else {
      strip(-w + 0.21, -0.06, 10.82, 11.15, 0.046, ivory)
      for (const t of [8.3, 10.18])
        strip(-w + 0.05, w - 0.05, t, t + 0.18, 0.044, ivory)
    }
  }
}
export function crossRoads(group, batch, start, end, trees) {
  const nodes = nearNodes((start + end) / 2).filter(
    (n) => n.s >= start && n.s < end,
  )
  if (!nodes.length) return
  const tar = new Batch(),
    signals = []
  for (const n of nodes) {
    paintCrossing(n, tar, batch, trees, group.userData.streetObstacles)
    if (isControlled(n))
      signals.push(mountSignals(group, n, (x, z) => crossGrade(n, x, z)))
  }
  if (tar.p.length) {
    const x = Math.floor(nodes[0].x),
      z = Math.floor(nodes[0].z)
    for (let i = 0; i < tar.p.length; i += 3) {
      tar.p[i] -= x
      tar.p[i + 2] -= z
    }
    const road = paving(tar, group, pavement)
    road.name = 'Town streets'
    road.position.set(x, 0, z)
  }
  if (signals.length) {
    group.userData.lightsAt = (time) => {
      for (const a of signals) a.update(time)
    }
    group.userData.dismount = () => {
      for (const a of signals) a.dispose()
    }
  }
}
