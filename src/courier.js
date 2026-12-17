import * as T from 'three'
import { RoundedBoxGeometry } from 'three/addons/geometries/RoundedBoxGeometry.js'
import { Batch } from './geometry'
// Rigid insulated carrier, anchored to the upper spine. Cargo state lives in pack.job.
export function courierPack(spine) {
  const root = new T.Group(),
    m = new Batch()
  root.name = 'Courier'
  root.visible = false
  const body = new T.Mesh(
    new RoundedBoxGeometry(0.352, 0.342, 0.208, 3, 0.032),
    new T.MeshStandardMaterial({ color: 0x20464b, roughness: 0.76 }),
  )
  root.add(body)
  for (const d of [-1, 1]) {
    m.box(0.108 * d, 0.054, 0.152, 0.044, 0.26, 0.042, 0x242225)
    m.box(0.108 * d, 0.159, 0.116, 0.044, 0.035, 0.161, 0x242225)
    m.box(0.113 * d, 0.028, -0.11, 0.033, 0.259, 0.014, 0x242225)
    m.box(0.113 * d, 0.038, -0.121, 0.042, 0.042, 0.016, 0xb2aaa0)
  }
  m.box(0, 0.096, -0.103, 0.336, 0.025, 0.018, 0xe8b664)
  m.box(0, -0.11, -0.104, 0.33, 0.021, 0.017, 0xfff5d7)
  m.box(0, -0.012, -0.106, 0.141, 0.068, 0.012, 0x153238)
  for (const d of [-1, 0, 1])
    m.box(d * 0.031, -0.012, -0.115, 0.014, 0.039, 0.006, 0xffd699, 0.34)
  m.mesh(root, undefined, false)
  spine.add(root)
  root.position.set(0, -0.028, -0.235)
  return root
}
