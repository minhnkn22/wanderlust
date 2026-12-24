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
// For bake.js. Within `rings` nothing low may be drawn and the sand stays under the points of `floor`. Along the measured part, up to `whole` metres
// along `line`, whatever stands there goes as well, with the lamps that reach over the road from it. Further on lies the crossing, which stays.
export const clearing = {
  rings: lot.ground,
  floor: lot.meshes.filter((mesh) => mesh.kind === 'ground').flatMap((mesh) => mesh.at),
  line: JSON.parse(readFileSync(new URL('./regions/malibu_lot/line.json', import.meta.url))),
  side: plan.side,
  whole: [from - first, 169],
  end: to - first,
  deep: 34.4,
}
// What the scenery was baked around. Another plan, line or limit is another car park.
export const id = createHash('sha256').update(bytes).update(JSON.stringify([from, to, clearing])).digest('hex').slice(0, 16)
