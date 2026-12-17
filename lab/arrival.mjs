// Headless highway regression. Resolve browser facade imports to the actual
// route, service coordinates and EV speed limit as in signalDrive.mjs.
import { registerHooks } from 'node:module'
import assert from 'node:assert/strict'
import {
  arrivalCruise,
  startArrival,
  stepArrival,
  arrivalWalk,
} from '../src/arrival.js'
import { landing, worldAt, localAt } from '../src/boarding.js'
import { blockAt } from '../src/blockGraph.js'
import { townParking } from '../src/curbBays.js'
import { project, along } from '../src/drivePath.js'
import { phase, roadControls } from '../src/junctionCycle.js'
import { performanceTop } from '../src/powertrain.js'
import { arc } from '../src/recovery.js'
import { approachPlan, exitPlan } from '../src/sideReturn.js'
import { branchAt, offshoot, townNodes } from '../src/townNetwork.js'
import {
  mainLane,
  passingLane,
  resetFlow,
  trafficStep,
} from '../src/traffic.js'
import { waterfronts } from '../src/waterfronts.js'

const journey = new URL('../src/journey.js', import.meta.url)
const hooks = registerHooks({
  resolve(name, ctx, next) {
    if (
      ctx.parentURL !== journey.href ||
      !name.startsWith('./') ||
      name.endsWith('.js')
    )
      return next(name, ctx)
    if (name === './cars')
      return {
        url:
          'data:text/javascript,export const models={3:{top:' +
          performanceTop +
          '}}',
        shortCircuit: true,
      }
    const facade = { './coast': './drivePath', './services': './serviceLayout' }
    return next((facade[name] || name) + '.js', ctx)
  },
})
const { newTrip, engage, cruise } = await import(journey.href)
hooks.deregister()
const signals = roadControls(townNodes)
const parking = townParking()
const distance = (p, q) => Math.hypot(p.x - q.x, p.z - q.z)
const yes = () => true,
  no = () => false
let arrivals = 0,
  holds = 0,
  reversals = 0

