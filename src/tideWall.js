// A continuous painted breakwater on the ocean face only. The spans have
// already been cut for the accessible ramps by the promenade layout.
import * as T from 'three'
import { paint, rand, tau, Batch } from './geometry.js'

function paintBay(seed, low) {
  const r = rand(seed)
  const resolution = low ? 0.5 : 1
  const texture = paint(2048 * resolution, 256 * resolution, (c) => {
    c.scale(resolution, resolution)
    const sky = c.createLinearGradient(0, 0, 0, 139)
    sky.addColorStop(0, '#639fac')
    sky.addColorStop(0.84, '#f7c989')
    sky.addColorStop(1, '#ffe098')
    c.fillStyle = sky
    c.fillRect(0, 0, 2048, 256)
    c.fillStyle = '#fff2b6'
    c.beginPath()
    c.arc(560, 94, 79, 0, tau)
    c.fill()
    for (let i = 0; i < 3; i++) {
      c.beginPath()
      c.moveTo(0, 256)
      for (let x = 0; x <= 2048; x += 8) {
        const a = (x * tau) / 2048
        const ridge =
          Math.sin(a * 3 + i * 0.6) +
          Math.sin(a * 8 - i) * 0.35 +
          Math.sin(a * 22 + i) * 0.18
        c.lineTo(x, 83 + i * 22 + ridge * 34 + r() * 5)
      }
      c.lineTo(2048, 256)
      c.fillStyle = ['#cc8167', '#9f6053', '#366066'][i]
      c.fill()
    }
    for (let i = 0; i < 9; i++) {
      const height = (x) =>
        146 +
        i * 14 +
        Math.sin((x * tau) / 512 - i * 0.46) * 15 +
        Math.sin((x * tau) / 256 - i * 0.86) * 4
      c.beginPath()
      c.moveTo(0, 256)
      for (let x = 0; x <= 2048; x += 4) c.lineTo(x, height(x))
      c.lineTo(2048, 256)
      c.fillStyle = [
        '#76b8ad',
        '#e3dbab',
        '#337488',
        '#165769',
        '#54a29d',
        '#b6d0b2',
        '#246573',
        '#244353',
        '#143549',
      ][i]
      c.fill()
    }
    for (let i = 0; i < 16; i++) {
      const x = 815 + r() * 505,
        y = 10 + r() * 38,
        w = r() * 12 + 9
      c.beginPath()
      c.moveTo(x - w, y - 6)
      c.quadraticCurveTo(x - w * 0.4, y - 6, x, y)
      c.quadraticCurveTo(x + w * 0.4, y - 6, x + w, y - 6)
      c.strokeStyle = '#214857'
      c.lineWidth = 2.7
      c.stroke()
    }
    // Salt bloom and mineral streaks cross the paint but stop at board joints.
    for (let i = 0; i < 13200; i++) {
      const h = r()
      c.fillStyle = r() < 0.49 ? '#ece2bf26' : '#594f4218'
      c.fillRect(r() * 2048, r() * 256, 0.4 + r() * 3, 1 + h ** 7 * 30)
    }
    for (let x = 0; x < 2048; x += 16) {
      c.fillStyle = '#382f2b4e'
      c.fillRect(x, 0, 1.3, 256)
      c.fillStyle = '#fff5ce30'
      c.fillRect(x + 1.3, 0, 1, 256)
    }
  })
  texture.wrapS = T.RepeatWrapping
  return texture
}
export function tideWall(root, spans, site, low) {
  const color = new Batch(),
    trim = new Batch(),
    z = site.plaza[3]
  for (const [min, max] of spans) {
    const mid = (max + min) / 2,
      w = max - min
    if (w < 0.5) continue
    trim.box(mid, -0.19, z + 0.035, w, 0.32, 0.24, 0xcfc2aa)
    trim.box(mid, -0.395, z + 0.05, w, 0.12, 0.19, 0x53483e)
    trim.box(mid, -3.2, z + 0.08, w, 0.18, 0.2, 0x746553)
    color.quad(
      [min, -3.16, z + 0.06],
      [max, -3.16, z + 0.06],
      [max, -0.42, z + 0.06],
      [min, -0.42, z + 0.06],
      0xffffff,
    )
    const n = Math.max(1, Math.ceil(w / 9.8))
    for (let j = 0; j <= n; j++) {
      const x = min + 0.14 + ((w - 0.28) * j) / n
      trim.box(x, -3.5, z + 0.075, 0.22, 6.46, 0.26, 0x837361)
      trim.box(x, -0.59, z + 0.17, 0.28, 0.32, 0.08, 0x3a4648)
      if (!low)
        for (const y of [-0.51, -0.68, -2.83])
          trim.box(x, y, z + 0.211, 0.057, 0.057, 0.04, 0xddc997)
    }
  }
  if (!color.p.length) return
  const uv = []
  for (let i = 0; i < color.p.length; i += 3)
    uv.push(color.p[i] / 27.4, (color.p[i + 1] + 3.16) / 2.74)
  const mat = new T.MeshLambertMaterial({
    map: paintBay(site.spec.seed, low),
    color: 0xddd7ce,
  })
  const wall = color.mesh(root, mat, false)
  wall.geometry.setAttribute('uv', new T.Float32BufferAttribute(uv, 2))
  trim.mesh(root, undefined, false)
}
