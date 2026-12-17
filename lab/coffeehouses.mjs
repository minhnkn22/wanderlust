// Run with node lab/coffeehouses.mjs. Uses survey polygons, the road graph
// and the service layout directly, with no renderer or streaming dependency.
import assert from 'node:assert/strict'
import {
  coffeeAt,
  coffeeByLot,
  coffeeByUid,
  coffeeFloor,
  coffeeMix,
  entryClearance,
  residentChair,
  coffeeLots,
  coffeeStops,
} from '../src/coffeeStops.js'
import { layoutCoffee } from '../src/builder/coffeehouses.js'
import pack from '../src/builder/coffeehouses.json' with { type: 'json' }
import region from '../src/builder/malibu.json' with { type: 'json' }
import { inParcel, lotHit, townLots } from '../src/townBlocks.js'
import { offshoot, townNodes } from '../src/townNetwork.js'
import { ticket, validMenu } from '../src/cafe.js'

const { room, venues } = pack
const { width, depth, door, counter } = room
const menu = region.terrace.menu
const near = (a, b) => assert(Math.abs(a - b) < 1e-7, `${a} differs from ${b}`)
const radius = 0.25

function servicePath(shop, table) {
  const path = table.aisle.map((p) => shop.local(p.x, p.z))
  assert(path.length >= 2)
  const staff = 0.22
  const [left, back, right, front] = counter
  assert(path[0].v < front && path[0].u > right)
  near(
    Math.hypot(table.x - table.aisle.at(-1).x, table.z - table.aisle.at(-1).z),
    0.93,
  )
  // Test the sweep between waypoints. Corner cuts can cross the display
  // case or a chair even when the endpoints appear unobstructed.
  for (let i = 1; i < path.length; i++) {
    const a = path[i - 1],
      b = path[i]
    const steps = Math.ceil(Math.hypot(b.u - a.u, b.v - a.v) / 0.04)
    assert(steps > 0)
    for (let j = 0; j <= steps; j++) {
      const x = a.u + ((b.u - a.u) * j) / steps
      const z = a.v + ((b.v - a.v) * j) / steps
      const tag = `${shop.id} server → table ${table.index} at ${x.toFixed(2)}, ${z.toFixed(2)}`
      assert(shop.contact(x, z, staff, true), tag + ' wall')
      assert(
        x < left - staff ||
          x > right + staff ||
          z < back - staff ||
          z > front + staff,
        tag + ' counter',
      )
      for (const [u, v] of room.tables) {
        assert(Math.hypot(x - u, z - v) > 0.51 + staff, tag + ' table')
        assert(
          Math.abs(x - u) > 0.27 + staff ||
            Math.abs(Math.abs(z - v) - room.chairOffset) > 0.29 + staff,
          tag + ' chair',
        )
      }
    }
  }
}

function checkRoom(shop, lot) {
  const { contact, local, at } = shop
  for (const u of [-width / 2, 0, width / 2]) {
    for (const v of [-depth, -0.1, 0, 0.8]) {
      const p = at(u, v),
        q = local(p.x, p.z)
      near(q.u, u)
      near(q.v, v)
      if (v < 0)
        assert(inParcel(lot, p.x, p.z), shop.id + ' protruding from lot')
    }
  }
  for (const side of [-1, 1]) {
    assert.equal(contact(side * (door / 2 - radius - 0.01), 0, radius), true)
    assert.equal(contact(side * (door / 2 - radius + 0.01), 0, radius), false)
    assert.equal(contact((side * width) / 2, -2, radius), false)
    assert.equal(contact((side * width) / 2, -2, radius, true), false)
  }
  assert.equal(contact(0, -depth, radius, true), false)
  assert.equal(contact(0, counter[3], radius), false)
  assert.equal(contact(0, counter[3], radius, true), true)
  assert.equal(contact(0, 1, radius), undefined)
  assert.equal(shop.chair(shop.x, shop.z), undefined)
  assert.equal(shop.seats.length, 8)
  assert.equal(new Set(shop.seats.map((s) => s.table)).size, 4)
  for (const seat of shop.seats) {
    const { table, sign } = seat
    const [x, z] = shop.room.tables[table.index]
    const q = local(seat.x, seat.z)
    near(q.u, x)
    near(q.v, z + sign * room.chairOffset)
    near(table.y, room.tableHeight)
    near(table.x - seat.x, -Math.sin(seat.angle) * room.chairOffset)
    near(table.z - seat.z, -Math.cos(seat.angle) * room.chairOffset)
    assert.equal(table.uid, shop.uid)
    assert.equal(contact(x, z, radius), false)
    assert.equal(contact(q.u, q.v, radius), false)
    // Approach the seat from the walkable center aisle.
    const u = q.u - Math.sign(q.u) * 0.7
    for (let i = 0; i <= 20; i++) assert(contact((u * i) / 20, q.v, radius))
    const p = at(u, q.v)
    const picked = shop.chair(p.x, p.z)
    assert.equal(picked?.table, table)
    assert.equal(picked.sign, sign)
    if (sign === 1) servicePath(shop, table)
  }
}

function specials(shop, venue) {
  assert(validMenu(shop.menu))
  const drink = shop.menu.find((item) => item.id === 'house')
  const plate = shop.menu.find((item) => item.id === 'special')
  assert.deepEqual(
    [drink.name, drink.price, drink.detail],
    [venue.offer, venue.price, venue.detail],
  )
  assert.deepEqual(
    [plate.name, plate.price, plate.detail, plate.presentation],
    [venue.food, venue.cost, venue.filling, venue.dish],
  )
  assert.equal(
    shop.menu.some((r) => r.id === 'berry'),
    venue.dish !== 'fruit',
  )
  const wallet = { cash: venue.price + venue.cost, meal: 0, coffee: 0 }
  const order = ticket([drink, plate], 0, wallet)
  assert(order.commit())
  assert.equal(wallet.cash, 0)
  assert.deepEqual(wallet.servings, { coffee: [drink], meal: [plate] })
  assert.equal(order.commit(), false)
}

