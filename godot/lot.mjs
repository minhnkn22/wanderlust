// The car park beside the pier (godot/regions/malibu_lot), for whatever has to make room for it: the bake, the road and the build.
import { createHash } from 'node:crypto'
import { readFileSync } from 'node:fs'

const bytes = readFileSync(new URL('./regions/malibu_lot/lot.json', import.meta.url))
const plan = JSON.parse(readFileSync(new URL('./regions/malibu_lot/plan.json', import.meta.url)))
const lot = JSON.parse(bytes)
// Where it begins and ends along the road, in stations.
const first = 17505
const along = plan.areas.flatMap((area) => area.outline.map(([s]) => s))
export const from = first + Math.min(...along)
export const to = first + Math.max(...along)
const line = JSON.parse(readFileSync(new URL('./regions/malibu_lot/line.json', import.meta.url)))
// Metres along the line and out from it toward the sea, as tools/streets/lot.py lays them.
const spot = ([s, d]) => {
  const i = Math.min(Math.floor(s), line.length - 2)
  const [a, b] = [line[i], line[i + 1]]
  const long = Math.hypot(b[0] - a[0], b[1] - a[1])
  const [x, z] = [(b[0] - a[0]) / long, (b[1] - a[1]) / long]
  return [a[0] + x * (s - i) + z * d, a[1] + z * (s - i) - x * d]
}
// The browser's road ends 6.4 m from its middle, the real one 12.6. What the browser has between them has to go as well, or highway.mjs would move its
// pavement onto the measured one.
const STRIP = [[9, 6.36], [212, 6.36], [212, 11.8], [172.85, 14.2], [9, 14.2]]
const strip = STRIP.flatMap(([s, d], i) => {
  const [t, e] = STRIP[(i + 1) % STRIP.length]
  const n = Math.max(1, Math.round(Math.hypot(t - s, e - d) / 4))
  return Array.from({ length: n }, (_, k) => spot([s + ((t - s) * k) / n, d + ((e - d) * k) / n]))
})
const bed = Array.from({ length: 102 }, (_, i) => Array.from({ length: 7 }, (_, k) => {
  const [x, z] = spot([9 + 2 * i, 6.36 + 1.3 * k])
  return [x, 0, z]
})).flat()
// For bake.js. Within `rings` nothing low may be drawn and the sand stays under the points of `floor`. Along the measured part, up to `whole` metres
// along `line`, whatever stands there goes as well, with the lamps that reach over the road from it. Further on lies the crossing, which stays.
export const clearing = {
  rings: [...lot.ground, strip],
  floor: lot.meshes.filter((mesh) => mesh.kind === 'ground').flatMap((mesh) => mesh.at).concat(bed),
  line,
  side: plan.side,
  whole: [from - first, 169],
  end: to - first,
  deep: 34.4,
}
// What the scenery was baked around. Another plan, line or limit is another car park.
export const id = createHash('sha256').update(bytes).update(JSON.stringify([from, to, clearing])).digest('hex').slice(0, 16)
