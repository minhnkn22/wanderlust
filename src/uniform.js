import * as T from 'three'
import { paint } from './geometry'
import { windbreaker, denim } from './outfit'
import { skinTones } from './identity'
import { swatch } from './textiles'

const uniforms = new Map()
function workwear(color, name) {
  const key = color + '/' + name
  if (uniforms.has(key)) return uniforms.get(key)
  // A continuous bib and straps across the front UV seam. The fabric
  // stretches with the rib cage rather than floating above a moving torso.
  const map = paint(1024, 1024, (c) => {
    c.fillStyle = '#e2d3b6'
    c.fillRect(0, 0, 1024, 1024)
    const base = new T.Color(color).multiplyScalar(0.55)
    for (const u of [0, 1024]) {
      c.save()
      c.translate(u, 0)
      c.fillStyle = '#67422c'
      for (const s of [-1, 1]) {
        c.beginPath()
        c.moveTo(85 * s, 135)
        c.lineTo(65 * s, 0)
        c.lineTo(100 * s, 0)
        c.lineTo(111 * s, 135)
        c.fill()
      }
      c.fillStyle = '#' + base.getHexString()
      c.fillRect(-242, 311, 484, 201)
      c.beginPath()
      c.moveTo(-181, 331)
      c.lineTo(-115, 105)
      c.lineTo(115, 105)
      c.lineTo(181, 331)
      c.fill()
      c.strokeStyle = '#f7dda587'
      c.lineWidth = 1.7
      c.setLineDash([4, 3])
      c.strokeRect(-90, 242, 180, 93)
      for (const y of [111, 118]) c.strokeRect(-104, y, 208, 2)
      for (const d of [-95, 95]) {
        c.fillStyle = '#e9bc7a'
        c.beginPath()
        c.arc(d, 130, 7, 0, Math.PI * 2)
        c.fill()
      }
      if (name) {
        c.fillStyle = '#fff0cf'
        c.fillRect(17, 148, 86, 35)
        c.fillStyle = '#30231d'
        c.textAlign = 'center'
        c.font = 'bold italic 23px Georgia,serif'
        c.fillText(name, 60, 174, 78)
      }
      c.restore()
    }
    c.fillStyle = '#634731'
    c.fillRect(0, 0, 1024, 9)
    c.fillStyle = '#bfa988'
    c.fillRect(0, 982, 1024, 42)
  })
  const cloth = new T.MeshStandardMaterial({
    map,
    side: T.DoubleSide,
    roughness: 0.83,
    normalMap: swatch('jersey', 3.45, 3.6).normalMap,
  })
  uniforms.set(key, cloth)
  return cloth
}
const skin = skinTones.map(
  (color) =>
    new T.MeshStandardMaterial({
      color: new T.Color(color).multiplyScalar(1.26),
      roughness: 0.67,
    }),
)
const felt = new T.MeshStandardMaterial({
  color: 0x242126,
  roughness: 0.9,
  normalMap: swatch('jersey', 3.45, 3.6).normalMap,
})
export function uniformRig(body, bones, accent, face, name) {
  const head = bones.Head
  windbreaker(body, bones, workwear(accent, name), true)
  denim(body.material, new T.Color(0x304154), new T.Color(skinTones[face]))
  function fit(geo, mat, x, y, z) {
    const mesh = new T.Mesh(geo, mat)
    mesh.position.set(x, y, z)
    mesh.receiveShadow = true
    head.add(mesh)
    return mesh
  }
  fit(
    new T.CylinderGeometry(0.044, 0.054, 0.116, 20),
    skin[face],
    0,
    -0.038,
    0.011,
  )
  const portrait = head.getObjectByName('Driver')
  portrait.userData.cut(0)
  // Tucked low bun, fitted crown, top button and curved peak.
  fit(new T.SphereGeometry(0.061, 18, 12), felt, 0, 0.067, -0.1)
  fit(
    new T.SphereGeometry(0.093, 24, 12, 0, Math.PI * 2, 0, 1.59),
    felt,
    0,
    0.145,
    0.014,
  ).scale.set(1, 1.08, 1.27)
  fit(new T.SphereGeometry(0.008, 10, 6), felt, 0, 0.24, -0.002).scale.y = 0.55
  for (const d of [-1, 1]) {
    const lock = fit(
      new T.SphereGeometry(1, 12, 10),
      felt,
      0.069 * d,
      0.116,
      -0.009,
    )
    lock.scale.set(0.015, 0.045, 0.061)
    lock.rotation.x = 0.33
  }
  const peak = fit(new T.SphereGeometry(0.085, 22, 10), felt, 0, 0.145, 0.11)
  peak.scale.set(1, 0.061, 0.84)
  peak.rotation.x = 0.064
  const thread = new T.MeshStandardMaterial({ color: accent, roughness: 0.78 })
  thread.userData.local = true
  fit(
    new T.CylinderGeometry(0.016, 0.016, 0.006, 20),
    thread,
    0,
    0.18,
    0.124,
  ).rotation.x = 1.2
}
