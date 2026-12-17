import { walker } from './walker'
import { phaseRate } from './gait'
import { worldAt } from './boarding'

// The two straights follow the local shoreline. Circular ends let runners
// turn back without reversing their heading or snapping their feet.
function route(along, site, distance) {
  const [start, end, offset, r] = site.shoreWalk
  const length = end - start,
    bend = Math.PI * r
  const d = distance % (2 * (length + bend))
  const back = d >= length + bend
  const u = back ? d - length - bend : d
  const a = Math.max(0, u - length) / r
  const s = Math.min(length, u) + r * Math.sin(a)
  return worldAt(
    along(site.start + (back ? end - s : start + s)),
    offset + (back ? -1 : 1) * r * Math.cos(a),
    0,
  )
}
export function beachLife(group, sites, along, height) {
  const paths = sites.filter((o) => o.shoreWalk)
  let people, site
  return (p, time, dt) => {
    const near = paths.find(
      (o) => p.s > o.start - 90 && p.s < o.start + o.length + 90,
    )
    if (!near) {
      people?.forEach((a) => (a.root.visible = false))
      return null
    }
    if (!people)
      people = ['Mara', 'Jo'].map((name, i) => {
        const a = walker(i ? 0xadd9f4 : 0xffe5c5)
        a.root.scale.setScalar(i ? 1.03 : 0.96)
        group.add(a.root)
        return { ...a, name, run: i, phase: i, speed: 0, chat: 0 }
      })
    if (site !== near) {
      site = near
      people.forEach((a, i) => {
        a.distance = i ? site.length * 1.21 : site.length * 0.17
        a.root.visible = false
      })
    }
    let closest = 2.36,
      contact = null
    for (const a of people) {
      const { root, run } = a
      const here = route(along, site, a.distance)
      const gap = Math.hypot(here.x - p.x, here.z - p.z)
      const talk = a.chat > time || gap < 1.55
      const want = talk ? 0 : run ? 2.83 : 1.22
      const speed = (a.speed +=
        (want - a.speed) * (1 - Math.exp(-dt * (talk ? 8 : 3))))
      a.distance += speed * dt
      if (gap > 95) {
        root.visible = false
        continue
      }
      const at = route(along, site, a.distance)
      const to = talk ? p : route(along, site, a.distance + 0.32)
      const heading = Math.atan2(to.x - at.x, to.z - at.z)
      const turn = heading - root.rotation.y
      root.rotation.y += root.visible
        ? Math.atan2(Math.sin(turn), Math.cos(turn)) * (1 - Math.exp(-dt * 8))
        : turn
      root.visible = true
      const y = height(at.x, at.z)
      root.position.set(at.x, y + 0.009, at.z)
      const scale = root.scale.x
      const jog = run * Math.max(0, Math.min(1, (speed - 1.32) / 1.27))
      a.phase +=
        (Math.hypot(at.x - here.x, at.z - here.z) * phaseRate(jog)) / scale
      const ground = (x, z) => {
        const peg = worldAt(
          { x: at.x, z: at.z, angle: root.rotation.y },
          x * scale,
          z * scale,
        )
        return (height(peg.x, peg.z) - y) / scale
      }
      a.pose(
        time + run,
        a.phase,
        Math.min(1, speed / 1.05),
        jog,
        null,
        null,
        false,
        0,
        0,
        0,
        dt,
        ground,
        Math.sin(turn) * jog * 0.6,
      )
      if (gap < closest) {
        closest = gap
        contact = {
          name: a.name,
          face: Math.atan2(p.x - at.x, p.z - at.z),
          talk: () => (a.chat = time + 5),
          reply: run
            ? 'I turn back at the umbrellas. Want to run a lap?'
            : 'The sand is firmer down by the water.',
        }
      }
    }
    return contact
  }
}
