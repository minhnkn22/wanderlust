// A steady hill must look steady, whatever the speed or the frame times: the
// car may not ride up and down against the road as late frames come and go.
import assert from 'node:assert/strict'
import { suspension } from '../src/suspension.js'
const wheels = () =>
  [-1, 1].flatMap((x) =>
    [-1.45, 1.45].map((z) => ({ position: { x: x * 0.82, y: 0.35, z } })),
  )
// The steepest part of the California Incline, as a plain plane and turned.
for (const [gx, gz] of [
  [0, 0.08],
  [0.05, -0.06],
])
  for (const speed of [8, 24, 54])
    for (const direction of [0, Math.PI, 1.1]) {
      const road = (x, z) => x * gx + z * gz
      const settle = suspension(wheels())
      let x = 0,
        z = 0,
        worst = 0,
        pitch = 0,
        seed = 7
      for (let i = 0; i < 600; i++) {
        seed = (seed * 16807) % 2147483647
        const dt = (seed % 5 ? 1 / 60 : 1 / 30) + ((seed % 97) - 48) / 48000
        x -= Math.sin(direction) * speed * dt
        z -= Math.cos(direction) * speed * dt
        const body = settle({ x, z, angle: direction }, road, 1, dt)
        if (i < 120) continue
        worst = Math.max(worst, Math.abs(body.y - road(x, z)))
        const grade = -gx * Math.sin(direction) - gz * Math.cos(direction)
        pitch = Math.max(pitch, Math.abs(body.pitch - Math.atan(grade)))
      }
      assert(worst < 0.002, `body leaves a steady hill by ${worst} m at ${speed} m/s`)
      assert(pitch < 0.001, `body pitches ${pitch} rad on a steady hill at ${speed} m/s`)
    }
// A kerb is still taken up by the springs, not passed straight to the body.
{
  const settle = suspension(wheels())
  let z = 2,
    first
  const trace = []
  for (let i = 0; i < 240; i++) {
    z -= 5 / 60
    trace.push(settle({ x: 0, z, angle: 0 }, (_, v) => (v < 0 ? 0.1 : 0), 1, 1 / 60).y)
  }
  const steps = trace.map((y, i) => y - (trace[i - 1] ?? 0))
  assert(Math.max(...steps) < 0.02, 'kerb reaches the body in one frame')
  assert(Math.max(...trace) < 0.125, 'body overshoots the kerb')
  assert(Math.abs(trace.at(-1) - 0.1) < 0.002, 'body does not settle on the kerb')
}
console.log('Hill ride passed')
