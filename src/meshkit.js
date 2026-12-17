import * as T from 'three'
import { unpack } from './unpack.js'
export { unpack }
export function kit(uri, scale = 600) {
  const bytes = unpack(uri),
    v = new DataView(bytes.buffer, bytes.byteOffset, bytes.length)
  const result = {}
  for (let p = 0; p < bytes.length;) {
    const key = new TextDecoder()
      .decode(bytes.subarray(p, p + 24))
      .split('\0')[0]
    const n = v.getUint32(p + 24, true),
      count = v.getUint32(p + 28, true)
    p += 32
    const xyz = new Float32Array(n * 3),
      normal = new Float32Array(n * 3),
      uv = new Float32Array(n * 2)
    for (let i = 0; i < n; i++, p += 16) {
      for (let k = 0; k < 3; k++) {
        xyz[i * 3 + k] = v.getInt16(p + k * 2, true) / scale
        normal[i * 3 + k] = v.getInt16(p + k * 2 + 6, true) / 31000
      }
      for (let k = 0; k < 2; k++)
        uv[i * 2 + k] = v.getInt16(p + k * 2 + 12, true) / 15000
    }
    const g = new T.BufferGeometry()
    g.setIndex(
      new T.BufferAttribute(
        new Uint16Array(bytes.buffer, bytes.byteOffset + p, count),
        1,
      ),
    )
    p += count * 2
    g.setAttribute('position', new T.BufferAttribute(xyz, 3))
    g.setAttribute('normal', new T.BufferAttribute(normal, 3))
    if (scale === 600 || scale === 18000)
      g.setAttribute('uv', new T.BufferAttribute(uv, 2))
    g.userData.shared = true
    result[key] = g
  }
  return result
}
