import * as T from 'three'
import { Batch, rand } from './geometry'
import { streetCar } from './cars'
import { reduced } from './crowdDetail'
import { grove } from './chaparral'
import { sign } from './world'
import { panes } from './glazing'
import { buildings } from './environment'

const iron = 0x28232b,
  limestone = 0xe4cfb8,
  pewter = 0x675a53,
  gold = 0xb88958
const lit = new T.MeshBasicMaterial({ vertexColors: true, side: T.DoubleSide })

// A level building per lot, with a deeper plinth at the downhill end.
// Shop windows have separate display, transom, jamb and reflection layers.
function front(group, shell, glass, glow, f, slope) {
  const [type, left, right, n, hex] = f,
    wall = parseInt(hex, 16)
  const w = right - left,
    center = (left + right) / 2,
    base = slope * center
  const apt = type === 'apartments',
    low = type === 'awning'
  const h = apt ? n * 3.12 + 0.6 : low ? 6.57 : 10.86
  const box = (x, y, z, a, b, c, col, batch = shell) =>
    batch.box(x, base + y, center + z, a, b, c, col)
  const line = (x, h1, z1, h2, z2, r, col) =>
    shell.pole(
      [x, base + h1, center + z1],
      [x, base + h2, center + z2],
      r,
      r,
      col,
      5,
    )
  const trim = (y, b, depth, col) => box(-0.46, y, 0, depth, b, w + 0.04, col)
  const window = (x, y, z, width, height, sash, lights = false) => {
    box(x, y, z, 0.16, height + 0.15, width + 0.15, sash)
    box(
      x - 0.094,
      y,
      z,
      0.038,
      height,
      width,
      lights ? 0xffce88 : 0xa0aab5,
      lights ? glow : glass,
    )
    box(x - 0.128, y + 0.17 * height, z, 0.07, 0.05, width, sash)
    box(x - 0.132, y, z, 0.07, height, 0.039, sash)
    box(x - 0.125, y - height / 2 - 0.11, z, 0.26, 0.09, width + 0.31, sash)
  }
  // Leave the common hotel lobby intact behind the short party walls.
  const depth = apt ? 12 : 0.41
  box(-0.39 + depth / 2, (h - 0.76) / 2, 0, depth, h + 0.76, w, wall)
  if (!apt) box(5.96, (h + 4.14) / 2, 0, 12, h - 4.14, w, wall)
  for (const [y, b, a, c] of [
    [h - 0.55, 0.16, 0.31, pewter],
    [h - 0.26, 0.39, 0.19, wall],
    [h, 0.12, 0.57, apt ? iron : pewter],
    [0.14, 0.48, 0.24, apt ? pewter : iron],
  ])
    trim(y, b, a, c)
  if (apt) {
    for (let i = 0; i < n; i++) {
      const y = 1.82 + i * 3.12
      trim(y - 1.49, 0.14, 0.34, limestone)
      for (const side of [-1, 1]) {
        const d = side * w * 0.315
        box(-0.8, y, d, 0.94, 3.08, w * 0.287, wall)
        for (const j of [-1, 0, 1])
          window(-1.29, y + 0.11, d + j * w * 0.082, w * 0.065, 1.84, limestone)
        box(-0.96, y - 1.16, d, 1.25, 0.18, w * 0.315, limestone)
        box(-0.96, y + 1.39, d, 1.25, 0.16, w * 0.319, pewter)
        window(-0.48, y + 0.09, side * 0.77, 1.01, 1.88, limestone)
        for (let j = 0; j < 3; j++) {
          const z = side * (w / 2 + 0.02),
            x = 2.3 + j * 3.62
          box(x, y, z, 1.43, 2.05, 0.12, pewter)
          box(x, y, z + 0.08 * side, 1.23, 1.82, 0.08, 0xc1bfc1, glass)
          box(x, y + 0.29, z + 0.14 * side, 1.36, 0.08, 0.07, limestone)
        }
      }
      if (i === 0) continue
      box(-1.04, y - 1.12, 0, 1.21, 0.068, 3.25, iron)
      box(-1.64, y - 0.25, 0, 0.05, 0.054, 3.25, iron)
      for (let j = -9; j <= 9; j++)
        box(-1.64, y - 0.68, j * 0.178, 0.025, 0.88, 0.025, iron)
      if (i < n - 1) {
        for (const x of [-1, -1.52])
          line(x, y - 1.08, -0.93, y + 2, 0.93, 0.041, iron)
        for (let j = 0; j < 14; j++)
          box(
            -1.25,
            y - 1.06 + j * 0.221,
            -0.93 + j * 0.133,
            0.56,
            0.044,
            0.166,
            iron,
          )
      }
    }
    return
  }
  const sash = low ? 0x382724 : 0x15141b
  const display = low ? 0.77 : 0.51,
    width = w * (low ? 0.72 : 0.71)
  const bottom = 0.47,
    top = low ? 4.92 : 5.02
  box(-0.49, 2.71, display, 0.15, 4.85, width + 0.35, sash)
  for (let j = 0; j < 4; j++) {
    const z = display + (width * (j - 1.5)) / 4
    box(
      -0.59,
      (top + bottom) / 2,
      z,
      0.03,
      top - bottom,
      width / 4 - 0.045,
      low ? 0xffac61 : 0xffefc9,
      j === 0 || j === 3 ? glass : glow,
    )
    if (j < 3) box(-0.85, 2.72, z + width / 8, 0.13, 4.68, 0.063, sash)
  }
  for (const s of [-1, 1])
    box(-0.69, 2.78, display + s * (width / 2 + 0.13), 0.55, 5.11, 0.28, sash)
  for (const y of [0.43, 2.81, 3.03, top])
    box(-0.74, y, display, 0.44, 0.126, width + 0.3, sash)
  // Lit fixtures, shallow shelves, framed prints, and a row of bottles.
  for (let j = 0; j < 3; j++) {
    const z = display + (width * (j - 1)) / 3
    box(-0.71, 2.59, z, 0.025, 0.47, 0.024, sash)
    box(-0.71, 2.36, z, 0.25, 0.14, 0.35, 0xffdc9e, glow)
    if (low) {
      const a = z + 0.33,
        y = 1.03
      box(-0.71, y + 0.12, a, 0.23, 0.26, 0.28, 0x963f29)
      for (let k = -2; k <= 2; k++) {
        const h = 0.43 + 0.15 * Math.cos(2 * k + j)
        line(-0.73, y + 0.18, a, y + h, a + 0.092 * k, 0.039, 0x425037)
        box(
          -0.748,
          y + h,
          a + k * 0.092,
          0.055,
          0.086,
          0.077,
          k % 2 ? 0xffc088 : 0xff8666,
        )
      }
      continue
    }
    box(-0.65, 1.75, z, 0.05, 0.83, 0.65, iron)
    box(-0.69, 1.75, z, 0.04, 0.74, 0.57, limestone)
    box(-0.72, 1.81, z, 0.03, 0.43, 0.42, [0x515f51, 0x843e2d, 0xb67e43][j])
    for (let k = -3; k <= 3; k++) {
      const a = z + k * 0.148,
        b = 0.16 + 0.08 * Math.cos(k * 14 + j)
      box(
        -0.75,
        1 + b / 2,
        a,
        0.087,
        b,
        0.099,
        [gold, 0x5e3b2b, 0x547569][(j + k + 3) % 3],
      )
      box(-0.75, 1.032 + b, a, 0.043, 0.065, 0.046, gold)
    }
  }
  box(-0.71, 0.71, display, 0.37, 0.59, width, low ? 0x69422a : 0x635049)
  for (let j = -9; j <= 9; j++)
    box(-0.906, 0.71, display + (j * width) / 20, 0.032, 0.48, 0.021, gold)
  if (low) {
    // Set-back brick lightwell beyond the low shop roof.
    box(8, 8.1, 0, 7, 3.3, w, 0x794b41)
    for (const z of [-2.73, -1.38, 1.38, 2.73])
      window(4.41, 8.04, z, 0.67, 1.49, pewter)
    for (let k = -7; k <= 7; k++)
      box(-0.84, 4, display + (k * width) / 16, 0.055, 1.92, 0.03, sash) // transom
    const d = -1.38
    // Glazed entrance just below the awning.
    box(-0.94, 1.49, d, 0.08, 2.55, 1.66, iron)
    for (const side of [-1, 1]) {
      box(-0.995, 1.53, d + side * 0.405, 0.04, 2.12, 0.754, 0x494340, glass)
      box(-1.04, 1.23, d + side * 0.113, 0.048, 0.32, 0.032, gold)
    }
    // Canvas hood with scalloped front edge and two suspension rods.
    for (let k = -11; k <= 11; k++) {
      const a = d + k * 0.143
      const y = (t) =>
        3.02 + 0.61 * Math.sqrt(Math.max(0, 1 - ((t - d) / 1.66) ** 2))
      const pt = (x, t) => [x, base + y(t), center + t]
      shell.quad(
        pt(-0.88, a - 0.072),
        pt(-2.04, a - 0.072),
        pt(-2.04, a + 0.072),
        pt(-0.88, a + 0.072),
        iron,
      )
      box(-2.03, (y(a) + 2.79) / 2, a, 0.08, y(a) - 2.79, 0.149, iron)
      box(-2.03, 2.76, a, 0.081, 0.08 + (k % 2 === 0 ? 0.045 : 0), 0.149, iron)
    }
    for (const s of [-1, 1]) {
      const z = d + 1.39 * s
      shell.pole(
        [-0.72, base + 4.9, center + z],
        [-2, base + 3.13, center + z],
        0.018,
        0.018,
        iron,
      )
      line(-0.61, 6.63, s * 1.78, 7.14, 0, 0.095, limestone)
    }
    box(-0.44, 6.72, 0, 0.3, 0.37, 3.26, wall)
    sign(
      group,
      'K A B U',
      -2.09,
      base + 3.086,
      center + d,
      1.85,
      0.31,
      '#211e25',
      '#f1ddbe',
    )
    sign(
      group,
      'GARDENS',
      -1.19,
      base + 4.9,
      center - w / 2 + 0.1,
      1.57,
      0.57,
      '#422421',
      '#fce3ae',
      0,
    )
  } else {
    for (const z of [-2.56, -1.06, 1.06, 2.56])
      window(-0.52, 7.65, z, 0.42, 1.67, 0xa69a97)
    window(-0.52, 7.65, 0, 0.93, 1.67, 0xbeb4b2)
    for (const y of [5.62, 6.13, 9.73, 10.58]) trim(y, 0.148, 0.45, iron)
    for (let j = -8; j <= 8; j++)
      box(-0.71, 9.53, (j * w) / 18, 0.39, 0.19, 0.14, pewter)
  }
}

