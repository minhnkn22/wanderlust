// Promenade routes and encounters are independent of the scene, renderer and
// map projection. Only plain values in pack.locals cross the save boundary.
import { localAt, worldAt } from './boarding.js'
import { stroll } from './localLife.js'
import book from './builder/community.json' with { type: 'json' }

const clamp = (n, min, max) => Math.max(min, Math.min(max, n))
const mix = (x, y, t) => x + (y - x) * t

export function communityTrails(site, sand, data = book) {
  if (data.version !== 1) throw Error('Unsupported community format')
  const ids = new Set()
  const locals = (site.people ?? []).map(([name, x, lo, hi, reply, again]) => ({
    name,
    id: 'walk/' + name,
    reply,
    again,
    frame: 'deck',
    kind: 'walk',
    path: [
      [x, lo],
      [x, hi],
    ],
  }))
  const visits = data.sites[site.id]?.trails ?? []
  return [
    ...locals,
    ...visits.filter(
      (v) =>
        (v.frame !== 'beach' || sand) &&
        (v.frame !== 'link' || site.link) &&
        (v.frame !== 'boardwalk' || site.boardwalk),
    ),
  ].map((row) => {
    const { path, frame, kind, hours, name } = row
    const id = site.id + '/' + row.id
    if (
      !name ||
      !row.id ||
      ids.has(id) ||
      !row.reply ||
      !row.again ||
      !['walk', 'run', 'dog', 'surf'].includes(kind) ||
      !['street', 'deck', 'beach', 'boardwalk', 'link'].includes(frame) ||
      (row.drink &&
        (kind !== 'walk' || !['coffee', 'water'].includes(row.drink))) ||
      path?.length !== 2 ||
      !path.every((p) => p.length === 2 && p.every(Number.isFinite)) ||
      (hours && !(0 <= hours[0] && hours[0] < hours[1] && hours[1] <= 1440))
    )
      throw Error('Invalid coastal walk ' + id)
    ids.add(id)
    // Station in metres, then signed perpendicular offset. Resolve the same
    // graded segment as the street surface and keep turns clear at both ends.
    const link =
      frame === 'link' &&
      site.link.segments.find(({ a, b }) =>
        path.every(([station]) => station >= a.s + 1 && station <= b.s - 1),
      )
    if (frame === 'link' && !link)
      throw Error('Sidewalk crosses a corner ' + id)
    const convert = ([x, z]) => {
      if (link) {
        const { a, nx, nz } = link
        return localAt(site.deck, {
          x: a.x - nz * (x - a.s) + nx * z,
          z: a.z + nx * (x - a.s) + nz * z,
        })
      }
      if (frame === 'deck') return [x, z]
      if (frame === 'boardwalk')
        return localAt(site.deck, worldAt(site.boardwalk, x, z))
      return localAt(
        site.deck,
        frame === 'beach'
          ? worldAt(sand.frame, x, (sand.shore?.(x) ?? sand.water) + z)
          : site.point(x, z),
      )
    }
    const [a, b] = path.map(convert)
    const length = Math.hypot(b[0] - a[0], b[1] - a[1])
    if (!(length >= 6)) throw Error('Short coastal walk ' + id)
    const forward = [(b[0] - a[0]) / length, (b[1] - a[1]) / length]
    // Ground probes use the exact slope beneath each foot, including when
    // stepping sideways or turning on the sand.
    function height(x, z) {
      if (frame === 'deck' || frame === 'boardwalk') return 0
      const pos = worldAt(site.deck, x, z)
      if (link) {
        const { a, b, nx, nz, len } = link
        const t = ((pos.z - a.z) * nx - (pos.x - a.x) * nz) / len
        return mix(a.y, b.y, t) - site.level
      }
      const h =
        frame === 'street'
          ? site.grade(localAt(site.street, pos)[1])
          : sand.base(...localAt(sand.frame, pos))
      return h - site.level
    }
    function locate(meters, offset = 0) {
      const t = meters / length
      let x = mix(a[0], b[0], t)
      let z = mix(a[1], b[1], t)
      if (frame === 'beach') {
        const sx = mix(path[0][0], path[1][0], t)
        const sz =
          (sand.shore?.(sx) ?? sand.water) + mix(path[0][1], path[1][1], t)
        const q = localAt(site.deck, worldAt(sand.frame, sx, sz))
        x = q[0]
        z = q[1]
      }
      x += offset * forward[1]
      z -= offset * forward[0]
      return { x, z, y: height(x, z) }
    }
    function clear(q, r = 0.33) {
      const pos = worldAt(site.deck, q.x, q.z)
      return frame === 'beach'
        ? sand.free(...localAt(sand.frame, pos), r)
        : !!site.at(pos)?.pass(r)
    }
    return {
      ...row,
      id,
      siteId: site.id,
      from: 0,
      path: [a, b],
      length,
      forward,
      locate,
      height,
      clear,
      sidestep: link ? 0.19 : 0.95,
      run: kind === 'run',
    }
  })
}

