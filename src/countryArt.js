import { rand } from './geometry.js'

// Build in the same six-metre windows as the field and pasture fences.
// No attachment to the global vegetation RNG or to the order of tile visits.
export function countryEdge(site, s, side, m, row, angle, trees, hits) {
  if (site.side && site.side !== side) return
  const n = Math.floor((s - site.start) / 6)
  const random = rand(Math.imul(72821, n + 375 * side))
  const tree = (u, h, form) => {
    const [x, y, z] = row(side * u, -0.17)
    hits.push({ x, z, radius: h * 0.027 })
    trees.stand(x, y, z, {
      height: h,
      seed: random(),
      form,
      wind: [0.94, 0.34],
      yaw: random() * Math.PI,
      dryness: 0.54,
      detail: true,
    })
  }
  const p = (x, y, z = 0) => {
    const [X, Y, Z] = row(side * x, y)
    return [X + Math.sin(angle) * z, Y, Z + Math.cos(angle) * z]
  }
  const post = (u, v, r, h, tint) => {
    m.pole(p(u, -0.42, v), p(u, h, v), r, r * 0.93, tint, 7)
    const [x, , z] = p(u, 0, v)
    hits.push({ x, z, radius: r })
  }
  const box = (x, y, z, w, h, d, tint) =>
    m.box(...p(x, y, z), w, h, d, tint, angle)
  if (site.kind === 'grove') {
    if (random() > site.density) return
    // Exposed, pale forked boles above a low band of understorey.
    const u = 10.6 + random() * 4.5,
      h = 10 + random() * 8
    const trunk = p(u, h * 0.28, random() - 0.5)
    m.pole(p(u, -0.49), trunk, 0.39, 0.24, 0x948372, 7)
    const [x, , z] = trunk
    hits.push({ x, z, radius: 0.37 })
    for (const a of [-1, 1]) {
      const reach = 0.5 + random() * 1.05
      const branch = p(
        u + a * reach * 0.49,
        h * (0.37 + random() * 0.09),
        a * reach,
      )
      m.pole(trunk, branch, 0.21, 0.083, 0xb5aea1, 6)
      trees.at(
        branch[0],
        branch[1] - 0.18,
        branch[2],
        h * (0.53 + 0.14 * random()),
        0.72 + random() * 0.21,
        a === 1 ? 0 : 2,
      )
      if (a < 0 && n % 4 === 0) {
        // Overwintering roosts hang from branch tips. Small folded wings
        // share the woody batch and come into focus on foot.
        const r = rand(n + 1390)
        const tip = p(u - 2.1, h * 0.27, -1.7)
        m.pole(branch, tip, 0.085, 0.035, 0x6f5546, 5)
        for (let j = 0; j < 95; j++) {
          const v = r(),
            w = 0.26 * Math.sqrt(1 - v)
          const x = tip[0] + (r() - 0.5) * w,
            y = tip[1] - 0.6 * v,
            z = tip[2] + (r() - 0.5) * w
          const c = r() > 0.47 ? 0xcf6022 : 0x68351f
          for (const sign of [-1, 1])
            m.tri(
              [x, y, z],
              [x + 0.032 * sign, y - 0.036, z + 0.045],
              [x + 0.017 * sign, y - 0.079, z - 0.02],
              c,
            )
        }
      }
    }
    if (n % 2 === 0) tree(16.4, 9 + random() * 6, 'oak')
    trees.at(...p(u, -0.2), 1.8 + random(), 0.79, 4)
    return
  }
  if (site.kind === 'ranch') {
    // Group the oaks around sheltered patches. Keep broad gaps for the hills.
    if (
      random() <
      site.density * (0.26 + 0.24 * Math.cos(n * 0.37 + side * 1.7))
    ) {
      tree(12.7 + random() * 4, 6.1 + random() * 4.4, 'oak')
      return
    }
    if ((n + side * 19) % 71 !== 0) return
    const u = 16.3
    for (const v of [-2.58, 2.58]) {
      post(u, v, 0.15, 1.79, 0x6f5040)
      post(u + 1.55, v, 0.11, 1.27, 0x887059)
      m.pole(p(u, 0.22, v), p(u + 1.55, 1.19, v), 0.065, 0.065, 0x746451, 5)
    }
    for (const y of [0.21, 0.55, 0.89, 1.23, 1.57])
      box(u, y, 0, 0.07, 0.075, 5.19, 0xa2432c)
    for (const z of [-2.41, 0, 2.41])
      box(u, 0.89, z, 0.067, 1.42, 0.068, 0x9d3d27)
    for (const v of [-2.38, 2.38])
      m.pole(p(u, 0.22, v), p(u, 1.5), 0.042, 0.042, 0x9a422b, 5)
    box(u - 0.055, 1.17, 0, 0.046, 0.39, 0.63, 0xdccab0)
    box(u - 0.084, 1.24, 0, 0.024, 0.096, 0.52, 0xae3321)
    const [x, , z] = p(u, 0)
    hits.push({ x, z, angle, w: 0.12, d: 2.59 })
    return
  }
  // Low irrigation risers with a wheel valve, couplers and a feed into
  // the crops. Keep orchard windbreaks clustered rather than evenly spaced.
  if ((n + 11 * side) % 13 === 0) {
    const u = 13.8
    post(u, 0, 0.103, 1.17, 0x878d82)
    m.pole(p(u, 0.53), p(16.4, 0.53), 0.119, 0.119, 0xa3a69c, 8)
    for (const x of [14.23, 14.59, 15.13])
      m.pole(p(x, 0.53), p(x + 0.09, 0.53), 0.158, 0.158, 0x485656, 7)
    post(u, 0, 0.049, 1.34, 0x4e6064)
    for (let j = 0; j < 10; j++) {
      const rim = (i) =>
        p(
          u + 0.206 * Math.cos((i * Math.PI) / 5),
          1.34,
          0.206 * Math.sin((i * Math.PI) / 5),
        )
      m.pole(rim(j), rim(j + 1), 0.029, 0.029, 0xaf472c, 4)
      if (j % 2 === 0) m.pole(p(u, 1.34), rim(j), 0.022, 0.022, 0xaf472c, 4)
    }
  } else if (Math.sin(n * 0.081 + side * 2) > 0.88 && random() < site.density)
    tree(13.9 + random() * 1.23, 7 + 4 * random(), 'cypress')
}
