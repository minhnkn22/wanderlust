import { throughGate } from './swell'
import { rand } from './geometry'
import { nearestStop } from './services'
import { approach } from './pier'

// Irregular dune planting, with breaks at the tower, services and pier.
export function dunes(start, along, solid, beds) {
  if (start < 14900 || start > 18000) return
  const r = rand(7421 + start)
  for (let s = start; s < start + 288; s += 6) {
    const a = along(s),
      cs = Math.cos(a.angle),
      sn = Math.sin(a.angle)
    const pt = (u, v, d) => [a.x + cs * u + sn * d, v, a.z - sn * u + cs * d]
    if (approach(s) || Math.abs(s - nearestStop(s)) < 33) continue
    const town = s >= 15480 && s <= 18030
    const beach = (s >= 15275 && s < 15465) || (s >= 15690 && s < 15782)
    if (beach && !throughGate(s, 0) && Math.abs(s - 15377) > 9) {
      const offset = town ? -11.2 : -9.42
      const depth = 0.42 + 0.48 * Math.cos(s * 0.151)
      for (let j = 0; j < 8 + depth * 13; j++) {
        const u = offset + 0.81 - r() * 2.94
        const h = (0.26 + 0.51 * r()) * (1 + depth * 0.7)
        beds.at(
          ...pt(u, -0.16, r() * 6 - 3),
          h,
          0.69 + r() * 0.33,
          r() > 0.29 ? 5 : 4,
        )
      }
      if (s % 72 < 42) {
        // Weathered posts threaded with two slightly drooping cables.
        const post = (k, y) =>
          pt(offset - 0.37 + Math.sin((s - k) * 0.23) * 0.23, y, k)
        for (const k of [-3, 0, 3]) {
          const h = 0.67 + r() * 0.114
          solid.pole(post(k, -0.23), post(k, h), 0.061, 0.055, 0x917861, 6)
          solid.pole(post(k, h), post(k, h + 0.029), 0.056, 0.051, 0xcfb98c, 6)
        }
        for (let k = -3; k < 3; k++)
          for (const h of [0.31, 0.59]) {
            const cable = (q) => post(q, h - (q % 3 === 0 ? 0 : 0.058))
            solid.pole(cable(k), cable(k + 1), 0.012, 0.012, 0x685b43, 3)
          }
      }
    }
    if (!town && s > 15270 && s < 15410) {
      const u = 8.8 + Math.sin(s * 0.328) * 0.66
      for (let k = 0; k < 32; k++) {
        const dz = r() * 6 - 3,
          dx = u + r() ** 2 * 6.13
        const dry = 0.5 + 0.45 * Math.sin(s * 0.52 - dz * 0.52 + dx)
        const h = 0.31 + 0.72 * dry * r()
        beds.at(...pt(dx, -0.167, dz), h, 0.71 + r() * 0.43, r() > 0.36 ? 5 : 4)
      }
      if (s % 18 === 0)
        beds.at(
          ...pt(17.62, -0.11, 1),
          3.48 + r() * 2.5,
          0.85,
          Math.floor(4 * r()),
        )
    }
  }
}
