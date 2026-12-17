import pack from './builder/channel.json' with { type: 'json' }
import roads from './data/roadbook.json' with { type: 'json' }
import survey from './data/coastRail.json' with { type: 'json' }

// Content is in road metres. All decisions use station keys, independent of
// the order that meshes stream. Approach direction is +1 toward increasing s.
export function corridor(data, markers, rows) {
  const ids = new Set()
  const intervals = (list, check) => {
    let end = 0
    return [...list]
      .sort((a, b) => a[1] - b[1])
      .map((r) => {
        const [id, a, b] = r
        if (
          !id ||
          ids.has(id) ||
          !Number.isFinite(a + b) ||
          a < end ||
          b <= a ||
          !check(r)
        )
          throw Error('Bad roadside interval ' + id)
        ids.add(id)
        end = b
        return r
      })
  }
  const camps = intervals(
    data.camps,
    ([, a, b, gap, side]) =>
      a % 6 === 0 && gap >= 18 && gap % 6 === 0 && Math.abs(side) === 1,
  )
  const screens = intervals(
    data.screens,
    ([, a, b, side]) => a % 6 === 0 && b % 6 === 0 && Math.abs(side) === 1,
  )
  const gardens = intervals(
    data.gardens,
    (r) => r.slice(3).length === 2 && r.slice(3).every((n) => n >= 0 && n <= 1),
  )
  const places = data.guide
    .map((name) => {
      const marker = markers.find(
        ([, kind, text]) => kind === 'place' && text === name,
      )
      if (!marker) throw Error('Unknown guide destination ' + name)
      return { s: marker[0], name }
    })
    .sort((a, b) => a.s - b.s)
  const boards = new Set(data.boards)
  if (
    data.version !== 1 ||
    boards.size !== data.boards.length ||
    data.boards.some(
      (s) =>
        !Number.isFinite(s) ||
        s % 6 ||
        s <= places[0].s ||
        s >= places.at(-1).s,
    )
  )
    throw Error('Invalid board')
  const track = new Map()
  for (const [s, x, bridge] of rows) {
    if (
      !Number.isFinite(s + x) ||
      s % 12 ||
      Math.abs(x) <= 12 ||
      ![0, 1].includes(bridge) ||
      track.has(s)
    )
      throw Error('Bad rail point')
    track.set(s, { s, x, bridge })
  }
  const link = (a, b) => a && b && Math.abs(a.x - b.x) < 5
  // Interpolate over the mapped bridge using its two landings.
  for (const q of track.values()) {
    if (!q.bridge) continue
    let a = q,
      b = q
    while (a.bridge && link(a, track.get(a.s - 12))) a = track.get(a.s - 12)
    while (b.bridge && link(b, track.get(b.s + 12))) b = track.get(b.s + 12)
    if (!a.bridge && !b.bridge) q.span = [a, b]
  }
  return {
    track,
    link,
    places,
    board: (s) => boards.has(s),
    labels(s, dir) {
      return places
        .filter((p) => (p.s - s) * dir > 620)
        .sort((a, b) => dir * (a.s - b.s))
        .slice(0, 2)
        .map((p) => [
          p.name,
          Math.max(1, Math.round(Math.abs(p.s - s) / 1609.344)),
        ])
    },
    camp: (s) => camps.find(([, a, b]) => s >= a && s < b),
    screen: (s) =>
      screens.find(([, a, b]) => s >= a && s < b && (s - a) % 102 < 78)?.[3],
    garden: (s) => gardens.find(([, a, b]) => s >= a && s < b),
  }
}
export const channel = corridor(pack, roads.markers, survey)
