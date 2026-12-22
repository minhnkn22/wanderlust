import { gesture, ease } from './rituals'
import * as T from 'three'
import { paint } from './geometry'

const colors = {
  paper: 0xede6db,
  coffee: 0x143f34,
  black: 0x28262a,
  white: 0xf5eee2,
  cold: 0xc1e6ec,
}
const surfaces = {}
function coat(color) {
  return (surfaces[color] ??= new T.MeshStandardMaterial({
    color,
    roughness: 0.62,
    side: T.DoubleSide,
  }))
}
function ring(group, y, h, r, b, color) {
  const mesh = new T.Mesh(
    new T.CylinderGeometry(r, b, h, 36),
    color.isMaterial ? color : coat(color),
  )
  mesh.position.y = y
  mesh.castShadow = true
  group.add(mesh)
  return mesh
}
function label(bg, words) {
  const map = paint(768, 160, (c, w, h) => {
    c.fillStyle = bg
    c.fillRect(0, 0, w, h)
    for (let j = 0; j < 3; j++) {
      const x = 128 + j * 256
      c.strokeStyle = '#fbf5df'
      c.lineWidth = 3
      c.beginPath()
      c.arc(x, 80, 70, 0, Math.PI * 2)
      c.stroke()
      c.textAlign = 'center'
      c.fillStyle = '#fbf5df'
      c.font = 'bold 30px Georgia'
      c.fillText(words, x, 90, 129)
    }
  })
  return new T.MeshStandardMaterial({ map, roughness: 0.58 })
}
export function snackRack(parent) {
  const items = {}
  for (const kind of ['coffee', 'water', 'food', 'meal']) {
    const o = (items[kind] = new T.Group())
    parent.add(o)
    o.visible = false
    if (kind === 'coffee') {
      ring(o, 0, 0.147, 0.045, 0.032, colors.paper)
      ring(o, -0.004, 0.061, 0.0425, 0.037, label('#065640', 'MOON'))
      ring(o, 0.076, 0.009, 0.048, 0.048, colors.black)
      ring(o, 0.084, 0.011, 0.044, 0.046, colors.black)
      ring(o, 0.089, 0.003, 0.04, 0.04, 0x383439)
      ring(o, 0.091, 0.002, 0.006, 0.006, 0x0e0c09).position.z = 0.032
      const tab = ring(o, 0.094, 0.006, 0.007, 0.007, 0x167457)
      tab.position.z = 0.032
      const tail = new T.Mesh(
        new T.BoxGeometry(0.009, 0.004, 0.026),
        tab.material,
      )
      tail.position.z = -0.011
      tab.add(tail)
      o.userData.tab = tab
      ring(o, -0.074, 0.004, 0.033, 0.033, colors.paper)
      // Where a hand closes on it and where lips meet it, in its own metres.
      o.userData.hold = { radius: 0.039, at: -0.004, rim: 0.09, lip: 0.026 }
    } else if (kind === 'water') {
      const pet = new T.MeshPhysicalMaterial({
        color: 0xcbeafa,
        roughness: 0.18,
        clearcoat: 0.94,
        transparent: true,
        opacity: 0.24,
        depthWrite: false,
      })
      const blue = new T.MeshStandardMaterial({
        color: 0x67b7db,
        transparent: true,
        opacity: 0.66,
        roughness: 0.19,
        depthWrite: false,
      })
      const liquid = ring(o, 0, 0.17, 0.033, 0.033, blue)
      liquid.renderOrder = 1
      ring(o, -0.004, 0.171, 0.035, 0.035, pet).renderOrder = 2
      for (const i of [-6, -5, -4, -3, 3, 4, 5])
        ring(o, i * 0.014, 0.003, 0.036, 0.035, pet).renderOrder = 3
      ring(o, -0.09, 0.006, 0.034, 0.034, pet)
      ring(o, 0, 0.063, 0.036, 0.036, label('#114972', 'TIDE'))
      ring(o, 0.093, 0.027, 0.015, 0.035, pet)
      ring(o, 0.111, 0.019, 0.014, 0.014, pet)
      for (let i = 0; i < 3; i++)
        ring(o, 0.108 + i * 0.005, 0.002, 0.015, 0.015, 0xcadee2).rotation.z =
          0.062
      ring(o, 0.105, 0.003, 0.015, 0.015, 0x1558af)
      const cap = new T.Group()
      parent.add(cap)
      cap.visible = false
      ring(cap, 0, 0.017, 0.016, 0.016, 0x1271bc)
      for (let i = 0; i < 32; i++) {
        const theta = (i * Math.PI) / 16
        const rib = new T.Mesh(
          new T.BoxGeometry(0.001, 0.014, 0.001),
          coat(0x3690c8),
        )
        rib.position.set(0.016 * Math.cos(theta), 0, 0.016 * Math.sin(theta))
        cap.add(rib)
      }
      ring(cap, 0.009, 0.001, 0.012, 0.012, 0x1b6cae)
      Object.assign(o.userData, {
        liquid,
        cap,
        hold: { radius: 0.036, at: -0.012, rim: 0.12, lip: 0.006 },
      })
    } else if (kind === 'food') {
      const chip = new T.Mesh(
        new T.SphereGeometry(0.032, 20, 8),
        coat(0xe7bb60),
      )
      chip.scale.set(1, 0.13, 0.71)
      chip.rotation.z = 0.28
      o.add(chip)
      // Pinched by its edge, thumb under it.
      o.userData.hold = { pinch: 0.009, normal: [0.276, -0.961, 0], into: [0.5, 0, -0.85], rim: 0.02, bite: 0.03, tilt: [1.15, 0.15] }
    } else {
      for (const [y, h, r, c] of [
        [-0.034, 0.024, 0.061, 0xc57834],
        [-0.013, 0.017, 0.064, 0x522912],
        [0, 0.01, 0.066, 0xffaf1d],
        [0.01, 0.013, 0.063, 0x629538],
        [0.02, 0.008, 0.06, 0xc53318],
      ])
        ring(o, y, h, r, r, c)
      const bun = new T.Mesh(
        new T.SphereGeometry(0.062, 28, 14, 0, Math.PI * 2, 0, Math.PI / 2),
        coat(0xd38b42),
      )
      bun.scale.y = 0.58
      bun.position.y = 0.024
      o.add(bun)
      for (let j = 0; j < 22; j++) {
        const a = j * 2.4,
          r = 0.043 * Math.sqrt(j / 22)
        const seed = new T.Mesh(
          new T.SphereGeometry(0.0016, 7, 4),
          coat(0xffdeaa),
        )
        seed.position.set(
          r * Math.cos(a),
          0.024 + 0.036 * Math.sqrt(1 - (r / 0.062) ** 2),
          r * Math.sin(a),
        )
        seed.scale.z = 1.75
        o.add(seed)
      }
      // Bite the near slope of the bun. The palm can lie obliquely around
      // the lower bun while the far edge tips down, away from the eyes.
      o.userData.hold = { radius: 0.06, at: -0.03, bite: 0.042, high: 0.05, tilt: [0, 0.18], lean: 0.64 }
    }
  }
  return items
}

