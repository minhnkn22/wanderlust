// The trees where a laser saw them: regions/malibu_trees. The browser planted its own by lot, up the hill and between its houses, and palms along the kerb. This takes those out of the baked
// sections, puts the surveyed ones into the game, and gives road.gd the trunks that one can walk or drive into. What is lower than a person stays: no survey tells it from the ground.
import { readFileSync, writeFileSync, readdirSync, copyFileSync, mkdirSync } from 'node:fs'
import { deflateSync, inflateSync } from 'node:zlib'
import { join } from 'node:path'
import assert from 'node:assert/strict'
import { road, middle, PALM } from './highway.mjs'
import { FROM, SIDES, TO, hills, paved, sift, walls, within } from './fronts.mjs'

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

// Which ground the survey knows: a rule for x, z. Beyond it the browser's trees stay, since nothing would stand there instead. canopy.py asks for squares of 200 m that come near the road, squares().
export function surveyed({ laser }) {
  const { at, step, size } = laser.grid, n = Math.round(200 / step)
  const { line } = JSON.parse(readFileSync(new URL('./regions/malibu_highway/plan.json', import.meta.url)))
  const points = line.slice(1).flatMap(([x, z], i) => {
    const [a, b] = line[i], many = Math.max(Math.trunc(Math.hypot(x - a, z - b) / 5), 1)
    return Array.from({ length: many + 1 }, (_, k) => [a + ((x - a) * k) / many, b + ((z - b) * k) / many])
  })
  const seen = new Set()
  for (let j = 0; j * n < size[1]; j++)
    for (let i = 0; i * n < size[0]; i++) {
      const x0 = at[0] + i * n * step, z0 = at[1] + j * n * step
      const x1 = x0 + (Math.min(n, size[0] - i * n) - 1) * step, z1 = z0 + (Math.min(n, size[1] - j * n) - 1) * step
      const clip = (v, low, high) => Math.min(Math.max(v, low), high)
      if (points.some(([x, z]) => Math.hypot(x - clip(x, x0, x1), z - clip(z, z0, z1)) <= laser.reach)) seen.add(i + ' ' + j)
    }
  return (x, z) => {
    const i = Math.round((x - at[0]) / step), j = Math.round((z - at[1]) / step)
    return i >= 0 && j >= 0 && i < size[0] && j < size[1] && seen.has(Math.floor(i / n) + ' ' + Math.floor(j / n))
  }
}

export function plant(data) {
  const file = join(data, 'route.json')
  const route = JSON.parse(readFileSync(file))
  assert(route.fronts, 'The houses come first: they say where no tree can stand')
  assert(!route.trees, 'These trees stand there already')
  const survey = JSON.parse(readFileSync(new URL('survey.json', FROM_HERE)))
  const place = road(middle(14300, 19400)), known = surveyed(survey)
  const { specs } = JSON.parse(readFileSync(join(data, 'world.json')))
  const lot = JSON.parse(readFileSync(join(data, 'lot.json')))
  const cells = new Map()
  // Houses far up the hill are no walls to anybody, and no tree stands in one all the same.
  const houses = SIDES.flatMap(({ from }) => walls(JSON.parse(readFileSync(new URL('houses.json', from)))))
  // A palm may rise out of a hedge. What is no higher than one is the hedge: malibu_trees/make.py left it out.
  const { hedges } = JSON.parse(readFileSync(new URL('./regions/malibu_fronts/houses.json', import.meta.url)))
  const clipped = new Set(walls({ houses: [], hedges }).map(String))
  for (const wall of [...route.walls, ...houses]) {
    if (clipped.has(String(wall))) continue
    const [[x, , z], yaw, w, d] = wall
    const r = Math.hypot(w, d) + 1
    for (let i = Math.floor((x - r) / 32); i <= Math.floor((x + r) / 32); i++) cells.set(i, [...(cells.get(i) ?? []), [x, z, Math.cos(yaw), Math.sin(yaw), w, d]])
  }
  const built = (x, z, more) => (cells.get(Math.floor(x / 32)) ?? []).some(([a, b, c, s, w, d]) => {
    const dx = x - a, dz = z - b
    return Math.abs(dx * c - dz * s) < w + more && Math.abs(dx * s + dz * c) < d + more
  })
  const { shop } = route.destinations, { home } = route, gate = route.destinations[home.parking]
  // The game's own places are not the real ones: a forecourt, the house one lives in, the boards of the pier and the car park.
  const ours = (x, z) => {
    const q = place(x, z)
    if (Math.abs(q.s - shop.s) < 20 && q.u > 0 && q.u < 34) return true
    if (Math.abs(q.s - home.s) < 11 && q.u < -8 && q.u > -48) return true
    // The way to it from where the car stands.
    if (q.s > Math.min(home.s, gate.s) - 5 && q.s < Math.max(home.s, gate.s) + 5 && q.u < -8 && q.u > -27) return true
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
      // Half a crown further as well, or two would stand in one another at the border.
      if (![-6, 0, 6].some((a) => [-6, 0, 6].some((b) => known(x + a, z + b)))) return true
      gone[palm ? 'palms' : 'trees']++
      return false
    })
  }

  const { sheet, trees } = read(FROM_HERE)
  // The big ones in the yards stand in pits that were left for them. A shrub there would grow through the tar.
  const yard = paved(), shrub = sheet.kinds.indexOf('laurel_sumac')
  // At the back of the hill the drawn ground ends, and a tree would stand on nothing.
  const ground = hills(readdirSync(data).filter((name) => /^-?\d+_-?\d+\.glb\.bin$/.test(name)).map((name) => join(data, name)), specs)
  const stay = trees.filter(([x, z, , , kind]) => known(x, z) && Number.isFinite(ground(x, z)) && !built(x, z, 0.5) && !ours(x, z) && !(kind === shrub && yard(x, z, 0.8)))
  const rows = Float32Array.from(stay.flatMap((row) => [...row]))
  const to = join(data, 'trees')
  mkdirSync(join(to, 'plants'), { recursive: true })
  writeFileSync(join(to, 'trees.bin'), deflateSync(Buffer.from(rows.buffer), { level: 9 }))
  writeFileSync(join(to, 'trees.json'), JSON.stringify({ ...sheet, trees: stay.length, bytes: rows.byteLength }) + '\n')
  for (const one of ['ground.json', 'ground.bin']) copyFileSync(new URL(one, FROM_HERE), join(to, one))
  const plants = new URL('./plants/', FROM_HERE)
  for (const one of readdirSync(plants)) if (!one.endsWith('.md')) copyFileSync(new URL(one, plants), join(to, 'plants', one))
  // And what a hedge is drawn with: hedges.gd.
  const clippings = new URL('./regions/malibu_hedges/plants/', import.meta.url)
  mkdirSync(join(to, 'hedges'), { recursive: true })
  for (const one of readdirSync(clippings)) if (!one.endsWith('.md')) copyFileSync(new URL(one, clippings), join(to, 'hedges', one))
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
