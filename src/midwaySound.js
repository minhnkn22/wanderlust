// Ride clocks and distance in seconds and metres. Use the same hardware
// dimensions and identifiers as the ride builder, including moved parks.
import standard from './builder/fairground.json' with { type: 'json' }
const clamp = (v) => Math.max(0, Math.min(1, v))
export function midwaySound(wash, cue) {
  let previous,
    lastTime,
    lastAge,
    travelled = 0,
    nextPrize = 0,
    nextTrain = 0,
    nextGrill = 0
  return (time, m, walking, active) => {
    const { coaster, cable } = m.rideConfig || standard
    const train = m.rideId === coaster.id
    const lift = m.rideId === cable.id
    const riding = train || lift
    const street = clamp(m.midway || 0)
    if (!walking || !active || !(riding || street || m.byKitchen)) {
      previous = undefined
      return null
    }
    const speed = riding ? Math.min(32, Math.abs(m.rideSpeed || 0)) : 0
    const age = m.rideAge ?? time
    const continuing =
      riding && m.rideId === previous && age >= lastAge && time - lastTime < 1
    const dt = continuing ? Math.min(0.16, age - lastAge) : 0
    if (!continuing) travelled = 0
    const start = travelled
    previous = m.rideId
    lastTime = time
    lastAge = age
    travelled += speed * dt
    const rush = clamp(speed / 20)
    const land = -(m.seaPan || 0) * 0.66
    // The wheel pairs tap a joint in succession. On the lift hill the
    // much closer anti-rollback teeth are louder than the track seams.
    if (train && speed > 0) {
      const chain = speed > 2.85 && speed < 3.86
      const pitch = chain
        ? 0.65
        : coaster.length / Math.ceil(coaster.length / 3.31)
      const index = Math.floor(travelled / pitch)
      if (index > Math.floor(start / pitch)) {
        const side = (index % 2 ? 1 : -1) * 0.28
        wash(
          time,
          chain ? 1060 : 247,
          chain ? 373 : 82,
          0.114,
          chain ? 0.18 : 0.22 + 0.12 * rush,
          side,
          0.004,
        )
        wash(
          time + Math.min(0.079, 0.66 / speed),
          chain ? 2800 : 476,
          chain ? 905 : 175,
          0.076,
          chain ? 0.06 : 0.13,
          -side,
          0.003,
        )
      }
    }
    // Rollers line up with the towers, including the loop back to the beach.
    if (lift && speed > 0 && dt > 0) {
      const span = cable.end - cable.x
      const half = span + Math.PI * cable.radius
      const station = (s) =>
        Math.floor(s / half) * (cable.bays + 1) +
        Math.min(cable.bays, Math.floor(((s % half) * cable.bays) / span))
      const position = (s) => 2 * half * (s / cable.duration)
      const from = m.rideAge == null ? start : position(age - dt)
      const to = m.rideAge == null ? travelled : position(age)
      if (station(to) > station(from)) {
        wash(time, 410, 142, 0.43, 0.16, -0.22, 0.017)
        wash(time + 0.19, 532, 180, 0.31, 0.12, 0.26, 0.012)
      }
    }
    if (street > 0.05 && !riding && !m.byKitchen) {
      if (time >= nextTrain) {
        nextTrain = time + 12 + 4 * Math.sin(0.7 * time)
        wash(time, 171, 420, 2.4, street * 0.079, land - 0.24, 0.69)
        wash(time + 0.52, 626, 187, 2.38, street * 0.056, land + 0.24, 0.62)
      }
      if (time >= nextPrize) {
        nextPrize = time + 8.2 + 2.2 * Math.sin(time * 3.3)
        cue('prize', street)
      }
    }
    if (m.byKitchen && time >= nextGrill) {
      nextGrill = time + 5.1 + 1.7 * Math.sin(time)
      wash(time, 3290, 5150, 2.23, 0.049, land, 0.22)
      wash(time + 0.78, 1950, 950, 0.14, 0.109, land, 0.01)
      if (Math.sin(time * 0.81) > 0.05) cue('cups')
    }
    return {
      crowd: Math.max(street * (riding ? 0.18 : 0.67), m.byKitchen ? 0.84 : 0),
      rolling: !speed ? 0 : train ? 0.07 + 0.37 * rush : 0.05,
      motor: speed && lift ? 0.011 : 0,
      wind: speed ? (lift ? 0.095 : 0.047 + 0.34 * rush ** 1.65) : 0,
      pan: Math.sin(time * 1.37) * 0.21,
      hz: 132 + speed * 18,
    }
  }
}
