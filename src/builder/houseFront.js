import rules from './houseFront.json' with { type: 'json' }
import tenants from '../data/townTenants.json' with { type: 'json' }
import { rand } from '../geometry.js'

// An inferred use, limited to small low-rise pitched-roof footprints set
// back from the through route. Keep every observed occupant and landmark.
export function planHouseFront(
  { lot, plan, style, routeDistance },
  data = rules,
) {
  const { face, finish, levels, top, roof, shops, motif, accent } = plan
  if (
    !face ||
    !roof ||
    shops ||
    motif ||
    accent ||
    tenants.byId[lot.id]?.length ||
    !(routeDistance >= data.minimumRouteDistance) ||
    !(lot.gap <= 43) ||
    face.w < 5.25 ||
    face.w > 21 ||
    levels > 2 ||
    top / levels < 3 ||
    top / levels > 4.1 ||
    !['board', 'sash', 'court', 'tile'].includes(finish.family)
  )
    return null
  // townBlocks stores curb distance with a common half-road allowance.
  const reach = Math.min(1.35, lot.gap - 7.4 - data.clearPath)
  if (!(reach >= 0.82)) return null
  const profile = data.districts[style?.alcove]
  const colors = data.profiles[profile]
  if (!colors) return null
  const random = rand(Math.imul(finish.seed, 47279))
  const tint = (palette) =>
    parseInt(palette[Math.floor(random() * palette.length)].slice(1), 16)
  const count = Math.min(
    7,
    Math.max(
      2,
      Math.min(Math.floor(face.w / 2.54), Math.round(face.w / finish.pitch)),
    ),
  )
  const pitch = face.w / count
  const entry =
    count > 2 && random() < 0.68
      ? Math.floor((count - 1) * 0.5 + random() * 0.999)
      : random() < 0.5
        ? 0
        : count - 1
  const door = pitch * (entry + 0.5 - count / 2)
  const tile = finish.family === 'tile'
  const period = data.woodwork?.[lot.town]
  const fretwork = period?.fretwork && period.families.includes(finish.family)
  return {
    profile,
    door,
    entry,
    count,
    pitch,
    reach,
    half: Math.min(1.45, pitch * 0.49),
    tile,
    trim: tint(colors.trim),
    paint: tint(colors.doors),
    shutters: finish.family !== 'court' && random() < colors.shutters,
    diamond: !tile && random() < colors.diamond,
    portico: fretwork ? 'gable' : tile || random() < 0.28 ? 'shed' : 'gable',
    fretwork: fretwork ? tint(period.accent) : null,
  }
}
