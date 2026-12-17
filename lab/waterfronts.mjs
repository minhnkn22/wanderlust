// Run with node lab/waterfronts.mjs. No renderer, tiles or browser required.
import assert from 'node:assert/strict'
import {
  waterfrontAt,
  waterfronts,
  waterfrontShore,
} from '../src/waterfronts.js'
import { layoutWaterfront } from '../src/builder/waterfront.js'
import { wharfWidth } from '../src/builder/wharf.js'
import cruz from '../src/builder/cruzWaterfront.json' with { type: 'json' }
import pack from '../src/builder/waterfronts.json' with { type: 'json' }
import region from '../src/builder/malibu.json' with { type: 'json' }
import { worldAt, localAt } from '../src/boarding.js'
import { lotHit } from '../src/townBlocks.js'
import { validMenu, ticket } from '../src/cafe.js'

const radius = 0.27
const gap = (a, b) => Math.hypot(a.x - b.x, a.z - b.z)
const near = (a, b) => assert(Math.abs(a - b) < 1e-6, a + ' differs from ' + b)
const unique = (xs) => assert.equal(new Set(xs).size, xs.length)
function sweep(a, b, visit) {
  const n = Math.max(1, Math.ceil(gap(a, b) / 0.2))
  for (let i = 0; i <= n; i++)
    visit({ x: a.x + ((b.x - a.x) * i) / n, z: a.z + ((b.z - a.z) * i) / n })
}

function check(site, live = false) {
  const {
    id,
    street,
    walk,
    deck,
    letters,
    seats,
    people,
    vendors,
    strand,
    level,
    spec,
    pier,
  } = site
  const at = live ? (q) => waterfrontAt(q.x, q.z) : site.at
  function clear(q) {
    const hit = at(q)
    const where = id + ' at ' + q.x.toFixed(2) + ', ' + q.z.toFixed(2)
    assert(hit?.pass(radius), 'Blocked walk ' + where)
    assert(hit.site === site, 'Lost waterfront identity ' + where)
    if (live)
      assert(!lotHit(q.x, q.z, radius, site.s), 'Overlapping lot ' + where)
    return hit
  }
  if (!site.link) assert(!at(street))
  assert(!at(pier(0, spec.length + 0.1)))
  assert(!at(pier(0, spec.length - 0.1))?.pass(radius))
  near(clear(walk[0]).height, site.link?.start.y ?? street.y + 0.15)
  near(clear(walk.at(-1)).height, level)
  near(gap(walk.at(-1), pier(0, spec.length - 2)), 0)
  // Both directions must work even after leaving the route halfway through
  // a segment. Test interpolated positions rather than just the waypoints.
  const slope = (level - street.y - 0.15) / (site.plaza[1] - 10)
  let count = 0
  for (let i = 1; i < walk.length; i++) {
    const a = walk[i - 1],
      b = walk[i]
    assert(gap(a, b) > 0.01)
    const middle = { x: (a.x + b.x) / 2, z: (a.z + b.z) / 2 }
    assert.deepEqual(site.route(middle, false), walk.slice(i))
    assert.deepEqual(site.route(middle, true), walk.slice(0, i).reverse())
    let last
    sweep(a, b, (q) => {
      const hit = clear(q)
      const rise = Math.max(0, Math.min(site.plaza[1], hit.v) - 10)
      if (!hit.lane) near(hit.height, street.y + 0.15 + rise * slope)
      if (last)
        assert(
          Math.abs(hit.height - last.height) <=
            0.2 * (site.link ? 0.03 : Math.abs(slope)) + 1e-7,
        )
      if (hit.z > 0.001) assert(hit.wood)
      assert.equal(hit.cast, null)
      assert(!hit.vendor())
      assert(hit.volume >= 0 && hit.volume <= 1)
      last = hit
      count++
    })
  }
  assert(letters.title.trim() && letters.width > 0)
  for (const x of [-letters.width / 2, 0, letters.width / 2]) {
    for (const sign of [-1, 1]) {
      assert.equal(at(worldAt(letters, x, sign * 0.49))?.pass(radius), false)
      clear(worldAt(letters, x, sign * 0.6))
    }
  }
  for (const q of [...site.shades, ...site.gardens, ...seats, ...vendors])
    assert.equal(
      at(q)?.pass(radius),
      false,
      'Unblocked or misplaced fixture in ' + id,
    )
  for (const lamp of site.lamps) {
    const q = site.point(lamp.x, lamp.z)
    assert.equal(at(q)?.pass(radius), false, 'Unblocked lamp in ' + id)
    near(at(q).height, level + lamp.y)
    for (const g of site.gardens) {
      const [u, v] = localAt(g, q)
      assert(
        Math.abs(u) >= g.width / 2 + 0.21 || Math.abs(v) >= g.length / 2 + 0.21,
        'Lamp intersects planter in ' + id,
      )
    }
  }
  for (const s of seats) {
    assert([s.angle, s.cam].every(Number.isFinite))
    if (s.uid) {
      const accessible = [-0.96, 0.96].some((dx) => {
        const hit = at(worldAt(s, dx, 0))
        return hit?.pass(radius) && hit.seat() === s
      })
      assert(accessible, 'Shop seat unavailable')
    } else assert.equal(clear(worldAt(s, 0, s.picnic ? 0.96 : -0.96)).seat(), s)
  }
  unique(vendors.map((v) => v.uid))
  for (const vendor of vendors) {
    assert(vendor.kiosk && vendor.staff && vendor.hours[0] < vendor.hours[1])
    assert(validMenu(vendor.menu))
    assert.deepEqual(
      vendor.menu.map((r) => r.id),
      vendor.offer,
    )
    const [, z] = localAt(deck, vendor.window)
    sweep(pier(0, z), vendor.window, clear)
    assert.equal(clear(vendor.window).vendor(), vendor)
    const [dish] = vendor.menu
    const wallet = { cash: dish.price }
    const order = ticket([dish], 0, wallet)
    assert(order.commit())
    assert.equal(wallet.cash, 0)
    assert.equal(order.commit(), false)
  }
  unique(people.map((row) => row[0]))
  for (const [name, x, start, end, day, dusk] of people) {
    assert(name && start < end && day && dusk)
    sweep(pier(x, start), pier(x, end), clear)
  }
  // Check both rail faces, the dry section and the first offshore
  // casting positions. A cast should face away from the deck centre.
  assert(strand > 0 && strand + 12 < spec.length)
  near(clear(pier(0, strand)).volume, 1)
  assert(clear(pier(0, 1)).volume < 1)
  for (const sign of [-1, 1]) {
    for (const z of [
      strand - 2,
      strand + 12,
      ...spec.diamonds.map((d) => d.z),
    ]) {
      const edge = wharfWidth(spec, z) / 2
      assert(!at(pier(sign * (edge + 0.1), z)))
      assert.equal(at(pier(sign * (edge - 0.1), z))?.pass(radius), false)
      const q = pier(sign * (edge - 0.8), z)
      const { cast } = clear(q)
      if (z <= strand) assert.equal(cast, null)
      else {
        assert(Number.isFinite(cast))
        const [x] = localAt(deck, worldAt({ ...q, angle: cast }, 0, -1))
        near(sign * x, edge + 0.2)
      }
    }
  }
  console.log(
    id,
    count,
    'route samples,',
    seats.length,
    'seats,',
    vendors.length,
    'kiosks,',
    people.length,
    'residents',
  )
}

