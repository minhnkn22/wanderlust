import spec from './builder/pacific.json'
import { places, distance } from './navigation'
import { points, length } from './coast'
import './itinerary.css'

const legs = spec.stages.map(([name, title, tip]) => {
  const target = places.find((q) => q.name === name)
  if (!target) throw Error('Unknown stage ' + name)
  return { title, tip, target }
})
export const destination = legs.find(
  (q) => q.target.name === spec.finish,
)?.target
if (!destination?.finish) throw Error('Invalid end of itinerary')
const miles = (s) => Math.round(s / 1609.344)
export function roadbook(
  root,
  { trip, p, pack, parked, close, local, choose, openAlbum },
) {
  const final = legs.find((q) => q.target === destination)
  let active =
    (!trip.destination?.finish &&
      legs.find((q) => q.target.name === trip.destination?.name)) ||
    legs.find((q) => q.target.s >= p.s + 100) ||
    final
  // Project the actual coast line onto the printed strip.
  const start = points[0],
    end = points.at(-1)
  const plot = ([x, z]) => [
    14 + (100 * (x - end[0])) / (start[0] - end[0]),
    14 + (124 * (z - end[1])) / (start[1] - end[1]),
  ]
  const path = points
    .filter((_, i) => i % 24 === 0)
    .concat([end])
    .map(plot)
    .join(' ')
  const position = plot(points.find((a) => a[3] >= p.s) || end)
  root.innerHTML = `<section class="roadbook journey"><button class="close" aria-label="Close">×</button>
 <small>HIGHWAY 1　 /　 ${miles(length)} MILES</small>
 <h1>${spec.name}</h1><div class="leaves">
 <nav>${legs.map(({ target: t }, i) => `<button data-leg="${i}"><span>${(t.vista && pack.journal?.[t.vista]) || (t.finish && pack.tripEnd) ? '✓' : String(i + 1).padStart(2, '0')}</span>${t.name.split(' · ')[0]}</button>`).join('')}</nav>
 <article><div class="progress"><svg viewBox="0 0 134 148" aria-label="Your position on Highway 1"><polygon fill="#c4dbd1" points="134,0 134,148 ${path} 0,0"/><polyline fill="none" stroke="#22544c" stroke-width="2" points="${path}"/><circle class="pin" r="4" stroke="#fff" fill="#c95532"/><circle r="4" fill="#1644ae" stroke="white" cx="${position[0]}" cy="${position[1]}"/></svg>
 <div><small>COASTAL MILE ${miles(p.s)}</small><p>${miles(trip.mileage)} mi driven<br>${pack.tripEnd ? 'Reached ' + pack.tripEnd.name : distance(length - p.s) + ' to ' + legs.at(-2).target.name}</p></div></div>
 <small data-mile></small><h2></h2><p data-tip></p>
 <div class="tools"><button data-pin>Pin on map</button>${parked ? '' : '<button data-drive>Hands-free</button>'}</div>
 <button data-finish>Route to ${final.title}</button><button data-album>The Golden Journey · Album ↗</button><button data-local>Coastal field notes ↗</button>
 </article></div></section>`
  const find = (q) => root.querySelector(q)
  function select(stage) {
    active = stage
    const { title, tip, target } = stage
    find('[data-mile]').textContent =
      'MILE ' + miles(target.s) + '　/　' + target.name
    find('h2').textContent = title
    find('[data-tip]').textContent = tip
    find('[data-finish]').hidden = stage === final
    const [x, y] = plot(points.find((a) => a[3] >= target.s) || end)
    find('.pin').setAttribute('cx', x)
    find('.pin').setAttribute('cy', y)
    for (const b of root.querySelectorAll('[data-leg]'))
      b.setAttribute('aria-pressed', legs[b.dataset.leg] === stage)
  }
  find('.close').onclick = close
  find('[data-album]').onclick = openAlbum
  find('[data-local]').onclick = local
  find('[data-pin]').onclick = () => choose(active.target, false)
  if (!parked) find('[data-drive]').onclick = () => choose(active.target, true)
  find('[data-finish]').onclick = () => choose(final.target, false)
  for (const btn of root.querySelectorAll('[data-leg]'))
    btn.onclick = () => select(legs[btn.dataset.leg])
  select(active)
  find('[aria-pressed=true]').scrollIntoView({ block: 'nearest' })
}

// Keep display names and visit rules independent of the persistent IDs.
export const milestones = spec.checkpoints.map(
  ({ id, rule, name, venue, station, radius }) => {
    const target =
      station != null
        ? { name, id: 'route', s: station, x: 3, z: 0 }
        : places.find((p) => (venue ? p.venue === venue : p.name === name))
    if (!target) throw Error('Unknown checkpoint ' + id)
    return { id, target, rule, radius }
  },
)
if (new Set(milestones.map((m) => m.id)).size !== milestones.length)
  throw Error('Duplicate checkpoint')
