import { nearestStop } from './serviceLayout.js'
import { kitchens } from './builder/kitchens.js'
export function kitchenIndex(rows) {
  const byStation = new Map(),
    keys = new Set()
  for (const [key, s, region, name, meal, staff, color, photo, tip] of rows) {
    if (
      ![key, region, name, meal, staff, color, photo, tip].every(
        (v) => typeof v === 'string' && v.trim(),
      ) ||
      !/^#[0-9a-f]{6}$/i.test(color) ||
      !Number.isFinite(s) ||
      s !== nearestStop(s) ||
      byStation.has(s) ||
      keys.has(key)
    )
      throw Error('Invalid kitchen ' + key)
    keys.add(key)
    const site = { key, s, region, name, meal, staff, color, photo, tip }
    byStation.set(s, [
      name,
      color,
      '#ffdb99',
      region.toUpperCase(),
      meal,
      name
        .split(' ')
        .filter((w) => w !== '&')
        .map((w) => w[0])
        .join(''),
      site,
    ])
  }
  return byStation
}
export const specials = kitchenIndex(kitchens)
export const kitchenPins = [...specials.values()].map((o) => {
  const { s, name, region, key, meal } = o[6]
  return {
    id: 'route',
    s,
    name,
    service: true,
    kitchen: key,
    keywords: region + ' ' + meal + ' food',
  }
})
export function stampMeal(pack, outlet, order, hour) {
  const site = outlet[6]
  if (!site || !order.includes('meal')) return
  pack.tastings ??= {}
  pack.tastings[site.key] ??= { hour }
  pack.servings ??= {}
  const queue = (pack.servings.meal ??= [])
  const count = order.filter((k) => k === 'meal').length
  while (queue.length < pack.meal - count) queue.push(null)
  for (let i = 0; i < count; i++)
    queue.push({ item: 'meal', name: site.meal, kitchen: site.key })
}
export function advice(site, trip) {
  return (
    site.tip +
    (trip.rain > 0.4
      ? ' Wait for a break in the rain before walking out.'
      : trip.hour >= 19 || trip.hour < 6
        ? ' Come back in daylight for the view.'
        : '')
  )
}

export function compileAlbum(book, places, sites = specials) {
  const keys = new Set()
  function page(key, section, target, photo, tip, next, site) {
    if (
      !key ||
      keys.has(key) ||
      !book.sections[section] ||
      !target ||
      !Number.isFinite(target.s) ||
      !photo ||
      !tip
    )
      throw Error('Invalid journey page ' + key)
    keys.add(key)
    return { key, section, target, photo, tip, next, site }
  }
  if (book.version !== 1) throw Error('Unsupported journey edition')
  const pages = book.pages.map(([key, section, field, value, ...rest]) =>
    page(
      key,
      section,
      places.find((q) => q[field] === value),
      ...rest,
    ),
  )
  for (const [, outlet] of sites) {
    const k = outlet[6]
    pages.push(
      page(
        k.key,
        1,
        places.find((q) => q.kitchen === k.key),
        k.photo,
        k.tip,
        null,
        k,
      ),
    )
  }
  for (const p of pages)
    if (p.next && !keys.has(p.next))
      throw Error('Missing onward page ' + p.next)
  return pages.sort((a, b) => a.section - b.section || a.target.s - b.target.s)
}
export function atPage(pages, id, p) {
  return pages.find(
    ({ target: q }) =>
      q.id === id &&
      (id === 'route'
        ? Math.abs(q.s - p.s) < (q.kitchen ? 32 : 85)
        : Math.hypot(q.x - p.x, q.z - p.z) < (q.pier ? 165 : 44)),
  )
}
export function collectPage(pack, page, trip) {
  if (!page || pack.album?.[page.key]) return false
  pack.album ??= {}
  pack.album[page.key] = { hour: trip.hour, rain: trip.rain > 0.4 }
  return true
}
export function keepPicture(pack, page, url) {
  if (
    !pack.album?.[page.key] ||
    !url.startsWith('data:image/jpeg;base64,') ||
    url.length > 24000
  )
    return false
  const photos = (pack.postcards ??= {})
  photos[page.key] = url
  return true
}
