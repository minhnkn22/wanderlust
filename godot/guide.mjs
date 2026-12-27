// What the guide tells along these three kilometres: data/guide.json, and its photographs. The stories and the pictures are the browser game's
// (src/builder/pacificStories.json, pacificPhotos.json): text of our own with its source, photographs under free licences with author and licence.
import { readFileSync, writeFileSync, copyFileSync, mkdirSync } from 'node:fs'
import { join } from 'node:path'
import assert from 'node:assert/strict'
const read = (file) => JSON.parse(readFileSync(new URL('../src/builder/' + file, import.meta.url)))
const stories = read('pacificStories.json'), photos = read('pacificPhotos.json')
// Which card, from which station, how far to each side, and which strip of its photograph, 0 at the top. The first is for everywhere else.
const PLACES = [['malibu'], ['highway', 16600, 450, 0.92], ['dunes', 15339, 260], ['pier', 17698, 150, 0.63], ['point', 17965, 110]]
// Nobody fishes here yet.
const without = [' Stop midway and press J to cast.']
const FREE = /^(CC BY(-SA)? [234]\.0|CC0|Public domain)$/

export const cards = PLACES.map(([id, s, radius, focus = 0.42]) => {
  const { title, where, story, photos: [photo], source } = stories.find((row) => row.id === id)
  const { author, license, file } = photos[photo]
  assert.match(license, FREE, photo + ' is not free to ship')
  return { id, s, radius, focus, kicker: where.toUpperCase(), title, story: without.reduce((text, part) => text.replace(part, ''), story), source, photo, credit: author + ' · ' + license, file }
})
assert(cards.every((card) => !/press [A-Z]\b/.test(card.story)), 'A story names a key that does nothing here')
export const credits = 'Photographs of the guide\n\n' + cards.map((card) => `${card.title}: ${card.credit}, ${card.file}, made smaller`).join('\n')

if (process.argv[1] === new URL(import.meta.url).pathname) {
  const to = join(process.argv[2], 'guide')
  mkdirSync(to, { recursive: true })
  writeFileSync(join(process.argv[2], 'guide.json'), JSON.stringify(cards))
  for (const { photo } of cards) copyFileSync(new URL('../src/assets/journey/' + photo + '.webp', import.meta.url), join(to, photo + '.webp.bin'))
  console.log('Guide', cards.length, 'cards')
}