assert.equal(pack.version, 1)
assert.deepEqual(
  new Set(waterfronts.map((q) => q.id)),
  new Set([...pack.sites, cruz].map((q) => q.id)),
)
unique(waterfronts.map((s) => s.id))
for (const site of waterfronts) {
  const { n, a, d, u } = site.approach
  assert.equal(site.entry, n.id)
  assert.equal(site.streetName, a.name)
  assert(
    n.arms.includes(a) && d > 0 && d < a.length && Math.abs(u) < a.width / 2,
  )
  if (site.link) {
    check(site, true)
    continue
  }
  const [across, along] = localAt(site.street, n)
  assert(Math.abs(across) < 1.5 && along < -a.length)
  // The signed shore field drives both water and terrain. Confirm the
  // dry sand lies below the planks and the break follows the measured beach.
  const shore = ({ x, z }) => waterfrontShore(x, z)
  assert(!shore(site.street))
  const lane = site.walk[1],
    approach = shore(lane)
  assert(approach && !approach.sand && approach.base < site.at(lane).height)
  const { pier, strand } = site
  for (const u of [-48, 0, 48]) {
    for (const z of [0, strand / 2, strand, strand + 48, site.spec.length]) {
      const patch = shore(pier(u, z))
      assert(patch.sand && patch.base < site.level)
      near(patch.weight, 1)
      near(patch.water, z - strand)
      if (z <= strand / 2) assert(patch.base > 0)
      if (z > strand) assert(patch.base < 0)
    }
  }
  for (const sign of [-1, 1]) {
    const edge = shore(pier(sign * 220, strand))
    assert(edge.weight > 0 && edge.weight < 1)
    assert(!shore(pier(sign * 300, strand)))
  }
  check(site, true)
}

// Retain the surveyed relative positions and move the whole site. Make
// the grade climb to the water, change the sign and reverse vendor order.
const original = waterfronts[0]
const data = structuredClone(pack.sites[0])
data.id = 'north-trail'
data.name = 'North Trail Pier'
data.street = 'Mooring Road'
data.letters.title = 'NORTH TRAIL'
data.vendors.reverse()
data.gardens.reverse()
data.spec.diamonds.reverse()
const frame = { x: 521302, z: 241371, y: data.level - 2, s: 870, angle: 1.173 }
const menu = region.terrace.menu.toReversed()
const moved = layoutWaterfront(data, frame, menu)
assert.equal(moved.letters.title, data.letters.title)
assert.equal(moved.walk.length, original.walk.length)
const base = { ...original.street, angle: 0 }
for (const [i, p] of original.walk.entries()) {
  const expected = worldAt(frame, ...localAt(base, p))
  near(gap(moved.walk[i], expected), 0)
  assert(!waterfrontAt(expected.x, expected.z))
  assert(!waterfrontShore(expected.x, expected.z))
}
check(moved)
assert.throws(() => layoutWaterfront(data, frame, []), /Missing menu/)
