import assert from 'node:assert/strict'
import { waterfronts } from '../src/waterfronts.js'
import { strandLayout } from '../src/strandWalk.js'
import { worldAt } from '../src/boarding.js'
import { openNow } from '../src/localLife.js'
import {
  communityTrails,
  moveLocal,
  greetCommunity,
  advanceCommunity,
} from '../src/community.js'
import { layoutWaterfront } from '../src/builder/waterfront.js'
import coast from '../src/builder/waterfronts.json' with { type: 'json' }
import region from '../src/builder/malibu.json' with { type: 'json' }
import community from '../src/builder/community.json' with { type: 'json' }

const close = (a, b, tol = 1e-6) => assert(Math.abs(a - b) <= tol, [a, b])
const kinds = new Set(),
  frames = new Set(),
  ids = new Set()
let stations = 0,
  walks = 0
function outing(site, row, fraction) {
  const a = { ...row, seed: 42, clock: 0, meters: row.length * fraction }
  let pack = {}
  const { tip, activity } = greetCommunity(pack, a, site, 'Alex B')
  assert.equal(activity, row.kind)
  assert.equal(tip.end, fraction < 0.5 ? 1 : 0)
  const player = a.locate(a.meters)
  const meet = pack.locals.meeting
  const destination = {
    x: meet.x,
    z: meet.z,
    strand: meet.beach ? site.id : null,
  }
  assert(!advanceCommunity(pack, destination, 13))
  assert(!pack.water, 'must reach the end together')
  // Wait for the player during the conversation, then move at most nine
  // metres ahead of them, even if the player stops on the beach.
  for (let i = 0; i < 20; i++) moveLocal(a, meet, player.x, player.z, 0.1, true)
  close(meet.meters, a.meters)
  for (let i = 0; i < 120; i++)
    moveLocal(a, meet, player.x, player.z, 0.1, false)
  assert(Math.abs(meet.meters - a.meters) <= 9.2)
  assert(Math.abs(meet.meters - a.meters) > 2)
  pack = JSON.parse(JSON.stringify(pack))
  const continued = pack.locals.meeting
  const again = greetCommunity(pack, a, site, 'Alex B')
  assert.equal(again.count, 2)
  assert(again.line.includes('Alex'))
  assert.equal(continued.meters, meet.meters)
  for (let i = 0; i < row.length * 11 + 30; i++) {
    const q = a.locate(continued.meters)
    const m = moveLocal(a, continued, q.x, q.z, 0.1, false)
    assert(Number.isFinite(m.speed + m.yaw + m.x + m.z))
    if (m.speed === 0) break
  }
  const final = row.length * continued.end
  close(continued.meters, final)
  assert(
    !advanceCommunity(
      pack,
      { ...destination, strand: !destination.strand },
      14,
    ),
  )
  assert(!advanceCommunity(pack, { ...destination, z: destination.z + 4 }, 14))
  const reward = advanceCommunity(pack, destination, 14)
  assert(reward.line.includes(row.again))
  assert.equal(pack.water, 1)
  assert.equal(pack.locals.friends[a.id].tip, row.again)
  assert(!advanceCommunity(pack, destination, 14))
  assert(!greetCommunity(pack, a, site, 'Alex').tip)
  assert.equal(pack.water, 1)
  // A normal patrol resumes at the same physical position in either direction.
  close(moveLocal(a, null, player.x, player.z, 0, false).meters, final)
  walks++
}
for (const site of waterfronts) {
  const sand = strandLayout(site)
  const trails = communityTrails(site, sand)
  assert(trails.length > site.people.length)
  for (const a of trails) {
    assert(!ids.has(a.id))
    ids.add(a.id)
    kinds.add(a.kind)
    frames.add(a.frame)
    if (a.hours) {
      assert(openNow(a, (a.hours[0] + 1) / 60))
      assert(!openNow(a, (a.hours[1] + 1) / 60))
    }
    const n = Math.ceil(a.length / 0.19)
    for (let i = 0; i <= n; i++) {
      const p = a.locate((a.length * i) / n)
      const world = worldAt(site.deck, p.x, p.z)
      assert(a.clear(p, 0.37), a.id + ' at ' + i)
      assert(Number.isFinite(p.y))
      if (a.frame === 'link') {
        const hit = site.link.locate(world)
        close(hit.distance, 5.8)
        close(hit.height, p.y + site.level)
        for (const d of [-1, 1]) {
          const q = a.locate((a.length * i) / n, d * a.sidestep)
          const h = site.link.locate(worldAt(site.deck, q.x, q.z))
          assert(h.distance >= 5.5 && h.distance <= 6)
          close(h.height, q.y + site.level)
        }
      }
      if (a.frame !== 'beach') close(site.at(world).height, p.y + site.level)
      stations++
    }
    for (const f of [0.22, 0.76]) outing(site, a, f)
  }
  assert(communityTrails(site, null).every((a) => a.frame !== 'beach'))
  const visitor = {
    id: site.id + '/guest',
    name: 'Lola',
    reply: 'Hello',
    again: 'Hi again',
  }
  const pack = { locals: {} }
  assert.equal(greetCommunity(pack, visitor, site).line, 'Hello')
  assert(greetCommunity(pack, visitor, site, 'Jamie').line.includes('Jamie'))
  assert(!pack.locals.meeting)
}
assert.equal(kinds.size, 4)
assert.equal(frames.size, 5)

// Shift and rotate the entire district without rewriting routes or people's
// identity. A changed declaration order must preserve the same local poses.
const fixture = structuredClone(coast.sites[0])
const record = structuredClone(community.sites[fixture.id])
fixture.id = 'fixture'
const data = { version: 1, sites: { fixture: record } }
const plan = (angle) =>
  layoutWaterfront(
    fixture,
    { x: angle * 1600, y: 13, s: 50000, z: 800, angle },
    region.terrace.menu,
  )
const from = plan(0)
const reference = communityTrails(from, strandLayout(from), data)
record.trails.reverse()
fixture.people.reverse()
const to = plan(1.402)
for (const row of communityTrails(to, strandLayout(to), data)) {
  const prior = reference.find((a) => a.id === row.id)
  close(row.length, prior.length)
  const p = row.locate(row.length * 0.53),
    q = prior.locate(prior.length * 0.53)
  close(p.x, q.x)
  close(p.z, q.z)
  close(p.y, q.y)
  assert(row.clear(p))
}
record.trails.push(record.trails[0])
assert.throws(
  () => communityTrails(to, strandLayout(to), data),
  /Invalid coastal walk/,
)
assert.throws(() => communityTrails(to, null, { version: 0 }), /Unsupported/)
console.log(
  ids.size +
    ' locals, ' +
    stations +
    ' clearance stations, ' +
    walks +
    ' conversations and saved outings, transformed walk fixture passed',
)
