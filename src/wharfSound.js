// wharf measures exposure from the approach (0) to open water (1).
// Follow the delayed swell already used by the beach, even while seated.
export function wharfSound(wash) {
  let armed = true,
    next = 0
  return function tick(t, mix, walking, audible) {
    if (!walking || !(mix.wharf > 0) || mix.room) {
      armed = true
      return null
    }
    const level = Math.min(1, mix.wharf)
    const { crash = 0, shore = 0 } = mix.surf || {}
    const sea = mix.seaPan || 0
    const wind = Math.min(1, Math.max(0, mix.rain || 0))
    // Turning, retracing a step or crossing several wave fronts quickly
    // must not create a volley of impacts. Muted crests stay muted.
    if (crash < 0.15) armed = true
    const crest = armed && crash >= 0.52
    if (crest) armed = false
    const strike = audible && crest && level > 0.24 && t >= next
    if (strike) {
      next = t + 3.4
      const power = level * (1 + 0.48 * wind)
      // Water draws off the far side of the piles, then trickles through
      // the braces. The later, brighter sound travels toward the beach.
      wash(t + 0.29, 348, 142, 1.43, 0.15 * power, 0.27 * sea, 0.17)
      wash(t + 0.73, 1360, 2860, 1.87, 0.055 * power, -0.61 * sea, 0.32)
      if (mix.wood && Math.sin(0.31 * t) > 0.36)
        wash(t + 0.17, 481, 272, 0.32, 0.071 * power, -0.33 * sea, 0.043)
    }
    return {
      level,
      // Pulse the existing piling thump and gull scheduler only as a
      // swell arrives under the deck. Both retain their own cooldowns.
      deck: strike && level >= 0.72,
      // Move the low breaker below the listener. The shore foam crosses
      // behind as the listener walks past the break line.
      surfPan: 0.54 * sea * (1 - 0.89 * level),
      sprayPan: 0.79 * sea * (1 - 1.86 * level),
      foam: Math.max(shore * (1 - 0.54 * level), 0.21 * level),
    }
  }
}
