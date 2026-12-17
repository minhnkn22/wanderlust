import assert from 'node:assert/strict'
import { existsSync } from 'node:fs'
import { nearestStop, spacing } from '../src/serviceLayout.js'
import { visitPlan } from '../src/roadBreak.js'
import {
  frontage,
  streets,
  goldenBook,
  streetPins,
  streetStart,
  gardenSpine,
} from '../src/builder/golden.js'
import { kitchens } from '../src/builder/kitchens.js'
import {
  kitchenIndex,
  kitchenPins,
  specials,
  stampMeal,
  advice,
  atPage,
  compileAlbum,
  collectPage,
  keepPicture,
} from '../src/goldenRoute.js'
import geo from '../src/data/sf.json' with { type: 'json' }
import credit from '../src/builder/pacificPhotos.json' with { type: 'json' }
const relocated = kitchenIndex(
  kitchens.toReversed().map(([id, s, ...rest]) => [id, s + spacing, ...rest]),
)
for (const [s, q] of specials) {
  assert.equal(nearestStop(s), s)
  assert.equal(relocated.get(s + spacing)[0], q[0])
  assert(advice(q[6], { rain: 1, hour: 10 }).includes('rain'))
  assert.notEqual(advice(q[6], { hour: 22 }), advice(q[6], { hour: 11 }))
}
assert.throws(() => kitchenIndex(kitchens.concat(kitchens)))
assert.throws(() => kitchenIndex([['oops', 32]]))
const pins = streetPins()
const bend = streets.find((q) => q.kind === 'bends')
const spine = gardenSpine(bend, geo.labels)
assert.equal(spine.length, 31)
assert.deepEqual(
  gardenSpine({ ...bend, point: [80, 40] }, [
    [bend.street, spine.toReversed().flatMap(([x, z]) => [80 + x, 40 + z])],
  ]),
  spine,
)
assert.deepEqual(
  streetPins(
    streets
      .filter((q) => q.point)
      .toReversed()
      .map((q) => ({ ...q, point: [q.point[0] + 32, q.point[1]] })),
  ).toReversed(),
  pins.map((q) => ({ ...q, x: q.x + 32 })),
)
const basic = goldenBook.pages
  .filter((q) => q[2] !== 'sight')
  .map(([, i, field, id]) => ({ [field]: id, s: 100 * i }))
const targets = basic.concat(
  pins.map((q) => ({ ...q, s: 1000 })),
  kitchenPins,
)
const pages = compileAlbum(goldenBook, targets)
assert.deepEqual(compileAlbum(goldenBook, targets.toReversed()), pages)
assert.throws(() => compileAlbum(goldenBook, []))
for (const { photo } of pages) {
  assert(credit[photo]?.author)
  assert(
    existsSync(
      new URL('../src/assets/journey/' + photo + '.webp', import.meta.url),
    ),
  )
}
const pack = { cash: 2400, meal: 0, water: 1, food: 1 }
const t = {
  tanks: [82],
  food: 94,
  water: 93,
  comfort: 95,
  energy: 95,
  hour: 14,
  rain: 0.67,
}
assert.equal(visitPlan(t, pack, 0, null).length, 0)
const order = visitPlan(t, pack, 0, null, false, true).find(
  (q) => q.task?.order,
).task.order
assert.deepEqual(order, ['meal'])
assert(
  !visitPlan(t, { ...pack, cash: 120 }, 0, null, false, true).some(
    (q) => q.task?.order,
  ),
)
for (const [s, o] of specials) {
  const q = atPage(pages, 'route', { s: s + 14 })
  assert.equal(q.key, o[6].key)
  assert(collectPage(pack, q, t))
  assert(!collectPage(pack, q, t))
  assert(keepPicture(pack, q, 'data:image/jpeg;base64,abc'))
  assert(!keepPicture(pack, q, 'data:image/jpeg;base64,' + 'a'.repeat(26000)))
  stampMeal(pack, o, ['coffee'], 13)
  assert(!pack.tastings?.[q.key])
  pack.meal++
  stampMeal(pack, o, order, 14)
  assert.equal(pack.servings.meal.at(-1).name, q.site.meal)
}
for (const p of pins) assert.equal(atPage(pages, p.id, p).target.sight, p.sight)
assert.deepEqual(JSON.parse(JSON.stringify(pack)), pack)
console.log(
  pages.length,
  'album pages,',
  specials.size,
  'kitchens, shifted and reversed fixtures OK',
)

for (const site of streets.filter((q) => q.venue)) {
  const venues = [{ uid: site.venue, front: [4, 11] }]
  assert.deepEqual(frontage(site, venues), [4, 11])
  assert.throws(() => frontage(site, []))
}

for (const pin of pins) {
  const a = streetStart(pin)
  assert(Math.hypot(a.x - pin.x, a.z - pin.z) < 44)
  assert(Math.cos(a.angle - Math.atan2(a.x - pin.x, a.z - pin.z)) > 0.97)
  assert.equal(streetStart({ ...pin, x: pin.x + 10 }).x, a.x + 10)
}
