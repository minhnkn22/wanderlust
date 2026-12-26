// The trees where a laser saw them: regions/malibu_trees. The browser planted its own by lot, up the hill and between its houses, and palms along the kerb. This takes those out of the baked
// sections, puts the surveyed ones into the game, and gives road.gd the trunks that one can walk or drive into. What is lower than a person stays: no survey tells it from the ground.
import { readFileSync, writeFileSync, readdirSync, copyFileSync, mkdirSync } from 'node:fs'
import { deflateSync, inflateSync } from 'node:zlib'
import { join } from 'node:path'
import assert from 'node:assert/strict'
import { road, middle, PALM } from './highway.mjs'
import { FROM, TO, sift } from './fronts.mjs'

const FROM_HERE = new URL('./regions/malibu_trees/', import.meta.url)
// Metres that a card of the browser's is high at least to be one of its trees and not a bush.
export const TREE = 2.6
// Numbers of a tree in trees.bin: x, z, height, breadth, kind, tone.
const ROW = 6

export function read(folder) {
  const sheet = JSON.parse(readFileSync(new URL('trees.json', folder)))
  const raw = inflateSync(readFileSync(new URL(sheet.file, folder)))
  assert.equal(raw.length, sheet.bytes, 'trees.bin is not what trees.json says')
  const rows = new Float32Array(raw.buffer.slice(raw.byteOffset, raw.byteOffset + raw.length))
  return { sheet, trees: Array.from({ length: rows.length / ROW }, (_, i) => rows.subarray(i * ROW, i * ROW + ROW)) }
}

// Which ground the survey knows: a rule for x, z. Trees of the browser beyond it stay, since nothing would stand there instead.
export function surveyed({ laser }, place) {
  const { at, step, size } = laser.grid
  return (x, z) => {
    if (x < at[0] || z < at[1] || x > at[0] + step * size[0] || z > at[1] + step * size[1]) return false
    const q = place(x, z)
    return Math.abs(q.u) < laser.reach && q.s > 14300 && q.s < 19300
  }
}

function within(ring, x, z) {
  let odd = false
  for (let i = 0, j = ring.length - 1; i < ring.length; j = i++) {
    const [ax, az] = ring[i], [bx, bz] = ring[j]
    if (az > z !== bz > z && x < ((bx - ax) * (z - az)) / (bz - az) + ax) odd = !odd
  }
  return odd
}

export function plant(data) {
  const file = join(data, 'route.json')
  const route = JSON.parse(readFileSync(file))
  assert(route.fronts, 'The houses come first: they say where no tree can stand')
  assert(!route.trees, 'These trees stand there already')
  const survey = JSON.parse(readFileSync(new URL('survey.json', FROM_HERE)))
  const place = road(middle(14300, 19400)), known = surveyed(survey, place)
  const { specs } = JSON.parse(readFileSync(join(data, 'world.json')))
  const lot = JSON.parse(readFileSync(join(data, 'lot.json')))
  const cells = new Map()
  for (const [[x, , z], yaw, w, d] of route.walls) {
    const r = Math.hypot(w, d) + 1
    for (let i = Math.floor((x - r) / 32); i <= Math.floor((x + r) / 32); i++) cells.set(i, [...(cells.get(i) ?? []), [x, z, Math.cos(yaw), Math.sin(yaw), w, d]])
  }
  const built = (x, z, more) => (cells.get(Math.floor(x / 32)) ?? []).some(([a, b, c, s, w, d]) => {
    const dx = x - a, dz = z - b
    return Math.abs(dx * c - dz * s) < w + more && Math.abs(dx * s + dz * c) < d + more
  })
  const { shop } = route.destinations, { home } = route
  // The game's own places are not the real ones: a forecourt, the house one lives in, the boards of the pier and the car park.
  const ours = (x, z) => {
    const q = place(x, z)
    if (Math.abs(q.s - shop.s) < 20 && q.u > 0 && q.u < 34) return true
    if (Math.abs(q.s - home.s) < 11 && q.u < -8 && q.u > -48) return true
    const dx = x - route.deck.origin[0], dz = z - route.deck.origin[2], c = Math.cos(route.deck.yaw), s = Math.sin(route.deck.yaw)
    if (dx * s + dz * c > -9 && Math.abs(dx * c - dz * s) < 13) return true
    return lot.drive.some((ring) => within(ring, x, z)) || lot.stalls.some(({ at }) => at && Math.hypot(at[0] - x, at.at(-1) - z) < 3)
  }

  const gone = { trees: 0, palms: 0 }
  for (const name of readdirSync(data)) {
    const side = /^r\d+\.glb\.bin$/.test(name)
    if (!side && !/^(sector\d+|-?\d+_-?\d+)\.glb\.bin$/.test(name)) continue
    sift(join(data, name), ({ x, z, low, high, material }) => {
      const spec = specs[material], palm = side && (spec.map === PALM.trunk || spec.map === PALM.crown) && high[1] > 2
      if (!palm && (spec.kind !== 'canopy' || high[1] - low[1] < TREE)) return true
      if (!known(x, z)) return true
      gone[palm ? 'palms' : 'trees']++
      return false
    })
  }

  const { sheet, trees } = read(FROM_HERE)
  const stay = trees.filter(([x, z]) => !built(x, z, 0.5) && !ours(x, z))
  const rows = Float32Array.from(stay.flatMap((row) => [...row]))
  const to = join(data, 'trees')
  mkdirSync(join(to, 'plants'), { recursive: true })
  writeFileSync(join(to, 'trees.bin'), deflateSync(Buffer.from(rows.buffer), { level: 9 }))
  writeFileSync(join(to, 'trees.json'), JSON.stringify({ ...sheet, trees: stay.length, bytes: rows.byteLength }) + '\n')
  for (const one of ['ground.json', 'ground.bin']) copyFileSync(new URL(one, FROM_HERE), join(to, one))
  const plants = new URL('./plants/', FROM_HERE)
  for (const one of readdirSync(plants)) if (!one.endsWith('.md')) copyFileSync(new URL(one, plants), join(to, 'plants', one))
  // Nobody gets further up the hill than 90 m. A shrub is no trunk: one pushes past it.
  let trunks = 0
  for (const [x, z, high, , kind] of stay) {
    const { s, u } = place(x, z)
    if (s < FROM || s > TO || Math.abs(u) > 90 || sheet.kinds[kind] === 'laurel_sumac') continue
    const r = +Math.min(0.14 + 0.014 * high, 0.45).toFixed(2)
    route.walls.push([[+x.toFixed(2), 0, +z.toFixed(2)], 0, r, r])
    trunks++
  }
  route.trees = trunks
  writeFileSync(file, JSON.stringify(route))
  assert(gone.trees > 1000 && gone.palms > 100, 'The baked trees changed: ' + JSON.stringify(gone))
  console.log('Trees', stay.length, 'of', trees.length, 'surveyed ones,', trunks, 'trunks beside the road, in place of', JSON.stringify(gone))
}

if (process.argv[1]?.endsWith('/trees.mjs')) plant(process.argv[2])
