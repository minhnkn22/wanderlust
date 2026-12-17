import * as T from 'three'
import { Batch } from './geometry'

// Use the same plotted heights as the near facades. Upload one compact
// instance list only on street-cell changes, not every rendered frame.
export function distantDistrict(group, zones, walls, grade) {
  const layer = new T.Group()
  group.add(layer)
  const boxes = new T.InstancedMesh(
    new T.BoxGeometry(),
    new T.MeshLambertMaterial(),
    walls.length,
  )
  const matrix = new T.Matrix4()
  const palette = [
    0xb9a698, 0xa18c7e, 0xd6c7b2, 0x988e84, 0xaea4a0, 0xcbbaa6,
  ].map((c) => new T.Color(c))
  boxes.frustumCulled = false
  boxes.count = 0
  layer.add(boxes)
  return (x, z) => {
    let n = 0
    for (const cell of zones.values()) {
      if (
        cell.meshes.length ||
        Math.hypot((cell.i + 0.5) * 170 - x, (cell.j + 0.5) * 170 - z) > 1900
      )
        continue
      for (const v of cell.plots) {
        if (v.tower || v.height < 3 || v.u - v.l < 3 || v.bottom - v.top < 3) continue
        const y = (v.base ??= grade.height(v.x, v.z))
        matrix.makeScale(
          (v.u - v.l) * 0.86,
          v.height + 5,
          (v.bottom - v.top) * 0.86,
        )
        matrix.setPosition(v.x, y + (v.height - 5) * 0.5, v.z)
        boxes.setMatrixAt(n, matrix)
        boxes.setColorAt(n++, palette[v.seed % palette.length])
      }
    }
    boxes.count = n
    boxes.instanceMatrix.needsUpdate = true
    if (boxes.instanceColor) boxes.instanceColor.needsUpdate = true
  }
}

// Fluted concrete lookout with an open crown, in local district metres.
export function hillTower(group, plan) {
  const spec = plan.lookout
  if (!spec) return
  const {
    center: [x, z],
    height: h,
    radius: r,
  } = spec
  const y = plan.grade.height(x, z),
    m = new Batch(),
    tower = new T.Group()
  tower.position.set(x, y, z)
  group.add(tower)
  const stone = 0xe2d9c6,
    rim = 0xf2ead6
  function drum(a, b, lo, hi, c) {
    m.pole([0, a, 0], [0, b, 0], lo, hi, c, 32)
  }
  drum(-6, 5, r * 1.45, r * 1.45, stone)
  drum(5, h - 12, r, r * 0.87, stone)
  drum(h - 12, h - 9, r * 0.87, r * 1.12, rim)
  drum(h - 9, h - 1, r * 0.94, r * 0.94, 0x383733)
  drum(h - 1, h, 1.15 * r, 1.15 * r, rim)
  for (let i = 0; i < 16; i++) {
    const a = (i * Math.PI) / 8,
      p = (d, b) => [Math.cos(a) * d, b, Math.sin(a) * d]
    m.pole(p(r, 5), p(r * 0.87, h - 12), 0.36, 0.31, rim, 6)
    m.pole(p(1.04 * r, h - 9), p(1.04 * r, h - 1), 0.61, 0.61, stone, 7)
  }
  m.mesh(tower)
}
