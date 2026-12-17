import { paint, rand } from './geometry'

// Single alpha atlas. Feathered pinnate and ribbed palmate leaves occupy
// separate halves. Grayscale carries vein shading, vertex colors carry age.
export function palmAtlas() {
  return paint(1024, 1024, (c) => {
    const r = rand(1125)
    const gray = (v) => 'rgb(' + v + ',' + v + ',' + v + ')'
    function blade(x, y, u, v, curve, width) {
      const a = (x + u) / 2,
        b = (y + v) / 2 + curve
      const inv = width / Math.hypot(x - u, y - v)
      const dx = (v - y) * inv,
        dy = (x - u) * inv
      const value = 121 + 121 * r()
      c.fillStyle = gray(value)
      c.beginPath()
      c.moveTo(x, y)
      c.quadraticCurveTo(a + dx, b + dy, u, v)
      c.quadraticCurveTo(a - dx, b - dy, x, y)
      c.fill()
      c.beginPath()
      c.moveTo(x, y)
      c.quadraticCurveTo(a, b, u, v)
      c.lineWidth = 1.7
      c.strokeStyle = gray(value * 0.59)
      c.stroke()
    }
    for (const side of [-1, 1]) {
      for (let i = 0; i < 78; i++) {
        const t = i / 78,
          y = 963 - t * 852
        const x =
          256 +
          side *
            (56 + 176 * Math.sin(Math.PI * t) ** 0.79) *
            (0.73 + 0.27 * r())
        blade(
          256,
          y,
          x,
          y - (81 + r() * 79 + t * 30) * (1 - 0.63 * t * t),
          42 + 23 * r(),
          8 + 12 * r(),
        )
      }
    }
    c.fillStyle = gray(164)
    c.beginPath()
    c.moveTo(244, 1024)
    c.lineTo(256, 20)
    c.lineTo(268, 1024)
    c.fill()
    c.save()
    c.translate(768, 632)
    c.scale(1, 2.29)
    // Fingers share a folded web for their first half. Split and torn outer
    // segments give the curved fan its uneven rim.
    for (let i = -27; i <= 27; i++) {
      const a = i * 0.066,
        theta = a + 0.033
      const radius = 242 * (0.8 + 0.19 * r()) * (1 - (0.19 * Math.abs(a)) / 1.9)
      const x = Math.sin(a) * radius,
        y = -Math.cos(a) * radius
      const shade = 128 + 85 * r()
      c.fillStyle = gray(shade)
      c.beginPath()
      c.moveTo(0, 0)
      c.lineTo(x * 0.61, y * 0.61)
      c.lineTo(
        Math.sin(theta + 0.04) * radius * 0.69,
        -Math.cos(theta + 0.04) * radius * 0.69,
      )
      c.fill()
      blade(0, 0, x, y, 9 * r(), 8.9 + 6 * r())
      if (r() < 0.64)
        blade(x * 0.39, y * 0.39, x + 8, y + 41 * r() - 18, 6, 3.1)
    }
    c.restore()
    c.fillStyle = gray(191)
    c.beginPath()
    c.moveTo(754, 1024)
    c.lineTo(760, 615)
    c.lineTo(778, 611)
    c.lineTo(781, 1024)
    c.fill()
    c.fillStyle = gray(135)
    c.fillRect(758, 624, 6, 400)
  })
}
