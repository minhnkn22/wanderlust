import coast from './builder/sunCoast.json' with { type: 'json' }

// Half-open intervals measured along the route in metres. A gap leaves
// local features (e.g. a surveyed town centre) in complete control.
export function compileBands({ version, profiles, reaches }) {
  if (version !== 1 || !Array.isArray(reaches))
    throw Error('Unsupported coast data')
  const ids = new Set()
  let end = 0
  const bands = [...reaches]
    .sort((a, b) => a[1] - b[1])
    .map(([id, start, stop, key]) => {
      const p = profiles[key]
      if (
        !id ||
        ids.has(id) ||
        !Number.isFinite(start) ||
        start < end ||
        !Number.isFinite(stop) ||
        stop <= start ||
        !p ||
        ![p.palms, p.density, p.sage, p.sea].every(
          (n) => Number.isFinite(n) && n >= 0 && n <= 1,
        ) ||
        !Number.isFinite(p.height) ||
        p.height <= 0 ||
        p.height > 1.5 ||
        !['boolean', 'undefined'].includes(typeof p.concrete)
      )
        throw Error('Invalid coast reach ' + id)
      ids.add(id)
      end = stop
      return { ...p, id, start, stop }
    })
  return (s) => bands.find((b) => s >= b.start && s < b.stop)
}
export const coastBand = compileBands(coast)

// Smooth changes over runs of tens of metres, with independent banks.
// The random stream is local to this six-metre strip, so generating a
// neighbouring tile, even in reverse, cannot alter the distribution.
export function planting(band, s, side, random, plant) {
  const phase = s - band.start + side * 132
  const mass =
    0.51 +
    0.29 * Math.sin(phase * 0.063) +
    0.23 * Math.cos(phase * 0.182) +
    0.09 * Math.sin(phase * 0.482)
  const depth = side === 1 ? 1 : band.sea
  // Taller scrub behind grass uses the same foliage atlas, never
  // a new instanced scan group or another shadow pass.
  if (side === 1 && band.sage > 0.2) {
    const count = Math.floor(mass * band.density * 6)
    for (let k = 0; k < count; k++) {
      plant(
        12 + random() * 6,
        random(),
        (0.68 + random() * 1.67) * band.height,
        0.66 + random() * 0.41,
        4,
      )
    }
  }
  const n = Math.floor(
    Math.max(0, mass) * band.density * depth * 4.6 + random(),
  )
  for (let i = 0; i < n; i++) {
    const centre = 7.45 + random() * (side === 1 ? 6.35 : 4)
    const u = 0.16 + random() * 0.68
    const h = (0.53 + 0.54 * random()) * band.height * (0.57 + depth * 0.43)
    const bush = random() < band.sage
    const hue = (bush ? 0.69 : 1.13) + random() * 0.37
    const count = bush ? 3 : 5
    for (let k = 0; k < count; k++) {
      const taper = 1 - k / count
      const offset = Math.max(7.12, centre + (random() - 0.5) * 2.9)
      plant(
        side * offset,
        u + (random() - 0.5) * 0.31,
        h * (0.29 + 0.71 * taper),
        hue * (0.8 + random() * 0.36),
        bush && k < 2 ? 4 : 5,
      )
    }
  }
}
