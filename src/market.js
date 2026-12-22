import { stampMeal, advice } from './goldenRoute'
import { caffeine } from './rest'
import { rememberOrder } from './localLife'
import { delivery } from './dining'
import { ticket } from './cafe'
import {
  advanceSmoke,
  consumable,
  plan,
  gesture,
  consume,
  portions,
} from './rituals'
import { rentalDesk } from './rental'
import { along } from './coast'
import { nearestStop, chargerZ, pumpZ } from './serviceLayout.js'
import { brand } from './roadside'
import { el, toast } from './hud'
import { cue } from './sound'
import { service, stationDistance } from './journey'
import './market.css'

import { goods, money } from './goods'
export { orderLabel } from './goods'
const keys = Object.keys(goods)
const people = ['Sam', 'Jo', 'Ana', 'Charlie', 'Mal', 'Nina']
const total = (cart) => cart.reduce((sum, k) => sum + goods[k][1], 0)
export function market(t, pack, p, open, close, boost, swap) {
  let cart = [],
    action = null,
    store,
    conversation = 0
  el('hud').insertAdjacentHTML(
    'beforeend',
    '<div id="basket"></div><div id="activity"></div><div id="wash"></div>',
  )
  function start(name, kind, duration, finish, prop = kind) {
    if (action) return
    action = {
      name,
      kind,
      duration,
      finish,
      prop,
      age: 0,
      pct: 0,
      ...(consumable(kind) ? plan(kind, pack) : {}),
    }
    if (consumable(kind)) return
    cue(kind === 'pay' ? 'plug' : kind === 'rest' ? 'door' : kind)
  }
  function update(dt, insideRoute, walking) {
    if (
      advanceSmoke(
        t,
        dt,
        Math.min(
          1,
          walking ? 0.22 : (t.aperture || 0) * (1 + Math.abs(p.speed) / 12),
        ),
        cue,
      )
    )
      toast('Cigarette out')
    if (action) {
      const prev = action.pct
      action.age += dt
      action.pct = Math.min(1, action.age / action.duration)
      for (const [at, sound] of action.events || [])
        if (prev < at && action.pct >= at) cue(sound)
      if (action.age >= action.duration) {
        const f = action.finish
        action = null
        f()
      }
    }
    const bar = el('activity')
    if (action) {
      const label = action.delivery
        ? action.age < action.delivery.prep
          ? 'In the kitchen · ' +
            action.delivery.rows.map((r) => r.name).join(' + ')
          : 'Serving your table'
        : gesture(action).stage
      if (bar.dataset.label !== label) {
        bar.innerHTML = '<b>' + label + '</b><div><span></span></div>'
        bar.dataset.label = label
      }
      bar.firstElementChild.nextElementSibling.firstChild.style.transform =
        'scaleX(' + action.pct + ')'
    } else if (bar.firstChild) {
      bar.replaceChildren()
      bar.dataset.label = ''
    }
    if (action?.room) {
      const edge = Math.min(action.pct, 1 - action.pct)
      el('wash').style.opacity = Math.max(
        0,
        Math.min(1, edge / 0.13, (0.31 - edge) / 0.12),
      )
    } else if (action?.kind === 'rest')
      el('wash').style.opacity = Math.min(
        1,
        5 * Math.min(action.pct, 1 - action.pct),
      )
    else el('wash').style.opacity = 0
    if (cart.length && (!walking || !insideRoute || stationDistance(p) > 14)) {
      cart = []
      toast('Unpaid items returned to the shelf')
    }
    const basket = el('basket')
    const text = cart.length
      ? 'Basket  ·  ' +
        cart.length +
        '  /  8    ' +
        money(total(cart)) +
        '   ·   Q put back   ·   Pay at counter'
      : ''
    if (text !== basket.textContent) basket.textContent = text
  }
  function use(k) {
    if (action) return
    const item = goods[k],
      row = pack.servings?.[k]?.[0]
    if (!pack[k]) {
      toast('No ' + item[0].toLowerCase() + ' in your bag')
      return
    }
    start(
      row ? (k === 'meal' ? 'Eating ' : 'Drinking ') + row.name : item[2],
      k,
      item[3],
      () => {
        const count = pack[k]
        consume(k, pack, t)
        if (pack[k] < count) pack.servings?.[k]?.shift()
        if (k === 'coffee' && row?.caffeine !== false) {
          boost()
          caffeine(t)
        }
        toast(
          (row?.name || item[0]) +
            ' · ' +
            (portions(k, pack) || 'Finished') +
            (k === 'coffee' && row?.caffeine !== false
              ? ' · ' + Math.round(t.energy) + '% energy'
              : ''),
        )
      },
    )
    action.serial = row?.serial
  }
  function dine(rows, percent, v, seat) {
    if (action) return
    const n = (pack.orderNumber || 0) + 1
    const order = rows.map((r, i) => ({ ...r, serial: n + '.' + i }))
    const check = ticket(order, percent, pack)
    if (!check) return
    const job = delivery(v, seat, order)
    start(
      'Table service',
      'pay',
      job.duration,
      () => {
        if (!check.commit()) return
        rememberOrder(pack, v, order, percent)
        pack.orderNumber = n
        seat.order = order
        // Serve sealed orders ahead of spare stock. Keep open containers intact.
        for (const [k, field] of [
          ['coffee', 'sips'],
          ['water', 'ml'],
          ['meal', 'bites'],
        ]) {
          const queue = pack.servings[k],
            count = order.filter((r) => r.item === k).length
          if (!count) continue
          const fresh = queue.splice(-count)
          const partial = pack[field] && !(k === 'coffee' && pack.sips === 3)
          queue.splice(partial ? 1 : 0, 0, ...fresh)
        }
        pack.held = null
        pack.receipt =
          v.name +
          ' · ' +
          order.map((r) => r.name).join(', ') +
          ' · ' +
          money(check.total) +
          (check.tip ? ' incl. ' + money(check.tip) + ' tip' : '')
        cue('cups')
        toast(
          'Enjoy your meal · ' + money(check.total) + ' paid · B for receipt',
          3800,
        )
      },
      null,
    )
    action.delivery = job
    cue(rows.some((r) => r.item === 'coffee') ? 'steam' : 'cups')
  }
  function serve(rows, percent, v) {
    if (action) return
    const bill = ticket(rows, percent, pack)
    if (!bill) return
    let index = 0
    const next = () => {
      const row = rows[index++]
      start(
        v.staff + ' · ' + row.name + '  ' + index + '/' + rows.length,
        'pay',
        row.seconds,
        () => {
          cue('cups')
          if (index < rows.length) return next()
          if (!bill.commit()) return
          rememberOrder(pack, v, rows, percent)
          pack.receipt =
            v.name +
            ' · ' +
            rows.map((r) => r.name).join(', ') +
            ' · ' +
            money(bill.total) +
            (bill.tip ? ' incl. ' + money(bill.tip) + ' tip' : '')
          toast(
            v.staff +
              ' · Order ready · ' +
              money(bill.total) +
              ' paid · B for receipt',
            4300,
          )
        },
        row.item,
      )
      Object.assign(action, { outlet: v.name, venue: v.uid, product: row })
      if (row.item === 'coffee') cue('steam')
    }
    next()
  }
  function counter(k, outlet, venue) {
    if (action) return
    const [title, cost] = goods[k]
    if (pack.cash < cost)
      return toast('Need ' + money(cost - pack.cash) + ' more')
    start(
      'Preparing ' + title.toLowerCase(),
      'pay',
      k === 'meal' ? 3.75 : k === 'coffee' ? 2.15 : 1.04,
      () => {
        pack.cash -= cost
        pack[k]++
        if (k === 'coffee') pack.sips ||= 3
        if (k !== 'meal') pack.held = k
        pack.receipt = outlet + ' · ' + title + ' · ' + money(cost)
        toast(
          pack.receipt +
            ' · ' +
            (keys.indexOf(k) + 1) +
            ' to ' +
            (k === 'meal' ? 'eat' : 'drink'),
        )
        cue('cups')
      },
      k,
    )
    action.outlet = outlet
    action.venue = venue
    if (k === 'coffee') cue('steam')
  }
  function sheet(title, kicker, content) {
    open('market')
    const win = el('window')
    win.innerHTML =
      '<section class="till"><button class="close" aria-label="Close">×</button><small>' +
      kicker +
      ' &nbsp; / &nbsp; ' +
      money(pack.cash) +
      '</small><h1>' +
      title +
      '</h1>' +
      content +
      '</section>'
    win.querySelector('.close').onclick = close
    return win
  }
  function daybreak() {
    const hello = pack.receipt?.startsWith('Daybreak')
      ? 'Another round?'
      : 'What can I get you?'
    const win = sheet(
      'Daybreak',
      'Malibu Pier  ·  Ocean deck',
      '<p>Mara　/　' +
        hello +
        '</p>' +
        ['coffee', 'meal', 'water']
          .map(
            (k) =>
              '<button data-pier="' +
              k +
              '">' +
              (k === 'meal' ? 'Fish sandwich' : goods[k][0]) +
              '<em>' +
              money(goods[k][1]) +
              '</em></button>',
          )
          .join('') +
        '<button id="pierTip">Where should I sit?</button>',
    )
    win.querySelectorAll('[data-pier]').forEach(
      (button) =>
        (button.onclick = () => {
          close()
          counter(button.dataset.pier, 'Daybreak')
        }),
    )
    win.querySelector('#pierTip').onclick = () => {
      win.querySelector('p').textContent =
        'Mara　/　Walk past us toward the ocean, then turn right. The benches by the rail face west. Watch the water for fins.'
    }
  }
  function talk(outlet, staff) {
    const order = cart
      .map((k) => (k === 'meal' ? outlet[4] : goods[k][0]))
      .join(' · ')
    const seen = pack.visits?.[outlet[0]]
    const greeting = cart.length
      ? 'All set? I can ring that up here.'
      : outlet[6]
        ? (seen ? 'Welcome back. ' : '') +
          'Today we’re serving ' +
          outlet[4] +
          '. Ask me about ' +
          outlet[6].region +
          '.'
        : seen
          ? 'Back for another stop?'
          : 'Hey, welcome in. Chips are on the left and cold water is on the right as you face me.'
    const win = sheet(
      staff,
      outlet[0],
      '<p>' +
        greeting +
        '</p>' +
        (cart.length
          ? '<div class="order">' +
            order +
            '</div><button id="pay" class="primary">Tap to pay <b>' +
            money(total(cart)) +
            '</b></button>'
          : '') +
        '<button data-buy="meal">' +
        outlet[4] +
        '<em>+ $8.75</em></button><button data-buy="coffee">Cold brew <em>+ $3.50</em></button>' +
        '<button id="ask">Ask about the area</button><button id="back">Keep shopping</button>',
    )
    win.querySelectorAll('[data-buy]').forEach(
      (b) =>
        (b.onclick = () => {
          if (cart.length >= 8) {
            toast('Basket full')
            return
          }
          cart.push(b.dataset.buy)
          talk(outlet, staff)
        }),
    )
    el('ask').onclick = () => {
      if (outlet[6]) {
        win.querySelector('p').textContent = advice(outlet[6], t)
        return
      }
      const a = along(p.s)
      win.querySelector('p').textContent = [
        t.rain > 0.4
          ? 'That rain is settling in. Give yourself room to brake.'
          : t.hour > 18 || t.hour < 6
            ? 'Keep an eye out for the moon over the water.'
            : 'For a sunset drive, try the coast around 5:30.',
        'Restroom is by the water cooler. The door is on the end wall.',
        a.coast < 210
          ? 'Take a look across the road. You can see the boats from here.'
          : 'The next service stop is about three miles along the road.',
      ][conversation++ % 3]
    }
    el('back').onclick = close
    if (el('pay'))
      el('pay').onclick = () => {
        const price = total(cart)
        if (price > pack.cash) {
          win.querySelector('p').textContent =
            'You’re short ' +
            money(price - pack.cash) +
            '. Put an item back with Q or earn trip credit as you drive.'
          return
        }
        close()
        checkout(outlet, [])
      }
  }
  // The walking guide picks up shelf goods through the very same hotspots
  // as a player. Only cooked meals and coffee can be added at the till.
  function checkout(outlet, extras) {
    const order = [...cart, ...extras]
    const price = total(order)
    if (action || !order.length || price > pack.cash) return false
    start(
      order.includes('meal')
        ? 'Preparing your order'
        : 'Paying ' + money(price),
      'pay',
      order.includes('meal') ? 4 : 1.6,
      () => {
        pack.cash -= price
        for (const k of order) pack[k] = (pack[k] || 0) + 1
        if (order.includes('coffee')) {
          pack.sips ||= 3
          pack.held = 'coffee'
        }
        stampMeal(pack, outlet, order, t.hour)
        pack.visits[outlet[0]] = true
        pack.receipt =
          outlet[0] +
          (outlet[6] && order.includes('meal') ? ' · ' + outlet[4] : '') +
          ' · ' +
          order.length +
          (order.length===1?' item · ':' items · ') +
          money(price)
        cart = []
        cue('full')
        toast(
          'Paid ' +
            money(price) +
            (order.includes('coffee')
              ? ' · Press 4 to sip'
              : ' · B to open your bag'),
        )
      },
    )
    return true
  }
  function bag(model, at, reroute, track, nap, inn, findInn) {
    const label =
      pack.receipt || 'Pick up snacks at the shelves. Pay at the counter.'
    const win = sheet(
      'Travel bag',
      'Road trip',
      '<p>' +
        Math.round(t.energy) +
        '% energy · ' +
        (t.caffeine > 0 ? 'Coffee boost active' : 'Coffee helps for a while') +
        '</p><p>' +
        money((pack.earned || 0) + (pack.roadPay || 0)) +
        ' earned · ' +
        (pack.deliveries || 0) +
        ' deliveries · ' +
        money(pack.roadPay || 0) +
        ' mileage</p>' +
        (pack.job
          ? '<button data-supply="track">' +
            pack.job.parcel +
            ' → ' +
            pack.job.destination.name +
            ' <b>+' +
            money(pack.job.pay) +
            '</b></button><button data-supply="cancelJob">Cancel delivery</button>'
          : '<p>Earn at cafés and mall counters. Search “mall” on the map.</p>') +
        '<p>' +
        label +
        '</p>' +
        keys
          .map(
            (k, i) =>
              '<button data-supply="' +
              k +
              '" ' +
              (!pack[k] ? 'disabled' : '') +
              '><span>' +
              (i + 1) +
              '　' +
              (pack.servings?.[k]?.[0]?.name || goods[k][0]) +
              (portions(k, pack) ? ' · ' + portions(k, pack) : '') +
              '</span><b>× ' +
              pack[k] +
              '</b></button>',
          )
          .join('') +
        (t.charging
          ? '<button data-supply="fuel">Unplug charger</button>'
          : '') +
        (at
          ? '<p>Walk to the shelves, counter or restroom. Use E at a charger or pump.</p>'
          : '<button data-supply="locate">Find a service stop <b>↗</b></button>') +
        (nap
          ? '<button data-supply="nap">Rest in the car <b>2 hours</b></button>'
          : '') +
        (inn
          ? '<button data-supply="inn">Find lodging <b>' +
            inn.name +
            ' ↗</b></button>'
          : '') +
        (t.tanks[model] < 0.1
          ? '<button data-supply="rescue">Emergency roadside assistance</button>'
          : ''),
    )
    win.querySelectorAll('[data-supply]').forEach(
      (b) =>
        (b.onclick = () => {
          close()
          const key = b.dataset.supply
          if (key === 'nap') nap()
          else if (key === 'inn') findInn()
          else if (key === 'track') track()
          else if (key === 'cancelJob') {
            if (t.destination?.venue === pack.job.to)
              t.destination = t.nav = null
            pack.job = null
            toast('Delivery cancelled')
          } else if (key === 'locate') reroute()
          else if (key === 'fuel') t.charging = null
          else if (key === 'rescue') service(t, model, 'rescue')
          else use(key)
        }),
    )
  }
  function at(car, model) {
    const s = nearestStop(p.s),
      a = along(s)
    const u = (p.x - a.x) * Math.cos(a.angle) - (p.z - a.z) * Math.sin(a.angle)
    const v = (p.z - a.z) * Math.cos(a.angle) + (p.x - a.x) * Math.sin(a.angle)
    const outlet = brand(s),
      staff =
        outlet[6]?.staff ?? people[Math.abs(Math.round((s - 15444) / 4800)) % 6]
    const point = (text, run, x, z, task) => ({
      task,
      text: '<kbd>E</kbd> ' + text,
      run,
      face: Math.atan2(u - x, v - z) + a.angle,
    })
    if (Math.abs(v) > 14 || u < 5 || u > 21.3) return
    if (v < -7.12 && u > 12.2) {
      if (u < 16.2 || Math.abs(v + 10.42) > 2.18)
        return { text: 'Swell Rentals · Walk to the desk' }
      return {
        ...point(
          'Swell · Rent or return a vehicle',
          () => {
            if (cart.length)
              return toast('Pay for your basket or return the items first')
            rentalDesk({
              trip: t,
              pack,
              car,
              current: model,
              open,
              close,
              start,
              swap,
            })
          },
          19.64,
          -10.42,
        ),
        rental: true,
      }
    }
    if (v < -8.25 && u > 7.2)
      return { text: 'Swell Rentals · Pick up in bay 01' }
    if (u > 14.7 && Math.abs(v) < 6.9) {
      if (v > 5.22 && u < 19 && u > 16.55)
        return point(
          'Use restroom',
          () =>
            start('Restroom break', 'rest', 3.4, () => {
              service(t, model, 'comfort')
              cue('door')
            }),
          17.82,
          6.8,
          'wc',
        )
      if (u > 16.7 && Math.abs(v) > 2.93) {
        const k = v > 0 ? 'water' : 'food',
          item = goods[k]
        return point(
          'Pick up ' + item[0] + ' · ' + money(item[1]),
          () => {
            if (cart.length >= 8) {
              toast('Basket full · Pay at counter')
              return
            }
            start(
              'Picking up ' + item[0],
              'reach',
              0.85,
              () => {
                cart.push(k)
                store = s
              },
              k,
            )
          },
          20,
          v,
          k,
        )
      }
      if (u > 16.2 && Math.abs(v) <= 2.93)
        return point(
          'Talk to ' +
            staff +
            (cart.length ? ' · Checkout ' + money(total(cart)) : ''),
          () => talk(outlet, staff),
          19.8,
          0,
        )
      return { text: 'Chips  ←　 Counter  ↑　 →  Water & WC' }
    }
    if (u > 8.2 && u < 13.85 && Math.abs(v) < 8.5) {
      const closeEnough = stationDistance(car) < 9.7
      if (!closeEnough) return { text: 'Park next to a pump or charger' }
      if (model === 3) {
        if (t.charging)
          return point(
            'Unplug · ' + Math.ceil(t.charging.left) + 's',
            () => {
              t.charging = null
            },
            10.8,
            chargerZ,
          )
        if (t.tanks[3] >= 99.99) return { text: 'Battery full' }
        return point(
          'Connect fast charger',
          () =>
            start('Connecting cable', 'reach', 1.25, () =>
              service(t, model, 'fuel'),
            ),
          10.8,
          chargerZ * Math.sign(v || 1),
          'fuel',
        )
      }
      return point(
        'Fill tank',
        () =>
          start('Filling tank', 'reach', 5, () => service(t, model, 'fuel')),
        11.3,
        pumpZ * Math.sign(v || 1),
        'fuel',
      )
    }
    return { text: '← Swell Rentals　·　' + outlet[0] + ' ↑' }
  }
  return {
    at,
    checkout,
    update,
    bag,
    daybreak,
    counter,
    serve,
    dine,
    use,
    start,
    get action() {
      return action
    },
    get carrying() {
      return cart.at(-1) || pack.held || null
    },
    undo() {
      if (!cart.length && pack.held) {
        pack.held = null
        toast('Drink stowed')
      } else cart.pop()
    },
    clear() {
      cart = []
      action = null
    },
  }
}
