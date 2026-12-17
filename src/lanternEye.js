// Reuse one soft sprite map for every station. The individual lens materials
// carry the station's light signature. No fill lights or extra shadow passes.
import * as T from 'three'
import { paint } from './geometry.js'
let haze
export function lanternEye(g, x, y, z, signal, size = 1) {
  const light = new T.MeshBasicMaterial({ color: 0xffefd8 })
  const eye = new T.Mesh(new T.CylinderGeometry(0.172, 0.212, 0.36, 12), light)
  eye.position.set(x, y, z)
  eye.scale.setScalar(size)
  g.add(eye)
  haze ??= paint(128, 128, (c) => {
    const grad = c.createRadialGradient(64, 64, 0, 64, 64, 64)
    for (const [d, col] of [
      [0, '#fff'],
      [0.052, '#fffffff1'],
      [0.16, '#fff8e750'],
      [0.45, '#ffefe013'],
      [1, '#ffefe000'],
    ])
      grad.addColorStop(d, col)
    c.fillStyle = grad
    c.fillRect(0, 0, 128, 128)
  })
  const flare = new T.Sprite(
    new T.SpriteMaterial({
      map: haze,
      transparent: true,
      depthWrite: false,
      blending: T.AdditiveBlending,
    }),
  )
  flare.position.copy(eye.position)
  flare.position.y += 0.145
  g.add(flare)
  return (time, night, dist) => {
    const pulse = night * signal(time)
    light.color
      .set(0xfff3dd)
      .multiplyScalar((1 - night) * 0.59 + 0.032 + pulse * 6)
    flare.visible = pulse > 0.005
    flare.material.opacity = pulse * 0.96
    flare.scale.setScalar(5.3 + Math.min(11, dist * 0.024))
  }
}
