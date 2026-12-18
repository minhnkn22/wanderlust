import * as T from 'three'
import file from './assets/sculpt.bin?inline&url'
import { unpack } from './meshkit'
const bank = new Int16Array(unpack(file).buffer)
export const traits = [
  'Chin width',
  'Chin length',
  'Chin profile',
  'Cheekbones',
  'Cheek volume',
  'Nose width',
  'Nose profile',
  'Mouth width',
  'Lip fullness',
  'Smile',
  'Eye opening',
  'Eye tilt',
  'Brow arch',
  'Brow height',
  'Maturity',
]
const gain = [
  0.95, 0.44, 0.68, 0.8, 0.7, 1, 0.8, 1, 0.85, 0.95, 0.82, 1, 0.6, 0.55, 1,
]
export function features(v) {
  return traits.map((_, i) =>
    Number.isFinite(v?.[i]) ? T.MathUtils.clamp(v[i], -100, 100) : 0,
  )
}
let last, shape
// One shared portrait for the active player in every camera and studio.
export function sculpted(base, o) {
  const key = JSON.stringify([o.face, o.sculpt])
  if (last === key) return shape
  last = key
  shape ??= base.clone()
  const pos = shape.attributes.position
  pos.copy(base.attributes.position)
  const n = pos.array.length
  if (bank.length !== traits.length * n) throw Error('Unexpected head topology')
  features(o.sculpt).forEach((v, i) => {
    if (!v) return
    const scale = (v * gain[i]) / 1e7
    for (let k = 0; k < n; k++) pos.array[k] += bank[n * i + k] * scale
  })
  // Ease HM08's open collar under the garment, preserving chin and jaw.
  for (let i = 0; i < pos.count; i++) {
    const y = pos.getY(i),
      z = pos.getZ(i)
    if (y > -0.007 || z > 0.05) continue
    const w = T.MathUtils.smoothstep(-y, 0.007, 0.046)
    const radius = Math.hypot(pos.getX(i), z + 0.024)
    const scale = T.MathUtils.lerp(
      1,
      Math.min(1, 0.053 / Math.max(0.001, radius)),
      w,
    )
    pos.setXYZ(
      i,
      pos.getX(i) * scale,
      y - 0.041 * w,
      (z + 0.024) * scale - 0.024 + 0.016 * w,
    )
  }
  pos.needsUpdate = true
  shape.computeBoundingSphere()
  shape.computeVertexNormals()
  // Rejoin shading at UV seams without merging the split atlas vertices.
  if (!shape.userData.seams) {
    const groups = new Map()
    const src = base.attributes.position
    for (let i = 0; i < pos.count; i++) {
      const k = src.getX(i) + ',' + src.getY(i) + ',' + src.getZ(i)
      if (!groups.has(k)) groups.set(k, [])
      groups.get(k).push(i)
    }
    shape.userData.seams = [...groups.values()].filter((g) => g.length > 1)
  }
  const normal = shape.attributes.normal,
    norm = new T.Vector3(),
    tmp = new T.Vector3()
  for (const group of shape.userData.seams) {
    norm.set(0, 0, 0)
    for (const i of group) norm.add(tmp.fromBufferAttribute(normal, i))
    norm.normalize()
    for (const i of group) normal.setXYZ(i, norm.x, norm.y, norm.z)
  }
  return shape
}
