// What fronts.mjs leaves of the browser's sections around the measured houses: node godot/tests/roadside.mjs PROJECT
// Nothing hangs in the air where a house was, no palm lost its crown and no crown its trunk, and every house beside the road has its walls.
import { readFileSync, readdirSync } from 'node:fs'
import { join } from 'node:path'
import assert from 'node:assert/strict'
import { road, middle, PALM } from '../highway.mjs'
import { FROM, TO, hills, soil, things, walls } from '../fronts.mjs'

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

const side = files(/^r\d+\.glb\.bin$/).flatMap(things).filter(({ x, z }) => ((q) => q.s > FROM && q.s < TO)(place(x, z)))
const long = ({ low, high }) => Math.hypot(high[0] - low[0], high[2] - low[2])
const trunks = side.filter((one) => one.low[1] < 1 && one.high[1] > 4 && long(one) < 4)
const palms = trunks.filter(({ material }) => specs[material].map === PALM.trunk)
const crowns = side.filter((one) => one.low[1] > 3 && one.corners > 400 && specs[one.material].map === PALM.crown)
// Between the middle of a crown and the top of a trunk.
const far = (crown, palm) => Math.hypot(crown.x - palm.top[0], crown.z - palm.top[2])
assert(palms.length > 60 && crowns.length === palms.length, `${palms.length} palms and ${crowns.length} crowns`)
for (const one of crowns) assert(palms.some((palm) => far(one, palm) < 1), 'a crown without a palm at ' + place(one.x, one.z).s.toFixed(0))
for (const one of palms) assert(crowns.some((crown) => far(crown, one) < 1), 'a palm without a crown at ' + place(one.x, one.z).s.toFixed(0))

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
console.log(`Fronts: ${plants.length} plants on the ground, ${palms.length} whole palms, ${solid} solid houses`)
