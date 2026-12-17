// Follow the road datum until maintaining tire contact would demand a
// downward force greater than gravity. Integrate relative to the moving
// deck so rebasing the scene never changes flight or landing velocity.
export function crestMotion(grade) {
  const state = {
    lift: 0,
    velocity: 0,
    pitch: 0,
    airborne: false,
    duration: 0,
    compression: 0,
  }
  let lastS,
    lastSlope,
    rebound = 0
  function reset() {
    lastS = undefined
    rebound =
      state.lift =
      state.velocity =
      state.pitch =
      state.duration =
      state.compression =
        0
    state.airborne = false
  }
  function advance(s, speed, alignment, dt) {
    if (!(dt > 0)) return 0
    const slope = grade(s)
    const ds = s - lastS
    if (
      lastS === undefined ||
      Math.abs(ds) > Math.abs(speed) * dt * 1.35 + 0.12 ||
      !Number.isFinite(slope)
    ) {
      reset()
      lastS = s
      lastSlope = slope
      return 0
    }
    // Use projected longitudinal speed, since a sideways slide covers
    // less of the road. Only loss of support can start a ballistic phase.
    const change = (lastSlope - slope) * speed * alignment
    const relative = state.velocity + change - 9.81 * dt
    const next = state.lift + (state.velocity + relative) * 0.5 * dt
    let hit = 0
    if (
      next > 0 &&
      (state.lift > 0 || (Math.abs(speed) > 8 && Math.abs(ds) > 0.001))
    ) {
      if (!state.lift) state.pitch = Math.atan(lastSlope * alignment)
      state.velocity = relative
      state.lift = next
      state.duration += dt
      state.airborne ||= state.lift > 0.008
      state.pitch -= dt * 0.082
    } else {
      if (state.airborne) {
        hit = Math.max(0, -relative)
        rebound = -Math.min(1.65, hit * 0.34)
      }
      state.airborne = false
      state.duration = state.lift = state.velocity = 0
    }
    // Compression and rebound are relative body travel. Hubs stay on the
    // landing surface. Substep so low frame rates don't amplify the bounce.
    const n = Math.ceil(dt * 120)
    for (let i = 0; i < n; i++) {
      rebound -= ((state.compression * 205 + rebound * 15) * dt) / n
      state.compression += (rebound * dt) / n
    }
    lastSlope = slope
    lastS = s
    return hit
  }
  return { state, reset, advance }
}
