// The kerbs of the highway for Atum World's streets/kerb.gd: where the photograph has them painted and lowered (regions/malibu_kerbs), and lowered as well where this game has a way in or a
// garage. Its line has a point every six metres, where the road's own sides have theirs. highway.mjs takes the browser's slabs away wherever one of these runs lies.
import { readFileSync } from 'node:fs'
import { along } from '../src/drivePath.js'
import { markings, plan } from './highway.mjs'

const region = (name) => JSON.parse(readFileSync(new URL('./regions/' + name, import.meta.url)))
export const kerbs = region('malibu_kerbs/runs.json')
const read = region('malibu_kerbs/kerbs.json').sides
const NAMES = { left: 'sea', right: 'inland' }
export const STEP = 6
export const GUTTER = kerbs.gutter

// Within so many metres of a kerb of this game. `u` as in highway.mjs, + inland.
export const kerbed = (s, u, beyond = 0) => kerbs.runs[u < 0 ? 'left' : 'right'].some(([a, b]) => s > a - beyond && s < b + beyond)

const overlap = (a, b, c, d) => Math.min(b, d) - Math.max(a, c)

// Where cars go in: by the photograph, and into the yards of this game, some of which want more room than a real one.
export function ways() {
  const found = Object.fromEntries(Object.keys(NAMES).map((side) => [side, read[side].drops.map((row) => row.slice(0, 2))]))
  for (const { entrances } of region('malibu_yards/yards.json').yards) found.right.push(...entrances.map((row) => row.map((v) => v + markings.first)))
  return found
}

// The garages of the houses on the beach side, which are this game's own.
export function garages(place) {
  const { near, wide } = kerbs.garages
  return region('malibu_fronts/doors.json')
    .filter((door) => door.width > wide)
    .map((door) => ({ ...place(door.at[0], door.at[2]), width: door.width }))
    .filter(({ s, u }) => u < 0 && -u - plan.kerb < near && kerbed(s, u))
    .map(({ s, width }) => [s - width / 2, s + width / 2])
}

// A metre and a half with bumps at either end of each crossing.
const crossings = () => {
  const out = { left: [], right: [] }
  for (const { from: [a, u], to: [b, v] } of markings.ladders)
    for (const side of [-1, 1]) {
      const s = markings.first + a + ((b - a) * (side * plan.kerb - u)) / (v - u)
      out[side < 0 ? 'left' : 'right'].push([s - 0.75, s + 0.75, 'domes'])
    }
  return out
}

// Two that nearly touch are one.
const joined = (rows) => {
  const out = []
  for (const [a, b] of rows.sort((p, q) => p[0] - q[0])) {
    if (out.length && a - out.at(-1)[1] < kerbs.apart) out.at(-1)[1] = Math.max(out.at(-1)[1], b)
    else out.push([a, b])
  }
  return out
}

// Every stretch of a side's kerb over which cars go, those that nearly touch as one.
const driven = (side, cars, doors) => joined([...cars[side], ...(side === 'left' ? doors : [])])

export function lay(place) {
  const all = Object.values(kerbs.runs).flat(2)
  const [from, to] = [Math.min(...all), Math.max(...all)]
  const line = []
  for (let s = from; s <= to; s += STEP) {
    const { x, z } = along(s)
    line.push([+(x + 15000).toFixed(4), +(z + 3000).toFixed(4)])
  }
  // The engine measures along the line, whose chords are a little shorter than the road.
  const far = [0]
  line.slice(1).forEach((p, i) => far.push(far[i] + Math.hypot(p[0] - line[i][0], p[1] - line[i][1])))
  const at = (s) => {
    const t = Math.min(Math.max(s - from, 0), to - from) / STEP, i = Math.min(Math.floor(t), line.length - 2)
    return +(from + far[i] + (far[i + 1] - far[i]) * (t - i)).toFixed(3)
  }
  const cars = ways(), feet = crossings(), doors = garages(place)
  const sides = {}
  for (const side of Object.keys(NAMES)) {
    const runs = kerbs.runs[side]
    const within = ([a, b]) => runs.some(([c, d]) => a > c + 1 && b < d - 1)
    // Before the forecourt and beside the pier it comes down to the ground.
    const ends = kerbs.lowered[side].map((s) => [Math.max(s - 0.6, from), Math.min(s + 0.6, to)])
    const drops = [...driven(side, cars, doors).filter(within), ...feet[side].filter(within), ...ends].sort((a, b) => a[0] - b[0])
    sides[side] = {
      at: plan.kerb,
      runs: runs.map((run) => run.map(at)),
      drops: drops.map(([a, b, ...more]) => [at(a), at(b), ...more]),
      paint: read[side].paint.filter((run) => within([run.from, run.to])).map((run) => ({ ...run, from: at(run.from), to: at(run.to) })),
    }
  }
  return { line, first: from, style: kerbs.style, sides }
}

// Nobody stops where the kerb is red now, nor before a way in or a garage, whatever they did in the year of the photograph with the cars. Asks of a place along the road as in highway.mjs.
export function forbidden(place) {
  const cars = ways(), doors = garages(place)
  const never = Object.fromEntries(Object.keys(NAMES).map((side) => [side, [read[side].paint.filter((run) => run.colour === 'red').map((run) => [run.from, run.to]), driven(side, cars, doors)]]))
  return ({ s, side, long }) => {
    const own = Object.keys(NAMES).find((name) => NAMES[name] === side)
    if (!kerbed(s, own === 'left' ? -1 : 1)) return false
    return never[own].some((rows) => rows.some(([a, b]) => overlap(s - long / 2, s + long / 2, a, b) > kerbs.over))
  }
}
