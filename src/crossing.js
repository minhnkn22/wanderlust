// Local streets measure vehicle progress along -Z. Allow cars committed
// inside their braking distance to clear before releasing a pedestrian.
export function crossing({ edge, opposite, z }) {
  const left = opposite - 1.13,
    right = edge + 1.13
  let elapsed = 0
  const committed = new Set()
  const c = {
    time: 0,
    left,
    right,
    x: right,
    z,
    dir: -1,
    phase: 'green',
    distance: 0,
    speed: 0,
    cap(v) {
      const gap = (-v.d - z) * v.sign
      if (c.phase === 'green' || gap < 0 || committed.has(v)) return Infinity
      const room = Math.max(0, gap - 5.32)
      return Math.min(room * 1.6, Math.sqrt(10 * room))
    },
    tick(dt, traffic, car) {
      elapsed += dt
      c.time += dt
      const enter = (phase) => {
        elapsed = 0
        c.phase = phase
      }
      if (c.phase === 'green' && elapsed >= 13) {
        enter('amber')
        for (const v of traffic) {
          const gap = (-v.d - z) * v.sign
          if (v.enabled && gap >= 0 && gap < 5.32 + v.speed ** 2 / 12)
            committed.add(v)
        }
      }
      for (const v of committed)
        if (!v.enabled || (-v.d - z) * v.sign < 0) committed.delete(v)
      if (c.phase === 'amber' && elapsed >= 2.2) enter('red')
      const blocked =
        car.x > left - 1.5 && car.x < right + 1.5 && Math.abs(car.z - z) < 3.5
      if (c.phase === 'red' && elapsed > 0.7) {
        if (
          !blocked &&
          !committed.size &&
          !traffic.some((v) => v.enabled && Math.abs(-v.d - z) < 4)
        )
          enter('walk')
        else if (elapsed > 5) enter('green')
      }
      if (c.phase === 'walk') {
        const room = c.dir < 0 ? c.x - left : right - c.x
        const obstacle = blocked && (car.x - c.x) * c.dir > 0
        const target = obstacle
          ? Math.max(0, Math.min(room, (car.x - c.x) * c.dir - 2.6))
          : room
        c.speed = Math.min(c.speed + dt * 3.1, 1.46, Math.sqrt(5 * target))
        const step = Math.min(target, c.speed * dt)
        c.distance += step
        c.x += step * c.dir
        if (room - step < 0.001) {
          enter('clear')
          c.speed = 0
        }
      }
      if (c.phase === 'clear' && elapsed > 0.82) {
        c.dir *= -1
        enter('green')
      }
    },
    obstructs(x, z2, r) {
      return (
        c.phase === 'walk' &&
        Math.hypot(x - c.x, z2 - z) < (r > 0.5 ? 2.72 : r + 0.26)
      )
    },
  }
  return c
}
