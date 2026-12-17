import { excursions, placesOfInterest, remember } from './stops'
import { money } from './goods'
import './journal.css'

export function fieldNotes(
  root,
  { current, pack, trip, choose, close, parked, talk, wait, photo },
) {
  let index = current
    ? excursions.indexOf(current)
    : excursions.findIndex((v) => v.s >= trip.position)
  if (index < 0) index = excursions.length - 1
  const returning = !!pack.journal?.[current?.id]?.talked
  if (talk) remember(pack, current.id, 'talk', trip)
  const names = excursions.map((v) => v.name.split(' · ')[0])
  const stamps = () => excursions.filter((v) => pack.journal?.[v.id]).length
  function draw() {
    const v = excursions[index],
      entry = pack.journal?.[v.id],
      next = excursions[index + 1]
    const here = parked && v === current
    const conversation = here && talk
    const route = next
      ? names[index + 1] +
        ' is ' +
        (next.s - v.s < 2414
          ? 'just up the road.'
          : Math.round((next.s - v.s) / 1609.344) + ' miles north.')
      : 'Carmel and Monterey are just up the coast.'
    root.innerHTML = `<section class="roadbook">
    <button class="close" aria-label="Close">×</button>
    <small>CALIFORNIA　 /　 HIGHWAY 1</small>
    <h1>Coastal field notes</h1>
    <div class="leaves"><nav>${excursions.map((item, i) => `<button data-place="${i}" aria-pressed="${index === i}"><span>${pack.journal?.[item.id] ? '✓' : String(i + 1).padStart(2, '0')}</span>${names[i]}</button>`).join('')}
    <p>${stamps()} of ${names.length} stops visited</p></nav>
    <article><small> ${v.gps[1].toFixed(4)}° N　 ${(-v.gps[0]).toFixed(4)}° W</small>
    <h2>${v.name}</h2>
    <b>${conversation ? v.guide + '　/　' + (returning ? 'Welcome back' : 'Nice to meet you') : v.topic}</b>
    <p id="story">${v.note}</p>
    ${conversation ? `<button id="local">Where would you go next?</button>` : ''}
    <p class="note">${entry?.photos ? entry.photos + ' photos taken here · ' : ''}${v.prompt}</p>
    <div class="tools">${here ? `<button id="lens">Take out camera</button><button id="wait">${trip.hour < 17.3 ? 'Stay until sunset' : 'Stay until morning'}</button>` : `<button id="mark">Set destination</button>${parked ? '' : '<button id="start">Drive here</button>'}`}</div>
    <footer>${entry?.talked ? 'Met ' + v.guide + '　' : ''}${entry?.rested ? 'Rested here　' : ''}${money(pack.cash)} in wallet</footer></article></div></section>`
    const on = (s, f) => {
      const b = root.querySelector(s)
      if (b) b.onclick = f
    }
    for (const b of root.querySelectorAll('[data-place]'))
      b.onclick = () => {
        index = +b.dataset.place
        draw()
      }
    on('.close', close)
    on('#local', () => {
      root.querySelector('#story').textContent =
        route +
        ' ' +
        (next ? next.note : 'Watch for sea otters in the kelp beds.')
      root.querySelector('#local').remove()
    })
    on('#mark', () => choose(placesOfInterest[index], false))
    on('#start', () => choose(placesOfInterest[index], true))
    on('#lens', () => {
      close()
      photo()
    })
    on('#wait', () => {
      close()
      wait(v)
    })
  }
  draw()
}
