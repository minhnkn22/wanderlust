// Positions in metres, Y up. Keep the established 2 + 32*2 sample contract:
// the next road prop in an existing save is independent of the crown recipe.
export function palmForm(h, r) {
  const u = r(),
    v = r()
  const fan = (u + v * 3.273) % 1 < 0.64
  const dx = (u - 0.5) * (fan ? 1.78 : 2.25),
    dz = (v - 0.5) * 1.88
  const size = Math.min(1, h / 8) * (0.94 + 0.17 * u)
  const fronds = []
  for (let i = 0; i < 32; i++) {
    const p = r(),
      q = r(),
      t = i / 31
    const old = i > 26
    const span = fan ? 1.61 + 0.92 * p : 2.92 + 1.18 * p
    // Upright new spears unfurl into a broader skirt that bends below the heart.
    const a = 1.17 - 2.11 * t + 0.25 * (q - 0.5)
    const radius = old && fan ? 0.32 + 0.52 * p : Math.cos(a) * span
    const climb = Math.sin(a) * span
    fronds.push({
      yaw: 6.283 * u + i * 2.4 + 0.31 * (q - 0.5),
      reach: radius * size,
      rise: (old && fan ? -1.16 - 0.87 * p : climb) * size,
      fold: (0.66 + 0.43 * q) * (fan ? 0.55 : 1.14) * size,
      span: (fan ? 0.66 + 0.27 * q : 0.42 + 0.25 * q) * size,
      twist: (p - 0.5) * 0.5,
      age: t,
      tone: q,
      dry: old,
    })
  }
  return { dx, dz, fan, fronds, girth: (fan ? 0.15 : 0.22) * (0.91 + 0.19 * v) }
}

// Plants spreading from an established wild clump remain within two metres.
// The calling terrain supplies elevations, avoiding floating cards on road cuts.
export function offshoot(x, y, z, h, t, ground) {
  if (!ground || t > 0.19 || h < 1.14 || h > 4.3) return
  const d = Math.min(2, 0.82 * h),
    a = t * 283.1
  const u = x + d * Math.cos(a),
    v = z + d * Math.sin(a)
  const b = ground(u, v)
  if (!Number.isFinite(b) || Math.abs(b - y) > 1.7 * d || b < 0.25) return
  const height = h * (0.38 + 1.4 * t)
  return [u, b - 0.24 * height, v, height]
}

// A 5 m survey grid is a set of candidates, not a planting grid. Let the
// patch extend across a terrain cell boundary. Thin it out into the distance.
export function scrubCoverage(x, z, d) {
  const edge = Math.min(1, Math.max(0, (d - 135) / 210))
  const island =
    0.99 +
    0.55 * Math.sin(x * 0.139 + z * 0.089) +
    0.39 * Math.sin(z * 0.202 - x * 0.116)
  return (0.31 - 0.21 * edge) * island
}

// Low scrub that closes the ground between larger plants on an inland slope.
// Returns the chance of one plant per try at a world point `d` metres from
// the road. Patches thin out with distance, where the terrain texture reads
// as cover on its own.
export function understory(x, z, d) {
  const edge = Math.min(1, Math.max(0, (d - 110) / 90))
  const island =
    0.66 +
    0.27 * Math.sin(x * 0.071 + z * 0.043) +
    0.2 * Math.sin(z * 0.13 - x * 0.09)
  return Math.max(0, (1 - edge) * island)
}

// Fill the transition from the planted verge to mature scrub. The same
// world-space patches continue up the bank, with short grass at the toe.
export function bankPlant(x, z, d, seed, yaw, wind) {
  if (d <= 13 || d >= 34) return
  const taper = Math.min(1, (d - 13) / 5, (34 - d) / 9)
  if (seed >= taper * understory(x, z, d)) return
  const rise = Math.min(1, (d - 13) / 13)
  const grass = yaw < 0.76 - 0.52 * rise
  return {
    form: grass ? 'grass' : 'sage',
    height: (0.42 + 0.52 * seed + 0.76 * rise) * (grass ? 0.7 : 1),
    dryness: 0.62 - 0.34 * rise,
    seed,
    wind,
    yaw: yaw * Math.PI,
  }
}
