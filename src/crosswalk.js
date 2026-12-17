import { crossing } from './crossing'
import { Batch } from './geometry'
import { walker } from './walker'
import { phaseRate } from './gait'
import { crowdDetail } from './crowdDetail'
import * as T from 'three'

export function crosswalk(group, plan, solids) {
  if (!plan.street) return null
  const across = plan.street.across,
    c = crossing(across)
  const lights = [],
    frame = new Batch()
  for (const sign of [-1, 1]) {
    const z = c.z + sign * 1.99,
      curb = plan.street.section(z)
    const x = sign > 0 ? curb.edge + 0.51 : curb.opposite - 0.51
    frame.pole([x, 0, z], [x, 3.8, z], 0.084, 0.063, 0x36373a, 10)
    frame.box(x, 3.26, z, 0.423, 1.213, 0.271, 0x292b2a)
    frame.box(x, 1.89, z, 0.382, 0.45, 0.363, 0x24272b)
    solids.push([x, z, 0.103, 0.103])
    for (let i = 0; i < 4; i++) {
      const mat = new T.MeshBasicMaterial()
      const bulb = new T.Mesh(
        new T.CircleGeometry(i === 3 ? 0.102 : 0.134, 16),
        mat,
      )
      if (i === 3) {
        bulb.position.set(x - sign * 0.193, 1.89, z)
        bulb.rotation.y = (-sign * Math.PI) / 2
      } else {
        bulb.position.set(x, 3.64 - i * 0.38, z + sign * 0.143)
        bulb.rotation.y = sign < 0 ? Math.PI : 0
      }
      group.add(bulb)
      lights.push([i, mat])
    }
  }
  frame.mesh(group)
  const person = walker(0xf8c399, null, false, plan.seed % 4),
    root = person.root
  const detail = crowdDetail(person)
  group.add(root)
  root.rotation.y = -Math.PI / 2
  c.present = (p, low) => {
    for (const [i, m] of lights) {
      const active =
        i === 3
          ? c.phase === 'walk'
          : (c.phase === 'green' ? 2 : c.phase === 'amber' ? 1 : 0) === i
      m.color
        .set(
          i === 3 && !active
            ? 0xff4624
            : [0xff3319, 0xffad17, 0x21ed93, 0xfcffda][i],
        )
        .multiplyScalar(active ? 1.6 : i === 3 ? 1 : 0.081)
    }
    const gap = Math.hypot(c.x - p.x, c.z - p.z)
    root.visible = gap < (low ? 21 : 42)
    if (!root.visible) return
    detail(gap, low)
    root.position.set(c.x, 0.027, c.z)
    root.rotation.y +=
      Math.atan2(
        Math.sin((c.dir * Math.PI) / 2 - root.rotation.y),
        Math.cos((c.dir * Math.PI) / 2 - root.rotation.y),
      ) *
      (1 - Math.exp(-8 * (c.time - (c.drawn ?? 0))))
    c.drawn = c.time
    person.pose(c.time, c.distance * phaseRate(0), Math.min(1, c.speed / 1.2))
    person.bones.Head.rotation.y +=
      c.speed > 0.12 ? 0 : 0.58 * Math.sin(c.time * 2)
  }
  return c
}
