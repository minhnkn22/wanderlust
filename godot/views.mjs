import { readFileSync, writeFileSync } from 'node:fs'
import { along } from '../src/drivePath.js'
import { worldAt } from '../src/boarding.js'
import { join } from 'node:path'
import { out, plan } from './highway.mjs'
const shots = (dir) =>
  JSON.parse(readFileSync('records/runs/' + dir + '/after/views.json'))
const [shop, beach] = [shots('malibu/roadside'), shots('malibu-shore')]
const xyz = ([x, y, z]) => [x + 15000, y, z + 3000]
const approach = along(15428),
  shopPoint = along(15444)
const placed = (q, x, z) => {
  const p = worldAt(q, x, z)
  return xyz([p.x, 0, p.z])
}
// The browser's views of the forecourt, which stands further inland here, and from its lane, which lies further out.
const moved = (at, by) => [at[0] + Math.cos(shopPoint.angle) * by, at[1], at[2] - Math.sin(shopPoint.angle) * by]
const inland = (view) => ({ ...view, eye: moved(view.eye, out), ...(view.aim && { aim: moved(view.aim, out) }), ...(view.car && { car: moved(view.car, out) }) })
const views = [
  {
    id: 'forecourt',
    preset: 2,
    eye: [923, 2.45, -38],
    aim: [912, 1.7, -68],
    fov: 60,
    hour: 14,
    car: [909.99, 0, -61.17],
    heading: 1.344,
  },
  {
    id: 'front',
    preset: 2,
    eye: [921, 1.72, -57],
    aim: [912, 1.6, -68],
    fov: 64,
    hour: 17.6,
    car: [909.99, 0, -61.17],
    heading: 1.344,
  },
]
for (const [id, source] of Object.entries(shop)) {
  if (!id.startsWith('15444-') || source.mode !== 0) continue
  views.push({
    id,
    preset: source.walk ? 2 : 1,
    eye: moved(xyz(source.eye), source.walk ? out : plan.main - 4.37),
    angle: source.angle.slice(0, 3),
    hour: Number(id.split('-')[1]),
    fov: source.fov,
    car: source.walk ? placed(shopPoint, 8.45 + out, -5) : placed(approach, plan.main, 0),
    heading: approach.angle,
  })
}
views.push(
  { id: 'wheel', preset: 1, hour: 8 },
  {
    id: 'charger',
    preset: 2,
    hour: 16,
    charging: true,
    eye: [915.5, 1.5, -65.8],
    aim: [912, 0.97, -61.5],
    fov: 62,
  },
  {
    id: 'inside',
    preset: 2,
    hour: 14,
    eye: [911.55, 1.58, -69.1],
    aim: [912.23, 1.34, -73.6],
    fov: 68,
  },
  { id: 'coast', preset: 3, hour: 14.4 },
  { id: 'boardwalk', preset: 4, hour: 16 },
  { id: 'bench', preset: 5, hour: 17.5 },
  { id: 'rain', preset: 3, hour: 14, rain: 1 },
)
for (const id of ['pier', 'carbon']) {
  const source = beach[id]
  views.push({
    id,
    preset: id === 'pier' ? 4 : 2,
    eye: xyz(source.eye),
    aim: xyz(source.aim),
    hour: source.hour,
    time: source.time,
    fov: 54,
  })
}
writeFileSync(join(process.argv[2], 'views.json'), JSON.stringify(views.map((view) => (['forecourt', 'front', 'charger', 'inside'].includes(view.id) ? inland(view) : view))))
