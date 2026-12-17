import assert from 'node:assert/strict'
import { worldAt, localAt } from '../src/boarding.js'
import { wharfSections } from '../src/builder/wharf.js'
import { waterfronts } from '../src/waterfronts.js'
import { paintTown, blocksInView } from '../src/townChart.js'
import { plazaGardenSeats } from '../src/builder/gardenSeats.js'

// A canvas recording at logical phone resolution. Keep map geometry in
// metres and text in logical pixels after undoing camera yaw and zoom.
function chart(site, point, angle, scale, day) {
  const w = 340,
    h = 490,
    cx = w * 0.5,
    cy = h * 0.58
  const view = {
    x: point.x,
    z: point.z,
    w,
    h,
    cx,
    cy,
    scale,
    day,
    angle,
    reach: Math.hypot(cx, cy) / scale + 30,
  }
  const text = [],
    paths = [],
    stack = []
  let line = [],
    dash = [],
    transform
  const recorder = new Proxy(
    {},
    {
      get:
        (_, key) =>
        (...args) => {
          for (const n of args)
            if (typeof n === 'number') assert(Number.isFinite(n))
          if (key === 'save') stack.push({ dash, transform })
          if (key === 'restore') ({ dash, transform } = stack.pop())
          if (key === 'beginPath') line = []
          if (key === 'lineTo') line.push(args)
          if (key === 'setLineDash') dash = args[0]
          if (key === 'stroke') paths.push({ dash, line })
          if (key === 'transform') transform = args
          if (key === 'fillText') {
            const [label, u, v, width] = args
            text.push(label)
            if (label !== site.name && label !== 'Footpath') return
            assert(Math.abs(u) >= width * 0.5 + 31 || Math.abs(v) >= 36)
            assert(
              Math.abs(u) + width * 0.5 < w / 2 &&
                cy + v > 12 &&
                cy + v < h - 12,
            )
            assert.deepEqual(transform, [
              Math.cos(angle) / scale,
              -Math.sin(angle) / scale,
              Math.sin(angle) / scale,
              Math.cos(angle) / scale,
              point.x,
              point.z,
            ])
          }
        },
    },
  )
  paintTown(recorder, view)
  assert.equal(stack.length, 0)
  assert.deepEqual(dash, [])
  return { paths, text, view }
}

let checks = 0,
  seats = 0
for (const site of waterfronts) {
  // Dotted walks should clear lamps, the letters and bed corners at the
  // player's width. Sample at most 20 cm apart along every link.
  for (let i = 1; i < site.walk.length; i++) {
    const a = site.walk[i - 1],
      b = site.walk[i]
    const count = Math.ceil(Math.hypot(a.x - b.x, a.z - b.z) / 0.2)
    for (let j = 0; j <= count; j++) {
      const t = j / count
      const p = { x: a.x + (b.x - a.x) * t, z: a.z + (b.z - a.z) * t }
      assert(site.at(p)?.pass(0.34), site.name + ' blocked at segment ' + i)
    }
  }
  for (const lamp of site.lamps)
    for (const garden of site.gardens) {
      const [x, z] = localAt(garden, worldAt(site.street, lamp.x, lamp.z))
      assert(
        Math.abs(x) > garden.width * 0.5 + 0.21 ||
          Math.abs(z) > garden.length * 0.5 + 0.21,
      )
    }
  const sections = wharfSections(site.spec)
  const tip = site.walk.at(-1)
  const foot = site.walk[1]
  const mid = worldAt(site.deck, 0, site.spec.length / 2)
  for (const day of [false, true])
    for (const angle of [-2.75, -1.6, 0, 0.52, 1.8, Math.PI]) {
      for (const scale of [0.12, 0.7, 3.4, 7.2]) {
        for (const point of [mid, site.deck, tip]) {
          const { text, paths, view } = chart(site, point, angle, scale, day)
          assert(text.includes(site.name))
          if (point === tip && scale >= 3.4)
            assert.deepEqual(blocksInView(view), {
              lots: [],
              edges: [],
              nodes: [],
            })
          const footprint = paths.find(
            (v) => v.line.length === 2 * sections.length,
          ).line
          for (const [i, { width, z, offset = 0 }] of sections.entries()) {
            const [off, d] = localAt(site.deck, {
              x: footprint[i][0],
              z: footprint[i][1],
            })
            assert(
              Math.abs(width / 2 + offset - off) < 1e-6 &&
                Math.abs(z - d) < 1e-6,
            )
          }
          const walk = paths.find((v) => v.dash.length)
          assert.deepEqual(
            walk.line,
            site.walk.map((p) => [p.x, p.z]),
          )
          checks++
        }
        const { text } = chart(site, foot, angle, scale, day)
        if (scale >= 0.7) assert(text.includes('Footpath'))
        checks++
      }
    }
  assert.equal(chart(site, tip, 0, 0.006, true).paths.length, 0)
  for (const garden of site.gardens)
    for (const seat of plazaGardenSeats(garden)) {
      const p = worldAt(garden, seat.x, seat.z)
      const entry = worldAt(garden, seat.x - Math.sin(seat.angle), seat.z)
      const hit = site.at(entry)
      assert(hit?.pass(0.34))
      const target = hit.seat()
      assert(target && Math.hypot(target.x - p.x, target.z - p.z) < 0.001)
      seats++
    }
}
assert(checks > 0 && seats > 0)
console.log(checks, 'phone views,', seats, 'bench approaches')
