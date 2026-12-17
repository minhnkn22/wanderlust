import clips from './data/gestures.json' with { type: 'json' }
function sample(rows, phase) {
  const f = Math.min(1, Math.max(0, phase)) * (rows.length - 1)
  const i = Math.min(rows.length - 2, Math.floor(f))
  return rows[i].map((a, j) => a + (rows[i + 1][j] - a) * (f - i))
}
// Both takes are indexed from standing to seated. Playback direction is
// independent of the clip so that approach and chair contact stay anchored.
export function weightShift(phase, rising) {
  const [height, fold, roll, nod] = sample(
    rising ? clips.rise : clips.sit,
    phase,
  )
  return { height, fold: fold * 0.55, roll: roll * 0.43, nod: nod * 0.34 }
}
export function drinkPose(kind, pct) {
  const water = kind === 'water'
  const [pitch, yaw, roll] = sample(
    clips.sip,
    water ? (pct - 0.31) / 0.43 : (pct - 0.21) / 0.67,
  )
  return { pitch: pitch * (water ? 0.51 : 0.31), yaw, roll: roll * 0.65 }
}
// Elapsed in real seconds at the standard world clock rate. Deterministic
// phase per person even across streaming or a save/load.
export function cafeVisit(scene, hour, seed, approach = 0) {
  const elapsed = Math.max(0, (hour * 60 - scene.from) * 3 - approach)
  const remaining = Math.max(0, (scene.until - hour * 60) * 3 - approach)
  const phase = Math.min(1, elapsed / 1.55, remaining / 1.48)
  const motion = weightShift(phase, remaining < elapsed)
  const cycle = (elapsed + seed * 11.3) % (29 + (seed % 5))
  const sip = elapsed > 10 && remaining > 4 && cycle < 3.7 ? cycle / 3.7 : null
  return {
    motion,
    sip,
    served: elapsed > 7 && remaining > 1.6,
    reading: cycle > 7 && cycle < 21,
  }
}

// A forecourt's longitudinal service aisle is on the building side of
// the first row. Approach a bench from its outside end, clear of the table.
export function benchWalk(v, chair, scene, hour) {
  if (!v?.court || !chair?.patio) return null
  const c = Math.cos(v.yaw),
    s = Math.sin(v.yaw)
  const u = (chair.x - v.x) * c - (chair.z - v.z) * s
  const z = (chair.x - v.x) * s + (chair.z - v.z) * c
  if (Math.abs(u + v.court.rows[0]) > 0.02) return null
  const edge = Math.sign(
    (chair.x - chair.table.x) * s + (chair.z - chair.table.z) * c,
  )
  const aisle = u + 1.65,
    approach = z + edge * 0.52
  const points = [
    [0.48, 0],
    [aisle, 0],
    [aisle, approach],
    [u, approach],
    [u, z],
  ]
  const distances = points
    .slice(1)
    .map(([x, z], i) => Math.hypot(x - points[i][0], z - points[i][1]))
  const length = distances.reduce((a, b) => a + b, 0),
    duration = length / 1.23 + 0.35
  const elapsed = (hour * 60 - scene.from) * 3,
    remaining = (scene.until - hour * 60) * 3
  const time = Math.min(elapsed, remaining)
  if (time >= duration) return { duration }
  const direction = remaining < elapsed ? -1 : 1
  const left = Math.max(0, duration - time)
  const meters =
    left < 0.7 ? length - (left * left * 1.23) / 1.4 : Math.max(0, time * 1.23)
  let d = meters
  for (let i = 0; i < distances.length; i++) {
    const l = distances[i]
    if (d > l && i < distances.length - 1) {
      d -= l
      continue
    }
    const [a, b] = points[i],
      dx = points[i + 1][0] - a,
      dz = points[i + 1][1] - b
    const x = a + (dx * d) / l,
      y = b + (dz * d) / l
    return {
      duration,
      pos: {
        x: v.x + x * c + y * s,
        z: v.z - x * s + y * c,
        yaw: v.yaw + Math.atan2(dx * direction, dz * direction),
        meters: direction * meters,
        speed: 1.23 * Math.min(1, left / 0.7),
      },
    }
  }
}
