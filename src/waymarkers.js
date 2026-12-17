import * as T from 'three'
import { paint, plane } from './geometry'

// Each loaded sector owns its board textures. Hundreds of names would make
// an unbounded material cache a leak on longer drives.
export function waymarker(group, m, row, angle, { kind, label, dir }) {
  const crossing = kind === 'water',
    height = crossing ? 0.7 : 0.87,
    width = Math.min(5.8, Math.max(2.48, 0.207 * label.length + 1.06)),
    x = (7.12 + width * 0.5) * dir,
    y = crossing ? 2.11 : 2.51
  const map = paint(512, 128, (ctx, w, h) => {
    const gradient = ctx.createLinearGradient(0, 0, w, h)
    gradient.addColorStop(0, crossing ? '#24644d' : '#126345')
    gradient.addColorStop(1, crossing ? '#114c42' : '#06523d')
    ctx.fillStyle = gradient
    ctx.fillRect(0, 0, w, h)
    ctx.strokeStyle = ctx.fillStyle = '#fffce9'
    ctx.lineWidth = 4
    ctx.beginPath()
    ctx.roundRect(6, 6, w - 12, h - 12, 10)
    ctx.stroke()
    ctx.textBaseline = 'middle'
    ctx.textAlign = 'center'
    ctx.font = 'bold 74px Arial'
    ctx.fillText(label, w * 0.5, h * 0.53, w - 49)
  })
  const face = new T.MeshLambertMaterial({
    map,
    emissive: 0xffffff,
    emissiveMap: map,
    emissiveIntensity: 0.12,
  })
  face.userData.local = true
  face.addEventListener('dispose', () => map.dispose())
  const [u, v, w] = row(x, y)
  plane(group, face, u, v, w, width, height, angle + (dir === 1 ? 0 : Math.PI))
  const box = (offset, b, z, W, H, D, color) => {
    const [X, Y, Z] = row(x + offset, b)
    m.box(
      X + Math.sin(angle) * z * dir,
      Y,
      Z + Math.cos(angle) * z * dir,
      W,
      H,
      D,
      color,
      angle,
    )
  }
  box(0, y, -0.04, width, height, 0.052, 0x909592)
  for (const k of [-1, 1]) {
    box(
      k * width * 0.32,
      y * 0.5 - 0.11,
      -0.15,
      0.086,
      y + 0.62,
      0.113,
      0x898981,
    )
    box(0, y + k * 0.21, -0.077, width * 0.95, 0.058, 0.066, 0x616967)
  }
}
