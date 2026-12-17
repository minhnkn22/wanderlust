// Georeferenced Web Mercator grid. Caller supplies the regional world tie.
// Fade into the next source over a margin measured in cells.
export function heightField(meta, samples) {
  const {
    origin: [ox, oy],
    size: [w, h],
    zoom,
    unit,
  } = meta
  if (w * h !== samples.length || w < 2 || h < 2 || !(unit > 0))
    throw Error('Invalid elevation grid')
  const span = 256 * 2 ** zoom
  return (lon, lat, fallback, margin = 18) => {
    const x = ((lon + 180) * span) / 360 - ox - 0.5
    const y =
      (1 - Math.asinh(Math.tan((lat * Math.PI) / 180)) / Math.PI) * span * 0.5 -
      oy -
      0.5
    const edge = Math.min(x, y, w - 1 - x, h - 1 - y)
    if (!(edge > 0)) return fallback
    const idx = Math.floor(y) * w + Math.floor(x)
    const row = (j) => samples[j] + (samples[j + 1] - samples[j]) * (x % 1)
    const height = unit * (row(idx) * (1 - (y % 1)) + row(idx + w) * (y % 1))
    const f = Math.min(1, edge / margin)
    return fallback + f * f * (3 - 2 * f) * (height - fallback)
  }
}
