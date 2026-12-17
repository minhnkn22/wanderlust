import { readFileSync, writeFileSync } from 'node:fs'
import { registeredRoute } from './registeredRoute.mjs'
import { ridge } from '../src/highland.js'
// Preserve the independent broad survey's peak column and integer indices.
const points = registeredRoute()
let i = 1
const log = 'lab/mileposts.csv'
const rows = readFileSync(log, 'utf8')
  .trim()
  .split('\n')
  .map((row, j) => {
    if (!j) return row
    const [mile, d, , , , peak] = row.split(',')
    const s = mile * 1609.344
    while (points[i][2] < s) i++
    const a = points[i - 1],
      b = points[i],
      t = (s - a[2]) / (b[2] - a[2])
    return [
      mile,
      d,
      ...[3, 4].map((k) => (a[k] + (b[k] - a[k]) * t).toFixed(6)),
      ridge.height(s).toFixed(1),
      peak,
    ].join(',')
  })
writeFileSync(log, rows.join('\n') + '\n')
