// The room uses the surveyed facade's frame. All decorative offsets, seats,
// service aisles and collisions use metres from the same open threshold.
import { worldAt, localAt } from '../boarding.js'
import { planBlockFace } from './blockFaces.js'
import { validMenu } from '../cafe.js'

export function layoutCoffee(lot, data, venue, baseMenu) {
  const { face, top } = planBlockFace({ lot, street: lot.street })
  const {
    width,
    depth,
    height,
    door,
    tables,
    chairOffset,
    tableHeight,
    counter,
  } = data
  if (!face || face.w < width + 0.1 || top < height || door >= width)
    throw Error('Invalid coffeehouse frontage ' + lot.id)
  const angle = Math.atan2(-face.s, face.c)
  const origin = { x: face.x, z: face.z, angle }
  const at = (u, v) => worldAt(origin, u, v)
  const local = (x, z) => {
    const [u, v] = localAt(origin, { x, z })
    return { u, v }
  }
  const menu = baseMenu
    .map((r) => {
      if (r.id === 'salt')
        return {
          ...r,
          id: 'house',
          name: venue.offer,
          detail: venue.detail,
          price: venue.price,
        }
      if (r.id === 'sunrise')
        return {
          ...r,
          id: 'special',
          name: venue.food,
          detail: venue.filling,
          price: venue.cost,
          presentation: venue.dish,
        }
      return r
    })
    .filter((r) => r.id !== 'berry' || venue.dish !== 'fruit')
  if (!validMenu(menu)) throw Error('Invalid menu ' + venue.id)
  const uid = 'coffeehouse/' + venue.id
  const seats = tables.flatMap(([x, z], index) => {
    const side = Math.sign(x)
    const aisle = [
      at(2.67, -5.92),
      at(2.67, -4.59),
      at(side * 1.24, -4.59),
      at(side * 1.24, z),
      at(side * (Math.abs(x) - 0.93), z),
    ]
    const table = { ...at(x, z), uid, aisle, y: tableHeight, floor: 0, index }
    return [-1, 1].map((sign) => ({
      ...at(x, z + sign * chairOffset),
      table,
      angle: angle + (sign > 0 ? 0 : Math.PI),
      cam: angle - side * 1.29,
      sign,
    }))
  })
  function chair(x, z) {
    const q = local(x, z)
    if (Math.abs(q.u) < 0.9 || q.v > -0.1 || q.v < -4.59) return
    const near = seats
      .map((s) => [s, Math.hypot(s.x - x, s.z - z)])
      .sort((a, b) => a[1] - b[1])[0]
    if (near[1] < 1.19) return { ...near[0] }
  }
  function contact(u, v, r, camera = false) {
    if (Math.abs(u) > width / 2 + 0.26 || v < -depth - 0.3 || v > 0.32) return
    if (Math.abs(u) > width / 2 - 0.11 - r || v < -depth + 0.13 + r)
      return false
    if (v > -0.1 - r && Math.abs(u) > door / 2 - r) return false
    if (camera) return true
    if (v < counter[3] + r + 0.045) return false
    for (const [x, z] of tables) {
      if (Math.hypot(x - u, z - v) < 0.51 + r) return false
      if (
        Math.abs(x - u) < 0.27 + r &&
        Math.abs(Math.abs(v - z) - chairOffset) < 0.29 + r
      )
        return false
    }
    return true
  }
  return {
    ...venue,
    uid,
    menu,
    angle,
    at,
    local,
    face,
    chair,
    seats,
    contact,
    room: data,
    x: face.x,
    z: face.z,
    wood: parseInt(venue.wood.slice(1), 16),
    accent: parseInt(venue.accent.slice(1), 16),
    counter: at(data.register?.[0] ?? -0.6, counter[3]),
    machine: data.machine ? at(...data.machine) : undefined,
  }
}
