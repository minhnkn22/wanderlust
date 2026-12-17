import * as T from 'three'
import { Batch, plane, rand } from './geometry'
import { milled } from './textiles'
import panorama from './assets/illovo_beach_balcony.webp?inline'

// Local X is depth, Z runs along the sidewalk. Keep a 2.7 m central path.
export function gardenFlat({ house, room, v, collide, bushes, shade }) {
  const m = new Batch(),
    r = rand(v.seed + 512)
  const box = (...p) => m.box(...p)
  const rod = (a, b, w, c) => m.pole(a, b, w, w, c, 7)
  const linen = 0xfff5df,
    sage = 0x5b766c,
    bronze = 0x3b3833,
    cream = 0xf2dbba
  const path = plane(
    house,
    milled('stone', 2, 4, 0xfff1d8),
    -5.32,
    -0.021,
    0,
    10.67,
    2.66,
  )
  path.rotation.x = -Math.PI / 2
  path.receiveShadow = true
  for (let u = -4; u > -10.5; u -= 1.12)
    box(u, -0.017, 0, 0.017, 0.006, 2.64, 0x877e75)
  // Alternating window depths, paired balconies and a tiled front eave.
  box(6, 4.43, 0, 12.1, 2.98, 16, cream)
  box(5.89, 5.97, 0, 12.6, 0.195, 16.64, linen)
  for (let j = -20; j <= 20; j++)
    box(-0.29, 5.8, j * 0.398, 0.68, 0.115, 0.099, 0x754f3c)
  for (let j = 0; j < 92; j++) {
    const z = -8.26 + j * 0.181
    rod(
      [-0.52, 6.035, z],
      [1.4, 6.39, z],
      0.103,
      [0xa5583c, 0x97553b, 0x955039, 0xad6947][j % 4],
    )
  }
  box(6.6, 6.2, 0, 10.75, 0.19, 16.14, 0x93593f)
  for (const s of [-1, 1]) {
    const z = s * 4.91
    for (const h of [1.73, 4.55]) {
      box(-0.185, h, z, 0.164, 1.81, 3.5, linen)
      box(-0.282, h, z, 0.063, 1.637, 3.33, 0x506672)
      for (let i = -2; i <= 2; i++) {
        box(-0.33, h, z + i * 0.814, 0.081, 1.67, 0.043, linen)
        for (let j = -5; j <= 5; j++)
          box(-0.32, h + j * 0.119, z + i * 0.76, 0.018, 0.034, 0.735, 0x98a5a4)
      }
      box(-0.33, h + 0.25, z, 0.1, 0.041, 3.34, linen)
      box(-0.31, h - 0.94, z, 0.39, 0.118, 3.79, 0xf9ebd9)
    }
    box(-0.62, 3.12, z, 1.42, 0.18, 4.26, linen)
    for (let i = -10; i <= 10; i++)
      box(-1.29, 3.67, z + i * 0.2, 0.038, 1.04, 0.037, bronze)
    for (const h of [3.26, 4.1, 4.19])
      box(-1.29, h, z, 0.065, 0.052, 4.16, bronze)
    for (const j of [-1, 1])
      box(-0.699, 4.17, z + j * 2, 1.18, 0.054, 0.047, bronze)
    for (const q of [-1, 1]) {
      box(-1.08, 3.45, z + q * 1.22, 0.43, 0.39, 1.18, 0xb76e49)
      for (let i = -2; i <= 2; i++)
        bushes.at(-1.1, 3.51, z + q * 1.22 + i * 0.186, 0.63, 0.75, 5)
    }
    box(-0.13, 1.51, 1.94 * s, 0.29, 2.97, 1.48, cream)
    box(-0.13, 1.51, 7.21 * s, 0.3, 2.99, 1.56, cream)
    box(-1.58, 1.537, s * 1.57, 0.22, 3.04, 0.22, linen)
    box(-1.58, 0.55, s * 1.57, 0.37, 1.1, 0.37, sage)
    collide(-1.58, s * 1.57, 0.36, 0.36)
    box(-0.98, 1.51, s * 1.11, 1.82, 2.95, 0.16, linen)
    collide(-0.98, s * 1.11, 1.82, 0.16)
    box(-0.86, 3.07, 0, 2.32, 0.17, 3.84, linen)
    box(-0.86, 3.23, 0, 2.42, 0.16, 3.9, sage)
    box(-0.12, 4.61, s * 0.8, 0.23, 1.32, 1.15, linen)
    box(-0.24, 4.61, s * 0.8, 0.021, 1.22, 1.05, 0x687d7d)
    box(-0.28, 4.67, s * 0.8, 0.041, 0.04, 1.05, linen)
    // Low boundary wall and layered plantings, away from the driver door.
    const x = -5.3
    box(x, 0.28, s * 5.47, 0.245, 0.62, 6.53, 0xecd3b2)
    box(x, 0.61, s * 5.47, 0.33, 0.075, 6.63, 0xa77355)
    collide(x, s * 5.47, 0.33, 6.61)
    for (const a of [2.25, 5.64, 8.63]) {
      box(x, 0.59, s * a, 0.455, 1.21, 0.455, cream)
      box(x, 1.22, s * a, 0.55, 0.089, 0.55, 0xac6949)
      box(x, 1.31, s * a, 0.46, 0.101, 0.46, linen)
    }
    for (let i = 0; i < 26; i++) {
      const z = s * (2.48 + r() * 6.56),
        x = -4.8 + r() * 3.21
      bushes.at(x, 0.04, z, 0.7 + r() * 1.72, 0.59 + r() * 0.38, 4 + (i % 2))
    }
    for (let i = 0; i < 9; i++)
      bushes.at(-6, 0.01, s * (2.57 + i * 0.71), 0.81 + 0.48 * r(), 0.86, 5)
    collide(-3.49, s * 5.61, 3.44, 6.75)
    for (let i = 0; i < 90; i++) {
      const z = s * (2.45 + r() * 5.82),
        x = -5.47 - r() * 0.62,
        y = 0.51 + r() * 0.47
      const color = [0xf67683, 0xef577d, 0xd9416c, 0xffbfad][i % 4]
      rod([x, y, z], [x - 0.047, y + 0.056, z + 0.027], 0.052, color)
    }
    for (const z of [8.88, 12.29]) {
      bushes.at(-3.68, -0.02, s * z, 6.7 + 3 * r(), 0.9, s > 0 ? 1 : 2)
      collide(-3.68, s * z, 0.45, 0.45)
    }
  }
  // Continue the entrance path through the parkway with narrow strips
  // of ground cover and warm brass path fixtures either side of the walk.
  for (const side of [-1, 1]) {
    for (let j = 0; j < 3; j++) {
      const x = -2.24 - 2.21 * j,
        z = 1.55 * side
      rod([x, 0, z], [x, 0.53, z], 0.031, bronze)
      rod([x, 0.45, z], [x, 0.529, z], 0.069, 0xffedb7)
      rod([x, 0.535, z], [x, 0.562, z], 0.103, bronze)
    }
    for (let k = 0; k < 17; k++) {
      const x = -6.42 - r() * 1.34,
        z = (1.9 + k * 0.4) * side
      for (let n = 0; n < 6; n++) {
        const a = n * 2.4,
          height = 0.18 + r() * 0.23
        m.pole(
          [x, 0.02, z],
          [x + Math.sin(a) * 0.27, height, z + Math.cos(a) * 0.22],
          0.075,
          0.005,
          n % 2 ? 0x739077 : 0x587957,
          5,
        )
      }
    }
  }
  // A slatted closet with a partially open sliding panel and hanging clothes.
  box(8.36, 1.35, -2.91, 0.97, 2.5, 0.075, 0x574133)
  box(7.42, 1.39, -2.8, 0.99, 2.49, 0.093, linen)
  for (const x of [6.89, 8.88]) box(x, 1.375, -2.79, 0.081, 2.56, 0.15, linen)
  box(7.88, 2.67, -2.76, 2.14, 0.121, 0.19, linen)
  box(8.42, 2.24, -2.71, 0.88, 0.054, 0.31, linen)
  for (let k = 0; k < 5; k++)
    box(
      8.4,
      2.3 + 0.063 * k,
      -2.768,
      0.38,
      0.06,
      0.21,
      k % 2 ? 0xc7c4b8 : 0x819599,
    )
  rod([7.94, 2.13, -2.68], [8.84, 2.13, -2.68], 0.021, bronze)
  for (let i = 0; i < 6; i++) {
    const x = 8.04 + i * 0.125
    rod([x, 2.13, -2.69], [x, 1.95, -2.69], 0.009, 0xc48353)
    box(
      x,
      1.55,
      -2.675,
      0.112,
      0.83 + 0.14 * r(),
      0.306,
      [sage, 0x929da1, 0x374256, 0x3a4653, linen, 0xd0b496][i],
    )
  }
  // Paper travel journal, brass pencil, stacked instant prints and a camera.
  box(6.84, 0.941, 2.34, 0.445, 0.023, 0.291, 0x82553e)
  for (const side of [-1, 1]) {
    box(6.84 + side * 0.109, 0.959, 2.34, 0.211, 0.014, 0.282, linen)
    for (let i = 0; i < 10; i++)
      box(
        6.84 + side * 0.11,
        0.967,
        2.232 + i * 0.022,
        0.156 - r() * 0.04,
        0.001,
        0.002,
        i < 2 ? 0x935741 : 0xaea699,
      )
  }
  rod([6.93, 0.976, 2.25], [7.067, 0.976, 2.44], 0.005, bronze)
  for (let i = 0; i < 4; i++) {
    box(
      6.44 + i * 0.017,
      0.937 + i * 0.004,
      2.32,
      0.105,
      0.003,
      0.141,
      linen,
      i * 0.42,
    )
    box(
      6.44 + i * 0.017,
      0.939 + i * 0.004,
      2.32,
      0.091,
      0.002,
      0.091,
      0x618990,
      i * 0.42,
    )
  }
  box(7.42, 1.006, 2.29, 0.21, 0.132, 0.079, 0x292623)
  box(7.42, 1.069, 2.29, 0.21, 0.023, 0.08, 0xb5a393)
  rod([7.44, 1.008, 2.26], [7.44, 1.008, 2.176], 0.066, 0x232226)
  rod([7.44, 1.008, 2.176], [7.44, 1.008, 2.17], 0.049, 0x437186)
  // Paired pleated linen drapes and gathered valances.
  rod([5.49, 2.73, 2.69], [8.17, 2.73, 2.69], 0.019, bronze)
  for (const side of [-1, 1]) {
    for (let i = 0; i < 16; i++) {
      const pleat = (n, j) => [
        6.82 + side * (1.26 - n * (0.019 + 0.004 * Math.cos(j * 0.52))),
        2.69 - j * 0.283,
        2.68 +
          0.061 * Math.cos(n * 1.18 + j * 0.077) +
          0.022 * Math.sin(j * 0.69),
      ]
      for (let j = 0; j < 9; j++)
        m.quad(
          pleat(i, j),
          pleat(i + 1, j),
          pleat(i + 1, j + 1),
          pleat(i, j + 1),
          i % 5 < 2 ? 0xe6d4b4 : 0xfff4dd,
        )
    }
  }
  // Bright, recessed sash window above the writing desk.
  const sky = new T.TextureLoader().load(panorama)
  sky.colorSpace = T.SRGBColorSpace
  sky.repeat.set(0.193, 0.211)
  sky.offset.set(0.736, 0.395)
  plane(
    room,
    new T.MeshBasicMaterial({ map: sky }),
    5.49,
    1.68,
    -1.8,
    1.36,
    0.757,
    Math.PI / 2,
  )
  const outside = sky.clone()
  outside.repeat.set(0.17, 0.165)
  outside.offset.set(0.77, 0.44)
  outside.needsUpdate = true
  plane(
    room,
    new T.MeshBasicMaterial({
      map: outside,
      color: new T.Color(2.27, 2.28, 2.11),
    }),
    6.82,
    1.79,
    2.91,
    2.32,
    1.39,
    Math.PI,
  )
  box(6.82, 1.09, 2.82, 2.55, 0.066, 0.29, linen)
  box(6.82, 1.8, 2.85, 2.36, 0.055, 0.064, linen)
  box(6.82, 2.56, 2.79, 2.6, 0.15, 0.21, linen)
  for (let i = 0; i < 16; i++)
    box(6.82, 1.175 + i * 0.083, 2.815, 2.31, 0.013, 0.085, 0xfffaea)
  for (const x of [5.75, 6.8, 7.87])
    box(x, 1.84, 2.773, 0.007, 1.35, 0.007, 0xb1a79b)
  for (let i = 0; i < 5; i++) {
    const a = i * Math.PI * 0.4
    const x = 6.72 + 0.267 * Math.sin(a),
      z = 1.76 + 0.267 * Math.cos(a)
    rod([6.72, 0.26, 1.76], [x, 0.208, z], 0.024, bronze)
    rod([x, 0.176, z - 0.035], [x, 0.176, z + 0.035], 0.052, 0x242424)
  }
  box(5.36, 2.67, -1.85, 0.047, 0.29, 0.6, linen)
  for (let i = 0; i < 12; i++)
    box(5.397, 2.67, -2.103 + i * 0.045, 0.028, 0.206, 0.014, 0x6f675e)
  // Warm bounce from the window recess and a narrow shaft across the oak.
  const bounce = new T.PointLight(0xffedca, 14, 5.8, 2)
  bounce.position.set(6.85, 1.95, 2.39)
  room.add(bounce)
  shade(3.1, -3.19, 4.76, 2.63, 0.181)
  shade(6.72, 1.76, 1.36, 1.54, 0.136)
  m.mesh(house)
}
