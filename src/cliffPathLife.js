import { pathPose, pathWalks } from './cliffWalks.js'
import { promenadeRig } from './wharfPeople.js'
import { phaseRate } from './gait.js'
import { MathUtils as math } from 'three'

// Slots are lent to a new group only after leaving visual range. Stroll
// progress is tied to time rather than how often the actor was visible.
export function cliffPathLife(root, site, low, groups) {
  const walks = pathWalks(site, low, groups),
    pool = []
  // Distinct palettes for adjacent roles regardless of travel direction.
  const palette = { surf: 2, walk: 6, run: 9, dog: 11 }
  const near = low ? 67 : 100
  const height = (x, z) => site.profile(site.roadAt(x, z).d) + 0.115
  function borrow(row) {
    let a = pool.find((p) => p.kind === row.kind && !p.actor.root.visible)
    if (!a) {
      a = {
        id: row.id,
        kind: row.kind,
        run: row.run,
        phase: 0,
        distance: 0,
        seed:
          palette[row.kind] +
          pool.filter((p) => p.kind === row.kind).length * 7,
        frame: 'street',
        height,
      }
      promenadeRig(root, a)
      pool.push(a)
    }
    a.row = row
    a.phase = row.seed
    a.actor.root.name = row.id
    return a
  }
  return (x, z, t, night = 0) => {
    const eye = site.roadAt(x, z)
    for (const a of pool) {
      if (
        !a.row ||
        eye.dist > near ||
        Math.abs(eye.d - a.row.d) > near + 62 ||
        night > 0.92
      ) {
        a.actor.root.visible = false
        a.row = null
      }
    }
    if (eye.dist > near || night > 0.92) return
    for (const row of walks) {
      if (Math.abs(eye.d - row.d) > near + 62) continue
      const q = pathPose(site, row, t, eye)
      const gap = Math.hypot(q.x - x, q.z - z)
      let a = pool.find((v) => v.row === row)
      if (gap > near) {
        if (a) {
          a.actor.root.visible = false
          a.row = null
        }
        continue
      }
      const first = !a
      a ??= borrow(row)
      const { root: g, pose, bones } = a.actor
      g.visible = true
      const dt = first ? 0 : math.clamp(t - a.time, 0, 0.1)
      a.u = first ? q.u : math.damp(a.u, q.u, 9, dt)
      if (Math.abs(q.u - a.u) > 0.001) {
        const at = site.at(q.d, a.u)
        q.x = at.x
        q.z = at.z
      }
      const dx = q.x - g.position.x,
        dz = q.z - g.position.z
      const step = Math.hypot(dx, dz)
      const run = row.run ? math.smoothstep(q.pace, 1.32, 2.8) : 0
      if (!first && step < 0.65) a.phase += (step * phaseRate(run)) / g.scale.y
      a.distance = q.metres
      a.time = t
      g.position.set(q.x, q.y, q.z)
      if (first) g.rotation.y = q.yaw
      const yaw =
        step > 0.001 && step < 0.65 && q.pace > 0.16
          ? Math.atan2(dx, dz)
          : q.yaw
      const turn = yaw - g.rotation.y
      g.rotation.y +=
        Math.atan2(Math.sin(turn), Math.cos(turn)) * (1 - Math.exp(-dt * 7))
      a.detail(gap, low)
      pose(
        t + row.seed,
        a.phase,
        Math.min(1, q.pace),
        run,
        null,
        null,
        false,
        0,
        0,
        0,
        dt,
        gap < 16 ? a.ground : undefined,
      )
      if (a.kind === 'walk')
        bones.Head.rotation.y += 0.38 * Math.sin(t * 0.75 + row.seed)
      a.gear?.(q.pace, t)
    }
  }
}