export function terraceFront(group, v, ground, solids) {
  const { bays, curb } = v.terrace
  // A run across the street is the same kit turned half a circle, so its
  // offsets along the street and its grade change sign in the local frame.
  const facing = v.facing ?? 1
  const grade = facing * v.terrace.grade
  const fronts =
    facing > 0
      ? v.terrace.fronts
      : v.terrace.fronts.map(([kind, a, b, ...rest]) => [kind, -b, -a, ...rest]).reverse()
  const trees = v.terrace.trees.map((d) => facing * d)
  const local = new T.Group(),
    shell = new Batch(),
    glass = new Batch(),
    glow = new Batch()
  const base = ground(v.x, v.z)
  local.position.set(v.x, base, v.z)
  if (facing < 0) local.rotation.y = Math.PI
  group.add(local)
  for (const f of fronts) {
    front(local, shell, glass, glow, f, grade)
    const [kind, a, b] = f
    const depth = kind === 'apartments' ? 12 : 0.46
    solids.push([
      v.x + facing * (depth / 2 - 0.49),
      v.z + (facing * (a + b)) / 2,
      depth / 2,
      (b - a) / 2,
    ])
  }
  const plants = grove(local, rand(v.seed), true)
  for (let i = 1; i < fronts.length; i++) {
    const a = fronts[i - 1][2],
      b = fronts[i][1]
    if (b - a < 1.2 || (!v.run && a < 0 && b > 0)) continue
    const d = (a + b) / 2,
      y = d * grade
    // Set the planted screen inside the setback, off the walking line.
    shell.box(0.63, y + 0.21, d, 1.16, 0.76, b - a, pewter)
    for (let z = a + 0.3; z < b; z += 0.52)
      plants.at(0.56, y + 0.49, z, 1.62 + 0.4 * Math.sin(z * 3), 0.86, 4)
    solids.push([v.x + facing * 0.63, v.z + facing * d, 0.58, (b - a) / 2])
  }
  for (const d of trees) {
    const x = 0.68 - curb,
      y = grade * d + 0.115
    plants.at(x, y - 0.05, d, 9.55, 0.83, 1)
    shell.box(x, y, d, 1.21, 0.025, 1.47, pewter)
    for (let i = -5; i <= 5; i++)
      shell.box(x + i * 0.1, y + 0.018, d, 0.052, 0.018, 1.21, iron)
    solids.push([v.x + facing * x, v.z + facing * d, 0.18, 0.18])
  }
  const parkedCars = []
  for (const [i, d] of bays.entries()) {
    const car = streetCar(
      (i + (v.run ? v.seed >>> 2 : 0)) % 3,
      [0xd4c8af, 0x5e3231, 0x494c56, 0xc3c2bd][(i + (v.run ? v.seed : 0)) % 4],
    )
    car.root.geometry = reduced(car.root.geometry, 1)
    car.animate({ speed: 0, parked: true }, 1, 0, 48)
    group.add(car.root)
    parkedCars.push(car.root)
    const bay = {
      x: v.parking[0],
      z: v.z + d,
      angle: 0,
      roof: car.roof,
      update() {
        this.y = ground(this.x, this.z)
        this.pitch = -Math.atan(
          (ground(this.x, this.z + 1.4) - ground(this.x, this.z - 1.4)) / 2.8,
        )
        car.root.rotation.set(this.pitch, 0, 0, 'YXZ')
        car.root.position.set(this.x, this.y, this.z)
      },
    }
    bay.update()
    solids.push([bay.x, bay.z, 1.02, 2.44, bay])
    const x = 0.32 - curb,
      z = facing * d - 2.28,
      y = z * grade + 0.116
    shell.pole([x, y, z], [x, y + 1.09, z], 0.051, 0.043, iron)
    shell.box(x, y + 1.23, z, 0.19, 0.34, 0.22, pewter)
    shell.box(x + 0.097, y + 1.25, z, 0.02, 0.128, 0.15, iron)
    glow.box(x + 0.108, y + 1.28, z, 0.02, 0.031, 0.11, 0x60af96)
  }
  plants.build()
  shell.mesh(local, buildings)
  glass.mesh(local, panes, false)
  glow.mesh(local, lit, false)
  // The lot beside a venue always shows its neighbours' cars. A run's cars
  // stay solid but are drawn only near the player.
  if (!v.run || !parkedCars.length) return null
  let shown = true
  return (x, z, economy) => {
    const d = Math.hypot(x - v.x, z - v.z),
      range = economy ? 95 : 165
    if (shown ? d > range + 12 : d < range) {
      shown = !shown
      for (const car of parkedCars) car.visible = shown
    }
  }
}
