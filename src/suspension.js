// Independent sprung corner heights in world metres. Project their mean,
// pitch and bank onto a rigid chassis. Each hub takes up the residual until
// it hits its rebound or compression stop. Wheels are in the car frame.
export function suspension(wheels) {
  const corners = wheels.map((wheel) => ({
    wheel,
    rest: wheel.position.y,
    x: wheel.position.x,
    z: wheel.position.z,
    y: 0,
    v: 0,
  }))
  let lastX, lastZ
  return function settle(a, terrain, mix, dt) {
    if (!terrain || !mix) {
      lastX = undefined
      for (const k of corners) k.wheel.position.y = k.rest
      return null
    }
    const snap = lastX === undefined || Math.hypot(a.x - lastX, a.z - lastZ) > 3
    lastX = a.x
    lastZ = a.z
    const sn = Math.sin(a.angle),
      cs = Math.cos(a.angle)
    const n = Math.max(1, Math.ceil(dt * 120)),
      h = dt / n
    let y = 0,
      front = 0,
      rear = 0,
      left = 0,
      right = 0,
      width = 0,
      length = 0
    for (const k of corners) {
      const target = (k.ground =
        mix * terrain(a.x + k.x * cs + k.z * sn, a.z - k.x * sn + k.z * cs))
      if (snap) {
        k.y = target
        k.v = 0
      }
      for (let i = 0; i < n; i++) {
        const compression = target - k.y
        k.v += (compression * 153 - k.v * (k.v > 0 ? 15 : 19)) * h
        k.y += k.v * h
        if (Math.abs(k.y - target) > 0.113) {
          k.y = target + 0.113 * Math.sign(k.y - target)
          k.v = 0
        }
      }
      y += k.y * 0.25
      if (k.z < 0) front += k.y
      else rear += k.y
      if (k.x < 0) left += k.y
      else right += k.y
      width += Math.abs(k.x)
      length += Math.abs(k.z)
    }
    const pitch = Math.atan((front - rear) / length),
      bank = Math.atan((right - left) / width)
    const vertical = Math.cos(pitch) * Math.cos(bank)
    for (const k of corners) {
      const plane =
        y - k.z * Math.sin(pitch) + k.x * Math.sin(bank) * Math.cos(pitch)
      const travel = (k.ground - plane + k.rest * (1 - vertical)) / vertical
      k.wheel.position.y = k.rest + Math.max(-0.118, Math.min(0.132, travel))
    }
    return { y, pitch, bank }
  }
}

// Sweep the centre studs between frames, even at motorway speed. The
// projected tyre centres use each model's own track width and wheelbase.
export function studCrossings(wheels) {
  const history = wheels.map(() => ({ s: NaN, x: 0 }))
  return (a, road, impact) => {
    const d = road
      ? (a.x - road.x) * Math.cos(road.angle) -
        (a.z - road.z) * Math.sin(road.angle)
      : 0
    const yaw = road ? a.angle - road.angle : 0
    for (let i = 0; i < wheels.length; i++) {
      const prev = history[i]
      if (!road || Math.abs(d) > 3) {
        prev.s = NaN
        continue
      }
      const { x, z } = wheels[i].position
      const s = a.s + x * Math.sin(yaw) - z * Math.cos(yaw)
      const offset = d + x * Math.cos(yaw) + z * Math.sin(yaw)
      const travel = s - prev.s
      if (
        Math.abs(travel) < 9 &&
        Math.floor(prev.s / 12) !== Math.floor(s / 12)
      ) {
        const u = (12 * Math.floor(Math.max(s, prev.s) / 12) - prev.s) / travel
        const miss = Math.abs(prev.x + (offset - prev.x) * u)
        if (miss < 0.177)
          impact(
            Math.sign(x),
            Math.sign(z),
            Math.min(1, (0.177 - miss) * 12) *
              Math.min(1, Math.abs(a.speed) / 11),
          )
      }
      prev.s = s
      prev.x = offset
    }
  }
}
