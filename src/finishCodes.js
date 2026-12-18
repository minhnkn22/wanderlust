import pack from './builder/finishes.json' with { type: 'json' }

// Renderer-independent half of the scanned finishes. A wall or roof range
// stores family + 8 × surface code; code 0 is the shell's default plaster.
export const surfaces = pack.surfaces
export function surfaceCode(name, data = pack) {
  return (name && data.surfaces[name]?.code) || 0
}
export function shellKind(family, surface, data = pack) {
  return family + 8 * surfaceCode(surface, data)
}
// Every problem in a facade pack's finish references, for the data checks.
export function finishProblems(facades, data = pack, scans) {
  const out = []
  const seen = new Map()
  for (const [id, s] of Object.entries(data.surfaces)) {
    if (!Number.isInteger(s.code) || s.code < 1 || s.code > 7)
      out.push(`${id}: code must be 1 to 7`)
    if (seen.has(s.code)) out.push(`${id}: code shared with ${seen.get(s.code)}`)
    seen.set(s.code, id)
    if (s.scan && scans && !scans.scans[s.scan])
      out.push(`${id}: scan ${s.scan} is not converted`)
  }
  const known = (family, key, value) => {
    if (value !== undefined && !data.surfaces[value])
      out.push(`${family}.${key}: unknown surface ${value}`)
  }
  for (const [family, def] of Object.entries(facades.families)) {
    known(family, 'surface', def.surface)
    known(family, 'roof', def.roof)
    const m = def.masonry
    if (!m) continue
    known(family, 'masonry.surface', m.surface)
    if (!(m.share >= 0 && m.share <= 1))
      out.push(`${family}.masonry.share must be 0 to 1`)
    if (!m.walls?.length || m.walls.some((c) => !/^#[0-9a-f]{6}$/.test(c)))
      out.push(`${family}.masonry.walls must be #rrggbb colours`)
  }
  return out
}