// One narrow unoccupied branch and one wide, skewed street with real
// parked vehicles and a multi-block approach to the footpath.
for (const site of waterfronts.filter((v) =>
  ['pismo', 'cruz'].includes(v.id),
)) {
  const { a, n } = site.approach
  const valid = (x, z, r) => {
    const q = project(x, z, n.s, 400)
    if (parking.parkedBlocked(x, z, r)) return false
    const margin = r > 0.5 ? -r : 2.25 - r
    return (
      q.d < 7 - r ||
      !!branchAt(q.s, x, z, margin) ||
      !!blockAt(x, z, margin) ||
      distance({ x, z }, site.walk[0]) < 4
    )
  }
  const free = (q) =>
    [0, 1.38, -1.38].every((t) => {
      const pt = worldAt(q, 0, t)
      return valid(pt.x, pt.z, 1.02)
    })
  const walkable = (x, z) => valid(x, z, 0.28)
  for (const dir of [-1, 1])
    for (const lane of [mainLane, passingLane]) {
      const s = n.s - dir * 188
      const pos = along(s)
      pos.angle += dir < 0 ? Math.PI : 0
      const p = { ...pos, ...worldAt(pos, lane, 0), speed: 19 }
      const dest = { id: 'route', s: n.s, wharf: site.id }
      const t = { ...newTrip(), destination: dest, rain: dir > 0 ? 1 : 0 }
      engage(t, p)
      const driver = {
        sign: dir,
        player: true,
        desired: performanceTop,
        noPass: true,
      }
      resetFlow(driver, s, p.speed)
      driver.lane = driver.target = lane
      const dt = lane === mainLane ? 1 / 30 : 1 / 60
      let event, state
      for (let time = 0; time < 120; time += dt) {
        if (!state) {
          driver.d = p.s
          driver.speed = p.speed
          driver.junction = signals(driver, time, t.rain)
          trafficStep([driver], dt, t.rain)
          event = arrivalCruise(t, p, dt, 3, driver, site, cruise)
          assert.equal(t.destination, dest)
          if (event !== 'enter') continue
          assert(t.auto && p.speed === 0)
          assert(Math.abs((n.s - p.s) * dir - 16.9) < 0.2)
          assert.equal(t.signal, -dir)
          assert.equal(startArrival(site, p, dir, no, walkable), null)
          state = startArrival(site, p, dir, free, walkable)
          assert(state, site.name + ' ' + dir)
          const before = { ...p }
          const plan = structuredClone(state.plan)
          // The red lamp and an occupied crossing each prohibit movement.
          assert.equal(
            stepArrival(
              state,
              t,
              p,
              dt,
              15.8 - state.offset - state.axis * 17,
              free,
              no,
            ),
            'waiting',
          )
          assert.deepEqual(p, before)
          assert.equal(
            stepArrival(
              state,
              t,
              p,
              dt,
              2 - state.offset - state.axis * 17,
              free,
              yes,
            ),
            'waiting',
          )
          assert.deepEqual(state.plan, plan)
          assert.deepEqual(p, before)
          continue
        }
        const prev = { ...p }
        const committed = state.committed
        event = stepArrival(state, t, p, dt, time, free, no)
        assert.notEqual(event, 'blocked')
        if (!committed && state.committed)
          assert.equal(phase(time, state.axis, state.offset), 2)
        if (event === 'waiting') holds++
        if (p.speed < 0 && prev.speed >= 0) reversals++
        assert(distance(prev, p) <= 8.21 * dt + 1e-6)
        assert(Math.abs(p.angle - prev.angle) <= distance(prev, p) / 4.5 + 1e-6)
        assert(free(p))
        if (event === 'arrive') break
      }
      assert.equal(event, 'arrive', site.name)
      assert(!t.auto && p.speed === 0)
      assert(distance(p, state.bay) < 0.001)
      const [d, u] = offshoot(n, a, p.x, p.z)
      assert(d >= 24 && d < a.length - 4 && u < 0)
      assert(Math.cos(a.angle - p.angle) < -0.99)
      const back = approachPlan(p, { n, a, d, u }, free, no)
      assert(back)
      // The live cruise guard uses 1.09 m at the vehicle centre. The
      // planner's 1.02 m body probes alone missed a parked car near Laurel.
      const atBar = back.reduce((from, b) => {
        const samples = Math.ceil(b.left / 0.09)
        for (let i = 1; i <= samples; i++) {
          const at = arc(from, b.k, (b.gear * b.left * i) / samples)
          assert(valid(at.x, at.z, 1.09), site.name + ' curb clearance')
        }
        return arc(from, b.k, b.gear * b.left)
      }, p)
      assert(Math.abs(offshoot(n, a, atBar.x, atBar.z)[0] - 16.4) < 0.03)
      const outbound = exitPlan(atBar, { n, a }, dir, free, no, mainLane)
      assert(outbound)
      assert(distance(state.walk.at(-1), site.walk[0]) < 0.001)
      let foot = worldAt(p, ...landing)
      for (const next of state.walk) {
        const count = Math.ceil(distance(foot, next) / 0.15)
        for (let i = 1; i <= count; i++) {
          const q = {
            x: foot.x + ((next.x - foot.x) * i) / count,
            z: foot.z + ((next.z - foot.z) * i) / count,
          }
          const [x, z] = localAt(p, q)
          assert(
            (Math.abs(x) > 1.3 || Math.abs(z) > 2.68) && walkable(q.x, q.z),
          )
        }
        foot = next
      }
      assert.equal(arrivalWalk(site, p, no), null)
      arrivals++
    }
}
assert.equal(arrivals, 8)
assert.equal(reversals, arrivals)
assert(holds > 0)
console.log({ arrivals, reversals, holds })
