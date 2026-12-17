// Compact fixed lighting rigs for silhouette inspection without streaming a town.
import * as T from 'three'
import { palmGrove } from '../src/palms'
import { grove } from '../src/chaparral'
import { branches } from '../src/foliage'
import { seconds, seaWind } from '../src/weather'
import { swayShrub } from '../src/leafLight'
import { rand } from '../src/geometry'

const renderer = new T.WebGLRenderer({
  preserveDrawingBuffer: true,
  antialias: true,
})
renderer.setSize(640, 360)
document.body.append(renderer.domElement)
const scene = new T.Scene()
scene.background = new T.Color(0xaccce8)
const light = new T.DirectionalLight(0xffefcf, 2.45)
light.position.set(-3, 6, 4)
scene.add(light, new T.HemisphereLight(0xcde2ff, 0xe3c1a1, 1.3))
const camera = new T.PerspectiveCamera(38, 640 / 360, 0.1, 145)
const floor = new T.Mesh(
  new T.PlaneGeometry(200, 200),
  new T.MeshLambertMaterial({ color: 0x917852 }),
)
floor.rotation.x = -Math.PI / 2
scene.add(floor)
const grounds = new T.Group()
const palms = palmGrove(grounds, rand(823))
const r = rand(418)
const scrub = grove(grounds, r, false, () => 0)
const trees = branches(grounds, true)
const shrub = new T.MeshLambertMaterial({ color: 0x506936 })
swayShrub(shrub, 1, seconds, seaWind)
const model = new T.InstancedMesh(new T.BoxGeometry(0.15, 0.5, 0.15), shrub, 1)
model.setMatrixAt(0, new T.Matrix4().makeTranslation(1, 0, 0))
scene.add(model)
for (let i = 0; i < 4; i++) {
  palms.palm(i * 6.4 - 9.6, 0, 9.51 + i * 1.32)
  scrub.at(50 + i * 8 - 12, -0.12, 0, 6.6 + 0.5 * r(), 0.91, i)
  trees.at(95 + i * 7 - 11, -0.12, 0, 9.2 + 4.5 * r(), 0.92)
}
for (let i = 0; i < 76; i++) {
  const type = r() > 0.35 ? 4 : 5
  scrub.at(30 + 40 * r(), -0.09, 2 + 2.34 * r(), 0.34 + r() * 1.5, 1, type)
}
palms.build()
scrub.build()
trees.build()
scene.add(grounds)
window.readyCanopy = () => grounds.children.every((o) => !!o.material.map.image)
window.canopy = (x, z, h, t) => {
  camera.position.set(x, 2.74, z)
  camera.lookAt(x, h, 0)
  seconds.value = t
  renderer.render(scene, camera)
  return {
    image: renderer.domElement.toDataURL(),
    error: renderer.getContext().getError(),
    triangles: renderer.info.render.triangles,
    budget: grounds.children.map((o) => [
      o.geometry.attributes.position.count,
      o.geometry.index.count / 3,
    ]),
  }
}
