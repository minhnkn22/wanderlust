import rules from './roadFronts.json' with { type: 'json' }
import { frontFrame } from '../villas.js'
import { storefront } from './shopfront.js'
import { elevation } from '../facades.js'
import { rand } from '../geometry.js'

// Per-road names take precedence. Ramp the stylistic influence of named
// settlements over their outer quarters without a straight seam at a marker.
export function roadDistricts(markers, pack = rules) {
  const streets = new Map(),
    centers = []
  for (const [group, names] of Object.entries(pack.streets))
    for (const name of names) streets.set(name, group)
  for (const [s, kind, name] of markers) {
    if (kind !== 'place') continue
    for (const [group, places] of Object.entries(pack.centers)) {
      const reach = places[name]
      if (reach > 0) centers.push({ s, reach, group })
    }
  }
  centers.sort((a, b) => a.s - b.s)
  const district = (s, street, draw) => {
    const group = streets.get(street)
    if (group) return pack.districts[group]
    let best = 0.75 + 0.25 * draw,
      result
    for (const c of centers) {
      const t = Math.abs(s - c.s) / c.reach
      if (t < best) {
        best = t
        result = pack.districts[c.group]
      }
    }
    return result
  }
  // A named town street can cross several kilometres of countryside.
  // Keep the street edge near the settlement, or on mapped built-up blocks.
  district.street = (s, span, built = false) =>
    span[1] !== 'motorway' &&
    streets.has(span[3]) &&
    (built || centers.some((c) => Math.abs(s - c.s) <= c.reach))
  return district
}

// Transform the rectangle into street coordinates. Local +Z points
// toward the road. The source polygon, elevation and collider never rotate.
export function roadParcel(plot, p, roadAngle, chapter, span, cover, district) {
  const { x, y, z, w, d, angle, h } = plot
  const { w: width, d: depth, a } = frontFrame(w, d, angle, roadAngle, p.side)
  const radius =
    0.5 *
    (w * Math.abs(Math.cos(angle - roadAngle)) +
      d * Math.abs(Math.sin(angle - roadAngle)))
  const gap = p.d - radius
  const n = elevation(x, z, { chapter }).seed
  const roll = rand(n)
  const style = district(p.s, span[3], roll())
  const town = !!style || chapter[2] === 'urban' || cover === 5
  const family = style?.families[Math.floor(roll() * style.families.length)]
  // Cover 6 combines retail and industry. Distinguish small mixed-use plots
  // from loading sheds instead of assigning a loading dock to each one.
  const area = w * d
  const warehouse =
    h < 8.5 &&
    ((cover === 6 && area > (town ? 690 : 380)) ||
      (!town && area > 750) ||
      (area > 1750 && chapter[2] !== 'urban'))
  const finish = elevation(x, z, { chapter, warehouse, family })
  const compatible =
    style &&
    span[1] !== 'motorway' &&
    !warehouse &&
    ![1, 4, 7, 8, 10, 11].includes(cover) &&
    width >= 6 &&
    width <= 45 &&
    depth >= 5 &&
    gap >= 11.7 &&
    gap < 49
  const store =
    compatible &&
    roll() <
      style.trade * (cover === 6 ? 1.4 : 1) * Math.min(1, (49 - gap) / 13)
  const trade = store ? (roll() < style.studio ? 'studio' : 'retail') : null
  const estimated = h === 5 && !plot.measured
  const count = estimated
    ? 1 + Number(roll() < (style?.upper ?? (town ? 0.76 : 0.18)))
    : Math.round(h / 3.29)
  const levels = warehouse ? 1 : Math.min(10, Math.max(1, count))
  const top = warehouse ? Math.max(5, h) : levels * 3.29 + (trade ? 0.54 : 0)
  const face = {
    x: x + (Math.sin(a) * depth) / 2,
    y,
    z: z + (Math.cos(a) * depth) / 2,
    s: -Math.sin(a),
    c: Math.cos(a),
    side: -1,
    w: width,
    i: 0,
    setback: gap - 9,
    retailReach: 40,
  }
  const shops = trade ? storefront(face, trade, n, top) : null
  return {
    x,
    y,
    z,
    w: width,
    d: depth,
    angle: a,
    h,
    finish,
    warehouse,
    town,
    face,
    shops,
    levels,
    top,
    gap,
    station: p.s,
    alcove: style?.alcove,
  }
}

// Choose the first row before assigning signs. Sector source ordering and
// fetch order cannot change which facades get close detailing.
export function priority(places, remaining = 52) {
  let signs = 18
  return [...places]
    .sort(
      (a, b) =>
        a.gap - b.gap || a.x - b.x || a.z - b.z || a.w - b.w || a.d - b.d,
    )
    .map((p) => {
      const detail = p.gap < 69 && p.w > 5.5 && p.d > 4.5 && remaining-- > 0
      const signed = detail && p.shops && signs-- > 0
      return {
        ...p,
        face: { ...p.face },
        detail,
        shops: signed ? p.shops : null,
      }
    })
}

// The center of a deep parcel may be several metres above the threshold.
// Anchor near facades to the median grade along the shopfront. The upper
// storeys remain level and retaining walls continue to the low corner.
export function fitGrade(parcel, ground) {
  const { face, w, y, d } = parcel
  const row = (u, v) =>
    ground(
      face.x + u * face.c - v * face.s,
      face.z + u * face.s + v * face.c,
      parcel.station,
    )
  const near = [row(-w * 0.48, 0), row(0, 0), row(w * 0.48, 0)]
  const rear = [row(-w * 0.48, -d), row(w * 0.48, -d)]
  if (![...near, ...rear].every(Number.isFinite)) return parcel
  near.sort((a, b) => a - b)
  const base = Math.max(y - 2, Math.min(y + 2, near[1])) + 0.07
  parcel.y = face.y = base
  parcel.foundation = Math.max(2.4, base - Math.min(...near, ...rear) + 1.6)
  parcel.apron =
    near[2] - near[0] < 0.21 &&
    Math.abs(base - near[1]) < 0.15 &&
    parcel.gap > 14
  if (near[2] - near[0] > 1.6 || Math.abs(base - near[1]) > 0.61)
    parcel.shops = null
  return parcel
}

// A box foundation cannot bridge a ravine. Check the same oriented corners
// that will be used for drawing and contact before accepting a background lot.
export function supportsLot(x, z, w, d, angle, y, s, ground) {
  const c = Math.cos(angle),
    t = Math.sin(angle)
  for (const u of [-0.5 * w, 0.5 * w])
    for (const v of [-0.5 * d, 0.5 * d]) {
      const corner = ground(x + c * u + t * v, z + c * v - t * u, s)
      if (!Number.isFinite(corner) || Math.abs(y - corner) > 6) return false
    }
  return true
}
