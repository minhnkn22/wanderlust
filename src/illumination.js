import * as T from 'three'
import { mist } from './weather'
import { paint } from './geometry'

export const modes = ['Auto', 'Low', 'High']
export function highBeams(player, traffic, trip, walking) {
  if (walking) return false
  if (trip.lamps) return trip.lamps === 2
  if (
    (trip.hour >= 5.9 && trip.hour < 18.2) ||
    Math.abs(player.speed) < 8 ||
    trip.rain > 0.52 ||
    mist.value > 0.45 ||
    trip.weather === 2
  )
    return false
  const sn = Math.sin(player.angle),
    cs = Math.cos(player.angle)
  return !traffic.some(({ root }) => {
    if (!root.visible) return false
    const x = root.position.x - player.x,
      z = root.position.z - player.z
    const forward = -sn * x - cs * z
    return (
      forward > 0 &&
      forward < 142 &&
      Math.abs(cs * x - sn * z) < 7 + 0.075 * forward
    )
  })
}

// Photometric cookie for an asymmetric low beam. Reduce upward spill
// above the cutoff while preserving the wider pool near the road.
export function lampPattern() {
  return paint(256, 256, (c, w, h) => {
    const pixels = c.createImageData(w, h)
    for (let j = 0; j < h; j++)
      for (let i = 0; i < w; i++) {
        const x = (i / w) * 2 - 1,
          y = (j / h) * 2 - 1
        const cut = T.MathUtils.smoothstep(y + 0.058 + 0.05 * x, -0.033, 0.052)
        const intensity =
          (0.045 + 0.955 * cut) *
          (0.47 + 0.53 * Math.exp(-4 * x * x - 7 * y * y))
        const offset = (i + j * w) * 4
        pixels.data.fill(255 * Math.sqrt(intensity), offset, offset + 3)
        pixels.data[offset + 3] = 255
      }
    c.putImageData(pixels, 0, 0)
  })
}
const halo = paint(128, 128, (c) => {
  const g = c.createRadialGradient(64, 64, 0, 64, 64, 63)
  for (const [k, a] of [
    [0, 1],
    [0.035, 0.99],
    [0.069, 0.47],
    [0.14, 0.18],
    [0.38, 0.07],
    [0.69, 0.017],
    [1, 0],
  ])
    g.addColorStop(k, 'rgba(255,255,255,' + a + ')')
  c.fillStyle = g
  c.fillRect(0, 0, 128, 128)
})
const warm = new T.SpriteMaterial({
  map: halo,
  color: 0xffcca1,
  blending: T.AdditiveBlending,
  transparent: true,
  depthWrite: false,
})
const cool = warm.clone()
cool.color.set(0xcfe5ff)
const dish = paint(128, 128, (c) => {
  const g = c.createRadialGradient(64, 64, 0, 64, 64, 63)
  g.addColorStop(0, '#fff')
  g.addColorStop(0.44, '#ffffff6e')
  g.addColorStop(1, '#ffffff00')
  c.fillStyle = g
  c.fillRect(0, 0, 128, 128)
})
function pool(color) {
  return new T.MeshBasicMaterial({
    color,
    map: dish,
    transparent: true,
    depthWrite: false,
    blending: T.AdditiveBlending,
  })
}
const sodium = pool(0xffb373),
  white = pool(0xc6dfff)
const circle = new T.PlaneGeometry(23, 31)
circle.userData.shared = true
export function fixture(
  group,
  position,
  angle,
  cold,
  floor = 0,
  scale = 1,
  grade = 0,
) {
  const flare = new T.Sprite(cold ? cool : warm)
  flare.scale.setScalar(4.4 * scale)
  flare.position.fromArray(position)
  flare.position.y -= 0.12
  const wash = new T.Mesh(circle, cold ? white : sodium)
  wash.position.set(position[0], floor + 0.069, position[2])
  wash.scale.setScalar(scale)
  wash.rotation.order = 'YXZ'
  wash.rotation.set(-Math.PI * 0.5 + Math.atan(grade), angle, 0, 'YXZ')
  group.add(flare, wash)
  const lights = (group.userData.lamps ??= [])
  lights.push({ flare, wash, cold })
}
export function streetLights(group) {
  const lamp = new T.PointLight(0xffd4a0, 0, 19, 2)
  group.add(lamp)
  return (cache, p, night) => {
    let closest = 24
    lamp.intensity = 0
    warm.opacity = cool.opacity = night * 0.94
    sodium.opacity = white.opacity = night * 0.083
    for (const chunk of cache.values()) {
      // A low canopy has its own visible strips and static light pools.
      // Lend it the nearest street light for moving cars and people.
      const canopy = chunk.userData.canopyLamp
      if (canopy && night > 0.01) {
        const d = Math.hypot(canopy.x - p.x, canopy.z - p.z)
        if (d < closest && d < 14) {
          closest = d
          lamp.position.copy(canopy)
          lamp.color.set(0xffead2)
          lamp.intensity = night * 17 * (1 - T.MathUtils.smoothstep(d, 6, 14))
        }
      }
      for (const { flare, wash, cold } of chunk.userData.lamps || []) {
        const d = Math.hypot(flare.position.x - p.x, flare.position.z - p.z)
        flare.visible = night > 0.01 && d < 480
        wash.visible = night > 0.01 && d < 260
        if (d >= closest || !flare.visible) continue
        closest = d
        lamp.position.copy(flare.position)
        lamp.color.set(cold ? 0xddeaff : 0xffbb7f)
        lamp.intensity = night * 146 * (1 - T.MathUtils.smoothstep(d, 13, 22))
      }
    }
  }
}
