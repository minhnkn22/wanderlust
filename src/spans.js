// Independent of the renderer. The span centre is the channel, which may
// be offset from the midpoint between the mapped road abutments.
export function arches(rows, bridges) {
  const ids = new Set(),
    byStart = new Map()
  for (const row of rows) {
    const { id, bridge, center, span, rise, camera } = row
    const end = bridges.find(([a]) => a === bridge)?.[1]
    if (
      !id ||
      ids.has(id) ||
      byStart.has(bridge) ||
      !(
        span > 20 &&
        rise > 0 &&
        rise < span &&
        bridge < center - span / 2 &&
        end > center + span / 2
      ) ||
      camera?.length !== 3 ||
      !camera.every(Number.isFinite)
    )
      throw Error('Invalid bridge ' + id)
    ids.add(id)
    byStart.set(bridge, { ...row, end })
  }
  return [...byStart.values()]
}
export function arcAt(q, t) {
  const f = (2 * t) / q.span
  return -2.1 - q.rise * (0.76 * f * f + 0.24 * f ** 4)
}

// Structural dimensions use metres. Stations remain relative to the channel
// centre so a supported span can be moved without reauthoring its parts.
export function construction(q) {
  const dims = q.structure
  if (
    !dims ||
    !Number.isInteger(dims.bays) ||
    dims.bays < 4 ||
    dims.bays > 32 ||
    !(dims.tower > 1.5 && dims.tower < q.span / 10) ||
    !(dims.panel > 0 && dims.panel < dims.tower / 2) ||
    !(dims.pitch >= 0.36 && dims.pitch <= 0.75) ||
    !(dims.crown > 0.5 && dims.spring >= dims.crown && dims.spring < 4) ||
    !(dims.ribWidth > 0.65 && dims.ribWidth < 2.1) ||
    !(dims.pierSpacing >= 7 && dims.pierSpacing < 22)
  )
    throw Error('Invalid arch dimensions for ' + q.id)
  // Snap only the concrete under the deck to the existing six-metre
  // pavement cells. This is the same midpoint test as the generic rail.
  const first = 6 * Math.ceil((q.bridge - 3) / 6) - q.center
  const last = 6 * Math.ceil((q.end - 3) / 6) - q.center
  const half = q.span / 2
  const towers = [-half, half]
  const columns = Array.from(
    { length: dims.bays - 1 },
    (_, i) => -half + ((i + 1) * q.span) / dims.bays,
  )
  const approaches = []
  for (const [t, edge] of [
    [-half, first],
    [half, last],
  ]) {
    const count = Math.max(1, Math.round(Math.abs(edge - t) / dims.pierSpacing))
    for (let j = 1; j < count; j++)
      approaches.push(t + ((edge - t) * j) / count)
  }
  return { ...dims, first, last, half, towers, columns, approaches }
}

// Published rib depth is measured across the arch. Convert that depth
// to a vertical separation, allowing the profile to thicken at each foot.
export function ribAt(q, t) {
  const u = (2 * t) / q.span
  const grade = ((1.52 * u + 0.96 * u ** 3) * q.rise * 2) / q.span
  const { crown, spring } = q.structure
  const top = arcAt(q, t)
  return [top, top - (crown + (spring - crown) * u * u) * Math.hypot(1, grade)]
}
