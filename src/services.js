import { plan } from './rituals'
import { buildBranch } from './storefront'
import * as T from 'three'
import { stockedShop } from './stock'
import { walker } from './walker'
import { brand, marquee } from './roadside'
import { Batch, plane } from './geometry'
import { sign } from './world'
import { chargerZ, pumpZ, stationRoofs } from './serviceLayout.js'
import { apron, stationFinish, lampX, pumpLampX } from './forecourt'

export {
  spacing,
  first,
  nearestStop,
  nextStop,
  stopOffset,
} from './serviceLayout.js'
export function station(group, position, angle, y = 0) {
  const outlet = brand(position.s)
  const shop = new T.Group()
  shop.position.set(position.x, y, position.z)
  shop.rotation.y = angle
  group.add(shop)
  const m = new Batch(),
    bulbs = new Batch(),
    blue = new T.Color(outlet[1]),
    cream = 0xfcebd3,
    orange = 0xe96629,
    steel = 0x383945
  apron(shop, position.s)
  m.box(...stationRoofs.canopy.box, cream)
  m.box(11.75, 4.44, 0, 9.15, 0.26, 19.14, blue)
  bulbs.box(11.75, 4.21, 0, 9.2, 0.08, 19.21, 0xffab4b)
  m.box(lampX, 3.97, 0, 0.53, 0.13, 2.49, steel)
  bulbs.box(lampX, 3.9, 0, 0.4, 0.04, 2.36, 0xfff1db)
  group.userData.canopyLamp = new T.Vector3(lampX, 3.68, 0)
    .applyQuaternion(shop.quaternion)
    .add(shop.position)
  for (const z of [-pumpZ, pumpZ]) {
    m.box(11.5, 1.98, z, 0.4, 4.25, 0.51, blue)
    m.box(11.25, 0.12, z, 1.7, 0.22, 3.65, cream)
    m.box(11.25, 0.094, z, 1.716, 0.159, 3.67, 0xc08a3a)
    m.box(10.97, 0.312, z, 0.802, 0.164, 1.134, steel)
    m.box(10.585, 0.97, z, 0.05, 0.44, 0.76, 0xb64921)
    for (let j = 0; j < 5; j++)
      m.box(10.58, 0.51 + j * 0.035, z, 0.046, 0.014, 0.58, steel)
    m.box(10.97, 1.04, z, 0.74, 1.9, 1.06, orange)
    m.box(10.97, 1.62, z, 0.79, 0.78, 1.12, cream)
    m.box(10.53, 1.72, z, 0.15, 0.38, 0.78, steel)
    bulbs.box(10.45, 1.72, z, 0.025, 0.26, 0.59, 0x80e8cf)
    for (let s of [-1, 1]) {
      const post = z + s * 1.45
      for (const h of [0.78, 0.92])
        m.pole([10.97, h, post], [10.97, h + 0.072, post], 0.084, 0.084, steel)
      m.pole([10.97, 1.06, post], [10.97, 1.088, post], 0.08, 0, 0xffc14c)
      m.pole([10.97, 0.2, post], [10.97, 1.06, post], 0.08, 0.08, 0xffb642)
      m.pole(
        [10.9, 1.8, z + s * 0.49],
        [10.79, 0.57, z + s * 0.86],
        0.041,
        0.041,
        steel,
      )
      m.pole(
        [10.79, 0.57, z + s * 0.86],
        [10.56, 0.94, z + s * 0.56],
        0.041,
        0.041,
        steel,
      )
    }
    m.box(pumpLampX, 3.97, z, 0.5, 0.123, 4.98, steel)
    bulbs.box(pumpLampX, 3.91, z, 0.34, 0.042, 4.8, 0xfff1db)
  }
  // Roadside coffee shop. Local +X points inland, Z runs along the frontage.
  const wood = 0xb67042,
    oak = 0x7c452f,
    chalk = 0x142e35
  m.box(18, 0.014, 0, 6.6, 0.09, 14, 0x946849)
  m.box(21.17, 1.8, 0, 0.18, 3.65, 14, blue)
  m.box(...stationRoofs.cafe.box, cream)
  m.box(18, 3.41, 0, 6.92, 0.198, 14.45, oak)
  for (const side of [-1, 1]) {
    m.box(18, 1.7, side * 6.9, 6.5, 3.56, 0.19, cream)
    m.box(14.83, 0.43, side * 4.14, 0.22, 0.84, 5.53, blue)
    m.box(14.8, 2.92, side * 4.14, 0.28, 0.67, 5.53, wood)
    for (const v of [1.39, 2.95, 4.95, 6.9])
      m.box(14.8, 1.56, side * v, 0.23, 3.2, 0.113, steel)
    m.box(14.73, 0.87, side * 4.14, 0.4, 0.1, 5.54, cream)
    // Window tables, iced drinks and stools
    for (const n of [2.8, 5.5]) {
      const z = side * n
      m.pole([16, 0.06, z], [16, 0.78, z], 0.059, 0.059, steel)
      m.pole([16, 0.78, z], [16, 0.87, z], 0.57, 0.57, wood, 18)
      for (const offset of [-0.87, 0.87]) {
        m.pole(
          [16, 0.06, z + offset],
          [16, 0.53, z + offset],
          0.053,
          0.053,
          steel,
        )
        m.pole(
          [16, 0.49, z + offset],
          [16, 0.57, z + offset],
          0.24,
          0.24,
          orange,
          12,
        )
      }
      m.pole([16, 0.869, z], [16, 0.872, z], 0.57, 0.001, wood, 32)
      for (const off of [-0.87, 0.87]) {
        m.pole(
          [16, 0.569, z + off],
          [16, 0.579, z + off],
          0.24,
          0.001,
          orange,
          20,
        )
        m.pole(
          [16, 0.077, z + off],
          [16, 0.113, z + off],
          0.232,
          0.088,
          steel,
          15,
        )
      }
      m.pole([16, 0.87, z], [16, 1.025, z], 0.051, 0.073, cream, 11)
      m.pole([16, 1.052, z], [16, 1.056, z], 0.078, 0.001, steel, 16)
      m.pole([16, 1.024, z], [16, 1.052, z], 0.078, 0.078, steel)
    }
    for (let k = 0; k < 25; k++) {
      m.box(17, 0.065, side * (0.15 + k * 0.27), 4.54, 0.012, 0.012, oak)
    }
    m.box(20.53, 1.29, side * 4.71, 0.74, 2.58, 3.7, 0x242629)
  }
  for (let k = 0; k < 34; k++)
    m.box(18, 3.278, -6.68 + k * 0.4, 6.5, 0.11, 0.24, oak)
  m.box(18.99, 0.593, 0, 0.78, 1.07, 5.43, wood)
  for (let k = 0; k < 46; k++)
    m.box(18.587, 0.592, -2.67 + k * 0.118, 0.042, 1.03, 0.021, oak)
  m.box(18.96, 1.13, 0, 1.04, 0.1, 5.64, cream)
  m.box(19.06, 1.39, 0.93, 0.07, 0.38, 0.57, steel)
  m.box(18.79, 1.265, 0.93, 0.21, 0.16, 0.28, steel)
  bulbs.box(18.673, 1.285, 0.93, 0.023, 0.104, 0.207, 0x5fd5b1)
  for (let i = 0; i < 4; i++)
    m.pole(
      [18.84, 1.16, -0.93 - i * 0.185],
      [18.84, 1.54, -0.93 - i * 0.185],
      0.079,
      0.069,
      cream,
      10,
    )
  m.box(20.83, 1.84, 0, 0.37, 2.83, 5.62, oak)
  const branch = buildBranch(shop, outlet, m, bulbs)
  marquee(shop, outlet, m, bulbs)
  for (const z of [-2.06, 0, 2.06]) {
    m.pole([18.71, 3.42, z], [18.71, 2.51, z], 0.014, 0.014, steel)
    m.pole([18.71, 2.47, z], [18.71, 2.69, z], 0.247, 0.06, orange, 14)
    bulbs.pole([18.71, 2.43, z], [18.71, 2.47, z], 0.181, 0.181, 0xffe4b4, 14)
  }
  const goods = stockedShop(shop)
  const attendant = walker(0xc1faff, outlet[1])
  attendant.root.position.set(19.88, 0.084, 0.16)
  attendant.root.rotation.y = -Math.PI / 2
  shop.add(attendant.root)
  const windowMat = new T.MeshStandardMaterial({
    color: 0x8dd5db,
    transparent: true,
    opacity: 0.14,
    metalness: 0.25,
    roughness: 0.11,
    side: T.DoubleSide,
    depthWrite: false,
  })
  windowMat.userData.local = true
  for (const side of [-1, 1])
    plane(shop, windowMat, 14.8, 1.72, side * 4.14, 5.53, 1.73, -Math.PI / 2)
  for (const z of [-pumpZ, pumpZ]) {
    sign(shop, '87   89   91', 10.41, 1.32, z, 0.78, 0.18, '#fcc045', '#192632')
    sign(shop, '$  4.79', 10.414, 1.73, z, 0.63, 0.229, '#192632', '#a1fcda')
  }
  for (let j = -3; j < 4; j++) {
    m.box(11.76, 4.034, j * 2.66, 8.62, 0.063, 0.122, steel)
  }
  let guest
  shop.userData.station = true
  shop.userData.animate = (time, d, p, dt) => {
    const x = p.x - position.x,
      z = p.z - position.z
    branch(
      time,
      d,
      x * Math.cos(angle) - z * Math.sin(angle),
      z * Math.cos(angle) + x * Math.sin(angle),
      dt,
    )
    goods(d)
    if (outlet[0] === 'Moonbucks' && d < 32 && !guest) {
      guest = walker(0xffe4ce, null, true)
      guest.root.position.set(16, 0.079, 3.67)
      guest.root.rotation.y = Math.PI - 0.24
      shop.add(guest.root)
    }
    if (guest) {
      guest.root.visible = d < 32
      if (guest.root.visible) {
        const pct = ((time + 1.4) % 18) / 2.9
        const drink =
          pct < 1
            ? {
                kind: 'coffee',
                prop: 'coffee',
                pct,
                ...plan('coffee', { sips: 2 }),
              }
            : null
        guest.pose(time, 0, 0, 0, drink, 'coffee', false, 0, 1)
        const v = z * Math.cos(angle) + x * Math.sin(angle) - 3.67
        const u = x * Math.cos(angle) - z * Math.sin(angle) - 16
        const glance = 1 - T.MathUtils.smoothstep(Math.hypot(u, v), 1.4, 3.65)
        guest.bones.Head.rotation.y +=
          0.32 * Math.sin(time * 0.61) * (1 - glance) -
          glance * 0.81 * (drink ? 0.1 : 1)
        guest.bones.Spine1.rotation.y -= 0.09
      }
    }
    attendant.root.visible = d < 61
    if (d < 61) {
      attendant.pose(time, 0, 0)
      attendant.root.rotation.y =
        -Math.PI / 2 +
        Math.sin(time) * 0.073 +
        Math.atan2(
          z * Math.cos(angle) + x * Math.sin(angle) - 0.16,
          Math.max(2, 19.88 - x * Math.cos(angle) + z * Math.sin(angle)),
        ) *
          0.43
    }
  }
  for (let side of [-1, 1]) {
    m.box(9, 2.45, side * 12, 0.15, 5, 0.17, steel)
    // Lettered on both faces: it is read from the road and from the pumps.
    for (const face of [0, 1])
      sign(
        shop,
        'EV   /   GAS   /   WC',
        9,
        4.08,
        side * 12 + (face ? -0.1 : 0.1),
        3.65,
        0.72,
        '#ba441a',
        '#fff',
        face * Math.PI,
      )
  }
  m.mesh(shop, stationFinish)
  bulbs.mesh(shop, new T.MeshBasicMaterial({ vertexColors: true }), false)
}

