import { Group } from 'three'
import { bayBlocked } from './bayFootprint.js'
import { cliffLife } from './cliffLife.js'
import { cliffPathLife } from './cliffPathLife.js'
import { inlet, paddlePose } from './bayMotion.js'
import { seals, touringKayak, wake } from './inletKit.js'
import { seaWind } from './weather.js'
export { bayAudio } from './bayMotion.js'

export function bayLife(root, site, low) {
  const spec = inlet(site)
  const sea = cliffLife(root, site, low, { ...spec, obstructed: bayBlocked })
  const promenade = cliffPathLife(root, site, low, spec.walks)
  const group = new Group(),
    ledge = new Group()
  group.name = 'Paddling tour'
  ledge.name = 'Harbor seals'
  root.add(group, ledge)
  let fleet, colony
  return (x, z, t, night = 0) => {
    sea(x, z, t, night)
    promenade(x, z, t, night)
    const within = (rows, range) =>
      rows.find((r) => Math.hypot(r.x - x, r.z - z) < range)
    const p = night < 0.89 && within(spec.trails, low ? 177 : 208)
    group.visible = !!p
    if (p) {
      fleet ??= Array.from({ length: low ? 1 : 2 }, (_, i) => ({
        ...touringKayak(group, i),
        foam: low ? null : wake(group, site),
      }))
      fleet.forEach(({ move, foam }, i) => {
        const q = paddlePose(site, p, i, t, seaWind.value)
        move(q)
        foam?.(q, t, seaWind.value)
      })
    }
    const q = within(spec.rocks, low ? 142 : 206)
    ledge.visible = !!q
    if (q) {
      colony ??= seals(ledge, low)
      colony(q, t)
    }
  }
}
