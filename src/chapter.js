import { coastalRoutes } from './cliffAccess.js'
import { waterfronts } from './waterfronts.js'
import { pierOutings as cityPiers } from './builder/cityPiers.js'
import { banner } from './portMenu'
import { portGoal } from './promenade'
import { coffeeStops } from './coffeeStops.js'
import { mileMenu } from './mileMenu'
import region from './builder/malibu.json'
import { places } from './navigation'
import { resolveStops, discovered } from './outings'
import './chapter.css'
export const stops = resolveStops(region, places)
const stamp = (q) => region.id + '-' + q.id
export function visit(area, p, visits) {
  for (const q of stops)
    if (!visits[stamp(q)] && discovered(q, area, p)) visits[stamp(q)] = true
}
const visitIcon =
  '<b aria-hidden="true"><svg viewBox="0 0 24 24" width="21" height="21" fill="none" stroke="currentColor" stroke-linecap="round" stroke-linejoin="round" stroke-width="2.35"><path d="M5 19 19 5M6 5h13v13"/></svg></b>'
export function outingMenu(
  root,
  visits,
  pack,
  choose,
  hop,
  close,
  drive,
  station,
  cafe,
  waterfront,
  byway,
  pier,
  openAlbum,
) {
  root.innerHTML = `<section id="outings"><button class="close" aria-label="Close">×</button>
 <button data-album>The Golden Journey　·　Travel album & kitchens <span>↗</span></button>
 <div class="legs"><div class="coastalTrip"><small>${region.drive.subtitle}</small><h1>${region.drive.title}</h1>
 <button id="pacificStart">Start the drive　↗</button><span>Autopilot · Sunset arrival · Shift + 6 for camera</span></div>
 <div class="coastalTrip north"><small>${region.north.subtitle}</small><h1>${region.north.title}</h1>
 <button id="northStart">Drive to Point Dume　↗</button><span>Park and press F · G for the trail · T to choose the next leg</span></div></div>
 ${cityPiers
   .map(
     (
       site,
     ) => `<div class="bySea"><button data-city="${site.id}" data-pier="${site.start}" style="${banner(site)}"><span><small>${site.title}</small><strong>${site.name}</strong><em>${site.summary}</em></span>${visitIcon}</button></div>
 <div class="seaChoices">${site.choices.map(([id, label]) => `<button data-city="${site.id}" data-pier="${id}">${label}</button>`).join('')}</div>`,
   )
   .join('')}
 ${[...coastalRoutes]
   .reverse()
   .map((site) => {
     const { tour, id } = site
     const choices = [
       ['route', 'Drive from here'],
       ['turn', 'Start on Highway 1'],
       ...(tour.walks ?? [
         ['light', 'Walk to the lighthouse'],
         ['arch', 'View the arch'],
       ]),
     ]
     return `<div class="bySea"><button data-site="${id}" data-byway="drive" style="${banner(site)}"><span><small>${tour.heading.toUpperCase()}　 /　 ${(site.length / 1609.344).toFixed(1)} MI COASTAL DRIVE</small><strong>${tour.title ?? site.name}</strong><em>${tour.travel ?? 'Follow the surf past Lighthouse Point to Natural Bridges'}</em></span>${visitIcon}</button></div>
 <div class="seaChoices">${choices.map(([key, label]) => `<button data-site="${id}" data-byway="${key}">${label}</button>`).join('')}</div>`
   })
   .join('')}
 ${waterfronts
   .map(
     (
       v,
     ) => `<div class="bySea"><button data-waterfront="${v.id}" style="${banner(v)}"><span><small>FAST TRAVEL　 /　 ON FOOT</small><strong>${v.name}</strong><em>${v.park ? 'Main Beach, the Boardwalk and a walk along the wharf' : 'Pomeroy Avenue, clam chowder and a sunset under the pier'}</em></span>${visitIcon}</button></div>
 <div class="seaChoices"><button data-park="${v.id}">Drive &amp; park</button><button data-near="${v.id}">Start near the turn</button><button data-local="${v.id}">${v.park ? 'Visit the Boardwalk' : 'Walk on the beach'}</button></div>`,
   )
   .join('')}
 <div class="coffeeShelf"><small>COFFEE STOPS　 /　 FAST TRAVEL</small>
 <div>${coffeeStops.map((v) => `<button data-coffee="${v.id}" style="--roast:#${v.accent.toString(16).padStart(6, '0')}"><span>${v.town}${pack.cafes?.[v.uid]?.orders ? '　✓' : ''}</span><strong>${v.name}</strong><em>${v.offer}</em><b aria-hidden="true">↗</b></button>`).join('')}</div></div>
 <small>${region.label}</small><h2>${region.name}</h2>
 <p>${stops.filter((q) => visits[stamp(q)]).length} of ${stops.length} explored　 /　 ${pack.releases || 0} fish released　 /　 ${pack.dolphinPhotos || 0} dolphin photos　 /　 ${Math.round(pack.boardMeters || 0)} m on the water</p>
 <main>${stops.map((q, i) => `<div><small>${visits[stamp(q)] ? '✓ VISITED' : String(i + 1).padStart(2, '0')}</small><h3>${q.name}</h3><p>${q.tip}</p><footer><button data-route="${i}">${q.trail ? 'Drive here' : 'Directions'}</button><button data-hop="${i}">Go there</button></footer></div>`).join('')}</main></section>`
  mileMenu(root, station, drive, region.passages)
  for (const b of root.querySelectorAll('[data-pier]'))
    b.onclick = () =>
      pier(
        cityPiers.find((site) => site.id === b.dataset.city),
        b.dataset.pier,
      )
  for (const b of root.querySelectorAll('[data-byway]'))
    b.onclick = () => byway(b.dataset.byway, b.dataset.site)
  for (const site of waterfronts) {
    root.querySelector('[data-park="' + site.id + '"]').onclick = () =>
      choose(portGoal(site), true)
    root.querySelector('[data-near="' + site.id + '"]').onclick = () =>
      waterfront(site, 'drive')
    root.querySelector('[data-local="' + site.id + '"]').onclick = () =>
      waterfront(site, site.park ? 'dipper' : 'beach')
  }
  for (const b of root.querySelectorAll('[data-waterfront]'))
    b.onclick = () =>
      waterfront(waterfronts.find((v) => v.id === b.dataset.waterfront))
  for (const button of root.querySelectorAll('[data-coffee]'))
    button.onclick = () =>
      cafe(coffeeStops.find((v) => v.id === button.dataset.coffee))
  root.querySelector('#pacificStart').onclick = () => drive()
  root.querySelector('#northStart').onclick = () => drive(region.north)
  root.querySelector('[data-album]').onclick = openAlbum
  root.querySelector('.close').onclick = close
  for (const b of root.querySelectorAll('[data-hop]'))
    b.onclick = () => hop(stops[b.dataset.hop])
  for (const b of root.querySelectorAll('[data-route]'))
    b.onclick = () =>
      choose(stops[b.dataset.route].target, !!stops[b.dataset.route].trail)
}
