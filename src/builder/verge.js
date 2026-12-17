// Coordinates are metres in the directed, painted road frame. A second
// carriageway or a through street invalidates the inside curb.
export function curbPlans(a, free) {
  const result = []
  for (const [lo, hi] of a.runs) {
    const start = lo + (lo > 0 ? 3.75 : 0.19),
      stop = hi - (hi < a.length ? 3.75 : 0.19)
    if (stop - start < 2.1) continue
    const count = Math.max(1, Math.ceil((stop - start) / 20))
    for (const side of [-1, 1]) {
      let last = null
      for (let k = 0; k < count; k++) {
        const u = start + (k * (stop - start)) / count,
          end = start + ((k + 1) * (stop - start)) / count
        const center = (u + end) / 2
        if (!free(a.point(center, side * (a.width * 0.5 + 0.46)), 0.2)) {
          last = null
          continue
        }
        const drain = k === 0 && stop - start > 17
        const red = (k === 0 && lo > 0) || (k === count - 1 && hi < a.length)
        const row = { a, side, u, end, red, drain }
        // The rhythm of service poles is independent of how nearby plots load.
        if (
          a.width === 9 &&
          side === (a.seed % 2 ? 1 : -1) &&
          k % 2 === 0 &&
          end - u > 10
        ) {
          const offset = side * (a.width * 0.5 + 2.73)
          const at = a.point(center, offset)
          if (free(at, 0.51)) {
            row.pole = {
              x: at.x,
              z: at.z,
              u: center,
              offset,
              transformer: k % 6 === 0,
            }
            if (last && center - last.u < 49) row.from = last
            last = row.pole
          }
        }
        result.push(row)
      }
    }
  }
  return result
}
