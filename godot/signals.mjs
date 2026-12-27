// Traffic lights, street lamps and who stops where, out of regions/malibu_highway/lights.json: rows for the engine's signals.gd, and posts that nobody walks or
// drives through. Stations along the road and metres from its middle, + inland, as everywhere in here. And away with what the browser has in their stead.
import { readFileSync } from 'node:fs'
import assert from 'node:assert/strict'

const lights = JSON.parse(readFileSync(new URL('./regions/malibu_highway/lights.json', import.meta.url)))
const standard = JSON.parse(readFileSync(new URL('./malibu/addons/anka_world/streets/signal_standards.json', import.meta.url))).caltrans
const OUT = { sea: -1, hill: 1 }
// Where people wait and what a post with a button of its own has.
const WAIT = 0.9, POST = 1.6

// An open road has neither lights nor crossings, whatever stands there in truth. What was measured stays in the file.
export const flows = !!lights.open

export function fixtures(kerb) {
  const { first } = lights
  const masts = (flows ? [] : lights.masts).map(({ side, at: [s, u], ...row }) => ({ ...row, side: OUT[side], s: first + s, u: OUT[side] * u }))
  const crossings = (flows ? [] : lights.crossings).map(({ id, sea, hill, stops, warns }) => {
    // Up the coast one drives on the hill's side.
    const ends = { sea: first + sea, hill: first + hill }
    for (const side of ['sea', 'hill']) {
      // Whoever stands at the kerb finds the button on the mast, if one is near, or on a post beside the stripes.
      const near = masts.find((row) => row.id === id && row.side === OUT[side] && Math.abs(row.s - ends[side]) < 5)
      const row = near ?? { id, side: OUT[side], s: ends[side] + OUT[side] * 2.3, u: OUT[side] * (kerb + POST), added: true }
      if (!near) masts.push(row)
      if (!warns) row.walk = [0]
      // On the side towards the stripes. The mast's left is where the traffic comes from that it is for.
      row.button = (row.s - ends[side]) * OUT[side] > 0 ? 90 : -90
    }
    for (const row of masts) if (row.id === id && row.heads) row.beside = [0]
    return { id, warns: !!warns, s: (ends.sea + ends.hill) / 2, stops: stops.map((s) => first + s), sides: ['hill', 'sea'].map((side) => [ends[side], OUT[side] * (kerb + WAIT)]) }
  })
  const lamps = []
  for (const [guess, rows] of [[false, lights.lamps], [true, lights.lamps['beyond the photograph']]])
    for (const side of ['sea', 'hill'])
      for (const row of rows[side]) {
        const [s, arm] = Array.isArray(row) ? row : [row, lights.arms[side]]
        lamps.push({ s: first + s, u: OUT[side] * lights.poles[side], side: OUT[side], arm, ...(guess && { guess }) })
      }
  const round = (row) => Object.fromEntries(Object.entries(row).map(([k, v]) => [k, typeof v === 'number' ? +v.toFixed(3) : v]))
  const thick = (row) => ('arm' in row ? standard.mast.foot : standard.post.foot) / 2
  const posts = [
    ...masts.map((row) => ({ station: row.s, offset: row.u, radius: thick(row), top: 'arm' in row ? standard.mast.high : standard.post.high })),
    ...lamps.map((row) => ({ station: row.s, offset: row.u, radius: standard.lamp_post.foot, top: 9 })),
  ].map(round)
  for (const { offset } of posts) assert(Math.abs(offset) > kerb + 0.4, 'A post in the road')
  return { speed: lights.speed, crossings, masts: masts.map(round), lamps: lamps.map(round), posts }
}

// The browser's lamps stand every 96 metres, and it has one traffic light, at the pier. Both are of several pieces in a plain colour. What belongs to them goes.
export function toys(pieces, light, count) {
  const wide = (p) => Math.hypot(p.high[0] - p.low[0], p.high[2] - p.low[2])
  const pole = (p) => p.low[1] > -0.3 && p.low[1] < 0.2 && wide(p) < 0.35 && Math.abs(p.u) > 6.5 && Math.abs(p.u) < 9.2
  const lamps = pieces.filter((p) => pole(p) && Math.abs(p.high[1] - 6.8) < 0.12 && !p.picture)
  const signal = (p) => Math.abs(p.s - light) < 1 && Math.abs(p.u) < 7.6
  for (const p of pieces) {
    const lamp = lamps.find((post) => Math.sign(post.u) === Math.sign(p.u) && Math.hypot(post.middle[0] - p.middle[0], post.middle[2] - p.middle[2]) < 3.4 && Math.abs(p.s - post.s) < 1.2 && Math.abs(p.u) < Math.abs(post.u) + 0.2)
    const part = p === lamp || (lamp && !p.picture && (p.high[1] > 6 || wide(p) < 0.45) && p.low[1] > 0.8 && wide(p) < 3)
    const head = signal(p) && ((pole(p) && p.high[1] > 5.8) || p.low[1] > 4.5)
    // A lamp's light, a flat picture on the ground.
    const pool = p.glows && p.high[1] < 0.2 && wide(p) > 30 && p.points.length === 4
    if (!part && !head && !pool) continue
    p.gone = true
    p.more = 0
    count[pool ? 'pools' : head ? 'light' : 'lamps']++
  }
  return lamps.length
}
