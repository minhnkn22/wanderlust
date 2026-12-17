// Metre grid in X,Z. Positive distances are seaward. No camera-relative
// translation in the samples, so crossing a streaming cell keeps crests fixed.
export function marineClimate(pack) {
  const rows = pack.samples
  if (
    pack.version !== 1 ||
    !rows.length ||
    rows.some(
      ([s, id, ...values], i) =>
        !Number.isFinite(s) ||
        !id ||
        (i && s <= rows[i - 1][0]) ||
        values.length !== 4 ||
        values.some((v) => !(v >= 0 && v <= 1)),
    )
  )
    throw Error('Invalid ocean profile')
  return (s, out) => {
    let tail = 0
    while (tail < rows.length - 1 && s > rows[tail][0]) tail++
    const a = rows[Math.max(0, tail - 1)],
      b = rows[tail]
    const f = Math.max(0, Math.min(1, (s - a[0]) / (b[0] - a[0] || 1)))
    const t = f * f * (3 - 2 * f)
    for (let k = 0; k < 4; k++) out[k] = a[k + 2] + (b[k + 2] - a[k + 2]) * t
    return out
  }
}

export const coastStep = 32,
  fieldWidth = 65
export function strandField() {
  const n = fieldWidth
  const wet = new Uint8Array(n * n),
    shore = new Float32Array(n * n)
  const data = new Uint8Array(n * n * 2)
  const map = { data, x: Infinity, z: Infinity, update }
  // Seed half a cell from either side of each land / ocean boundary. Unknown
  // samples outside the survey never seed a fictitious edge across a bay.
  function update(x, z, cover) {
    const x0 = (Math.round(x / 128) * 4 - (n >> 1)) * coastStep
    const z0 = (Math.round(z / 128) * 4 - (n >> 1)) * coastStep
    if (x0 === map.x && z0 === map.z) return false
    map.x = x0
    map.z = z0
    shore.fill(9)
    for (let j = 0, k = 0; j < n; j++)
      for (let i = 0; i < n; i++, k++) {
        const v = cover(x0 + i * coastStep, z0 + j * coastStep)
        wet[k] = v === undefined ? 0 : v === 8 ? 2 : 1
        if (!wet[k]) continue
        if (i && wet[k - 1] && wet[k] !== wet[k - 1])
          shore[k] = shore[k - 1] = 0.5
        if (j && wet[k - n] && wet[k] !== wet[k - n])
          shore[k] = shore[k - n] = 0.5
      }
    for (const d of [1, -1]) {
      for (let a = 1; a < n; a++) {
        const row = (d > 0 ? a : n - 1 - a) * n
        for (let b = 1; b < n - 1; b++) {
          const k = row + (d > 0 ? b : n - 1 - b),
            prev = k - d * n
          shore[k] = Math.min(
            shore[k],
            shore[k - d] + 1,
            shore[prev] + 1,
            Math.min(shore[prev - 1], shore[prev + 1]) + Math.SQRT2,
          )
        }
      }
    }
    // Interpolate confidence independently, otherwise out-of-bounds pixels
    // produce a fictitious foam line across the Pacific at the survey edge.
    for (let k = 0; k < wet.length; k++) {
      data[k * 2] = wet[k]
        ? 128 +
          (wet[k] === 2 ? 1 : -1) *
            Math.min(126, Math.round(shore[k] * coastStep))
        : 0
      data[k * 2 + 1] = wet[k] ? 255 : 0
    }
    return true
  }
  return map
}
