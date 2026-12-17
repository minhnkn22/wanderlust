import pack from './seafront.json' with { type: 'json' }
import { localAt, worldAt } from '../boarding.js'
import { validMenu } from '../cafe.js'

const kinds = ['kitchen', 'hotel', 'surf']
function layout(site, plan, room) {
  const {
    id,
    name,
    kind,
    at: [u, v],
  } = plan
  if (!id || !name || !kinds.includes(kind) || ![u, v].every(Number.isFinite))
    throw Error('Invalid seafront venue')
  const uid = site.id + '-' + id
  const { width, depth, opening, counter } = room
  const angle = site.street.angle,
    door = site.point(u, v),
    base = { ...door, angle }
  const at = (x, z) => worldAt(base, x, z)
  const local = (p) => localAt(base, p)
  const inside = (x, z, r) =>
    Math.abs(x) <= width / 2 + r && z >= -depth - r && z <= r
  const contains = (p, extra = 0) => inside(...local(p), extra)
  const solids = [
    [0, -depth + 0.13, width, 0.26],
    [
      counter[0],
      (-depth + counter[1] + counter[3] / 2) / 2,
      counter[2],
      depth + counter[1] + counter[3] / 2,
    ],
  ]
  for (const sign of [-1, 1])
    solids.push(
      [sign * (width / 2 - 0.14), -depth / 2, 0.28, depth],
      [(sign * (width + opening)) / 4, -0.03, (width - opening) / 2, 0.36],
      [sign * 5.59, -5.03, 0.46, 7.8],
    )
  const pass = (p, r = 0) => {
    if (Math.abs(p.x - base.x) + Math.abs(p.z - base.z) > 24 + r * 2)
      return true
    const [x, z] = local(p)
    return (
      !inside(x, z, r + 0.17) ||
      !solids.some(
        ([cx, cz, w, d]) =>
          Math.abs(x - cx) < w / 2 + r && Math.abs(z - cz) < d / 2 + r,
      )
    )
  }
  const desk = at(0, counter[1] + counter[3] / 2 + 0.64)
  const shop = {
    ...plan,
    ...base,
    room,
    door,
    uid,
    at,
    local,
    pass,
    contains,
    hours: [0, 1440],
    interior: at(0, -2.68),
    desk,
    seats: [],
    clerk: {
      ...at(0.31, counter[1] - counter[3] / 2 - 0.72),
      angle,
      y: site.level + 0.03,
    },
  }
  if (kind === 'hotel') {
    const [x, z, w, d] = room.queen
    solids.push(...room.suite, room.queen, room.lounge)
    shop.bed = at(x - w / 2, z + d / 2 + 0.58)
    shop.pillow = {
      ...at(x, z - d / 2 + 0.49),
      y: site.level + 0.68,
      angle: angle + Math.PI,
    }
  } else if (kind === 'surf') {
    solids.push(...room.boards, ...room.stacks)
    shop.inventory = pack.inventory
    const [x, z, w] = room.stacks[1]
    shop.shop = at(x - w / 2 - 0.65, z)
  } else {
    if (!validMenu(pack.menu)) throw Error('Invalid food menu at ' + name)
    solids.push(...room.galley)
    shop.menu = pack.menu
    for (const [x, z] of room.tables) {
      solids.push([x, z, 1.02, 1.02])
      for (const side of [-1, 1]) {
        const chair = z + side * room.chairOffset
        const yaw = angle + (side < 0 ? Math.PI : 0)
        solids.push([x, chair, 0.5, 0.53])
        shop.seats.push({
          ...at(x, chair),
          uid,
          pier: true,
          angle: yaw,
          cam: angle - Math.sign(x) * 1.24,
        })
      }
    }
    const [x, z] = room.tables[2]
    shop.table = at(x - 1.03, z)
  }
  return shop
}

// Never key a visit to the ordering of the storefronts. A district may
// supply its own placements, or omit promenade venues entirely.
export function layoutSeafront(site, plans = pack.sites[site.id] ?? []) {
  const shops = plans.map((plan) => layout(site, plan, pack.room))
  if (new Set(shops.map((v) => v.uid)).size !== shops.length)
    throw Error('Duplicate seafront ID')
  return shops
}
