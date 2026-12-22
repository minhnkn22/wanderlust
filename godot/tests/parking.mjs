// Read the production selector directly. Native assist has no backing plan.
import { writeFileSync } from 'node:fs'
import { directionGear, driverOptics } from '../../src/cabinSystems.js'

const vectors = []
for (const last of ['P', 'D', 'R'])
  for (const speed of [-2, -0.051, -0.05, 0, 0.05, 0.051, 2])
    for (const pedal of [-1, 0, 1])
      for (const auto of [false, true])
        for (const parked of [false, true])
          vectors.push([
            last,
            speed,
            pedal,
            auto,
            parked,
            directionGear(last, speed, pedal, parked, auto, false),
          ])
writeFileSync(
  process.argv[2],
  JSON.stringify({ optics: driverOptics.parking, vectors }),
)
