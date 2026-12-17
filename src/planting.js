import { Batch, rand } from './geometry'
import { grove } from './chaparral'

// Each strand has its own droop and flowering tip. Group foliage
// by street block for frustum culling.
export function planting(parent, seed) {
  const r = rand(seed),
    beds = grove(parent, r),
    patches = new Map()
  function cascade(pos, angle, width, length, index = 0) {
    const [x, y, z] = pos
    const key = Math.floor(x / 72) + ':' + Math.floor(z / 72)
    if (!patches.has(key)) patches.set(key, new Batch())
    const flowers = patches.get(key)
    const pink = [
      [0xcd2465, 0xee5186, 0x9c2148],
      [0xda5234, 0xff9265, 0xcf4530],
      [0xfff6eb, 0xfde2d6, 0xe2c3bc],
    ][index % 3]
    const c = Math.cos(angle),
      s = Math.sin(angle)
    const pt = (u, v, w) => [x + c * u + s * w, y + v, z + c * w - s * u]
    for (let j = 0; j < width * 4; j++) {
      const u = (r() - 0.5) * width,
        drop = (0.15 + r() ** 2) * length,
        phase = r() * 6.28
      const root = pt(u, -drop, 0.083)
      flowers.tri(
        pt(u - 0.015, 0.04, -0.077),
        pt(u + 0.018, 0.06, 0.163),
        root,
        0x475525,
      )
      for (let k = 0; k < 7; k++) {
        const t = k / 6
        const a = u + 0.09 * Math.sin(phase + 3 * t),
          b = 0.14 - drop * t + 0.09 * r()
        const h = 0.06 + 0.09 * r(),
          w = (0.065 + 0.19 * r()) * (1 - 0.4 * t)
        for (let i = 0; i < 4; i++) {
          const offset = i * Math.PI * 0.5 + phase
          const dx = Math.cos(offset) * h,
            dz = Math.sin(offset) * h
          const tint =
            r() < 0.16 + 0.35 * t
              ? pink[Math.floor(r() * 3)]
              : [0x24442a, 0x57752a, 0x415a24, 0x658348][i]
          const fold = 0.094 * r()
          const tip = pt(a + dx, b - 0.044 - fold, w + dz)
          const root = pt(a, b, w)
          const mid = pt(a + 0.49 * dx, b + 0.019 - 0.25 * fold, w + 0.49 * dz)
          for (const s of [-1, 1]) {
            const edge = pt(
              a + 0.5 * dx - s * 0.304 * dz,
              b - 0.27 * fold,
              w + 0.5 * dz + s * 0.304 * dx,
            )
            flowers.quad(root, edge, tip, mid, tint)
          }
        }
      }
    }
  }
  function build() {
    beds.build()
    for (const b of patches.values()) {
      const o = b.mesh(parent, undefined, false)
      o.name = 'Bougainvillea'
      o.geometry.computeBoundingSphere()
      ;(parent.userData.vines ??= []).push(o)
    }
  }
  return { at: beds.at, cascade, build }
}

export function pruneFlowers(group, x, z, economy) {
  for (const mesh of group.userData.vines || []) {
    const { center, radius } = mesh.geometry.boundingSphere
    mesh.visible =
      (x - center.x) ** 2 + (z - center.z) ** 2 <
      ((economy ? 44 : 93) + radius) ** 2
  }
}
