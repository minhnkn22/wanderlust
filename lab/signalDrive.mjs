// Optional headless steering regression under Node 22.15+ or Node 24.
// Resolve journey.js's browser facade imports to the same path and service
// providers without importing any artwork or allocating a WebGL context.
import { registerHooks } from 'node:module'
import assert from 'node:assert/strict'
import { townNodes } from '../src/townNetwork.js'
import {
  barDistance,
  roadControls,
  isControlled,
} from '../src/junctionCycle.js'
import { project, along } from '../src/drivePath.js'
import { performanceTop } from '../src/powertrain.js'
import {
  mainLane,
  passingLane,
  resetFlow,
  stallClock,
  trafficStep,
} from '../src/traffic.js'

const journey = new URL('../src/journey.js', import.meta.url)
const hooks = registerHooks({
  resolve(name, ctx, next) {
    if (
      ctx.parentURL !== journey.href ||
      !name.startsWith('./') ||
      name.endsWith('.js')
    )
      return next(name, ctx)
    // The sole property used from the car renderer's model table.
    if (name === './cars')
      return {
        url:
          'data:text/javascript,export const models={3:{top:' +
          performanceTop +
          '}}',
        shortCircuit: true,
      }
    const controller = {
      './coast': './drivePath',
      './services': './serviceLayout',
    }
    return next((controller[name] || name) + '.js', ctx)
  },
})
const { cruise, newTrip, engage } = await import(journey.href)
hooks.deregister()
const signals = roadControls(townNodes)
let stops = 0,
  passes = 0
for (const id of [
  'cross-220813',
  'cross-73729',
  'cross-295952',
  'cross-714575',
]) {
  const node = townNodes.find((n) => n.id === id)
  assert(node && isControlled(node))
  for (const dir of [1, -1])
    for (const speed of [10, 27, 50, 69])
      for (let start = 0; start < 34; start += 3) {
        const wet = Number(start % 2 === 0)
        const begin = Math.max(90, (speed * speed) / 4.1 + 25)
        const s = node.s - begin * dir
        const pt = along(s),
          angle = pt.angle + (dir === -1 ? Math.PI : 0)
        const p = {
          s,
          x: pt.x + Math.cos(angle) * 4.37,
          z: pt.z - Math.sin(angle) * 4.37,
          angle,
          speed,
        }
        const t = { ...newTrip(), rain: wet, limit: 155 }
        engage(t, p)
        const actor = { sign: dir, player: true, desired: performanceTop }
        resetFlow(actor, s, speed)
        let passed = false,
          stopped = false
        const dt = 0.025
        for (let time = start; time < start + 145; time += dt) {
          actor.d = p.s
          actor.speed = p.speed
          actor.junction = signals(actor, time, wet)
          trafficStep([actor], dt, wet)
          cruise(t, p, dt, 3, actor)
          const r = (node.s - p.s) * dir
          if (Math.abs(r) < 20) {
            assert(project(p.x, p.z, p.s).d < 5.45, id + ' lane departure')
            if (p.speed < 0.1) stopped = true
          }
          if (!passed && r < barDistance) {
            passed = true
            assert(
              actor.junction && actor.junction.lamp !== 0,
              id + ' red overrun',
            )
            if (stopped) stops++
            else passes++
          }
          if (r < -35) break
        }
        assert((p.s - node.s) * dir > 35, id + ' failed to clear')
      }
}
assert(stops > 0 && passes > 0)
console.log({ stops, passes })

// Release a stopped queue and follow it with the real throttle response. The
// traffic cap clears while the car is still below the stall speed.
let released = 0
const queue = townNodes.find((n) => n.id === 'cross-220813')
for (const [reach, lane, waits] of [
  [155, passingLane, [2, 6, 20, 30]],
  [60, mainLane, [2, 6, 10]],
])
  for (const dir of [1, -1])
    for (const wait of waits) {
      const dt = 1 / 60,
        exit = reach > 115
      const s = queue.s - reach * dir,
        pt = along(s),
        angle = pt.angle + (dir < 0 ? Math.PI : 0)
      const p = {
        s,
        x: pt.x + Math.cos(angle) * lane,
        z: pt.z - Math.sin(angle) * lane,
        angle,
        speed: 0,
      }
      const t = newTrip()
      t.destination = { s: s + dir * (exit ? 120 : 2000), service: exit }
      engage(t, p)
      const actor = { sign: dir, player: true, desired: 38, exit },
        lead = { sign: dir, manual: true }
      resetFlow(actor, s)
      resetFlow(lead, s + 8.2 * dir)
      actor.lane = actor.target = lane
      const lamp = (time) => signals({ d: s, sign: dir, speed: 0 }, time).lamp
      let start = 0
      while (lamp(start) === 2) start += dt
      while (lamp(start) !== 2) start += dt
      const stall = stallClock()
      let time = 0
      for (; time < wait + 6 && p.speed < 1; time += dt) {
        if (time > wait) {
          lead.speed = Math.min(12, lead.speed + 2.2 * dt)
          lead.d += lead.speed * dir * dt
        }
        Object.assign(actor, { d: p.s, speed: p.speed })
        actor.junction = signals(actor, start + time)
        trafficStep([actor, lead], dt, 0)
        cruise(t, p, dt, 3, actor)
        const { hold, distance } = actor.junction
        if (p.speed < 0.22 && !(hold && distance < 115))
          assert(
            !stall.step(actor, dt),
            JSON.stringify({ reach, dir, wait, time, cap: actor.cap }),
          )
        else stall.reset()
      }
      assert(time > wait && p.speed >= 1, 'queue did not pull away')
      released++
    }
console.log(released, 'released queues passed')

// A cross-road pump exit used to carry the car beyond the far fog
// line once the steering controller released the throttle restriction.
for (const s of [15444, 53844, 111444, 149844, 173844]) {
  for (const dir of [-1, 1])
    for (const dt of [0.02, 0.04]) {
      const a = along(s)
      const p = {
        s,
        x: a.x + 8 * Math.cos(a.angle),
        z: a.z - 8 * Math.sin(a.angle),
        angle: a.angle + (dir < 0 ? Math.PI : 0),
        speed: 0,
      }
      const t = newTrip()
      t.destination = { s: s + dir * 1250 }
      engage(t, p)
      let peak = 0
      for (let n = 0; n < 20 / dt && Math.abs(p.s - s) < 135; n++) {
        cruise(t, p, dt, 3)
        if (Math.abs(p.s - s) > 32)
          peak = Math.max(peak, project(p.x, p.z, p.s).d)
      }
      assert.ok(
        peak > 0 && peak < 5.55 && !t.rejoining && p.speed > 13,
        JSON.stringify({ s, dir, dt, peak, speed: p.speed }),
      )
    }
}
console.log('Twenty two-way service departures passed')
