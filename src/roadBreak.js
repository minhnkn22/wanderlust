// Trip policy, independent of the walking controller and the renderer.
// Route stations increase northbound, all offsets are in the frontage frame.
import { nextStop } from './serviceLayout.js'
import { lodges, lodgePlan } from './lodges.js'
import { goods } from './goods.js'

export function nextInn(s, dir, sites = lodges) {
  return dir > 0 ? sites.find((v) => v.s >= s) : sites.findLast((v) => v.s <= s)
}

export function breakAhead(t, s, model, end, sites = lodges) {
  const dir = t.dir,
    ahead = s + dir * Math.max(360, (t.limit * 0.44704) ** 2 / 4 + 65)
  const beforeEnd = (q) => q != null && (end - q) * dir > 60
  const pump = nextStop(ahead, dir)
  const inn = t.energy < 34 ? nextInn(ahead, dir, sites) : null
  const supplies = Math.min(t.water, t.food, t.comfort, t.tanks[model]) < 22
  if (beforeEnd(pump) && (supplies || (t.energy < 12 && !beforeEnd(inn?.s)))) {
    if (!beforeEnd(inn?.s) || (inn.s - pump) * dir > 0) return pump
  }
  if (beforeEnd(inn?.s)) return inn.s
  return null
}

export function sleepLength(t) {
  return t.energy < 17 || t.hour >= 19 || t.hour < 6 ? 8 : 2
}

// Medical emergencies and pass-outs never count as a paid room.
export function roomRate(hours) {
  return hours === 8 ? 5400 : hours === 2 ? 1800 : Infinity
}
export function checkIn(pack, place, hours) {
  const price = roomRate(hours)
  if (!Number.isFinite(price) || pack.cash < price || pack.roomKey) return false
  pack.cash -= price
  pack.roomKey = { uid: place.uid, hours }
  return true
}
export function takeKey(pack, place) {
  const key = pack.roomKey
  if (!key || key.uid !== place.uid || !Number.isFinite(roomRate(key.hours)))
    return
  delete pack.roomKey
  return key.hours
}

// Shop for whole containers. Count an open bottle or meal only once.
export function shopping(t, pack, taste = false) {
  let budget = pack.cash
  const list = []
  const add = (k) => {
    if (budget < goods[k][1]) return false
    budget -= goods[k][1]
    list.push(k)
    return true
  }
  if (taste) add('meal')
  if (t.water < 55) {
    const stock = 4 * pack.water - (pack.ml ? 4 - pack.ml / 125 : 0)
    for (let n = stock; n < Math.ceil((91 - t.water) / 11); n += 4) add('water')
  }
  if (t.food < 60) {
    let gain =
      (list.includes('meal') ? 72 : 0) +
      pack.food * 32 +
      (pack.meal * 3 - (pack.bites ? 3 - pack.bites : 0)) * 24
    if (t.food + gain < 70 && add('meal')) gain += 72
    while (t.food + gain < 70 && add('food')) gain += 32
  }
  if (t.energy < 24 && !pack.coffee) add('coffee')
  return list
}
export function nextPortion(t, pack) {
  if (t.food < 72 && (pack.food || pack.meal))
    return pack.meal ? 'meal' : 'food'
  if (t.water < 83 && pack.water) return 'water'
  if (t.energy < 25 && pack.coffee) return 'coffee'
}
export const stationPoints = {
  pump: [9.87, 3.05],
  fuel: [9.92, 5.8],
  entrance: [14, 0],
  aisle: [17.26, 0],
  water: [17.77, 4.1],
  food: [17.77, -4.1],
  counter: [17.8, 0],
  wc: [17.81, 5.94],
}
export function visitPlan(
  t,
  pack,
  model,
  lodge,
  checkOnly = false,
  taste = false,
) {
  const steps = []
  const step = (at, label, task) => steps.push({ at, label, task })
  if (lodge) {
    if (pack.roomKey?.uid !== lodge.uid) {
      step(lodgePlan.entry, 'Walking to reception')
      step(lodgePlan.desk, 'Front desk', checkOnly ? 'reception' : 'checkIn')
      if (checkOnly) return steps
      step(lodgePlan.entry, 'Room 01 · Outside entrance')
    }
    step(lodgePlan.room, 'Walking to room 01')
    step(lodgePlan.bed, 'Room 01', 'sleep')
    step(lodgePlan.room, 'Checking out')
  } else {
    const pt = stationPoints,
      ev = model === 3
    const refuel = t.tanks[model] < 65
    if (refuel)
      step(
        ev ? pt.pump : pt.fuel,
        ev ? 'Walking to the charger' : 'Walking to the pump',
        'fuel',
      )
    const list = shopping(t, pack, taste)
    const inside =
      list.length ||
      t.comfort < 60 ||
      t.food < 60 ||
      t.water < 55 ||
      t.energy < 24
    if (inside) {
      step(pt.entrance, 'Entering the shop')
      step(pt.aisle, 'In the shop')
      for (const k of list)
        if (k === 'water' || k === 'food')
          step(pt[k], k === 'water' ? 'Water cooler' : 'Snack shelf', k)
      if (list.length)
        step(pt.counter, 'At the register', {
          order: list.filter((k) => k !== 'water' && k !== 'food'),
        })
      step(pt.aisle, 'Taking a break', 'eat')
      if (t.comfort < 60) step(pt.wc, 'Walking to the restroom', 'wc')
      step(pt.aisle, 'Leaving the shop')
      step(pt.entrance, 'Heading outside')
    }
    if (refuel && ev) step(pt.pump, 'Back at the charger', 'unplug')
  }
  return steps
}
