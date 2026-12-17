import pack from './data/highland.json'
import region from './builder/passage.json'
import { ridge } from './highland'
import { arches } from './spans'
import { concreteFinish } from './bridgeSkin'
import { bridgeGeometry } from './bridgeGeometry'
import { Mesh } from 'three'
import { worldAt } from './boarding'
const spans = arches(region.arches, pack.bridges)
export const archAt = (s) => spans.find((q) => s >= q.bridge && s < q.end)

// Keep the reduced silhouette on distant tiles. A loaded structure
// remains one indexed draw and shares its material with adjacent spans.
export function viaduct(group, start, end, along) {
  const builds = spans
    .filter((q) => q.center >= start && q.center < end)
    .map((q) => {
      const versions = new Map()
      return (s, economy) => {
        const near = Math.abs(q.center - s) < (economy ? 190 : 370)
        if (!versions.has(near)) {
          const { geometry, origin } = bridgeGeometry(q, along, ridge, near)
          const mesh = new Mesh(geometry, concreteFinish())
          mesh.castShadow = mesh.receiveShadow = true
          mesh.position.set(origin.x, 0, origin.z)
          mesh.name = q.id + ' · open spandrel arch'
          group.add(mesh)
          versions.set(near, mesh)
        }
        for (const [detail, mesh] of versions) mesh.visible = detail === near
      }
    })
  return (s, economy) => {
    for (const build of builds) build(s, economy)
  }
}
// A cut away from the chase shot only in Director mode. Shift+6 or
// dragging immediately hands the camera back to the player.
export function spanView(camera, p, along) {
  const q = archAt(p.s)
  if (!q || Math.abs(p.s - q.center) > q.span * 0.74) return
  const [x, y, z] = q.camera,
    u = (p.s - q.center) / q.span
  const a = along(q.center),
    eye = worldAt(a, x, z - u * 32)
  camera.position.set(
    eye.x,
    y + ridge.height(q.center) - ridge.height(p.s),
    eye.z,
  )
  camera.lookAt(
    a.x + (p.x - a.x) * 0.17,
    -q.rise * 0.38,
    a.z + (p.z - a.z) * 0.17,
  )
  camera.fov = 42
}
