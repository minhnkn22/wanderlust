import assert from 'node:assert/strict'
import { channel, corridor } from '../src/channelRoad.js'
import { railBuilder, trackFloor } from '../src/channelTrack.js'
import { campers } from '../src/channelArt.js'
import { Batch } from '../src/geometry.js'
import pack from '../src/builder/channel.json' with { type: 'json' }
import roads from '../src/data/roadbook.json' with { type: 'json' }
import rows from '../src/data/coastRail.json' with { type: 'json' }
const delta = 2400
const copy = structuredClone(pack)
for (const k of ['camps', 'screens', 'gardens'])
  for (const item of copy[k].reverse()) {
    item[1] += delta
    item[2] += delta
  }
copy.boards = copy.boards.reverse().map((s) => s + delta)
copy.guide.reverse()
const move = (list) =>
  list.map(([s, ...rest]) => [s + delta, ...rest]).reverse()
const shifted = corridor(copy, move(roads.markers), move(rows))
for (const s of pack.boards) {
  assert.equal(roads.spans.findLast(([a]) => a <= s)[2], '101')
  assert(shifted.board(s + delta))
  for (const dir of [-1, 1]) {
    const labels = channel.labels(s, dir)
    assert(labels.length)
    assert.deepEqual(shifted.labels(s + delta, dir), labels)
    for (const [name, miles] of labels) {
      const distance = (channel.places.find((p) => p.name === name).s - s) * dir
      assert(distance > 620 && Math.abs(miles - distance / 1609.344) < 0.62)
    }
  }
}
assert.throws(
  () =>
    corridor(
      { ...pack, camps: pack.camps.concat(pack.camps) },
      roads.markers,
      rows,
    ),
  /interval/,
)
assert.throws(
  () => corridor(pack, roads.markers, [...rows, rows[0]]),
  /rail point/,
)
const row = (s) => (x, y) => [x, y, -s]
const ground = (x, z, s) => (channel.track.get(s).bridge ? -8 : 1 + s / 100000)
const batch = new Batch(),
  contacts = []
const rail = railBuilder(channel, row, ground, () => true)
const blocked = railBuilder(channel, row, ground, () => false)
let spans = 0
for (const [s, x] of rows) {
  const q = channel.track.get(s)
  assert.equal(shifted.track.get(s + delta).x, x)
  if (q.span) {
    spans++
    assert.deepEqual(
      shifted.track.get(s + delta).span.map((p) => p.s),
      q.span.map((p) => p.s + delta),
    )
  }
  const before = batch.p.length
  blocked(batch, s, contacts)
  assert.equal(batch.p.length, before)
  rail(batch, s, contacts)
  if (!channel.link(q, channel.track.get(s + 12))) {
    assert.equal(batch.p.length, before)
    continue
  }
  const c = contacts.at(-1)
  assert(batch.p.length > before && batch.p.every(Number.isFinite))
  assert.equal(c.a[0], x)
  assert(Math.abs(trackFloor(c, x, -s) - c.a[1]) < 1e-6)
  if (q.span) assert(Math.abs(c.a[1] - 1.18 - s / 100000) < 1e-6)
  assert.equal(trackFloor(c, 0, -s), undefined)
  batch.p.length = batch.c.length = 0
}
assert(spans && channel.track.get(166296).span)
assert(contacts.some((c) => c.a[0] > 12) && contacts.some((c) => c.a[0] < -12))
const group = { userData: { streetObstacles: [] } }
for (const k of ['camps', 'screens', 'gardens'])
  for (const [, a, b] of pack[k]) {
    for (let s = a; s < b; s += 6) {
      assert.equal(shifted.screen(s + delta), channel.screen(s))
      assert.equal(shifted.garden(s + delta)?.[0], channel.garden(s)?.[0])
      const camp = channel.camp(s)
      assert.equal(shifted.camp(s + delta)?.[0], camp?.[0])
      if (camp) campers(group, batch, row(s), row(s + 6), s, 0, camp)
    }
  }
assert(batch.p.length > 0 && batch.p.every(Number.isFinite))
const obstacles = group.userData.streetObstacles
assert(obstacles.length && obstacles.every((o) => Math.abs(o.x) - o.w > 7.28))
console.log({
  boards: pack.boards.length,
  railSegments: contacts.length,
  interpolated: spans,
  campObstacles: obstacles.length,
})
