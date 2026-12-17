// Stationing comes from the same projected junctions as the side streets.
// Crosswalks and loading restrictions are inferred, not surveyed controls.
import rules from './builder/bayMarkings.json' with { type: 'json' }

const within = (bands, x) => bands.some(([a, b]) => x >= a && x <= b)
export function crossings(site, recipe = rules.sites[site.id]) {
  if (!recipe) return []
  const result = []
  const cuts = site.cuts
    .map((q) => ({ ...q, d: site.roadAt(q.x, q.z).d }))
    .sort((a, b) => a.d - b.d || a.name.localeCompare(b.name))
  for (const q of cuts) {
    if (result.some((r) => Math.abs(r.d - q.d) < 14)) continue
    const sides = within(recipe.paired, q.d)
      ? [-1, 1]
      : recipe.single.includes(q.name)
        ? [1]
        : []
    const marks = sides
      .map((k) => q.d + k * 9.7)
      .filter((d) => {
        if (
          d < 5 ||
          d > site.length - 5 ||
          cuts.some((r) => Math.abs(r.d - d) < 8)
        )
          return false
        // Skip tight bends. Long parallel bars should not fan across a corner.
        const a = site.at(d - 2),
          b = site.at(d + 2)
        return Math.cos(a.angle - b.angle) > 0.985
      })
    if (marks.length || within(recipe.curbs, q.d))
      result.push({
        d: q.d,
        name: q.name,
        marks,
        red: within(recipe.curbs, q.d),
      })
  }
  return result
}
const cache = new WeakMap()
export function streetPaint(site, start, end, trim, stripe, low) {
  const recipe = rules.sites[site.id]
  if (!recipe) return
  if (!cache.has(site)) cache.set(site, crossings(site, recipe))
  const rows = cache
    .get(site)
    .filter((q) => q.d >= start - 20 && q.d <= end + 20)
  const red = parseInt(recipe.red.slice(1), 16),
    white = parseInt(recipe.white.slice(1), 16)
  // Clip each stripe against the road's two-metre strips so section edges
  // and bends don't generate duplicate or missing fragments.
  return (d, e) => {
    const mid = (d + e) * 0.5
    let curb = false,
      gap = false
    const paint = (a, b, l, r, y, col) => {
      const f = Math.max(d, a),
        t = Math.min(e, b)
      if (t - f > 0.001) stripe(trim, f, t, l, r, y, col)
    }
    for (const q of rows) {
      if (Math.abs(mid - q.d) > 18) continue
      if (q.red && Math.abs(mid - q.d) < 16) curb = true
      for (const station of q.marks) {
        if (Math.abs(mid - station) > 5) continue
        if (Math.abs(mid - station) < 2.58) gap = true
        const a = station - 1.52,
          b = station + 1.52
        // Continental bars miss the typical wheel tracks within each lane.
        for (const x of [-3.95, -2.3, -1.58, -0.37, 0.37, 1.58, 2.3, 3.95])
          paint(a, b, x - 0.24, x + 0.24, 0.028, white)
        for (const k of [-1, 1]) {
          // Half-width limit lines face approaching traffic only.
          if (Math.sign(station - q.d) === -k) {
            const y = station - k * 2.93
            paint(y - 0.178, y + 0.178, 0.16 * k, 3.78 * k, 0.03, white)
          }
          paint(
            station - 0.86,
            station + 0.86,
            k * 4.764,
            k * 5.38,
            0.131,
            0xe5b34b,
          )
          if (!low && d <= station && station < e) {
            for (let j = -4; j <= 4; j++) {
              const h = station + j * 0.171
              stripe(
                trim,
                h - 0.024,
                h + 0.024,
                k * 4.86,
                k * 5.27,
                0.138,
                0xc79134,
              )
            }
          }
        }
      }
    }
    return { gap, red: curb ? red : null }
  }
}
