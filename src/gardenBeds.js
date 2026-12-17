import * as T from 'three'
import { agave } from './agave'
import { rand } from './geometry'

// Plant roots are local to each masonry bed. Use a separate seed stream
// per bed, so adding a palm or changing a lot never rearranges other beds.
export function gardenBeds(parent, plan, m, materials, plants, shade) {
  const beds = plan.venues.flatMap((v) => v.planters)
  if (!beds.length) return
  const succulents = new T.InstancedMesh(agave.g, agave.mat, beds.length * 3)
  succulents.receiveShadow = true
  const pose = new T.Object3D()
  let i = 0
  for (const { x, z, w, d, seed } of beds) {
    const r = rand(seed)
    const y = plan.street.ground(x, z) + 0.56
    shade(x, z, 3.65, 4.32, y - 0.56)
    materials.coral.box(x, y * 0.5, z, w * 2, y, d * 2)
    m.box(x, y + 0.01, z, w * 2 - 0.082, 0.029, d * 2 - 0.094, 0x463429)
    for (const s of [-1, 1]) {
      m.box(x + s * (w - 0.048), y + 0.017, z, 0.108, 0.072, d * 2, 0xb49b7c)
      m.box(
        x,
        y + 0.017,
        z + s * (d - 0.048),
        w * 2 - 0.193,
        0.072,
        0.095,
        0xbfa98a,
      )
    }
    for (let j = 0; j < 7; j++) {
      plants.at(
        x + 0.18 + r() * 0.266,
        y,
        z + (r() - 0.5) * 1.32,
        0.38 + r() * 0.43,
        0.98,
        4,
      )
      plants.at(
        x - 0.57 + r() * 0.21,
        y,
        z + (r() - 0.5) * 1.55,
        0.27 + r() * 0.24,
        1.06,
        4,
      )
    }
    for (const a of [-1, 0, 1]) {
      pose.position.set(x - (a ? 0.32 : 0.047), y + 0.014, z + a * d * 0.555)
      pose.rotation.set(0.074 * r(), r() * 6.28, 0.26 * (r() - 0.5))
      pose.scale.setScalar(a ? 0.24 + 0.11 * r() : 0.53 + 0.12 * r())
      pose.updateMatrix()
      succulents.setMatrixAt(i++, pose.matrix)
    }
    // Branched coral flower spikes rise above the waxy leaves.
    for (let j = 0; j < 11; j++) {
      const u = x - 0.54 + r() * 0.52,
        v = z + (r() - 0.5) * 1.47
      const h = 0.32 + r() * 0.6,
        bend = r() * 0.22
      const tip = [u - bend, y + h, v + 0.064]
      m.pole([u, y, v], tip, 0.008, 0.004, 0x627036, 3)
      for (let k = 0; k < 9; k++) {
        const a = k * 2.4
        const stem = [
          tip[0] + bend * k * 0.021,
          tip[1] - k * 0.021,
          tip[2] - 0.001 * k,
        ]
        const end = [
          stem[0] + Math.cos(a) * 0.045,
          stem[1] + 0.015,
          stem[2] + Math.sin(a) * 0.045,
        ]
        m.tri(
          [stem[0] - 0.012, stem[1] - 0.018, stem[2]],
          end,
          [stem[0] + 0.012, stem[1] + 0.018, stem[2] + 0.01],
          k < 4 ? 0xffbc47 : 0xee5a27,
        )
      }
    }
    plants.cascade(
      [x - w - 0.009, y + 0.045, z],
      -Math.PI / 2,
      d * 1.67,
      0.38,
      Math.abs(seed) % 3,
    )
  }
  parent.add(succulents)
}
