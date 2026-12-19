// Hours are game time. Only a completed rest credits sleep.
export const sleepWater = (hours) => hours * 2.5

export function sleep(t, hours, { hotel = false, breakfast = false } = {}) {
  if (t.caffeine) {
    t.energy = Math.max(0, t.energy - t.caffeine)
    t.caffeine = 0
  }
  t.hour = (t.hour + hours) % 24
  t.energy = Math.min(100, (t.energy ?? 95) + hours * (hotel ? 15 : 12.5))
  t.comfort = hotel ? 100 : Math.max(0, t.comfort - hours * 1.25)
  const meal = breakfast && t.hour >= 6 && t.hour < 11
  t.food = meal ? 100 : Math.max(0, t.food - hours * 2)
  t.water = meal ? 100 : Math.max(0, t.water - sleepWater(hours))
  return meal
}
export function fatigue(t, dt, walk, speed) {
  const load = walk
    ? Math.abs(speed) > 2.6
      ? 2.3
      : Math.abs(speed) > 0.3
        ? 1.3
        : 0.82
    : 1
  const fading = Math.min(t.caffeine || 0, dt / 24)
  if (fading) t.caffeine -= fading
  t.energy = Math.max(0, (t.energy ?? 95) - (dt * load) / 28.8 - fading)
}

// Each caffeinated sip contributes a limited reserve. The player still
// builds sleep pressure and the reserve drains over ~2.4 game hours.
export function caffeine(t) {
  const amount = Math.max(
    0,
    Math.min(6, 100 - t.energy, 18 - (t.caffeine || 0)),
  )
  t.caffeine = (t.caffeine || 0) + amount
  t.energy += amount
}
