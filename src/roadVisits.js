import { localAt, worldAt } from './boarding'
import { nearestLodge, lodgeAt } from './lodges'
import {
  roomRate,
  checkIn,
  takeKey,
  sleepLength,
  lastShop,
  stayAfterShop,
  visitPlan,
  nextPortion,
} from './roadBreak'
import { brand } from './roadside'
import { money } from './goods'
import { clock } from './journey'
import { cue } from './sound'
import { el, toast } from './hud'
import './stay.css'

export function roadVisits(
  t,
  pack,
  p,
  store,
  along,
  open,
  close,
  rest,
  hotelHere = () => null,
) {
  function nearby() {
    const hotel = hotelHere()
    if (hotel) return hotel
    const v = nearestLodge(p.s)
    if (Math.abs(v.s - p.s) > 19) return
    const a = along(v.s)
    const [x] = localAt(a, p)
    if (x < 6) return
    return { v, at: lodgeAt(p, a), a }
  }
  // Re-engaging on foot after taking over must keep a pending room key
  // and the through destination. Keep check-in/payment at the actual desk.
  function resume() {
    const here = nearby()
    if (!here || here.v.pillow) return false
    const [x, z] = localAt(here.a, p)
    return (
      x <= 21.7 &&
      Math.abs(z) < 15 &&
      (pack.roomKey?.uid === here.v.uid || (!pack.roomKey && t.energy < 34))
    )
  }
  function prompt() {
    const here = nearby()
    if (!here) return
    const { v, at } = here
    const key = pack.roomKey?.uid === v.uid && pack.roomKey
    if (at === 'bed' && key)
      return (
        '<kbd>E</kbd> ' +
        (key.hours === 2 ? 'Nap' : 'Sleep') +
        ' · ' +
        key.hours +
        ' hours'
      )
    if (at === 'desk') return '<kbd>E</kbd> ' + v.name + ' · Reception'
    return key
      ? v.pillow
        ? 'Room 01 · E by the bed'
        : 'Room 01 · Outside entrance　<kbd>G</kbd> Walk to bed'
      : v.name +
          ' · Check in at reception' +
          (resume() ? '　<kbd>G</kbd> Auto stay' : '')
  }
  function issue(v, hours) {
    if (pack.roomKey) return false
    const price = roomRate(hours)
    if (pack.cash < price) return false
    store.start('Checking in · ' + money(price), 'pay', 1.85, () => {
      if (!checkIn(pack, v, hours)) return
      pack.receipt = v.name + ' · Room 01 · ' + hours + ' hr · ' + money(price)
      pack.visits[v.uid] = true
      cue('bell')
      toast(
        v.pillow
          ? 'Room 01 · E beside the bed to sleep'
          : 'Room 01 · Outside, next door · E at the bed',
        5000,
      )
    })
    return true
  }
  function turnIn(v) {
    const hours = takeKey(pack, v)
    if (!hours) return false
    rest(v, hours)
    return true
  }
  function reception(v) {
    cue('bell')
    open('shop')
    const panel = el('window')
    const key = pack.roomKey
    panel.innerHTML = `<section class="stay"><button class="close" aria-label="Close">×</button>
      <small>RECEPTION　 /　 ${clock(t.hour)}</small><h1>${v.name}</h1>
      <p>${key ? (key.uid === v.uid ? (v.pillow ? 'Your room is ready. Press E beside the bed.' : 'Your key opens room 01. Head outside to the next door and press E by the bed.') : 'You still have a key from another motel.') : 'Room 01 is ready. When would you like your wake-up call?'}</p>
      ${key ? '<button id="returnKey">Return unused key for a refund</button>' : [2, 8].map((h) => `<button data-stay="${h}" ${pack.cash < roomRate(h) ? 'disabled' : ''}><span>${h === 2 ? 'Nap' : 'Full sleep'} · ${h} hours<small>Wake around ${clock((t.hour + h) % 24)}</small></span><strong>${money(roomRate(h))}</strong></button>`).join('')}
      <footer>Energy ${Math.round(t.energy)}% <span>Wallet　${money(pack.cash)}</span></footer></section>`
    panel.querySelector('.close').onclick = close
    for (const btn of panel.querySelectorAll('[data-stay]'))
      btn.onclick = () => {
        close()
        if (nearby()?.at === 'desk') issue(v, +btn.dataset.stay)
      }
    const refund = panel.querySelector('#returnKey')
    if (refund)
      refund.onclick = () => {
        close()
        if (!nearby() || pack.roomKey !== key) return
        pack.cash += roomRate(key.hours)
        pack.receipt =
          'Key returned · ' + money(roomRate(key.hours)) + ' refunded'
        delete pack.roomKey
        toast(pack.receipt)
      }
  }
  function interact() {
    const here = nearby()
    if (!here?.at) return false
    if (here.at === 'desk') reception(here.v)
    else if (!turnIn(here.v))
      toast(
        here.v.pillow
          ? 'Ask at reception for your key'
          : 'Check in next door for a room key',
      )
    return true
  }
  function route(s, model, explicit, taste = false) {
    const v = nearestLodge(s)
    const lodge = v.s === s ? v : null,
      frame = along(s)
    const checkOnly = explicit && lodge && t.energy >= 34
    const steps = visitPlan(
      t,
      pack,
      model,
      lodge,
      checkOnly,
      taste,
      lastShop(t, s),
      !explicit && !lodge ? stayAfterShop(t, s) : undefined,
    )
    return {
      lodge,
      frame,
      explicit,
      stops: steps.map((q) => ({ ...q, ...worldAt(frame, ...q.at) })),
    }
  }

  // Only dispatch an action on reaching its physical anchor. A control
  // takeover leaves completed purchases, the room key and vehicle in place.
  function arrive(g, step, car, model) {
    const { task } = step,
      { lodge, frame } = g
    if (!task) return 'done'
    if (task === 'checkIn' || task === 'reception') {
      const hours = sleepLength(t)
      if (
        task === 'checkIn' &&
        (issue(lodge, hours) || (hours === 8 && issue(lodge, 2)))
      )
        return 'done'
      if (task === 'reception') return 'desk'
      return 'manual'
    }
    if (task === 'eat' || task === 'sleep') {
      const k = nextPortion(t, pack, lodge)
      if (k) {
        store.use(k)
        return 'wait'
      }
      if (task === 'sleep') return turnIn(lodge) ? 'done' : 'manual'
      return 'done'
    }
    if (task === 'unplug') {
      if (!t.charging) return 'done'
      if (t.charging.left > 0) {
        t.footAssist =
          'Charging · ' +
          Math.round(t.tanks[model]) +
          '% · ' +
          Math.ceil(t.charging.left) +
          's'
        return 'wait'
      }
      store.start('Returning the cable', 'reach', 1.3, () => {
        t.charging = null
      })
      return 'done'
    }
    if (task.order) {
      return store.checkout(brand(frame.s), task.order) ? 'done' : 'manual'
    }
    const target = store.at(car, model)
    if (!target?.run || target.task !== task) return 'manual'
    target.run()
    if (task === 'fuel' && store.action) {
      const done = store.action.finish
      store.action.finish = () => {
        done()
        if (t.charging && t.footAssist) t.charging.attended = true
      }
    }
    return 'done'
  }
  return { issue, turnIn, prompt, interact, route, arrive, reception, resume }
}
