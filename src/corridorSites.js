import data from './builder/central.json' with { type: 'json' }

export function sites(pack) {
  const ids = new Set()
  function ordered(rows, check) {
    let end = -1
    return rows
      .sort((a, b) => a.start - b.start)
      .map((q) => {
        if (
          !q.id ||
          ids.has(q.id) ||
          !Number.isFinite(q.start + q.end) ||
          q.start < end ||
          q.end <= q.start ||
          !check(q)
        )
          throw Error('Bad road site ' + q.id)
        end = q.end
        ids.add(q.id)
        return q
      })
  }
  if (pack.version !== 1) throw Error('Bad site version')
  const tunnels = ordered(
    [...pack.tunnels],
    (q) =>
      Math.abs(q.side) === 1 &&
      q.start % 6 === 0 &&
      q.end % 6 === 0 &&
      q.width >= 7 &&
      q.width < 11 &&
      q.spring >= 2.4 &&
      q.spring <= 5,
  )
  const reaches = ordered(
    pack.reaches.map(([id, start, end, kind, side, density]) => ({
      id,
      start,
      end,
      kind,
      side,
      density,
    })),
    (q) =>
      [-1, 0, 1].includes(q.side) &&
      ['ranch', 'beds', 'grove'].includes(q.kind) &&
      q.density > 0 &&
      q.density <= 1,
  )
  return {
    reach: (s) => reaches.find((q) => s >= q.start && s < q.end),
    tunnel: (s, pad = 0) =>
      tunnels.find((q) => s >= q.start - pad && s < q.end + pad),
  }
}
export const routeSites = sites(data)
// Shared horseshoe opening. Positive u always points into the covered lanes.
export function headroom(t, u) {
  const r = t.width / 2
  return u <= 0 || u >= t.width ? 0 : t.spring + Math.sqrt(u * (2 * r - u))
}
export function portalEdge(q, r) {
  const t = routeSites.tunnel(q.s, r)
  if (!t) return null
  if (q.d < r + 0.16) return 0.16
  if (q.side === t.side && q.d > t.width - r - 0.08) return t.width
  return null
}
