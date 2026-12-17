import pacific from './builder/pacificHabitat.json' with { type: 'json' }
import { habitatPlant, habitatIndex } from './habitat.js'

export const woodland = habitatIndex(pacific)

// Pass the actual ground and cover samplers. Secondary roots must remain
// within the same use class, above sea level, and clear of the road.
export function growStand(
  canopy,
  trees,
  zone,
  x,
  y,
  z,
  d,
  code,
  spacing,
  ground,
  cover,
  leafTint,
) {
  const plant = habitatPlant(zone, x, z, d, code, leafTint(x, z), spacing)
  if (!plant) return
  const { height, seed, form, yaw } = plant
  const tree = form === 'pine' || form === 'oak' || form === 'cypress'
  const radius = tree ? 2.55 : 1.62
  const u = x + radius * Math.cos(2 * yaw),
    v = z + radius * Math.sin(2 * yaw)
  // Avoid projecting small plants off steep road cuts. Every tree keeps an
  // individual root, independent of sector load order or mesh resolution.
  if ((tree || d < 75) && cover(u, v) === code) {
    const a = ground(u, v)
    if (a > 0.3 && Math.abs(a - y) < radius * 0.77) {
      x = u
      y = a
      z = v
    }
  }
  if (form === 'pine') trees.at(x, y - 0.52, z, height, 0.64 + 0.27 * seed)
  else canopy.stand(x, y, z, plant)

  // Group the seed heads in short irregular swaths at the verge. No draw
  // call per clump and no detailed blades on the far side of the valley.
  if (d > 89 || tree) return
  const count = form === 'grass' || form === 'rush' ? 3 : 1
  for (let k = 0; k < count; k++) {
    const t = 2.4 * k + yaw
    const reach = 0.88 + 0.51 * k
    const a = x + reach * Math.cos(t),
      b = z + reach * Math.sin(t)
    if (cover(a, b) !== code) continue
    const floor = ground(a, b)
    if (!(floor > 0.3) || Math.abs(floor - y) > reach * 0.76) continue
    canopy.stand(a, floor, b, {
      ...plant,
      height: height * (0.54 + 0.28 * seed + 0.084 * k),
      yaw: t + 1.29,
    })
  }
}
