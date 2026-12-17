// Distances in saved trips, stops and elevation profiles refer to the
// original survey. A replacement may be a little longer or shorter in x,z.
// Tie its endpoints to existing vertices. Never accumulate it into later s.
const tied = (a, b) => Math.abs(a - b) < 0.001
export const align = (source, refined = { alignments: [] }) => {
  let s = 0
  const points = source.map(([x, z, coast], i) => {
    if (i) s += Math.hypot(x - source[i - 1][0], z - source[i - 1][1])
    return [x, z, coast, s]
  })
  const ordered = [...refined.alignments].sort((a, b) => a.start - b.start)
  const result = []
  let cursor = 0
  for (const { start, end, nodes } of ordered) {
    if (!(end > start) || !Array.isArray(nodes) || nodes.length < 2)
      throw Error('Invalid alignment range')
    const anchor = (at, node) => {
      while (cursor < points.length && points[cursor][3] < at - 0.001) cursor++
      const p = points[cursor]
      if (!p || !tied(p[3], at) || !p.every((n, i) => tied(n, node[i])))
        throw Error('Alignment does not match base survey at ' + at)
    }
    while (cursor < points.length && points[cursor][3] < start - 0.001)
      result.push(points[cursor++])
    anchor(start, nodes[0])
    result.push(points[cursor])
    for (let i = 1; i < nodes.length; i++) {
      const [x, z, coast, station] = nodes[i]
      const a = result.at(-1)
      if (
        ![x, z, coast, station].every(Number.isFinite) ||
        station <= a[3] ||
        (x === a[0] && z === a[1]) ||
        coast < 0
      )
        throw Error('Invalid alignment vertex at ' + station)
      if (i + 1 < nodes.length) result.push([x, z, coast, station])
    }
    anchor(end, nodes.at(-1))
  }
  while (cursor < points.length) result.push(points[cursor++])
  return result
}

// DEM updates keep the base half-metre encoding and sample phase. Apply
// before the common grade limiter so both tie-ins share its slope budget.
export function alignDeck(survey, refined) {
  const profile = survey.profile.slice()
  for (const { start, end, deck } of refined.alignments) {
    if (!deck) continue
    const k = Math.floor(start / survey.spacing)
    const last = Math.ceil(end / survey.spacing)
    if (
      deck.step !== survey.spacing ||
      deck.start !== k * survey.spacing ||
      deck.heights.length !== last - k + 1 ||
      !deck.heights.every(Number.isFinite) ||
      deck.heights[0] !== profile[k] ||
      deck.heights.at(-1) !== profile[last]
    )
      throw Error('Elevation patch does not match base survey at ' + start)
    profile.splice(k, deck.heights.length, ...deck.heights)
  }
  return { ...survey, profile }
}
