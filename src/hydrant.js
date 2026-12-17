import * as T from 'three'
import { kit } from './meshkit'
import { surface } from './coastProps'
import file from './assets/hydrant.bin?inline&url'
import { Batch } from './geometry'

let shapes, proxy
function distant() {
  const b = new Batch()
  for (const y of [0.04, 0.57, 0.68])
    b.pole([0, y, 0], [0, y + 0.055, 0], 0.153, 0.146, 0x9d3c25)
  b.pole([0, 0, 0], [0, 0.69, 0], 0.122, 0.119, 0xa94427)
  b.pole([0, 0.69, 0], [0, 0.8, 0], 0.13, 0.048, 0xa3402b)
  b.pole([0, 0.42, 0], [0, 0.42, 0.169], 0.104, 0.098, 0x812f22)
  const mesh = b.mesh(new T.Group())
  mesh.geometry.userData.shared = true
  return mesh
}
export function hydrant(group, point, yaw) {
  shapes ??= kit(file)
  proxy ??= distant()
  const object = new T.LOD()
  const full = new T.Mesh(shapes.hydrant, surface('hydrant'))
  const low = proxy.clone()
  full.castShadow = full.receiveShadow = true
  object.addLevel(full, 0)
  object.addLevel(low, 23, 0.13)
  object.position.set(...point)
  object.rotation.y = yaw - Math.PI / 2
  group.add(object)
}
