// Foot centres measured on the six rendered source plates, in tile UV.
// Reversing a card now keeps the bole attached to the same surveyed root.
export const foot = [0.504, 0.486, 0.529, 0.449, 0.491, 0.458]

// Fits the shared branch atlas to a growth habit, writing straight into the
// caller's tile buffers. The paired plates share a root and lean with the
// prevailing wind. Height and half width profiles are discrete for batching.
export function standShape(out, x, y, z, plant) {
  const { form, height, dryness: dry, seed, wind, yaw, detail } = plant
  const { positions, normals, uv, color, indices } = out
  const oak = form === 'oak',
    cypress = form === 'cypress'
  const tree = oak || cypress,
    grass = form === 'grass',
    rush = form === 'rush'
  const span = oak
    ? 0.68 + 0.32 * seed
    : cypress
      ? 0.48 + 0.22 * seed
      : grass
        ? 1.83
        : 0.78
  const lean = cypress
    ? 0.16 + 0.19 * seed
    : oak
      ? -0.08 + 0.16 * seed
      : rush
        ? 0.15
        : 0.27
  const channels = oak
    ? [0.7, 0.79, 0.52]
    : cypress
      ? [0.51, 0.65, 0.63]
      : rush
        ? [1.22, 1.31, 0.79]
        : grass
          ? [1.19 + 3.04 * dry, 1.29 + 1.1 * dry, 0.72 + 0.55 * dry]
          : [1.02 + 0.44 * dry, 1.74 - 0.56 * dry, 1.24 - 0.42 * dry]
  const panels = tree ? 3 : 2
  for (let j = 0; j < panels; j++) {
    const a = yaw + (j * Math.PI) / panels
    const cs = Math.cos(a),
      sn = Math.sin(a)
    const flip = j % 2
    // The oak starts to spread close to the ground. The isolated cypress
    // forks above a long bare trunk, then develops a low, flat crown.
    const type = oak ? (j === 1 ? 0 : 2) : cypress ? 3 : grass || rush ? 5 : 4
    const steps = tree && detail ? 3 : tree ? 2 : 1
    const w = height * span * (1 - 0.115 * j)
    const size = height * (1 - j * (cypress ? 0.039 : tree ? 0.075 : 0.14))
    for (let k = 0; k <= steps; k++) {
      const b = positions.length / 3
      const f = k / steps
      const v = cypress ? 1 - (1 - f) ** 1.45 : oak ? f ** 1.22 : f
      const shift = height * lean * f ** 1.6
      const breadth = w * (tree ? 0.71 + 0.33 * Math.sin(f * 2.05) : 1)
      const lift = tree ? (cypress ? 0.075 : 0.086) : 0.22
      const light = (0.43 + 0.96 * v) * (0.93 + 0.19 * seed) * (1 - 0.051 * j)
      for (let i = 0; i < 2; i++) {
        const side = i * 2 - 1
        const u = flip ? 1 - i : i
        const across = (u - foot[type]) * (flip ? -2 : 2) * breadth
        const asym = side * height * f * (seed - 0.5) * (oak ? 0.124 : 0.06)
        const depth = tree ? Math.sin(f * 2.98) * 0.19 * across : 0
        positions.push(
          x + cs * across - sn * depth + wind[0] * shift,
          y + size * v - height * lift + asym,
          z + sn * across + cs * depth + wind[1] * shift,
        )
        normals.push(0.73 * cs * side, 0.32 + 0.63 * f, 0.73 * sn * side)
        uv.push(
          ((type % 3) + 0.008 + 0.984 * u) / 3,
          (1 - Math.floor(type / 3) + 0.008 + 0.984 * f) / 2,
        )
        for (let q = 0; q < 3; q++) color.push(channels[q] * light)
      }
      if (k) indices.push(b - 2, b - 1, b, b, b - 1, b + 1)
    }
  }
}
