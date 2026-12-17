import { models } from './cars'
import { el, toast } from './hud'
import { stationDistance } from './journey'
import { cue } from './sound'

const offers = [
  ['Grand tourer', 1800, 'M6 35L16 26L56 19L86 6H132L166 21L187 27L193 43H6Z'],
  ['Four-wheel drive', 1400, 'M5 26L43 21L62 4H158L176 18H192V43H5Z'],
  ['Sport compact', 950, 'M5 32L40 22L79 5H136L158 13L180 17L185 42H6Z'],
  ['Your EV', 0, 'M4 35L17 24L51 19Q94 -11 147 11L178 21L191 30L189 44H7Z'],
]
function profile(i) {
  const path = offers[i][2]
  const ink = '#' + models[i].color.toString(16).padStart(6, '0')
  return `<svg viewBox="0 0 200 58" aria-hidden="true"><path d="${path}" fill="${ink}"/><path fill="#142431" d="${['M66 19L90 8H106V19ZM110 8H130L153 19H110Z', 'M51 21L66 7H94V21ZM99 7H156L168 21H99Z', 'M53 20L82 8H100V20ZM105 8H135L153 20H105Z', 'M61 19Q80 6 98 6V19ZM102 6Q127 5 156 19H102Z'][i]}"/><path d="M9 39H186" stroke="#0005" stroke-width="3"/>${[41, 152].map((x) => `<circle cx="${x}" cy="41" r="15" fill="#07111a"/><circle cx="${x}" cy="41" r="9" fill="#9eaeb5"/><circle cx="${x}" cy="41" r="6" fill="#354453"/>`).join('')}</svg>`
}

export function rentalDesk({
  trip,
  pack,
  car,
  current,
  open,
  close,
  start,
  swap,
}) {
  if (trip.charging) return toast('Unplug the charger first')
  if (stationDistance(car) > 16)
    return toast('Bring your car to this forecourt first')
  open('rental')
  const win = el('window')
  let selected = offers.findIndex(
    ([, fee], i) => i !== current && fee <= pack.cash,
  )
  const money = (n) => '$' + (n / 100).toFixed(2)
  win.innerHTML = `<section class="fleet">
 <button class="close" aria-label="Close">×</button>
 <small>SWELL　 /　 CAR RENTAL</small><h1>Choose your ride</h1>
 <p>One flat rate until you return it. Pick up in bay 01. Your Model Y is free to reclaim at any branch.</p>
 <div class="cars">${models
   .map(
     (
       { name, top },
       i,
     ) => `<button data-hire="${i}" ${i === current || pack.cash < offers[i][1] ? 'disabled' : ''}>${profile(i)}
 <b>${name}</b><span>${offers[i][0]} · ${Math.round(top / 0.44704)} mph</span>
 <strong>${i === current ? 'Current ride' : i === 3 ? 'Free return' : money(offers[i][1])}</strong></button>`,
   )
   .join('')}</div>
 <p id="terms"></p><button id="takeKeys"></button></section>`
  win.querySelector('.close').onclick = close
  const keys = el('takeKeys')
  function choose(i) {
    selected = i
    for (const b of win.querySelectorAll('[data-hire]')) {
      b.setAttribute('aria-pressed', +b.dataset.hire === i)
      b.onclick = () => choose(+b.dataset.hire)
    }
    keys.disabled = i < 0
    el('terms').textContent =
      'Balance ' + money(pack.cash) + '  ·  Returning ' + models[current].name
    keys.textContent =
      i < 0
        ? 'Earn trip credit by driving'
        : i === 3
          ? 'Return rental and collect Model Y'
          : 'Rent ' + models[i].name + '  ·  ' + money(offers[i][1])
  }
  choose(selected)
  keys.onclick = () => {
    if (
      selected < 0 ||
      selected === current ||
      trip.charging ||
      pack.cash < offers[selected][1]
    )
      return
    close()
    start('Collecting keys · Bay 01', 'keys', 1.7, () => {
      pack.cash -= offers[selected][1]
      pack.receipt =
        'Swell · ' + models[selected].name + ' · ' + money(offers[selected][1])
      swap(selected)
      cue('full')
      toast('Bay 01 · Walk outside to your ' + models[selected].name)
    })
  }
}
