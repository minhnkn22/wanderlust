// A single browser can hold several independent trips. Keep the original
// unsuffixed save slots attached to the first player for backwards compatibility.
const registry = 'wanderlust.profiles.v1'
const dataKeys = [
  'coastline.style.v1',
  'coastline.trip.v1',
  'wanderlust.progress.v1',
  'wanderlust.guide.v1',
  'wanderlust.mirrors.v1',
]
const slot = (key, id) => (id === 'main' ? key : key + ':' + id)
export function profiles(storage) {
  const initial = () => ({
    active: 'main',
    players: [{ id: 'main', name: 'Player 1' }],
  })
  function read() {
    const data = JSON.parse(storage().getItem(registry)) || initial()
    if (!data.players.some((p) => p.id === data.active))
      throw Error('Profile unavailable')
    return data
  }
  let current
  try {
    current = read()
  } catch {
    current = initial()
  }
  const player = current.players.find((p) => p.id === current.active)
  const key = (k) => slot(k, player.id)
  function manage(action, value) {
    const next = read()
    if (next.active !== player.id)
      throw Error('Profile changed in another tab. Reload to continue.')
    if (action === 'rename' || action === 'create') {
      const name = value.trim().slice(0, 24)
      if (
        !name ||
        next.players.some(
          (p) =>
            (action === 'create' || p.id !== player.id) &&
            p.name.toLowerCase() === name.toLowerCase(),
        )
      )
        throw Error('Choose a unique name.')
      if (action === 'create') {
        // Browsers keep randomUUID from pages on plain http, such as a phone on the home network.
        next.active =
          crypto.randomUUID?.() ??
          [...crypto.getRandomValues(new Uint8Array(16))]
            .map((b) => b.toString(16).padStart(2, '0'))
            .join('')
        next.players.push({ id: next.active, name })
      } else next.players.find((p) => p.id === player.id).name = name
    } else if (action === 'switch' && next.players.some((p) => p.id === value))
      next.active = value
    else if (action === 'remove' && next.players.length > 1) {
      next.players = next.players.filter((p) => p.id !== player.id)
      next.active = next.players[0].id
    } else throw Error('Choose a player.')
    storage().setItem(registry, JSON.stringify(next))
    if (action === 'remove')
      for (const k of dataKeys) storage().removeItem(slot(k, player.id))
    current = next
  }
  return { key, player, list: () => current.players, manage }
}
export const account = profiles(() => localStorage)
export const accountKey = account.key

export function milestoneReached(stop, area, p, pack) {
  const { target: t, rule } = stop
  if (rule === 'home') return true
  if (rule === 'order') return pack.cafes?.[t.venue]?.orders > 0
  if (t.finish && pack.tripEnd) return true
  if (t.vista && pack.journal?.[t.vista]) return true
  if (t.id === 'route')
    return area === 'route' && Math.abs(p.s - t.s) < (stop.radius ?? 180)
  return (
    (area === t.id &&
      (t.district || Math.hypot(t.x - p.x, t.z - p.z) < (stop.radius ?? 65))) ||
    (t.district && t.s > 0 && area === 'route' && Math.abs(p.s - t.s) < 180)
  )
}
