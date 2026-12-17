// All distances are in the same metre frame as the horizontal road alignment.
export function districts(rows, length) {
  if (
    rows[0]?.[0] !== 0 ||
    rows.some(
      ([s, name, kind], i) =>
        !name || !kind || !(s < length) || (i && s <= rows[i - 1][0]),
    )
  )
    throw Error('Invalid drive sections')
  return (s) => {
    let i = 0,
      j = rows.length
    while (i + 1 < j) {
      const k = (i + j) >> 1
      if (s < rows[k][0]) j = k
      else i = k
    }
    return rows[i]
  }
}
export function roadBed(data, flat, anchor, detail) {
  const { profile, spacing, length } = data
  if (!(
    spacing > 0 &&
    profile.length === Math.ceil(length / spacing) + 1 &&
    profile.every(Number.isFinite)
  ))
    throw Error('Bad survey profile')
  if (
    detail &&
    (!(detail.step > 0 && detail.blend > 0) ||
      detail.end - detail.start !== detail.step * (detail.heights.length - 1) ||
      !detail.heights.every(Number.isFinite))
  )
    throw Error('Bad local elevation profile')
  const step = spacing / 4,
    slope = step * 0.067
  const deck = new Float64Array((profile.length - 1) * 4 + 1),
    limit = new Float64Array(deck.length)
  for (let i = 0; i < deck.length; i++) {
    const s = i * step,
      j = i >> 2,
      u = (i % 4) / 4
    let y = (profile[j] * (1 - u) + (profile[j + 1] ?? 0) * u) / 2
    // Feather two absolute elevations before applying a single continuous
    // grade envelope. Neither end of a more detailed survey is a sea-level stop.
    if (detail && s > detail.start && s < detail.end) {
      const v = (s - detail.start) / detail.step
      const k = Math.floor(v)
      const local =
        detail.heights[k] +
        (detail.heights[k + 1] - detail.heights[k]) * (v - k)
      const a = Math.min(
        1,
        (s - detail.start) / detail.blend,
        (detail.end - s) / detail.blend,
      )
      y += a * a * (3 - 2 * a) * (local - y)
    }
    deck[i] = flat.some(([a, b]) => s >= a && s <= b) ? 0 : Math.max(0, y)
    limit[i] = anchor(s - step / 2) ? 0 : slope
  }
  for (let i = 1; i < deck.length; i++)
    deck[i] = Math.min(deck[i], deck[i - 1] + limit[i])
  for (let i = deck.length - 2; i >= 0; i--)
    deck[i] = Math.min(deck[i], deck[i + 1] + limit[i + 1])
  const smooth = deck.map(
    (h, i) => 0.5 * h + 0.25 * ((deck[i - 1] ?? h) + (deck[i + 1] ?? h)),
  )
  return (s) => {
    const u = Math.max(0, Math.min(s, length)) / step,
      i = Math.floor(u)
    return smooth[i] + ((smooth[i + 1] ?? smooth[i]) - smooth[i]) * (u - i)
  }
}
export function roadGrid(pack, delta, labels) {
  const { cells, size, n, columns } = pack
  const index = new Map(cells.map(([x, z], k) => [x + ':' + z, k]))
  if (
    pack.version !== 1 ||
    !(size > 0 && n > 1 && columns >= 1) ||
    index.size !== cells.length ||
    delta.length !== cells.length * n * n ||
    labels.length !== delta.length
  )
    throw Error('Bad survey tiles')
  const samples = delta.slice()
  for (let k = 0; k < samples.length; k++)
    if (k % n) samples[k] += samples[k - 1]
  const stride = size / n
  function key(x, z) {
    return index.get(x + ':' + z)
  }
  function locate(i, j) {
    const a = Math.floor(i / n),
      b = Math.floor(j / n),
      k = key(a, b)
    return k == null ? -1 : k * n * n + (j - b * n) * n + i - a * n
  }
  // Depths and no-data sentinels belong below the wave troughs. Limiting
  // them before interpolation keeps one bad pixel from dragging a bluff
  // below the waterline. Keep the original samples for source QA.
  const shelf = (k) => (labels[k] === 8 ? -4 : Math.max(-4, samples[k]))
  function ground(x, z, coastal = false) {
    const a = x / stride,
      b = z / stride,
      i = Math.floor(a),
      j = Math.floor(b),
      u = a - i,
      v = b - j
    const t = locate(i, j)
    if (t < 0) return
    const r = (i + 1) % n === 0 ? locate(i + 1, j) : t + 1
    const l = (j + 1) % n === 0 ? locate(i, j + 1) : t + n
    const e =
      (j + 1) % n === 0 || (i + 1) % n === 0 ? locate(i + 1, j + 1) : t + n + 1
    if (Math.min(l, e, r) < 0) return
    if (coastal)
      return (
        (shelf(t) * (1 - u) + shelf(r) * u) * (1 - v) +
        (shelf(l) * (1 - u) + shelf(e) * u) * v
      )
    return (
      (samples[t] * (1 - u) + samples[r] * u) * (1 - v) +
      (samples[l] * (1 - u) + samples[e] * u) * v
    )
  }
  function cover(x, z) {
    return labels[locate(Math.round(x / stride), Math.round(z / stride))] || 0
  }
  function frame(x, z) {
    const a = Math.floor(x / size),
      b = Math.floor(z / size),
      k = key(a, b)
    if (k == null) return
    const n = pack.colourSamples ?? pack.n,
      stride = size / n
    const w = columns * (n + 1),
      h = Math.ceil(cells.length / columns) * (n + 1)
    return [
      ((k % columns) * (n + 1) + 0.5 + (x - a * size) / stride) / w,
      1 -
        (Math.floor(k / columns) * (n + 1) + 0.5 + (z - b * size) / stride) / h,
      1 / stride / w,
      -1 / stride / h,
    ]
  }
  return { ground, shoreGround: (x, z) => ground(x, z, true), cover, frame }
}
