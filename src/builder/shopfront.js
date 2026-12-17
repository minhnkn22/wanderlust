import pack from './shopfronts.json' with { type: 'json' }

export function corridors(id, data = pack) {
  return new Map(
    Object.entries(data.corridors[id] || {}).flatMap(([kind, roads]) =>
      roads.map((name) => [name, kind]),
    ),
  )
}

// Hash by street position, never by the order that a streamed cell arrives.
export function storefront(face, kind, seed, height, data = pack) {
  if (
    !face ||
    !['retail', 'studio'].includes(kind) ||
    height < 3.24 ||
    face.w < 5.5 ||
    face.setback > (face.retailReach ?? 16) ||
    face.setback < 1.15
  )
    return
  const width = face.w - 0.48
  const count = Math.max(
    1,
    Math.min(4, Math.round(width / (kind === 'studio' ? 18 : 10.4))),
  )
  const size = width / count
  const choices = data.tenants
    .map(([type], i) => (type === kind ? i : -1))
    .filter((i) => i >= 0)
  if (!choices.length) return
  // Opposite faces use disjoint tenant pools. A hash collision would
  // otherwise put the same name directly across a narrow street.
  const facing =
    (Math.abs(face.c) > Math.abs(face.s) ? -face.c : face.s) * face.side
  const half = choices.filter((_, i) => i % 2 === (facing < 0 ? 1 : 0))
  const available = half.length >= count ? half : choices
  const n = Math.min(17, Math.max(1, Math.round(height / 3.55)))
  const level = Math.min(4.46, Math.max(3.2, height / n))
  return {
    level,
    upper: n - 1,
    units: Array.from({ length: count }, (_, i) => {
      const id = available[(seed + i) % available.length]
      const [type, name, tag, bg, ink] = data.tenants[id]
      return {
        name,
        id,
        tag,
        bg,
        ink,
        type,
        size,
        center: (i + 0.5 - count * 0.5) * size,
        awn: type === 'retail' && (seed + i) % 4 !== 0,
        stripe: (seed + id + i) % 3 === 1,
      }
    }),
  }
}
