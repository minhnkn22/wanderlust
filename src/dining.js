// A service path follows the aisle to the side of the table, through
// the door for a terrace order. Seconds and local metres only.
export function delivery(v, seat, rows) {
  const table = seat.table
  const sign = v.turn === 2 ? -1 : 1
  const outside = seat.patio && v.court
  const side =
    sign *
    (outside
      ? Math.abs(table.x - v.x) < v.court.depth / 2
        ? -1
        : 1
      : seat.patio
        ? 1
        : Math.abs(table.x - v.x) < 4
          ? -1
          : 1)
  const x = table.x + side * (outside ? 1.56 : seat.patio ? 0.81 : 1.04)
  const path = table.aisle ?? [
    { x: v.counter.x - sign * 1.04, z: v.z },
    { x, z: v.z },
    { x, z: table.z },
  ]
  const walk =
    path
      .slice(1)
      .reduce(
        (s, b, i) => s + Math.hypot(path[i].x - b.x, path[i].z - b.z),
        0,
      ) / 1.5
  const prep = rows.reduce((s, row) => s + row.seconds, 0)
  return {
    table,
    path,
    heading: table.aisle ? bearing(path.at(-1), table) : undefined,
    side,
    rows,
    prep,
    walk,
    threshold: outside ? { x: v.x, direction: -sign } : null,
    duration: prep + walk + 1.2,
  }
}
function bearing(a, b) {
  return Math.atan2(b.x - a.x, b.z - a.z)
}
export function serverPose(job, age) {
  const {
    path: [a, b, c],
    side,
    walk,
    prep,
  } = job
  const d = Math.min(walk, Math.max(0, age - prep)) * 1.5
  const turn = Math.abs(a.x - b.x),
    first = d < turn
  const x = first ? a.x + Math.sign(b.x - a.x) * d : b.x
  const z = first ? a.z : b.z + Math.sign(c.z - b.z) * (d - turn)
  const approach = c.z > b.z ? 0 : Math.PI
  const smooth = (u) => {
    u = Math.max(0, Math.min(1, u))
    return u * u * (3 - 2 * u)
  }
  const angle = (a, b, t) =>
    a + Math.atan2(Math.sin(b - a), Math.cos(b - a)) * t
  if (job.heading != null) {
    const path = job.path
    let distance = d
    for (let i = 1; i < path.length; i++) {
      const start = path[i - 1],
        end = path[i]
      const size = Math.hypot(end.x - start.x, end.z - start.z)
      if (distance > size && i < path.length - 1) {
        distance -= size
        continue
      }
      const factor = Math.min(1, distance / size)
      let yaw = bearing(start, end)
      if (i > 1)
        yaw = angle(
          bearing(path[i - 2], start),
          yaw,
          smooth(0.5 + distance / 0.7),
        )
      const next = path[i + 1]
      yaw = angle(
        yaw,
        next ? bearing(end, next) : job.heading,
        smooth(0.5 + (distance - size) / 0.7),
      )
      return {
        x: start.x + (end.x - start.x) * factor,
        z: start.z + (end.z - start.z) * factor,
        yaw,
        d,
        place: smooth((age - prep - walk - 0.16) / 0.92),
      }
    }
  }
  const yaw = angle(
    angle(
      (Math.sign(b.x - a.x) * Math.PI) / 2,
      approach,
      smooth((d - turn + 0.42) / 0.84),
    ),
    (-side * Math.PI) / 2,
    smooth((age - prep - walk + 0.34) / 0.66),
  )
  return { x, z, yaw, d, place: smooth((age - prep - walk - 0.16) / 0.92) }
}
export function served(seat, pack) {
  if (!seat?.order) return []
  return seat.order.filter((dish) =>
    pack.servings?.[dish.item]?.some((r) => r?.serial === dish.serial),
  )
}
