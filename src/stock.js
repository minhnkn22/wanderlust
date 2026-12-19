import { Batch } from './geometry'
import { sign } from './world'
export function drawProduct(m, k, x, y, z, i = 0) {
  const c = [0x066d85, 0xa2ddf0, 0x69bad4]
  const bag = [0xe49318, 0x285d59, 0xb23820, 0x71324c][i % 4]
  if (k === 'water' || k === 'coffee') {
    const coffee = k === 'coffee'
    const ring = (h, b, r, s, col) =>
      m.pole([x, y + h, z], [x, y + b, z], r, s, col, 9)
    ring(0, 0.16, 0.048, 0.054, coffee ? 0xbb7850 : c[1])
    ring(0.058, 0.126, 0.056, 0.056, coffee ? 0x18593a : c[0])
    ring(0.16, 0.201, 0.054, coffee ? 0.056 : 0.024, coffee ? 0xe8be98 : c[2])
    ring(
      0.201,
      0.224,
      coffee ? 0.06 : 0.025,
      coffee ? 0.06 : 0.025,
      coffee ? 0x231c1c : 0x2274b8,
    )
    m.box(x - 0.055, y + 0.091, z, 0.008, 0.029, 0.051, 0xf3ffff)
  } else if (k === 'meal') {
    m.box(x, y + 0.045, z, 0.145, 0.084, 0.143, 0xe7a54f)
    m.box(x, y + 0.066, z, 0.148, 0.021, 0.15, 0xfff5cf)
  } else {
    m.box(x, y + 0.115, z, 0.081, 0.224, 0.147, bag)
    for (const h of [0.016, 0.215])
      m.box(x, y + h, z, 0.086, 0.018, 0.153, 0xfbd469)
    m.box(x - 0.043, y + 0.131, z, 0.006, 0.051, 0.12, 0xfff2cc)
    m.box(x - 0.047, y + 0.13, z, 0.006, 0.015, 0.081, bag)
  }
}
// Where a hand takes each product, about the point `drawProduct` is centred on
// when it is drawn 87 mm down: cups round their sleeve, a packet by its back
// edge with the thumb on the near side, a lunch box flat on the fingers.
export const holds = {
  water: { radius: 0.056, at: 0.005 },
  coffee: { radius: 0.056, at: 0.005 },
  food: { pinch: 0.081, normal: [1, 0, 0], into: [0, 0, 1], centre: [0, 0.03, 0], rim: 0.03 },
  meal: { pinch: 0.084, normal: [0, 1, 0], into: [0, 0, 1], centre: [0, -0.042, 0], rim: 0.03 },
}
export function stockedShop(shop) {
  const m = new Batch()
  for (let side of [-1, 1]) {
    const z = side * 4.75,
      water = side === 1
    for (const j of [-1, 1])
      m.box(19.89, 1.28, z + j * 1.8, 0.15, 2.52, 0.071, 0x292e30)
    for (let j = 0; j < 5; j++) {
      const y = 0.383 + j * 0.403
      m.box(19.92, y, z, 0.51, 0.059, 3.54, 0x3a3934)
      m.box(19.65, y, z, 0.035, 0.026, 3.52, 0xe3c38d)
      for (let i = 0; i < 17; i++) {
        const d = z - 1.55 + i * 0.194
        drawProduct(
          m,
          water ? 'water' : 'food',
          19.755,
          y + 0.033,
          d,
          Math.floor(i / 4) + j,
        )
        if (i % 4 === 0) m.box(19.625, y, d, 0.014, 0.055, 0.164, 0xf5eee4)
      }
    }
  }
  m.box(17.84, 1.27, 6.753, 1.35, 2.54, 0.106, 0x482f21)
  m.box(17.84, 1.23, 6.678, 1.18, 2.43, 0.076, 0x345651)
  m.box(17.43, 1.09, 6.596, 0.21, 0.044, 0.082, 0xeabf7e)
  sign(
    shop,
    'RESTROOM',
    17.84,
    1.77,
    6.596,
    0.938,
    0.27,
    '#102c36',
    '#e6dac1',
    Math.PI,
  )
  // Window planters sit against the sill, away from the stool knees.
  for (const b of [-1, 1]) {
    const x = 15.27,
      z = b * 4.15
    const rim = (y, h, r, s, col) =>
      m.pole([x, y, z], [x, y + h, z], r, s, col, 28)
    rim(0.081, 0.55, 0.159, 0.229, 0xa35338)
    rim(0.59, 0.068, 0.244, 0.25, 0xc17551)
    rim(0.657, 0.004, 0.221, 0.221, 0x382321)
    for (let j = 0; j < 31; j++) {
      const t = j * 2.4,
        h = 0.41 + 0.23 * Math.cos(t * 2.4)
      const size = 0.087 + 0.28 * (0.68 - h)
      const leaf = (k, w) => {
        const r = 0.049 + (0.15 + size) * k * k,
          off = 0.047 * w * Math.sin(Math.PI * k)
        return [
          x + r * Math.cos(t) - off * Math.sin(t),
          0.647 + h * k - 0.14 * k ** 4 - 0.014 * Math.abs(w),
          z + r * Math.sin(t) + off * Math.cos(t),
        ]
      }
      for (let n = 0; n < 6; n++)
        for (const side of [-1, 1]) {
          const a = n / 6,
            b = (n + 1) / 6
          m.quad(
            leaf(a, 0),
            leaf(a, side),
            leaf(b, side),
            leaf(b, 0),
            side > 0 ? [0x306449, 0x57804b, 0x777e38][j % 3] : 0x224e39,
          )
        }
    }
  }
  const o = m.mesh(shop)
  return (d) => (o.visible = d < 50)
}
