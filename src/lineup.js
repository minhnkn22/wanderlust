import { walker } from './walker'
import { crowdDetail } from './crowdDetail'
import { shoreGear } from './shoreGear'
import { swellAt } from './swell'
import { seaWind } from './weather'
import { surf } from './tide'
// The same board and balancing pose used by the player. The wave and
// shoreline depth are sampled in world space, the paths are dock-local.
export function lineup(dock, sites, project) {
  const riders = sites.map(([u, v, offset], i) => {
    const actor = walker([0x406770, 0x373f56, 0xba7049][i % 3])
    dock.add(actor.root)
    return {
      actor,
      u,
      v,
      offset,
      gear: shoreGear(actor),
      detail: crowdDetail(actor),
    }
  })
  const state = { ride: 'board' }
  return (t, along) => {
    for (const { actor, u, v, offset, gear, detail } of riders) {
      const a = (t + offset) * 0.103
      const x = u + 18 * Math.sin(a),
        z = v + 12 * Math.cos(a)
      const p = project(x, z),
        q = surf(p.x, p.z)
      actor.root.visible = along > 30 && q > 3
      if (!actor.root.visible) continue
      const h = swellAt(p.x, p.z, q, t, seaWind.value)
      actor.root.position.set(x, -2.35 + h.height, z)
      actor.root.rotation.y = Math.atan2(18 * Math.cos(a), -12 * Math.sin(a))
      detail(35, true)
      actor.pose(t, 0, 0)
      gear(state, t, 2, 0)
    }
  }
}
