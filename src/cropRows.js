// Pure survey logic. Local x/z increase east and south. Rings are stored
// counter- or clockwise in quarter metres. Even/odd intersections leave
// building courtyards, headlands and other holes unplanted.
export function plots(pack) {
  if (pack.version !== 1 || !(pack.size > 0))
    throw Error('Invalid agriculture pack')
  const totals = pack.plots.map(([at, angle, kind]) => {
    if (!Number.isFinite(at + angle) || ![0, 1, 2].includes(kind))
      throw Error('Invalid crop type')
    return {
      at,
      c: Math.cos(angle),
      s: Math.sin(angle),
      kind,
      spacing: [2.12, 6.18, 3.05][kind],
      rgb: [0, 0, 0],
      n: 0,
    }
  })
  for (const group of Object.values(pack.cells)) {
    for (const [key, rgb] of group) {
      const plot = totals[key]
      if (!plot || rgb.length !== 3 || rgb.some((v) => !(v >= 0 && v <= 255)))
        throw Error('Invalid crop parcel')
      for (let k = 0; k < 3; k++) plot.rgb[k] += rgb[k]
      plot.n++
    }
  }
  for (const p of totals) {
    if (!p.n) continue
    const [r, g, b] = p.rgb.map((t) => t / p.n)
    p.dry = p.kind === 0 && r > g + 5
    p.green = Math.min(1, Math.max(0, 0.4 + (g - r) * 0.023 + (g - b) * 0.004))
    p.light = Math.min(1.35, Math.max(0.66, (g + 32) / 142))
  }
  return { cells: pack.cells, profiles: totals, size: pack.size }
}

// Anchor spacing and bearing to the survey frame. Streaming another cell
// cannot reset a row at the loading seam.
export function rowsForCell(data, i, j, visit) {
  const { cells, profiles, size } = data
  const entries = cells[i + ':' + j]
  if (!entries) return
  for (const [key, , rings] of entries) {
    const plot = profiles[key],
      { s, c, spacing } = plot
    const origin = (j * c - i * s) * size
    let min = Infinity,
      max = -Infinity
    const edges = []
    for (const ring of rings) {
      const last = ring.length - 2
      let u = (ring[last] * c + ring[last + 1] * s) * 0.25,
        v = (ring[last + 1] * c - ring[last] * s) * 0.25
      for (let k = 0; k < ring.length; k += 2) {
        const a = (ring[k] * c + ring[k + 1] * s) * 0.25,
          b = (ring[k + 1] * c - ring[k] * s) * 0.25
        min = Math.min(min, b)
        max = Math.max(max, b)
        if (b !== v)
          edges.push([u, v, (a - u) / (b - v), Math.min(v, b), Math.max(v, b)])
        u = a
        v = b
      }
    }
    const hits = []
    for (
      let line = Math.ceil((origin + min) / spacing);
      line * spacing < origin + max;
      line++
    ) {
      const cross = line * spacing - origin
      hits.length = 0
      for (const [u, v, run, a, b] of edges)
        if (cross >= a && cross < b) hits.push(u + (cross - v) * run)
      hits.sort((a, b) => a - b)
      for (let k = 1; k < hits.length; k += 2) {
        const low = hits[k - 1] + 0.19,
          high = hits[k] - 0.19
        if (high - low < 0.7) continue
        visit(plot, line, low, high, cross)
      }
    }
  }
}

export function canopyClimate(meta, values) {
  if (values.length !== meta.cells.length * 100)
    throw Error('Invalid canopy data')
  const cells = new Map(meta.cells.map(([x, z], k) => [x + ':' + z, k]))
  return (x, z) => {
    const a = x / meta.size,
      b = z / meta.size,
      i = Math.floor(a),
      j = Math.floor(b),
      key = cells.get(i + ':' + j)
    if (key === undefined) return 19
    return values[
      key * 100 + Math.floor((b - j) * 10) * 10 + Math.floor((a - i) * 10)
    ]
  }
}

// Geographic profiles only decide how to interpret *unclassified* farmland.
// Named orchard and vineyard polygons always win. Bare ground is retained
// within rotating blocks even in an otherwise irrigated growing district.
export function farming(pack) {
  const sorted = [...pack.belts].sort((a, b) => a.from - b.from)
  const names = new Set()
  if (pack.version !== 1) throw Error('Invalid farm version')
  let end = -Infinity
  for (const { id, from, to, beds } of sorted) {
    if (
      !id ||
      names.has(id) ||
      !Number.isFinite(from + to) ||
      from < end ||
      from >= to ||
      !beds.length ||
      beds.some((name) => !['berry', 'globe', 'leaf'].includes(name))
    )
      throw Error('Invalid farm belt')
    end = to
    names.add(id)
  }
  return (p) => {
    const belt = sorted.find((b) => p.at >= b.from && p.at < b.to)
    const hash = Math.imul(p.at, 0x61c88647) >>> 0
    const bed =
      p.kind === 1
        ? 'tree'
        : p.kind === 2
          ? 'vine'
          : belt
            ? belt.beds[hash % belt.beds.length]
            : 'leaf'
    // A metre frame and persistent station, never cell order, control row groups.
    return {
      bed,
      rotating: p.dry,
      fallow: p.dry && (!belt || p.green < 0.24),
      offset: (hash >>> 20) % 19,
      seed: hash,
    }
  }
}

export function cropBand(plan, line) {
  if (plan.bed === 'tree' || plan.bed === 'vine') return plan.bed
  if (plan.fallow) return 'earth'
  const block = Math.floor((line + plan.offset) / 9)
  // Alternating growth stages and exposed furrows, one block at a time.
  if (plan.rotating && block % 3 !== 0) return 'earth'
  return plan.bed
}

// A continuous strip uses a single metre grid at the surveyed bearing.
// Cell clipping adds vertices only at the ends of a strip. Posts land
// on the grid itself, so an arbitrary tile edge cannot spawn two of them.
export function stations(lo, hi, origin, step, visit) {
  visit(lo, null)
  for (let k = Math.ceil((origin + lo) / step); k * step - origin <= hi; k++) {
    const t = k * step - origin
    if (t > lo + 0.025 && t < hi - 0.025) visit(t, k)
  }
  visit(hi, null)
}