// Ordinary walks use the same slow turns and distance clock as café guests.
// A guide steps out toward the farther end, waiting for the player when
// ahead. Save metres along this line, never transforms or animation frames.
export function moveLocal(a, meeting, x, z, dt, paused) {
  const [[ax, az]] = a.path
  const [dx, dz] = a.forward
  if (meeting?.id === a.id) {
    const lead = meeting.end ? 1 : -1
    const ahead = lead * (meeting.meters - (x - ax) * dx - (z - az) * dz)
    const remain = Math.abs(a.length * meeting.end - meeting.meters)
    const speed = a.run ? 2.82 : 1.31
    const lateral = Math.abs((x - ax) * dz - (z - az) * dx)
    const desired = Math.min(
      speed,
      remain * 2.7,
      clamp((9 - Math.max(ahead, lateral)) * 0.65, 0, speed),
    )
    meeting.speed = paused
      ? 0
      : mix(meeting.speed, desired, 1 - Math.exp(-dt * 8))
    const step = Math.min(remain, meeting.speed * dt)
    meeting.meters += step * lead
    if (remain - step < 0.08) {
      meeting.meters = meeting.end * a.length
      meeting.speed = 0
    }
    // Resume the right leg even if a second invitation replaces this one.
    const walking = a.run ? 2.82 : 1.18
    const duration = a.length / walking + 0.7
    const s =
      (meeting.end ? meeting.meters : a.length - meeting.meters) / walking
    const t =
      s < 0.35
        ? Math.sqrt(1.4 * s)
        : s > duration - 1.05
          ? duration - Math.sqrt(Math.max(0, 1.4 * (duration - 0.7 - s)))
          : s + 0.35
    a.clock = meeting.end ? t : duration + 2.5 + t
    const px = ax + dx * meeting.meters,
      pz = az + dz * meeting.meters
    return {
      x: px,
      z: pz,
      yaw:
        meeting.speed < 0.09
          ? Math.atan2(x - px, z - pz)
          : Math.atan2(dx * lead, dz * lead),
      speed: meeting.speed,
      meters: meeting.meters,
    }
  }
  if (!paused) a.clock += dt * (0.94 + 0.035 * (a.seed % 5))
  const motion = stroll(a, a.clock / 180)
  motion.meters = clamp(
    (motion.x - ax) * dx + (motion.z - az) * dz,
    0,
    a.length,
  )
  if (paused) motion.speed = 0
  return motion
}

export function greetCommunity(pack, a, site, playerName) {
  const state = (pack.locals ??= {})
  state.friends ??= {}
  const friend = (state.friends[a.id] ??= {
    name: a.name,
    count: 0,
    done: false,
  })
  const count = ++friend.count
  const nick =
    typeof playerName === 'string'
      ? playerName.trim().split(/\s+/)[0].slice(0, 24)
      : ''
  const hello =
    count > 1 ? (nick ? 'Hey, ' + nick + '! ' : 'Good to see you! ') : ''
  if (friend.done || !a.path || a.photo != null) {
    const text = count % 2 ? a.reply : a.again
    return { line: hello + text, count }
  }
  let tip = state.meeting
  if (tip?.id !== a.id) {
    const end = a.meters < a.length * 0.5 ? 1 : 0
    const [x, z] = a.path[end]
    const place = worldAt(site.deck, x, z)
    const label = a.label ?? (a.run ? 'Pier run' : 'Pier walk')
    tip = state.meeting = {
      id: a.id,
      name: a.name,
      label,
      s: site.s,
      ...place,
      end,
      meters: a.meters,
      speed: 0,
      distance: a.length,
      activity: a.kind,
      tip: a.again,
      beach: a.frame === 'beach',
    }
  }
  const meters = Math.round(Math.abs(tip.end * a.length - tip.meters))
  const invite = a.run ? 'Run with me' : 'Walk with me'
  const line =
    count === 1
      ? a.reply + ' ' + invite + ' · ' + meters + ' m.'
      : hello + invite + ' · ' + meters + ' m to go.'
  return { line, count, tip, activity: tip.activity }
}

export function advanceCommunity(pack, p, hour) {
  const state = pack?.locals,
    meet = state?.meeting
  if (
    !meet ||
    !!p.strand !== meet.beach ||
    !(Math.abs(meet.meters - meet.distance * meet.end) <= 0.1) ||
    !(Math.hypot(meet.x - p.x, meet.z - p.z) <= 3.25)
  )
    return
  const friend = state.friends?.[meet.id]
  state.meeting = null
  if (!friend || friend.done) return
  friend.tip = meet.tip
  friend.done = true
  friend.hour = hour
  pack.water = (pack.water ?? 0) + 1
  return {
    id: meet.id,
    label: meet.label,
    line: friend.name + ' · ' + meet.tip + '  +1 water',
  }
}
