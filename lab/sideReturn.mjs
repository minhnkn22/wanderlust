import assert from 'node:assert/strict'
import { arc } from '../src/recovery.js'
import { townNodes, offshoot } from '../src/townNetwork.js'
import { approachPlan, canEnter, exitPlan } from '../src/sideReturn.js'
import { isControlled } from '../src/junctionCycle.js'

const run = (p, plan) => plan.reduce((q, v) => arc(q, v.k, v.gear * v.left), p)
const yes = () => true,
  no = () => false
let approaches = 0,
  exits = 0,
  holds = 0
for (const n of townNodes) {
  for (const a of n.arms) {
    const d = Math.min(52, a.length - 4)
    for (const sign of [-1, 1]) {
      const u = sign * 1.85
      const p = {
        x: n.x + a.dx * d - a.dz * u,
        z: n.z + a.dz * d + a.dx * u,
        angle: a.angle + (sign > 0 ? 0 : Math.PI) + 0.04,
      }
      const hit = { a, n, d, u }
      const approach = approachPlan(p, hit, yes, no)
      assert(approach)
      approaches++
      assert.equal(approachPlan(p, hit, yes, yes), null)
      const at = run(p, approach)
      const [station, offset] = offshoot(n, a, at.x, at.z)
      assert(station >= 16.38 && station < 16.45)
      assert(Math.sign(offset) === sign)
      if (!isControlled(n)) continue
      const windows = Array.from({ length: 34 }, (_, t) => canEnter(hit, t))
      assert(windows.includes(true) && windows.includes(false))
      holds++
      for (const dir of [-1, 1]) {
        const plan = exitPlan(at, hit, dir, yes, no, 4.37)
        if (!plan) {
          console.log('No clear plan', n.id, a.name, sign, dir)
          continue
        }
        const end = run(at, plan)
        const angle = n.entries.find((e) => e.dir === -dir).angle
        assert(Math.cos(angle - end.angle) > 0.96)
        assert(
          (n.x - end.x) * Math.sin(angle) + (n.z - end.z) * Math.cos(angle) >=
            13,
        )
        exits++
      }
    }
  }
}
console.log({ approaches, holds, exits })
assert(holds > 50 && exits === holds * 2)
