import { goldenBook as book } from './builder/golden'
import { compileAlbum, atPage, collectPage, keepPicture } from './goldenRoute'
import { places } from './navigation'
import { clock } from './journey'
import { photoUrl, rights } from './travelGuide'
import photos from './builder/pacificPhotos.json'
import { goods, money } from './goods'
import './goldenJournal.css'

export const pages = compileAlbum(book, places)
export const pageTarget = (key) => pages.find((q) => q.key === key)?.target
export const mealNext = (dest, fallback) =>
  !dest?.albumNext ? fallback : (pageTarget(dest.albumNext) ?? fallback)
export const findPage = (id, p) => atPage(pages, id, p)
export function snapshotPage(pack, id, p, trip, canvas) {
  const page = findPage(id, p)
  if (!page) return false
  collectPage(pack, page, trip)
  const card = document.createElement('canvas')
  card.width = 272
  card.height = 153
  const width = Math.min(canvas.width, (canvas.height * 16) / 9),
    height = (width * 9) / 16
  try {
    card
      .getContext('2d')
      .drawImage(
        canvas,
        (canvas.width - width) / 2,
        (canvas.height - height) / 2,
        width,
        height,
        0,
        0,
        272,
        153,
      )
    return keepPicture(pack, page, card.toDataURL('image/jpeg', 0.66))
  } catch {
    return false
  }
}
export function album(root, pack, id, p, trip, choose, close) {
  const memories = pack.album || {},
    tastes = pack.tastings || {}
  const selected =
    findPage(id, p) ??
    pages.find((q) => q.target.name === trip.destination?.name) ??
    pages.find((q) => q.target.s >= p.s && !memories[q.key]) ??
    pages.at(-1)
  const count = pages.filter((q) => memories[q.key]).length
  root.innerHTML = `<section id="golden" aria-label="Travel album"><header><div><small>WANDERLUST　 /　 CALIFORNIA</small><h1>${book.title}</h1></div><div>${count} / ${pages.length} visited<br>${pages.filter((q) => q.site && tastes[q.key]).length} kitchens tried</div><button class="close" aria-label="Close">×</button></header>
 <div class="spread"><nav aria-label="Journey stops">${book.sections
   .map(
     (area, i) =>
       `<h3>${area}</h3>` +
       pages
         .filter((q) => q.section === i)
         .map(
           (q) =>
             `<button data-place="${q.key}"><span>${tastes[q.key] ? '★' : memories[q.key] ? '✓' : '○'}</span><div>${q.target.name}<small>${q.site?.region || q.target.address || (q.section === 1 ? 'Highway 1' : 'Explore')}</small></div>${pack.postcards?.[q.key] ? '▣' : ''}</button>`,
         )
         .join(''),
   )
   .join('')}</nav><article></article></div></section>`
  const find = (q) => root.querySelector(q)
  find('.close').onclick = close
  const pins = [...root.querySelectorAll('[data-place]')]
  function show(q, myPhoto = true) {
    const { key, site, target, photo } = q
    const taken = pack.postcards?.[key],
      own = myPhoto && taken?.startsWith('data:image/jpeg;base64,')
    const visit = memories[key],
      tasted = tastes[key],
      meal = site && money(goods.meal[1])
    for (const b of pins)
      b.setAttribute('aria-pressed', String(b.dataset.place === key))
    find('#golden article').innerHTML =
      `<figure><img alt="${own ? 'Your photo' : 'Regional reference'}" src="${own ? taken : photoUrl(photo)}"><figcaption>${own ? 'Your photograph' : 'Regional photo · ' + rights(photos[photo])}</figcaption>${taken ? '<button data-flip>' + (own ? 'Reference' : 'My photo') + '</button>' : ''}</figure>
 <div class="copy"><small>${site ? 'FICTIONAL KITCHEN　 /　 ' + site.region.toUpperCase() : book.sections[q.section].toUpperCase()}　 ·　 MILE ${Math.round(target.s / 1609.344)}</small>
 <h2>${target.name}</h2>
 ${site ? `<strong>${site.meal} · ${meal}</strong>` : ''}
 <p>${q.tip}</p>
 <div class="stamp">${tasted ? '★ Ordered at ' + clock(tasted.hour) : visit ? '✓ Visited at ' + clock(visit.hour) + (visit.rain ? ' in the rain' : '') : site ? 'Regional recipe' : 'Open stop'}${taken ? '' : '　·　7 here saves a photo'}</div>
 <footer><button data-route>Pin on map</button><button data-go>${q.next ? 'Breakfast → Pier' : site ? 'Drive & order · ' + meal : 'Autopilot　↗'}</button></footer></div>`
    const photoNode = find('#golden figure img')
    photoNode.onload = () =>
      photoNode.classList.toggle(
        'upright',
        photoNode.naturalHeight > photoNode.naturalWidth,
      )
    if (photoNode.complete) photoNode.onload()
    if (taken) find('[data-flip]').onclick = () => show(q, !myPhoto)
    find('[data-route]').onclick = () => choose(target, false)
    const go = find('[data-go]')
    if (site && pack.cash < goods.meal[1]) {
      go.textContent =
        'Need ' + money(goods.meal[1] - pack.cash) + ' more to order'
      go.disabled = true
    }
    go.onclick = () =>
      choose(
        q.next
          ? {
              ...target,
              onward: true,
              albumNext: q.next,
              ordersBefore: pack.cafes?.[target.venue]?.orders ?? 0,
            }
          : site
            ? { ...target, taste: true }
            : target,
        true,
      )
  }
  for (const btn of pins)
    btn.onclick = () => show(pages.find((q) => q.key === btn.dataset.place))
  show(selected)
  find('[aria-pressed=true]').scrollIntoView({ block: 'nearest' })
}
