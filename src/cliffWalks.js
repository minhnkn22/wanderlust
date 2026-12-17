import { stroll } from './localLife.js'
import pack from './builder/cliffWalks.json' with { type: 'json' }

// Reserved lateral metres. The paired walkers share a clock. A third
// lane allows runners to pass, keeping the slatted seats at 8.3 clear.
const groups = {
  friends: [
    ['walk', -5.37],
    ['walk', -6.29],
    ['run', -7.19],
  ],
  board: [
    ['surf', -6.28],
    ['walk', -5.35],
    ['run', -7.21],
  ],
  pair: [
    ['walk', -5.68],
    ['run', -6.97],
  ],
  dog: [['dog', -6.23]],
}
export function pathWalks(site, low, rows = pack.sites[site.id] || []) {
  const side = site.seaSide ?? -1
  if (Math.abs(side) !== 1) throw Error('Invalid shoreline side')
  const ids = new Set(),
    walks = []
  if (pack.version !== 1) throw Error('Unknown path pack')
  let prev = -Infinity
  for (const [id, d, kind] of [...rows].sort((a, b) => a[1] - b[1])) {
    if (
      !id ||
      ids.has(id) ||
      !Object.hasOwn(groups, kind) ||
      !Number.isFinite(d) ||
      d < 65 ||
      d > site.length - 65 ||
      d - prev < 210
    )
      throw Error('Invalid path group ' + id)
    prev = d
    ids.add(id)
    let seed = 0
    for (const letter of id) seed = (seed * 31 + letter.charCodeAt(0)) % 173
    const lanes = groups[kind]
    for (const [n, [type, u]] of lanes.entries()) {
      if (low && lanes.length === 3 && n === 1) continue
      const run = type === 'run',
        half = run ? 59 : 41
      const offset = run ? 18 + (seed % 8) : 26 + (seed % 14)
      const at = d + (n === 1 && !run ? 0.45 : 0)
      walks.push({
        id: id + '/' + n,
        d,
        u: -side * u,
        rank: u > -5.89 ? 0 : u < -6.77 ? 2 : 1,
        run,
        kind: type,
        path: [
          [at - half, 0],
          [at + half, 0],
        ],
        from: 0,
        offset,
        seed: seed + n * 31,
      })
    }
  }
  return walks
}

export function pathPose(site, row, t, eye) {
  const state = stroll(row, (t + row.offset) / 180)
  const d = state.x
  let u = row.u
  const side = site.seaSide ?? -1
  if (eye && eye.dist < 8.4 && Math.abs(d - eye.d) < 4) {
    const f = Math.max(0, Math.min(1, (4 - Math.abs(d - eye.d)) / 2.8))
    // Reserve one of four lanes for the player. Assign the other three
    // in shore order so companions never try to sidestep into each other.
    const slot = Math.max(
      0,
      Math.min(3, Math.round((side * eye.u - 5.1) / 0.75)),
    )
    const target = side * (5.1 + 0.75 * (row.rank + (row.rank >= slot ? 1 : 0)))
    const reserve =
      Math.max(0, Math.min(1, (eye.dist - 4.45) * 2)) *
      Math.max(0, Math.min(1, (8.4 - eye.dist) * 1.6))
    u += (target - u) * f * f * (3 - 2 * f) * reserve
  }
  const q = site.at(d, u)
  const yaw =
    q.angle +
    (state.speed < 0.025 ? (side * Math.PI) / 2 : state.yaw > 0 ? Math.PI : 0)
  return {
    x: q.x,
    y: site.profile(d) + 0.115,
    z: q.z,
    d,
    u,
    yaw,
    pace: state.speed,
    metres: state.meters,
  }
}
