import * as T from 'three'
import { Batch, rand } from './geometry'

// Pointed leaves grow in a spiral, folded along the rib with blue-green waxy tips.
function rosette() {
  const r = rand(2188),
    m = new Batch()
  for (let j = 0; j < 35; j++) {
    const f = j / 35,
      a = j * 2.39996,
      c = Math.cos(a),
      s = Math.sin(a)
    const h = 1.22 - f * 0.82 + r() * 0.17,
      w = 0.11 + r() * 0.036,
      b = 0.098 + f * 0.88
    const leaf = (t, k) => {
      const spread = w * k * (0.16 + Math.sin(Math.PI * t) ** 0.83)
      const d = b * (0.08 + t * t)
      return [
        d * c + s * spread,
        h * t + 0.24 * Math.sin(t * 2.95) * f - 0.061 * Math.abs(k),
        d * s - c * spread,
      ]
    }
    for (let k = 0; k < 3; k++) {
      const t = k / 3,
        u = t + 1 / 3
      for (let side of [-1, 1]) {
        const color = [0x31594b, 0x537760, 0x72917b][k]
        m.quad(
          leaf(t, 0),
          leaf(u, 0),
          leaf(u, side),
          leaf(t, side),
          side === 1 ? color : [0x2e5043, 0x436758, 0x61806a][k],
        )
      }
    }
  }
  const g = m.mesh(new T.Group()).geometry
  g.userData.shared = true
  return g
}
export const agave = {
  g: rosette(),
  mat: new T.MeshLambertMaterial({ vertexColors: true, side: T.DoubleSide }),
}
