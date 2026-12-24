// Reference the production planner directly. These vectors live only in
// the disposable headless test project, like tests/handling.mjs.
import { readFileSync, writeFileSync } from 'node:fs'
import { dirname, join } from 'node:path'
import { mainLane, passingLane, resetFlow, trafficStep } from '../../src/traffic.js'

const dt = 0.025
const route = JSON.parse(readFileSync(join(dirname(process.argv[2]), 'route.json')))
const runs = []
for (const sign of [1, -1]) {
  for (const wet of [0, 1]) {
    // vehicle.test.mjs, rear traffic overtakes a manual driver.
    const lead = { manual: true, sign }
    const rear = { desired: 31, sign }
    const origin = (route.end - route.start) * (sign > 0 ? 0.3 : 0.7)
    resetFlow(lead, 0, 16)
    resetFlow(rear, -sign * 147, rear.desired)
    const frames = []
    for (let i = 0; i < 1000; i++) {
      lead.d += sign * dt * lead.speed
      // play.js also supplies the local wet bend limit to trafficStep.
      const sample = route.samples[Math.round(origin + rear.d)]
      rear.footCap = Math.sqrt(sample[sign > 0 ? 3 : 4] * (1 - 0.31 * wet))
      trafficStep([lead, rear], dt, wet)
      frames.push([
        lead.d,
        rear.d,
        rear.speed,
        rear.lane,
        rear.target,
        rear.signal,
        rear.steering,
        rear.cap,
      ])
    }
    runs.push({ sign, wet, frames })
  }
}
writeFileSync(process.argv[2], JSON.stringify({ dt, lanes: [mainLane, passingLane], runs }))
