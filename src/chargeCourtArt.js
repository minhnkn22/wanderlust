import { grove } from './chaparral'
import { rand } from './geometry'
import { sign } from './world'
// Pedestal, pavement and cable sockets use the same row as the actions.
export function renderCourt(group, m, plan, solids) {
  const { bays } = plan.court
  const { pitch, kw } = plan.excursion
  const { x, z } = bays[0],
    width = bays.length * pitch
  const mid = z + (width - pitch) / 2
  const rng = rand(plan.seed + 58),
    plants = grove(group, rng, true)
  const planting = (x, z, i) => {
    m.box(x, 0.044, z, 3.2, 0.13, 4.7, 0xbcb1a2)
    m.box(x, 0.12, z, 2.86, 0.053, 4.36, 0x72543b)
    plants.at(x, 0.09, z, 5.2 + rng() * 2.4, 0.83, i % 3)
    for (let k = 0; k < 14; k++)
      plants.at(
        x + 2.4 * (rng() - 0.5),
        0.104,
        z + 3.9 * (rng() - 0.5),
        0.44 + rng() * 0.56,
        0.79,
        4 + (k % 2),
      )
    solids.push([x, z, 0.26, 0.26])
  }
  for (let i = 0; i < bays.length; i += 3) planting(x - 3.7, bays[i].z, i / 3)
  for (const side of [-1, 1]) {
    planting(x + 5, mid + side * (width / 2 + 3), 1)
    planting(x + 19, mid + side * (width / 2 + 4), 2)
    const u = x + 21,
      d = mid + side * 18
    m.box(u, 0.43, d, 0.41, 0.86, 0.41, 0x938b82)
    m.box(u, 3.1, d, 0.12, 6.2, 0.12, 0x49474a)
    m.box(u - 0.62, 6.2, d, 1.34, 0.12, 0.18, 0x49474a)
    m.box(u - 1.3, 6.12, d, 0.86, 0.14, 0.48, 0xf9edcc)
    solids.push([u, d, 0.22, 0.22])
  }
  plants.build()
  const white = 0xf6f3e8,
    red = 0xc5252b,
    black = 0x24262b
  m.box(x + 5, -0.028, mid, 16, 0.09, width + 3, 0x565458)
  m.box(x - 0.28, 0.061, mid, 1.12, 0.15, width + 0.62, 0xa29486)
  for (const b of bays) {
    const u = b.z
    m.box(x, 0.29, u, 0.42, 0.56, 0.69, white)
    m.box(x, 1.65, u, 0.39, 0.53, 0.69, white)
    m.box(x + 0.2, 1.68, u, 0.018, 0.061, 0.38, red)
    m.box(x + 0.13, 0.57, u, 0.089, 0.088, 0.62, red)
    m.box(x + 0.13, 1.37, u, 0.089, 0.088, 0.62, red)
    for (const s of [-1, 1]) {
      m.box(x, 1, u + s * 0.297, 0.38, 0.91, 0.109, white)
      m.box(x + 0.13, 1, u + s * 0.225, 0.12, 0.88, 0.062, red)
      m.box(x + 0.16, 0.95, u + s * 0.166, 0.038, 0.75, 0.03, black)
      m.box(x + 0.15, 0.4, u + s * 0.65, 0.11, 0.78, 0.11, black)
      m.box(x + 0.15, 0.68, u + s * 0.65, 0.119, 0.085, 0.119, white)
      m.box(x + 1.05, 0.078, u + s * 0.64, 0.147, 0.147, 0.47, 0xb6a885)
    }
    m.box(x + 3.3, 0.024, u - pitch / 2, 5.66, 0.01, 0.083, white)
    solids.push([x, u, 0.24, 0.37])
  }
  m.box(x + 3.3, 0.024, mid + width / 2, 5.66, 0.01, 0.083, white)
  for (const s of [-1, 1]) {
    const d = mid + s * (width / 2 + 0.43)
    m.box(x, 0.99, d, 0.11, 2, 0.11, black)
    m.box(x, 2.25, d, 0.13, 0.6, 2.34, red)
    sign(
      group,
      'SUPERCHARGER   /   ' + kw + ' kW',
      x + 0.09,
      2.25,
      d,
      2.28,
      0.48,
      '#b41f27',
      '#fff',
      Math.PI / 2,
    )
    solids.push([x, d, 0.2, 0.2])
  }
}
