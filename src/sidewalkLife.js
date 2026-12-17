import { nearbyPaths, localWalks, strollAt } from './streetPaths.js'
import { walker } from './walker'
import { dressLocal } from './regulars'
import { phaseRate } from './gait'
import { crowdDetail } from './crowdDetail'
import cast from './builder/sidewalkLife.json' with { type: 'json' }

// One pool for the whole trip, separate from the lifetime of the road
// meshes. Keep an active conversation in place when the camera moves.
export function sidewalkLife(group, level) {
  const pool = new Map(),
    stops = new Map()
  function add(i) {
    const local = cast.locals[i]
    const actor = walker(0xe1cab6, null, false, i % 4)
    dressLocal(actor, i % 4, local.jeans, local.top, !!(i % 2))
    actor.bones.Head.getObjectByName('Driver').userData.cut((i + 1) % 3)
    actor.root.scale.setScalar(local.height)
    actor.root.visible = false
    group.add(actor.root)
    const entry = { actor, local, detail: crowdDetail(actor) }
    pool.set(i, entry)
    return entry
  }
  return (p, time, dt, low, night) => {
    const near = []
    for (const path of [...nearbyPaths(p.s), ...localWalks(p.x, p.z)]) {
      const { until = 0, delay = 0 } = stops.get(path) || {}
      if (night > 0.64 && path.seed % 3 && until <= time) continue
      const at = strollAt(path, Math.max(time, until) - delay)
      const gap = Math.hypot(at.x - p.x, at.z - p.z)
      if (gap < (low ? 52 : 83)) near.push({ path, at, gap, until, delay })
    }
    near.sort(
      (a, b) =>
        Number(b.until > time) - Number(a.until > time) || a.gap - b.gap,
    )
    let remaining = low ? 2 : cast.locals.length
    let contact = null
    for (const item of pool.values()) item.actor.root.visible = false
    for (const { path, at, gap, until, delay } of near) {
      if (!remaining) break
      const i = path.seed % cast.locals.length
      const slot = pool.get(i) ?? add(i)
      if (slot.actor.root.visible) continue
      remaining--
      const { local, detail, actor } = slot
      const { root } = actor
      const waiting = until > time
      const angle = waiting ? Math.atan2(p.x - at.x, p.z - at.z) : at.angle
      const delta = angle - root.rotation.y
      root.rotation.y +=
        slot.path === path
          ? Math.atan2(Math.sin(delta), Math.cos(delta)) *
            (1 - Math.exp(-dt * 12))
          : delta
      slot.path = path
      root.position.set(at.x, at.y ?? level(path.n, at.x, at.z) + 0.132, at.z)
      root.visible = true
      detail(gap, low)
      actor.pose(
        time + (path.seed % 7),
        (at.travel * phaseRate(0)) / local.height,
        waiting ? 0 : Math.min(1, at.speed / 1.1),
      )
      if (!contact && gap < 2.4)
        contact = {
          id: path.id,
          name: local.name,
          face: Math.atan2(p.x - at.x, p.z - at.z),
          reply: cast.first
            .replace('{side}', path.a.name)
            .replace('{main}', path.main ?? path.n.street),
          again: cast.again,
          talk: () =>
            stops.set(path, {
              until: time + 5,
              delay: delay + 5 - Math.max(0, until - time),
            }),
        }
    }
    return contact
  }
}
