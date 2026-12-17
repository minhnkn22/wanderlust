// Malibu One. The loader owns the browser derivatives. Placement uses metres.
import * as T from 'three'
import { kit } from './meshkit'
import geometry from './assets/coast-props.bin?inline&url'
const maps = import.meta.glob(
  './assets/{pier-*,cafe-pastry-*,hydrant-*}.webp',
  {
    eager: true,
    import: 'default',
    query: '?inline',
  },
)
let shapes
const materials = new Map()
export function surface(slot) {
  if (materials.has(slot)) return materials.get(slot)
  const deck = slot === 'pier-deck'
  function texture(channel) {
    const url = maps['./assets/' + slot + '-' + channel + '.webp']
    if (!url) throw new Error('Missing texture ' + slot + ' ' + channel)
    const t = new T.TextureLoader().load(url)
    t.colorSpace = channel === 'diff' ? T.SRGBColorSpace : T.NoColorSpace
    t.wrapS = t.wrapT = T.RepeatWrapping
    t.flipY = false
    t.anisotropy = deck ? 8 : 4
    return t
  }
  const arm = texture('arm')
  const mat = new T.MeshStandardMaterial({
    map: texture('diff'),
    normalMap: texture('nor_gl'),
    roughnessMap: arm,
    metalnessMap: arm,
    metalness: 1,
    aoMap: arm,
    aoMapIntensity: 0.76,
    normalScale: new T.Vector2(1, deck ? 1 : -1),
    vertexColors: deck,
  })
  materials.set(slot, mat)
  return mat
}
export function placeProps(group, slot, poses) {
  shapes ??= kit(geometry)
  const mesh = new T.InstancedMesh(shapes[slot], surface(slot), poses.length)
  const pose = new T.Object3D()
  poses.forEach(([x, y, z, yaw], i) => {
    pose.position.set(x, y, z)
    pose.rotation.y = yaw
    pose.updateMatrix()
    mesh.setMatrixAt(i, pose.matrix)
  })
  mesh.name = slot
  mesh.receiveShadow = true
  group.add(mesh)
  return mesh
}
