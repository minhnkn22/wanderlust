import * as T from 'three'
import { Batch } from './geometry'

// Local +Z is the walker's forward direction. Phase follows distance, including
// the short pauses and reversals at the end of a promenade.
export function dogWalk(parent) {
  const dog = new T.Group(),
    body = new Batch(),
    legs = [],
    fur = 0xb77534
  const cream = 0xf8dbb4
  const bone = (a, b, r, s, c = fur) => body.pole(a, b, r, s, c, 10)
  bone([0, 0.371, -0.187], [0, 0.389, 0.195], 0.112, 0.138)
  bone([0, 0.39, 0.166], [0, 0.523, 0.254], 0.14, 0.098)
  bone([0, 0.481, 0.225], [0, 0.505, 0.237], 0.115, 0.113, 0x2f686d)
  bone([0, 0.48, 0.27], [0, 0.577, 0.272], 0.105, 0.087)
  bone([0, 0.577, 0.272], [0, 0.62, 0.277], 0.09, 0.045)
  bone([0, 0.527, 0.305], [0, 0.522, 0.431], 0.075, 0.038, cream)
  bone([0, 0.53, 0.421], [0, 0.534, 0.447], 0.031, 0.022, 0x241a18)
  for (const s of [-1, 1]) {
    bone(
      [s * 0.054, 0.56, 0.341],
      [s * 0.054, 0.56, 0.366],
      0.015,
      0.011,
      0x231713,
    )
    bone(
      [s * 0.083, 0.567, 0.245],
      [s * 0.123, 0.425, 0.211],
      0.041,
      0.023,
      0x71401b,
    )
    for (const t of [-1, 1]) {
      const m = new Batch()
      m.pole([0, 0, 0], [0, -0.175, -0.022 * t], 0.057, 0.032, fur, 9)
      m.pole([0, -0.175, -0.022 * t], [0, -0.325, 0], 0.036, 0.022, cream, 8)
      m.box(0, -0.34, 0.018, 0.063, 0.04, 0.097, cream)
      const part = m.mesh(dog)
      part.position.set(s * 0.074, 0.36, t * 0.15)
      legs.push({ part, side: s * t })
    }
  }
  body.mesh(dog)
  const brush = new Batch()
  brush.pole([0, 0, 0], [0, 0.105, -0.23], 0.047, 0.023, fur, 9)
  brush.pole([0, 0.105, -0.23], [0, 0.195, -0.296], 0.026, 0.008, cream, 8)
  const tail = brush.mesh(dog)
  tail.position.set(0, 0.38, -0.15)
  const lead = new Batch()
  lead.pole([0, 0.487, 0.226], [0.37, 0.61, -0.24], 0.007, 0.007, 0x29383a, 5)
  const handle = new T.Vector3(0.5, 0.94, -0.42)
  const grip = { at: new T.Vector3(), up: new T.Vector3(0, 0, 1), radius: 0.012 }
  const end = (d) => handle.clone().addScaledVector(grip.up, d).toArray()
  lead.pole([0.37, 0.61, -0.24], end(0.065), 0.007, 0.007, 0x29383a, 5)
  lead.pole(end(0.065), end(-0.065), grip.radius, grip.radius, 0x29383a, 8)
  lead.mesh(dog).name = 'Dog lead'
  parent.add(dog)
  dog.position.set(-0.79, 0, 0.58)
  return (enabled, meters, speed, t) => {
    dog.visible = enabled
    if (!enabled) return
    for (const { part, side } of legs)
      part.rotation.x =
        Math.sin(meters * 8.9) * 0.62 * side * Math.min(1, speed)
    tail.rotation.y = Math.sin(t * 8) * 0.54
    dog.position.y = 0.006 + 0.021 * Math.abs(Math.sin(meters * 8.9))
    grip.at.copy(handle).add(dog.position)
    return grip
  }
}