export const taste = (a) => gesture(a).contact
export function animateDrink(rack, action, pack, freeHand) {
  const g = gesture(action),
    water = rack.water,
    coffee = rack.coffee
  const { cap, liquid } = water.userData
  cap.visible = water.visible
  if (water.visible) {
    const using = action?.kind === 'water'
    const fill =
      (using ? action.initial - 125 * g.progress : pack?.ml || 500) / 500
    liquid.scale.y = Math.max(0.001, fill)
    liquid.position.y = -0.087 + 0.085 * fill
    cap.position
      .set(0, 0.115 + (using ? g.twist * 0.022 : 0), 0)
      .applyQuaternion(water.quaternion)
      .add(water.position)
    cap.quaternion.copy(water.quaternion)
    if (using) {
      cap.position.lerp(freeHand, g.loose)
      cap.rotateY(g.twist * 6.84)
      cap.rotateZ(-0.53 * g.loose)
    }
  }
  if (coffee.visible && action?.kind !== 'water') {
    const tab = coffee.userData.tab
    const open =
      action?.kind === 'coffee'
        ? action.first
          ? ease(action.pct, 0.2, 0.27)
          : 1
        : pack.sips === 3
          ? 0
          : 1
    tab.position.z = 0.032 - open * 0.048
    tab.position.y = 0.094 + Math.sin(open * Math.PI) * 0.017
    tab.rotation.x = -0.72 * Math.sin(Math.PI * open)
    return tab.position
      .clone()
      .applyQuaternion(coffee.quaternion)
      .add(coffee.position)
  }
  return cap.position.clone()
}