assert.equal(pack.version, 1)
assert(coffeeStops.length >= 2)
for (const set of [
  coffeeStops,
  coffeeLots,
  coffeeByLot,
  coffeeByUid,
  new Set(coffeeStops.map((v) => v.uid)),
])
  assert.equal(set.size ?? set.length, venues.length)

for (const venue of [...venues].reverse()) {
  const shop = coffeeByLot.get(venue.lot)
  const lot = townLots.find((b) => b.id === venue.lot)
  assert(coffeeLots.has(venue.lot) && coffeeStops.includes(shop))
  assert.equal(shop.uid, 'coffeehouse/' + venue.id)
  assert.equal(coffeeByUid.get(shop.uid), shop)
  assert.equal(shop.accent, parseInt(venue.accent.slice(1), 16))
  assert.equal(shop.wood, parseInt(venue.wood.slice(1), 16))
  assert(
    venue.hours[0] >= 0 &&
      venue.hours[1] > venue.hours[0] &&
      venue.hours[1] <= 1440,
  )
  assert(Number.isFinite(shop.s) && Number.isFinite(shop.y))
  const { n, a, d, u } = shop.approach
  assert(townNodes.includes(n) && n.arms.includes(a))
  assert.equal(a.name, shop.street)
  assert(d > 0 && d <= a.length)
  near(shop.x, n.x + a.dx * d - a.dz * u)
  near(shop.z, n.z + a.dz * d + a.dx * u)
  if (venue.regular) {
    const { seat, hours } = venue.regular
    assert.equal(residentChair(shop, hours[0] / 60 + 0.1), shop.seats[seat])
    assert.equal(residentChair(shop, hours[1] / 60 + 0.1), undefined)
    assert(hours[0] >= venue.hours[0] && hours[1] <= venue.hours[1])
  }
  for (const u of [-3, 0, 3]) {
    const point = shop.at(u, shop.depthAt(u))
    const [, off] = offshoot(n, a, point.x, point.z)
    near(Math.abs(off), a.width / 2 + 1.86)
    assert(entryClearance(point.x, point.z))
  }
  const curb = shop.at(0, shop.apron)
  const [along, offset] = offshoot(n, a, curb.x, curb.z)
  assert(along > 0 && along < a.length && Math.sign(offset) === Math.sign(u))
  assert(Math.abs(offset) > a.width / 2 && Math.abs(offset) < a.width / 2 + 2.5)
  // The parcel is normally solid. Door lookup must take over before the
  // collision disc begins overlapping that parcel, in both directions.
  const steps = Math.ceil((shop.apron + 4.25) / 0.04)
  let lastMix = 0
  for (let i = 0; i <= steps; i++) {
    const v = shop.apron - ((shop.apron + 4.25) * i) / steps
    const { x, z } = shop.at(0, v)
    const mix = coffeeMix(x, z)
    assert(mix >= lastMix && mix <= 1)
    lastMix = mix
    if (i > 0) assert.equal(coffeeFloor(x, z), shop.y)
    const hit = coffeeAt(x, z, 0.32)
    const clear = hit?.shop.contact(hit.u, hit.v, radius)
    assert(
      clear ?? !lotHit(x, z, radius, shop.s),
      shop.id + ' blocked approach at ' + v,
    )
    if (v <= 0) assert.equal(hit?.shop, shop)
  }
  assert.equal(lastMix, 1)
  const street = shop.at(0, shop.apron + 0.1)
  assert.equal(coffeeFloor(street.x, street.z), undefined)
  assert.equal(coffeeAt(curb.x, curb.z), undefined)
  checkRoom(shop, lot)
  specials(shop, venue)
}

// A fourth venue on a fresh 14 × 10 m lot. Change origin, angle, footprint
// winding, starting corner, table order and menu order without new code.
const venue = {
  ...venues[0],
  lot: 'courtyard-test',
  id: 'courtyard',
  name: 'Courtyard',
  offer: 'Fig latte',
  price: 485,
}
for (const turn of [0, 0.743]) {
  const c = Math.cos(turn),
    s = Math.sin(turn)
  const x = turn ? 271346 : 0,
    z = turn ? -108197 : 0
  const ring = [
    [-7, 5],
    [7, 5],
    [7, -5],
    [-7, -5],
  ].map(([a, b]) => [c * a - s * b, s * a + c * b])
  if (turn) {
    ring.push(ring.shift())
    ring.reverse()
  }
  const lot = {
    id: venue.lot,
    x,
    z,
    height: 4.2,
    extent: 9,
    ring,
    street: { x: x - 15 * s, z: z + 15 * c },
  }
  const spec = turn ? { ...room, tables: [...room.tables].reverse() } : room
  const shop = layoutCoffee(lot, spec, venue, turn ? [...menu].reverse() : menu)
  near(shop.x, x - 5 * s)
  near(shop.z, z + 5 * c)
  near(shop.angle, -turn)
  checkRoom(shop, lot)
  specials(shop, venue)
  assert.throws(
    () => layoutCoffee(lot, spec, { ...venue, price: -1 }, menu),
    /Invalid menu/,
  )
  assert.throws(
    () => layoutCoffee({ ...lot, height: 2 }, spec, venue, menu),
    /Invalid coffeehouse frontage/,
  )
}
console.log(
  'Coffeehouses checked',
  coffeeStops.map((s) => s.name),
  '+ rotated courtyard',
)
