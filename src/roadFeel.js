// A fixed surface sampled in metres at four tire patches. Filter short ripples
// as speed climbs to avoid high-frequency vibration in the driver's view.
export function roadFeel(wheels) {
  const patches = new Float32Array(wheels.length)
  const z = wheels.map((w) => w.position.z)
  const wheelbase = Math.max(...z) - Math.min(...z)
  let height = 0,
    bank = 0,
    pitch = 0
  return (car, gravel, dt, speed) => {
    const { x, z, angle } = car
    const a = Math.cos(angle),
      b = Math.sin(angle)
    const v = Math.abs(speed),
      load = Math.min(1, v / 7) * (gravel ? 3.6 : 1)
    let y = 0,
      tilt = 0,
      roll = 0
    for (let i = 0; i < wheels.length; i++) {
      const wheel = wheels[i]
      const { x: u, z: w } = wheel.position
      const l = x + u * a + w * b,
        r = z - u * b + w * a
      const patch =
        load *
        (0.0042 * Math.sin(0.331 * l + 0.208 * r) +
          0.0023 * Math.cos(0.27 * l - 0.53 * r) +
          (0.003 * Math.sin(l * 1.29 + r * 0.83 + Math.sin(0.77 * r))) /
            (1 + v * v * 0.003))
      patches[i] = patch
      y += patch
      tilt += w < 0 ? patch : -patch
      roll += u > 0 ? patch : -patch
    }
    const k = 1 - Math.exp(-dt * 12.5)
    height += (y * 0.25 - height) * k
    bank += (roll * 0.29 - bank) * k
    pitch += (tilt / (2 * Math.max(1, wheelbase)) - pitch) * k
    return { height, bank, pitch, patches }
  }
}
