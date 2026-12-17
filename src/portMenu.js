import bayside from './assets/journey/square.webp?inline'
import pier39 from './assets/journey/pier39.webp?inline'
import wheel from './assets/journey/wheel.webp?inline'
import monterey from './assets/monterey-drive.webp?inline'
import sunset from './assets/journey/west-cliff.webp?inline'
import { money } from './goods'
import pismo from './assets/journey/pismo.webp?inline'
import cruz from './assets/journey/cruz.webp?inline'
import { gap } from './promenade.js'
import './portMenu.css'

const photos = {
  bayside,
  pier39,
  'ocean-park': wheel,
  pismo,
  cruz,
  monterey,
  'west-cliff': sunset,
}
export const banner = (s) =>
  "--promenade:url('" + (photos[s.id] || pismo) + "')"
const itemKey = (v, row) => v.uid + '-' + row.id
export function show(root, site, title, subtitle, rows, close, select) {
  root.innerHTML =
    '<section class="portMenu"><header style="' +
    banner(site) +
    '"><button class="close" aria-label="Close">×</button><small>' +
    site.name +
    '</small><h2>' +
    title +
    '</h2><p>' +
    subtitle +
    '</p></header><div></div></section>'
  root.querySelector('.close').onclick = close
  const menu = root.querySelector('section > div')
  for (const [id, name, detail, badge, disabled] of rows) {
    const b = document.createElement('button')
    b.disabled = !!disabled
    b.dataset.local = id
    b.innerHTML = '<span><b></b><small></small></span><strong></strong>'
    b.querySelector('b').textContent = name
    b.querySelector('small').textContent = detail
    b.querySelector('strong').textContent = badge
    b.onclick = () => select(id)
    menu.appendChild(b)
  }
}
export function shoreMenu(root, site, p, bay, pack, close, walk) {
  const gift = Object.values(pack.keepsakes || {}).filter(
    (g) => g.site === site.id,
  )
  const dist = (q) => {
    const d = gap(q, p)
    return d < 1000 ? Math.round(d) + ' m' : (d / 1000).toFixed(1) + ' km'
  }
  const shops = site.shops.map((v) => [
    v.kind,
    v.name,
    v.bed
      ? 'Check in for a nap or stay the night'
      : v.inventory
        ? 'Surf gear and souvenirs'
        : 'Order seafood and take a seat',
    dist(v.desk),
  ])
  if (site.shops.some((v) => v.bed && v.uid === pack.roomKey?.uid))
    shops.unshift(['bed', 'Room 01', 'Your key is ready', 'Sleep'])
  const rows = [
    [
      'beach',
      site.park ? 'Main Beach' : 'Pismo State Beach',
      'Take the ramp to the water',
      'Surf',
    ],
    [
      'pier',
      site.name,
      'Walk to the end and fish with J',
      dist(site.walk.at(-1)),
    ],
    ...(site.park?.rides || []).map((r) => [
      r.id,
      r.name,
      'Walk to the gate and press E to board',
      dist(r),
    ]),
    ...shops,
    [
      'car',
      'Back to the car',
      'Walk back, get in and resume the drive',
      dist(bay),
    ],
  ]
  show(
    root,
    site,
    'By the water',
    'Choose a walk · G to take over' +
      (gift.length ? '　/　' + gift.map((v) => v.name).join(' · ') : ''),
    rows,
    close,
    walk,
  )
}
export function surfMenu(root, site, v, pack, close, pay) {
  show(
    root,
    site,
    v.name,
    'Take a piece of the coast home　/　' + money(pack.cash),
    v.inventory.map((row) => {
      const owned = pack.keepsakes?.[itemKey(v, row)]
      return [
        row.id,
        row.name,
        row.detail,
        owned ? 'Collected' : money(row.price),
        owned || pack.cash < row.price,
      ]
    }),
    close,
    (id) => pay(v.inventory.find((r) => r.id === id)),
  )
}
export function collect(site, v, row, pack) {
  const id = itemKey(v, row)
  if (
    pack.cash < row.price ||
    pack.keepsakes?.[id] ||
    !v.inventory.includes(row)
  )
    return
  pack.cash -= row.price
  ;(pack.keepsakes ??= {})[id] = { site: site.id, name: row.name }
  pack.visits[v.uid] = true
  return (pack.receipt = v.name + ' · ' + row.name + ' · ' + money(row.price))
}
