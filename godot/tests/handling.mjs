// Compile reference motion from the browser's production control functions.
// Never import these vectors into the game.
import { writeFileSync } from 'node:fs'
import { corner, rackInput } from '../../src/handling.js'
import { slideInput } from '../../src/tireForces.js'
import { accelerate } from '../../src/powertrain.js'
import { models } from '../../src/vehicles.js'
const dt = 1 / 60
const frames = []
for (const rain of [0, 0.8]) {
  let speed = 0,
    angle = 0,
    heading = 0,
    rack = 0,
    slide = 0
  for (const [count, pedal, turn, hand] of [
    [140, 1, 0, false],
    [33, 1, 1, false],
    [24, 1, 1, true],
    [30, 1, 1, false],
    [10, 0, -1, false],
    [130, -1, 0, false],
    [65, -1, -1, false],
    [45, 1, 0, false],
  ]) {
    for (let i = 0; i < count; i++) {
      rack = rackInput(rack, turn, dt, 'arcade')
      const next = accelerate(speed, pedal, hand, dt, rain)
      slide = slideInput(slide, dt, speed, rack, hand, pedal)
      const motion = corner(
        models[3],
        'arcade',
        dt,
        next,
        angle,
        heading,
        rack,
        hand,
        false,
        rain,
        false,
        { acceleration: (next - speed) / dt, slide },
      )
      speed = motion.speed
      angle = motion.angle
      heading = motion.heading
      frames.push({
        rain,
        pedal,
        turn,
        hand,
        speed,
        angle,
        heading,
        wheel: motion.wheelAngle,
      })
    }
  }
}
writeFileSync(process.argv[2], JSON.stringify(frames))
