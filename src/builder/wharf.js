// Survey sections are station, full span and transverse offset in the
// deck's original frame. Straight and cantilevered decks need no profile.
function measure(profile, z, column) {
  if (z <= 0) return profile[0][column]
  for (let i = 1; i < profile.length; i++) {
    const a = profile[i - 1],
      b = profile[i]
    if (z <= b[0])
      return a[column] + ((b[column] - a[column]) * (z - a[0])) / (b[0] - a[0])
  }
  return profile.at(-1)[column]
}
// Metres from the deck edge, shared by the timber, the reel and the angler.
export const railCap = { inset: 0.103, y: 1.033, height: 0.073 }
export const crank = { inset: 0.18, y: 1.236, start: 0.094, end: 0.144 }

export function wharfOffset(spec, z) {
  return spec.profile ? measure(spec.profile, z, 2) : 0
}

// The width at a station is the outside envelope of the promenade and
// cantilevered fishing decks. A diamond's width is its full tip-to-tip span.
export function wharfWidth(spec, z) {
  if (z < 0 || z > spec.length) return 0
  if (spec.profile) return measure(spec.profile, z, 1)
  let width = spec.width
  for (const diamond of spec.diamonds ?? []) {
    const t = 1 - (2 * Math.abs(z - diamond.z)) / diamond.length
    if (t > 0)
      width = Math.max(width, spec.width + (diamond.width - spec.width) * t)
  }
  return width
}

// Break both the boards and rail at every change of grade in plan view.
// Overlapping diamonds can swap the outer edge between their two tips.
export function wharfSections(spec) {
  const { width, length, diamonds = [] } = spec
  if (!(
    Number.isFinite(width) &&
    width > 1 &&
    Number.isFinite(length) &&
    length > 0
  ))
    throw Error('Invalid wharf dimensions')
  if (spec.profile) {
    const p = spec.profile
    if (
      p.length < 2 ||
      p[0][0] !== 0 ||
      p.at(-1)[0] !== length ||
      p.some(
        ([z, w, x], i) =>
          ![z, w, x].every(Number.isFinite) ||
          w < width ||
          (i > 0 && z <= p[i - 1][0]),
      )
    )
      throw Error('Invalid wharf profile')
    return p.map(([z, width, offset]) => ({ z, width, offset }))
  }
  const stops = new Set([0, length])
  const add = (z) => {
    if (z > 0 && z < length) stops.add(z)
  }
  const arms = []
  for (const d of diamonds) {
    if (
      ![d.z, d.width, d.length].every(Number.isFinite) ||
      d.width < width ||
      d.length <= 0
    )
      throw Error('Invalid wharf extension')
    const left = d.z - d.length / 2,
      right = d.z + d.length / 2
    add(left)
    add(d.z)
    add(right)
    for (const sign of [-1, 1]) {
      const a = sign === 1 ? left : d.z,
        b = sign === 1 ? d.z : right
      const slope = (sign * 2 * (d.width - width)) / d.length
      const offset = d.width - d.z * slope
      for (const other of arms) {
        if (other.slope === slope) continue
        const z = (offset - other.offset) / (other.slope - slope)
        if (z > Math.max(a, other.a) + 1e-6 && z < Math.min(b, other.b) - 1e-6)
          add(z)
      }
      arms.push({ a, b, slope, offset })
    }
  }
  const sections = []
  for (const z of [...stops].sort((a, b) => a - b)) {
    const current = { z, width: wharfWidth(spec, z) }
    const a = sections.at(-2),
      b = sections.at(-1)
    if (
      a &&
      Math.abs(
        (b.width - a.width) * (z - b.z) -
          (current.width - b.width) * (b.z - a.z),
      ) < 1e-7
    )
      sections.pop()
    sections.push(current)
  }
  return sections
}
