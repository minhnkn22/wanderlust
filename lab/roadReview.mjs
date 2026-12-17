import { routeContext } from '../src/roadContext.js'
import book from '../src/data/roadbook.json' with { type: 'json' }
import { registeredRoute } from './registeredRoute.mjs'

// North up, pixels in the original 112 px crop. Interpolate along road
// metres, including endpoint clipping and turns shorter than one mile.
export function references(length) {
  const { road } = routeContext(book, length)
  const points = registeredRoute()
  const xy = (s) => {
    const k = points.findIndex((p) => p[2] >= s)
    if (k < 0) return points.at(-1)
    if (k === 0) return points[0]
    const a = points[k - 1],
      b = points[k],
      t = (s - a[2]) / (b[2] - a[2])
    return [a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t]
  }
  return (s) => {
    const [x, z] = xy(s),
      [u, v] = xy(s + 18)
    const heading =
      (360 + Math.round((Math.atan2(u - x, z - v) * 180) / Math.PI)) % 360
    let track = []
    for (let d = -1250; d <= 1250; d += 50) {
      if (s + d < 0 || s + d > length) continue
      const [a, b] = xy(s + d)
      track.push(
        [56 + (a - x) / 16, 56 + (b - z) / 16]
          .map((i) => i.toFixed(1))
          .join(','),
      )
    }
    const [_, kind, ref, name] = road(s)
    const landmarks = book.markers
      .filter(([m]) => m >= s && m < s + 1609.344)
      .map(([, k, n]) => n)
    return { heading, track: track.join(' '), kind, ref, name, landmarks }
  }
}
