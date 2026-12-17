import { ease } from './rituals.js'

// All distances in metres. Keep feet on the jump parabola while crossing the
// edge of a raised object. Only the descending phase can acquire new support.
const gravity = 9.81
export function leap() {
  const a = { reset, press, step }
  function reset(perch = null) {
    Object.assign(a, {
      state: 'ready',
      air: false,
      load: 0,
      lift: perch ? a.lift : 0,
      vault: false,
      perch,
      tuck: 0,
      age: 0,
      v: 0,
      lead: 1,
      impact: 0,
      buffer: 0,
    })
  }
  reset()
  function press() {
    if (a.state === 'ready') {
      a.last = null
      a.state = 'gather'
      a.age = 0
    } else if (a.state === 'settle' && a.age > 0.075) a.buffer = 0.16
  }
  function step(dt, ground, run, water, phase, contact, obstacle = 0) {
    const surface =
      contact && contact.gap <= 0 && contact.y > ground ? contact : null
    const floor = surface?.y ?? ground
    if (a.perch) {
      if (!surface || a.y - floor > 0.24) {
        // The last foot left the edge, or traffic was turned off underneath it.
        a.perch = null
        a.state = 'flight'
        a.air = true
        a.age = a.v = a.load = 0
      } else {
        a.perch = surface
        a.y = floor
        a.lift = floor - ground
      }
    }
    if (a.state === 'ready') return
    a.age += dt
    if (a.state === 'gather') {
      const uphill =
        a.last == null
          ? 0
          : Math.min(1.27, Math.max(-0.48, (floor - a.last) / dt))
      a.last = floor
      const u = a.age / (0.16 - 0.052 * run)
      a.load = Math.sin(Math.PI * Math.min(1, u)) ** 2 * (1 - 0.45 * run)
      if (u >= 1) {
        a.state = 'flight'
        a.air = true
        a.perch = null
        a.age = 0
        a.y = floor
        const jump =
          uphill + (2.83 + 0.36 * run) * (1 - 0.45 * ease(water, 0, 0.48))
        // Assisted vault when facing an obstacle, with headroom to clear its lip.
        a.vault = obstacle > 0 && obstacle <= 2.22 && water < 0.25
        a.v = a.vault
          ? Math.max(jump, Math.sqrt(2 * gravity * (obstacle + 0.34)))
          : jump
        a.lead = Math.cos(phase) > 0 ? 1 : -1
        return 'launch'
      }
    } else if (a.air) {
      a.y += dt * (a.v - 0.5 * gravity * dt)
      a.v -= dt * gravity
      a.lift = Math.max(0, a.y - ground)
      a.tuck = ease(a.age, 0, 0.22) * ease(a.y - floor, 0.01, 0.29)
      if (a.y <= floor && (a.v <= 0 || a.age > 0.06)) {
        a.state = 'settle'
        a.y = floor
        a.perch = surface
        a.lift = floor - ground
        a.tuck = a.age = 0
        a.air = false
        a.impact = Math.min(1.55, Math.max(0.42, -a.v / 2.9))
        return 'land'
      }
    } else {
      a.load = a.impact * ease(a.age, 0, 0.07) * (1 - ease(a.age, 0.07, 0.25))
      if (a.age >= 0.25) {
        const queued = a.buffer > 0
        reset(a.perch)
        if (queued) press()
      }
      a.buffer -= dt
    }
  }
  return a
}