export function kiosk(x, z, a, r) {
  const dx = x - a.x,
    dz = z - a.z
  const u = dx * Math.cos(a.angle) - dz * Math.sin(a.angle)
  const v = Math.abs(dz * Math.cos(a.angle) + dx * Math.sin(a.angle))
  if (u < 6 || v > 16) return false
  if (Math.abs(u - 10.89) < 0.48 + r && Math.abs(v - chargerZ) < 0.69 + r)
    return true
  if (Math.abs(u - 11.24) < 0.74 + r && Math.abs(v - pumpZ) < 1.84 + r)
    return true
  if (Math.abs(u - 9) < 0.15 + r && Math.abs(v - 12) < 0.15 + r) return true
  if (r > 0.5) return u > 13.1 && v < 14.6
  const signed = dz * Math.cos(a.angle) + dx * Math.sin(a.angle)
  if (signed < -7 && u > 14.58 - r && signed > -13.95 - r) {
    const offset = Math.abs(signed + 10.42)
    return (
      offset > 3.21 - r || (u < 15.05 + r && offset > 1.24 - r) || u > 18.46 - r
    )
  }
  if (u < 14.55 - r || v > 7 + r) return false
  if (u < 15.03 + r && v > 1.32 - r) return true
  if (v > 6.71 - r || u > 20.91 - r) return true
  if (u > 18.38 - r && v < 2.89 + r) return true
  if (u > 19.57 - r) return true
  if (
    Math.abs(u - 16) < 0.56 + r &&
    (Math.abs(v - 2.8) < 1.13 + r || Math.abs(v - 5.5) < 1.13 + r)
  )
    return true
  return false
}
