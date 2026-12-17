import { streetPins } from '../src/builder/golden.js'
import assert from 'node:assert/strict'
import { readFileSync } from 'node:fs'
import { compileStories, guideTracker } from '../src/guidebook.js'
import photos from '../src/builder/pacificPhotos.json' with { type: 'json' }
import stories from '../src/builder/pacificStories.json' with { type: 'json' }
import road from '../src/data/road.json' with { type: 'json' }
import vistas from '../src/routeStops.json' with { type: 'json' }
import malibu from '../src/builder/malibu.json' with { type: 'json' }
const load = (id) =>
  JSON.parse(readFileSync('src/builder/districts/' + id + '.json'))
const places = road.stops.map(([name, s]) => ({ id: 'route', name, s }))
places.push(...streetPins())
for (const row of [...vistas, ...malibu.stops.filter((s) => s.station)])
  places.push({ id: 'route', name: row.name, s: row.s ?? row.station })
for (const id of ['sm', 'sf', 'creek', 'king']) {
  const data = load(id)
  for (const {
    name,
    point: [x, z],
  } of data.landmarks || [])
    places.push({ id, name, x, z })
  for (const {
    id: k,
    front: [x, z],
  } of data.lots)
    places.push({ id, venue: id + '/' + k, x, z })
}
places.push({ id: 'creek', venue: 'creek/boutique', x: -150, z: 50 })
for (const [id, meta] of Object.entries(photos)) {
  if (!meta.url)
    assert.equal(
      readFileSync('src/assets/journey/' + id + '.webp').toString(
        'ascii',
        8,
        12,
      ),
      'WEBP',
    )
  assert.ok(
    stories.some((q) => q.photos.includes(id)),
    id,
  )
}
const book = compileStories(stories, photos, places)
const track = guideTracker(book)
const at = (id, s = 0) => track.update(id, { x: 0, z: 0, s })
assert.equal(at('sm').row.id, 'sm')
for (const q of book) {
  if (q.area) continue
  const tracker = guideTracker(book)
  const hit = tracker.update(
    q.anchor.id,
    q.region ? { ...q.anchor, s: q.anchor.s - 700 } : q.anchor,
  )
  assert.equal(hit.row.id, q.id)
  assert.ok(hit.first)
  assert.equal(
    tracker.update(
      q.anchor.id,
      q.region ? { ...q.anchor, s: q.anchor.s - 700 } : q.anchor,
    ),
    null,
  )
  assert.ok(
    !guideTracker(book, tracker.seen).update(
      q.anchor.id,
      q.region ? { ...q.anchor, s: q.anchor.s - 700 } : q.anchor,
    ).first,
  )
}
assert.equal(at('route', 85).row.id, 'highway')
assert.equal(at('route', 12800).row.id, 'malibu')
assert.equal(at('route', 17698).row.id, 'pier')
assert.equal(at('route', 17698 + 119), null)
assert.equal(at('route', 17965).row.id, 'point')
assert.equal(at('route', 17698).first, false)
const moved = compileStories([stories[1]], photos, [
  { id: 'test', venue: stories[1].venue, x: 602, z: -350 },
])
assert.equal(
  guideTracker(moved).update('test', { x: 610, z: -331 }).row.id,
  'blueys',
)
for (const bad of [
  [stories[0], stories[0]],
  [{ ...stories[0], area: 'missing' }],
  [{ ...stories[1], photos: ['missing'] }],
  [{ ...stories[1], station: 10 }],
]) {
  assert.throws(() => compileStories(bad, photos, places))
}
console.log(
  book.length,
  'guide entries and',
  Object.keys(photos).length,
  'photographs, priority, moved location and revisit checks passed',
)
