import { swatch } from './textiles'
import { windbreaker, denim } from './outfit'
import { skinTones } from './identity'
import { benchWalk, cafeVisit, drinkPose } from './performanceClips'
import { pulse } from './rituals'
import { dogWalk } from './companions'
import * as T from 'three'
import { walker } from './walker'
import { onShift, stroll, openNow } from './localLife'
import { phaseRate } from './gait'
import { crowdDetail } from './crowdDetail'
import { Batch } from './geometry'
export function dressLocal(actor, face, tint, top, crew = false) {
  const knit = new T.MeshStandardMaterial({
    normalMap: swatch('jersey', 3.45, 3.6).normalMap,
    color: top,
    roughness: 0.82,
    side: T.DoubleSide,
  })
  knit.userData.local = true
  windbreaker(actor.skin, actor.bones, knit, crew)
  denim(actor.skin.material, new T.Color(tint), new T.Color(skinTones[face]))
}
function props(parent, laptop) {
  const m = new Batch()

  if (laptop) {
    m.box(0, 0.89, 0.76, 0.45, 0.02, 0.3, 0x908f8e)
    m.box(0, 0.9, 0.77, 0.4, 0.006, 0.16, 0x353535)
    m.box(0, 1.043, 0.903, 0.45, 0.29, 0.018, 0x545659)
    m.box(0, 1.043, 0.89, 0.419, 0.267, 0.008, 0x618e9e)
    m.box(0, 1.04, 0.917, 0.048, 0.048, 0.008, 0xd5d6d2)
  } else {
    m.box(0, 0.887, 0.69, 0.26, 0.024, 0.195, 0x42565d)
    m.box(0, 0.903, 0.69, 0.243, 0.01, 0.18, 0xffecce)
  }
  return m.mesh(parent)
}
function cup(parent) {
  const m = new Batch()
  m.pole([0, -0.06, 0], [0, 0.056, 0], 0.034, 0.048, 0xffedd1, 16)
  m.pole([0, -0.027, 0], [0, 0.022, 0], 0.04, 0.046, 0x537771, 16)
  m.pole([0, 0.057, 0], [0, 0.064, 0], 0.051, 0.049, 0x373735, 16)
  m.pole([0, 0.064, 0], [0, 0.068, 0], 0.049, 0, 0x282829, 16)
  return m.mesh(parent)
}
function atTable(a, visit, t, near, chair) {
  const { actor, mug, sceneSeed } = a
  const head = actor.bones.Head,
    root = actor.root
  const s = visit.sip ?? 0,
    reach = pulse(s, 0, 0.16, 0.85, 1),
    lift = pulse(s, 0.16, 0.44, 0.6, 0.85)
  const busy = visit.motion.height
  const glance = near ? 0 : visit.reading ? 0.235 : 0.028
  a.look = T.MathUtils.lerp(a.look, glance, 0.1)
  head.rotation.x +=
    (a.look + 0.032 * Math.sin(t * 1.5)) * (1 - lift) * busy +
    drinkPose('coffee', s).pitch
  const smile = head.getObjectByName('Driver').userData.smile
  if (smile)
    smile.value = T.MathUtils.lerp(
      smile.value,
      near ? 0.93 : visit.reading ? 0.06 : 0.34,
      0.13,
    )
  mug.visible = visit.served
  if (!busy) return
  const y = chair.table.y - root.position.y
  const rest = new T.Vector3(-0.238, y + 0.06, 0.519)
  mug.rotation.x = -0.69 * lift
  mug.position.copy(rest)
  if (reach) {
    const lip = root.worldToLocal(
      head.localToWorld(new T.Vector3(0, 0.042, 0.116)),
    )
    lip.sub(new T.Vector3(0, 0.067, -0.034).applyQuaternion(mug.quaternion))
    mug.position.lerp(lip, lift)
    mug.position.y += 0.053 * Math.sin(Math.PI * lift)
  }
  for (const side of [-1, 1]) {
    const writing = 0.012 * Math.sin(5 * t + sceneSeed + side * 2.3)
    const hand = new T.Vector3(
      0.134 * side,
      y + 0.031 + writing,
      0.448 + 0.024 * Math.sin(2.9 * t + side),
    )
    if (side < 0) hand.lerp(mug.position, reach)
    actor.grip(
      hand,
      side < 0 ? 'Right' : 'Left',
      busy * (side > 0 && !visit.reading ? 0 : 0.98 + 0.02 * reach),
      side < 0 && reach > 0.25 ? 'cup' : false,
    )
  }
}
export function regulars(group, plan) {
  const cast = (plan.locals || []).map((local) => {
    const i = Array.from(local.id).reduce(
      (seed, c) => (seed * 31 + c.codePointAt(0)) % 997,
      0,
    )
    const actor = walker(
      [0x86b8cb, 0xe89d77, 0xb0d19a][i % 3],
      null,
      false,
      i % 4,
    )
    dressLocal(
      actor,
      i % 4,
      [0x465365, 0x5a6159, 0x745951][i % 3],
      [0x52756e, 0xb96b4a, 0x70819c, 0xe6ccb1, 0x96535b][i % 5],
      i % 2 === 1,
    )
    group.add(actor.root)
    actor.bones.Head.getObjectByName('Driver').userData.cut((i + 1) % 3)
    return {
      local,
      sceneSeed: i % 23,
      look: 0,
      mug: cup(actor.root),
      actor,
      dog: local.schedule.some((s) => s.dog) ? dogWalk(actor.root) : null,
      detail: crowdDetail(actor),
      items: [props(group, false), props(group, true)],
    }
  })
  return (p, t, dt, walk, economy, seat, hour) => {
    let contact = null,
      best = 2.45
    for (const a of cast) {
      const { actor, local, items } = a,
        root = actor.root,
        scene = onShift(local, hour)
      a.mug.visible = root.visible = items[0].visible = items[1].visible = false
      if (!scene) continue
      const venue = scene.at && plan.venues.find((v) => v.id === scene.at)
      const chair = venue?.seats[scene.seat]
      if (
        chair &&
        (!openNow(venue, hour) ||
          (seat && Math.hypot(seat.x - chair.x, seat.z - chair.z) < 0.4))
      )
        continue
      const arrival = chair && benchWalk(venue, chair, scene, hour)
      const sitting = chair && !arrival?.pos
      const pos = arrival?.pos || chair || stroll(scene, hour)
      const gap = Math.hypot(p.x - pos.x, p.z - pos.z)
      if (gap > (economy ? 21 : 46)) continue
      root.visible = true
      a.detail(gap, economy)
      const near = walk && gap < best
      const yaw = sitting ? chair.angle + Math.PI : pos.yaw
      if (a.last !== scene) root.rotation.y = yaw
      const diff = yaw - root.rotation.y
      root.rotation.y +=
        Math.atan2(Math.sin(diff), Math.cos(diff)) * (1 - Math.exp(-dt * 7))
      root.position.set(
        pos.x,
        chair?.patio
          ? 0.015
          : chair
            ? plan.shell.floor
            : (plan.grade?.height(pos.x, pos.z) ?? 0),
        pos.z,
      )
      const lead = a.dog?.(scene.dog, pos.meters, pos.speed, t)
      a.last = scene
      const visit = sitting
        ? cafeVisit(scene, hour, a.sceneSeed, arrival?.duration)
        : null
      actor.pose(
        t,
        sitting ? 0 : pos.meters * phaseRate(scene.run ? 1 : 0),
        sitting ? 0 : Math.min(1, pos.speed),
        scene.run ? Math.min(1, pos.speed / 2.82) : 0,
        null,
        null,
        false,
        0,
        visit?.motion.height || 0,
        0,
        dt,
        null,
        0,
        0,
        null,
        0,
        {},
        null,
        chair?.patio ? 0.468 : 0.5,
        null,
        visit?.motion,
      )
      if (lead) actor.grip(lead.at, 'Right', 1, 'small', lead)
      if (sitting) {
        const prop = items[scene.laptop ? 1 : 0]
        prop.visible = visit.motion.height > 0.8
        prop.position.set(
          pos.x,
          chair.patio || chair.table.floor != null ? chair.table.y - 0.879 : 0,
          pos.z,
        )
        prop.rotation.y = yaw
        atTable(a, visit, t, near, chair)
      }
      if (near) {
        const angle = Math.atan2(p.x - pos.x, p.z - pos.z) - yaw
        actor.bones.Head.rotation.y += T.MathUtils.clamp(
          Math.atan2(Math.sin(angle), Math.cos(angle)),
          -0.63,
          0.63,
        )
        best = gap
        contact = { name: local.name, local }
      }
    }
    return contact
  }
}
