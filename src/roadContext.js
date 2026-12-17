// Coordinates are metres from route start. Geometry and travel direction are
// supplied by the caller, so a survey can be moved without moving the signs.
export function routeContext(pack, length, bridges = []) {
  const { spans, markers } = pack
  if (
    pack.version !== 1 ||
    !(length > 0) ||
    spans[0]?.[0] !== 0 ||
    [spans, markers].some((rows) =>
      rows.some(
        ([at, ...fields], i) =>
          !(at >= 0 && at < length) ||
          (i > 0 && at <= rows[i - 1][0]) ||
          fields.some((v) => typeof v !== 'string'),
      ),
    ) ||
    markers.some(
      ([, kind, name]) => !['water', 'place'].includes(kind) || !name,
    ) ||
    spans.some((row) => row.length !== 4)
  )
    throw Error('Invalid road references')
  const crossings = markers.filter(([, kind]) => kind === 'water')
  function next(rows, s) {
    let lo = 0,
      hi = rows.length
    while (lo < hi) {
      const mid = (lo + hi) >> 1
      if (rows[mid][0] <= s) lo = mid + 1
      else hi = mid
    }
    return lo
  }
  const road = (s) => spans[Math.max(0, next(spans, s) - 1)]
  function riparian(s) {
    const k = next(crossings, s)
    return Math.max(
      0,
      1 -
        Math.min(
          (crossings[k]?.[0] ?? Infinity) - s,
          s - (crossings[k - 1]?.[0] ?? -Infinity),
        ) /
          80,
    )
  }
  // Direction-specific leads. Place waypoints are centres, not city limits.
  // Reject overlapping boards and source-specific map labels with reach IDs.
  function placement(at, kind, dir) {
    const deck =
      kind === 'water' && bridges.find(([a, b]) => a <= at && at <= b)
    // Anchor approach signs outside bridge railings and towers.
    const lead = deck
      ? deck[dir > 0 ? 0 : 1] - dir * 32
      : at - dir * (kind === 'place' ? 132 : 55)
    return Math.round(lead / 6) * 6
  }
  const signs = new Map()
  for (const dir of [-1, 1]) {
    let last = -Infinity
    const queue = markers
      .map(([at, kind, label]) => ({
        s: placement(at, kind, dir),
        dir,
        kind,
        label,
      }))
      .sort((a, b) => a.s - b.s)
    for (const record of queue) {
      const { s, label } = record
      if (
        s - last < 120 ||
        s < 24 ||
        s > length - 24 ||
        /\d/.test(label) ||
        label.length > 30
      )
        continue
      const list = signs.get(s) ?? []
      list.push(record)
      signs.set(s, list)
      last = s
    }
  }
  return { road, riparian, signs }
}
