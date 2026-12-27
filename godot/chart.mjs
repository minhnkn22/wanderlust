// The map in the corner: data/chart.json, in the game's metres east and south. Drawn by Atum World's interface/chart.gd.
//   route   the middle of the highway every 10 m, from `from` on: beyond the ends of the built road too, so that it does not stop on the map
//   water   where the browser's surveyed shore has the sea, and past that survey in a straight line   sand  its edge
//   blocks  the measured houses of regions/malibu_fronts and malibu_hillside
//   roads, green   streets, paths and parks of OpenStreetMap, from the browser's own map (src/data/streets.json, see DATA.md)
import { readFileSync, writeFileSync } from 'node:fs'
import { join } from 'node:path'
import assert from 'node:assert/strict'
import { along } from '../src/drivePath.js'
import { unpack } from '../src/unpack.js'
import { SIDES } from './fronts.mjs'

const data = process.argv[2]
const origin = [-15000, -3000]
const round = (p) => p.map((v) => +v.toFixed(1))
const from = 11000, to = 22000, step = 10
const route = []
for (let s = from; s <= to; s += step) {
  const { x, z } = along(s)
  route.push(round([x - origin[0], z - origin[1]]))
}
// The survey counts metres from the shore, more than 127 in the water, on a grid of 4 m. In each column the shore is the first dry point seen from the sea.
const tide = unpack('data:,' + readFileSync('src/assets/tide.bin').toString('base64'))
const [wide, deep] = [1621, 471]
assert.equal(tide.length, wide * deep)
const shore = []
for (let i = 0; i < wide; i += 3) {
  let j = deep - 1
  while (j > 0 && tide[i + wide * j] > 127) j--
  if (j === deep - 1) continue
  const wet = tide[i + wide * (j + 1)] - 127, dry = 127 - tide[i + wide * j]
  shore.push(round([i * 4 - 19000 - origin[0], (j + dry / (wet + dry)) * 4 - 3980 - origin[1]]))
}
assert(shore.length > 400, 'No shore in the survey')
// Beyond it the sea keeps its last distance from the road.
const beyond = (end, points) => {
  const near = route.reduce((a, b) => (Math.hypot(b[0] - end[0], b[1] - end[1]) < Math.hypot(a[0] - end[0], a[1] - end[1]) ? b : a))
  return points.map((p) => round([p[0] + end[0] - near[0], p[1] + end[1] - near[1]]))
}
const west = beyond(shore[0], route.filter((p) => p[0] < shore[0][0]).sort((a, b) => a[0] - b[0])).filter((p) => p[0] < shore[0][0])
const last = shore.at(-1)
const east = beyond(last, route.filter((p) => p[0] > last[0]).sort((a, b) => a[0] - b[0])).filter((p) => p[0] > last[0])
const edge = [...west, ...shore, ...east]
const south = Math.max(...edge.map((p) => p[1])) + 4000
const water = [...edge, [edge.at(-1)[0] + 3000, edge.at(-1)[1]], [edge.at(-1)[0] + 3000, south], [edge[0][0] - 3000, south], [edge[0][0] - 3000, edge[0][1]]]
const blocks = []
for (const { from: folder } of SIDES)
  for (const { at, yaw, parts } of JSON.parse(readFileSync(new URL('houses.json', folder))).houses) {
    const c = Math.cos(yaw), s = Math.sin(yaw)
    for (const { box: [x0, z0, x1, z1] } of parts)
      blocks.push([[x0, z0], [x1, z0], [x1, z1], [x0, z1]].map(([x, z]) => round([at[0] + x * c + z * s, at[1] - x * s + z * c])))
  }
const roads = [], green = []
for (const [left, top, right, bottom, kind, name, line] of JSON.parse(readFileSync('src/data/streets.json'))) {
  // A row with a name is only where the name is written.
  if (name || right - origin[0] < route.at(-1)[0] || left - origin[0] > route[0][0]) continue
  const points = []
  for (let i = 0; i < line.length; i += 2) points.push(round([line[i] - origin[0], line[i + 1] - origin[1]]))
  if (kind) roads.push([kind * 2.8, points])
  else green.push(points)
}
writeFileSync(join(data, 'chart.json'), JSON.stringify({ from, step, route, water, sand: edge, blocks, roads, green }))
console.log('Chart', route.length, 'of the road,', edge.length, 'of the shore,', blocks.length, 'blocks,', roads.length, 'streets')
