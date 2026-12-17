import { streetCar } from './cars'
import { reduced } from './crowdDetail'

// Pool by trim, keep detailed geometry near the player and never drop
// a nearby collision proxy's visible car to satisfy a distance budget.
export function curbView(garage, level = () => 0) {
  const parking = []
  return (bays, x, z, economy = false) => {
    const nearest = bays
      .filter((p) => Math.hypot(x - p.x, z - p.z) < 117)
      .sort(
        (a, b) => Math.hypot(x - a.x, z - a.z) - Math.hypot(x - b.x, z - b.z),
      )
      .filter(
        (b, i) => i < (economy ? 5 : 9) || Math.hypot(b.x - x, b.z - z) < 55,
      )
    const colors = [0x455661, 0xece9e3, 0x203549, 0x8c3733, 0xccc7bc, 0x373637]
    for (const car of parking) car.root.visible = false
    for (const bay of nearest) {
      let car = parking.find((o) => o.slot === bay)
      if (!car) {
        car = parking.find(
          (o) => !nearest.includes(o.slot) && o.style === bay.salt % 6,
        )
        if (!car) {
          car = {
            ...streetCar(bay.salt % 3, colors[bay.salt % 6]),
            style: bay.salt % 6,
          }
          parking.push(car)
          garage.add(car.root)
        }
        car.slot = bay
        bay.roof = car.roof
        car.root.rotation.y = bay.angle
      }
      car.root.position.set(bay.x, level(bay), bay.z)
      const distance = Math.hypot(x - bay.x, z - bay.z)
      car.source ??= car.root.geometry
      car.root.geometry = reduced(
        car.source,
        distance > 69 ? 2 : distance > 31 ? 1 : 0,
      )
      car.root.visible = true
      car.animate({ speed: 0, parked: true }, 1, 0, distance * 1.5)
    }
  }
}
