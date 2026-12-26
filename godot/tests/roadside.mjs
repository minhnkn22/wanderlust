// What fronts.mjs leaves of the browser's sections around the measured houses: node godot/tests/roadside.mjs PROJECT
// Nothing hangs in the air where a house was, every house beside the road has its walls, and of the browser's trees none is left, nor half a one, where trees.mjs put the surveyed ones.
import { readFileSync, readdirSync } from 'node:fs'
import { join } from 'node:path'
import { pathToFileURL } from 'node:url'
import assert from 'node:assert/strict'
import { road, middle, PALM } from '../highway.mjs'
import { FROM, SIDES, TO, hills, soil, things, walls } from '../fronts.mjs'
import { TREE, read, surveyed } from '../trees.mjs'

const data = join(process.argv[2], 'data')
const { specs } = JSON.parse(readFileSync(join(data, 'world.json')))
const route = JSON.parse(readFileSync(join(data, 'route.json')))
const place = road(middle(14300, 19400))
const files = (rule) => readdirSync(data).filter((name) => rule.test(name)).map((name) => join(data, name))
const inland = ({ x, z }) => {
  const q = place(x, z)
  return q.s > FROM && q.s < TO && q.u > 8
}
const canopy = ({ material }) => specs[material].kind === 'canopy'

assert(soil(-0.4) === -0.4 && soil(-Infinity) === 0, 'ground below the road is ground')
const ground = hills(files(/^-?\d+_-?\d+\.glb\.bin$/), specs)
const plants = files(/^sector\d+\.glb\.bin$/).flatMap(things).filter((one) => canopy(one) && inland(one))
assert(plants.length > 300, 'their gardens are gone')
const floating = plants.filter(({ x, z, low }) => low[1] > soil(ground(x, z)) + 1.01)
assert.equal(floating.length, 0, floating.length + ' plants hang in the air, the first at ' + JSON.stringify(floating[0]))

const known = surveyed(JSON.parse(readFileSync(new URL('../regions/malibu_trees/survey.json', import.meta.url))))
const side = files(/^r\d+\.glb\.bin$/).flatMap(things)
const half = side.filter((one) => known(one.x, one.z) && one.high[1] > 2 && [PALM.trunk, PALM.crown].includes(specs[one.material].map))
assert.equal(half.length, 0, half.length + ' palms or halves of them beside the road')
const old = files(/^(r\d+|sector\d+|-?\d+_-?\d+)\.glb\.bin$/).flatMap(things).filter((one) => canopy(one) && one.high[1] - one.low[1] >= TREE && known(one.x, one.z))
assert.equal(old.length, 0, old.length + " of the browser's trees stand between the surveyed ones")

// The surveyed ones: beside every road, wall and stall, and as solid as they are thick.
const { sheet, trees } = read(pathToFileURL(join(data, 'trees') + '/'))
assert(trees.length > 12000 && trees.length === sheet.trees, trees.length + ' trees')
// Asked without the rule that took them out: no crown of the browser's anywhere has its middle in one of the surveyed.
const near = new Map()
for (const row of trees) {
  const key = Math.floor(row[0] / 16) + ' ' + Math.floor(row[1] / 16)
  near.set(key, [...(near.get(key) ?? []), row])
}
const beside = (x, z) => [-1, 0, 1].flatMap((i) => [-1, 0, 1].flatMap((j) => near.get(Math.floor(x / 16) + i + ' ' + (Math.floor(z / 16) + j)) ?? []))
const cards = files(/^(r\d+|sector\d+|-?\d+_-?\d+)\.glb\.bin$/).flatMap(things).filter((one) => canopy(one) && one.high[1] - one.low[1] >= TREE)
const twice = cards.filter((one) => beside(one.x, one.z).some(([x, z, high, broad]) => Math.hypot(x - one.x, z - one.z) < Math.max(broad / 2, high * 0.15)))
assert(cards.length > 100, 'the browser has no trees left anywhere, so this says nothing')
assert.equal(twice.length, 0, twice.length + ' trees of the browser stand in surveyed ones')

const homes = SIDES.flatMap(({ from }) => JSON.parse(readFileSync(new URL('houses.json', from))).houses).flatMap((one) => walls({ houses: [one] }).map((box) => [one.id, ...box]))
for (const [id, [a, , b], yaw, w, d] of homes)
  for (const [x, z] of trees) {
    const dx = x - a, dz = z - b, c = Math.cos(yaw), s = Math.sin(yaw)
    assert(!(Math.abs(dx * c - dz * s) < w && Math.abs(dx * s + dz * c) < d), `a tree in house ${id} at ${x.toFixed(0)}, ${z.toFixed(0)}`)
  }
const boxes = new Set(route.walls.map(([[x, , z]]) => x + ' ' + z))
let trunks = 0
for (const [x, z, high, broad, kind] of trees) {
  const { s, u } = place(x, z)
  assert(Number.isFinite(ground(x, z)), `a tree on nothing at ${x.toFixed(0)}, ${z.toFixed(0)}`)
  assert(high > 3 && high < 40 && broad >= 0 && broad < 30, `a tree ${high} m high and ${broad} broad`)
  if (s < FROM || s > TO) continue
  assert(Math.abs(u) > 15, 'a tree in the road at ' + s.toFixed(0))
  if (Math.abs(u) > 90 || sheet.kinds[kind] === 'laurel_sumac') continue
  assert(boxes.has(+x.toFixed(2) + ' ' + +z.toFixed(2)), 'a tree is air at ' + s.toFixed(0))
  trunks++
}
assert(trunks === route.trees && trunks > 1000, trunks + ' trunks beside the road, and the route has ' + route.trees)

// Every box with a corner nearer than 90 m belongs to a house one cannot walk into.
const { houses } = JSON.parse(readFileSync(join(data, 'hillside/houses.json')))
const there = new Set(route.walls.map((row) => JSON.stringify(row)))
let solid = 0
for (const one of houses) {
  const boxes = walls({ houses: [one] })
  const nearest = Math.min(...boxes.flatMap(([[x, , z], yaw, w, d]) => [[-w, -d], [w, -d], [w, d], [-w, d]].map(([a, b]) => place(x + a * Math.cos(yaw) + b * Math.sin(yaw), z - a * Math.sin(yaw) + b * Math.cos(yaw)).u)))
  if (nearest >= 90) continue
  solid++
  for (const row of boxes) assert(there.has(JSON.stringify(row)), 'house ' + one.id + ' is air')
}
assert(solid > 70, 'only ' + solid + ' houses beside the road')
console.log(`Fronts: ${plants.length} plants on the ground, ${trees.length} surveyed trees, ${trunks} of them solid, ${solid} solid houses`)
