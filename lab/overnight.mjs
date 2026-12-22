// Exercise the actual service controller, basket, inventory and trip clock
// at their anchors. No browser, traffic, pathfinding or mileage credits.
import assert from 'node:assert/strict'
import { registerHooks } from 'node:module'
import { along } from '../src/drivePath.js'
import { breakAhead, routeClock } from '../src/roadBreak.js'
import { lodges, compileLodges } from '../src/lodges.js'
import content from '../src/builder/motorLodges.json' with { type: 'json' }
import { nextStop, spacing } from '../src/serviceLayout.js'
import { sleep } from '../src/rest.js'

// Same headless import seam as signalDrive.mjs. Replace only presentation
// and the unused car table. The actual station frames drive market.at().
const hooks = registerHooks({
  resolve(name, ctx, next) {
    if (
      !name.startsWith('./') ||
      name.endsWith('.js') ||
      name.endsWith('.json')
    )
      return next(name, ctx)
    const stub = {
      './cars': 'export const models=[]',
      './hud':
        'export function el(){return {style:{},insertAdjacentHTML(){}}} export function toast(){}',
      './sound': 'export function cue(){}',
      './roadside': 'export const brand=s=>[String(s)]',
    }
    if (name in stub || name.endsWith('.css'))
      return {
        url: 'data:text/javascript,' + (stub[name] ?? ''),
        shortCircuit: true,
      }
    const source = { './coast': './drivePath', './services': './serviceLayout' }
    return next((source[name] ?? name) + '.js', ctx)
  },
})
const { newTrip, tick } = await import('../src/journey.js')
const { roadVisits } = await import('../src/roadVisits.js')
const { market } = await import('../src/market.js')
hooks.deregister()

function driver(t, pack) {
  const p = {}
  const store = market(t, pack, p)
  const visits = roadVisits(
    t,
    pack,
    p,
    store,
    along,
    null,
    null,
    (_, hours) => {
      tick(t, 5, 0, 3, true)
      sleep(t, hours, { hotel: true })
    },
  )
  function visit(s) {
    const g = visits.route(s, 3, false)
    const log = []
    for (const step of g.stops) {
      Object.assign(p, step, { s })
      let result
      do {
        result = visits.arrive(g, step, null, 3)
        if (result === 'manual') return result
        if (result === 'wait') assert.ok(store.action)
        if (store.action) {
          const { kind, duration } = store.action
          log.push(kind)
          tick(t, duration, 0, 3, true)
          store.update(duration, true, true)
        }
        assert.ok(log.length < 20)
      } while (result === 'wait')
    }
    return log
  }
  return { visit, visits }
}

const empty = { water: 0, food: 0, meal: 0, coffee: 0 }
assert.equal(routeClock(0), 1)
assert.equal(routeClock(-8), routeClock(8))
assert.ok(Math.abs(routeClock(14) - 0.2) < 1e-9)
for (const dir of [1, -1]) {
  const site = lodges.find(
    (v) => v.uid === (dir === 1 ? 'lodge/solana' : 'lodge/sequoia'),
  )
  const pump = nextStop(site.s, -dir)
  const following = nextStop(site.s, dir)
  const destination = { id: 'route', s: following + dir * 1000 }
  const t = {
    ...newTrip(),
    dir,
    destination,
    energy: 34.4,
    hour: 22,
    water: 31,
  }
  const s = pump - 430 * dir
  const stop = (changes, at = s, sites) =>
    breakAhead({ ...t, ...changes }, at, 3, destination.s, sites)
  assert.equal(stop({}), pump)
  assert.equal(stop({ hour: 12 }), null)
  assert.equal(stop({ hour: 18.76 }), pump)
  assert.equal(stop({ hour: 12, limit: 20 }), pump)
  assert.equal(stop({ energy: 60 }), null)
  assert.equal(stop({ water: 49 }), null)
  assert.equal(stop({ limit: 20, water: 58 }), pump)
  assert.equal(stop({ breakAt: site.s }, pump - dir * 100), site.s)
  assert.equal(breakAhead(t, s, 3, site.s + dir * 60), null)
  assert.equal(stop({}, s - spacing * dir), null)
  // Reversed data with a longer run to the lodge. Caffeine can wear off
  // before that driveway even when ordinary fatigue would not trigger it.
  const moved = compileLodges({
    ...content,
    sites: [
      ['later', 'Later', pump + dir * 3900, 'surf'],
      ['other', 'Other', pump - dir * 12000, 'drift'],
    ].reverse(),
  })
  assert.equal(stop({ energy: 37 }, s, moved), null)
  assert.equal(stop({ energy: 37, caffeine: 4 }, s, moved), pump)
  const close = compileLodges({
    ...content,
    sites: [['near', 'Near', pump + dir * 300, 'surf']],
  })
  assert.equal(stop({ energy: 25, water: 39 }, s, close), close[0].s)

  // A driver who can only afford the nap keeps it. Without the extra
  // bottle price, neither the till nor the planner can create supplies.
  for (const cash of [0, 1975, 5400]) {
    const trip = { ...t, energy: 30 }
    const bag = { ...empty, cash, visits: {} }
    const { visit } = driver(trip, bag)
    const actions = visit(pump)
    if (cash === 1975) {
      assert.equal(bag.cash, 1800)
      assert.equal(actions.filter((k) => k === 'water').length, 4)
      assert.deepEqual(visit(site.s), ['pay'])
      assert.ok(trip.energy > 55 && trip.energy < 60)
      assert.equal(bag.cash, 0)
    } else {
      assert.deepEqual(actions, [])
      assert.equal(trip.water, t.water)
      assert.equal(bag.cash, cash)
      if (cash === 5400) {
        assert.deepEqual(visit(site.s), ['pay'])
        assert.equal(bag.cash, 0)
        assert.equal(bag.roomKey, undefined)
        assert.equal(trip.energy, 100)
        assert.equal(bag.water, 0)
      }
    }
  }

  // Enough for exactly one bottle and the full stay. At 06385e2 both
  // drivers skipped this pump and ran dry before reaching the next one.
  const pack = { ...empty, cash: 5575, visits: {} }
  const { visit } = driver(t, pack)
  const travel = (metres) => tick(t, metres / 14, 14, 3, false, routeClock(14))
  travel(430)
  assert.deepEqual(visit(pump), [
    'reach',
    'pay',
    'water',
    'water',
    'water',
    'water',
  ])
  assert.equal(pack.cash, 5400)
  assert.equal(pack.water, 0)
  assert.equal(pack.ml, 0)
  travel(570)
  assert.equal(stop({}, pump + dir * 570), site.s)
  travel(Math.abs(site.s - pump) - 570)
  tick(t, 18, 1.5, 3, true)
  assert.deepEqual(visit(site.s), ['pay'])
  assert.equal(t.energy, 100)
  assert.equal(t.comfort, 100)
  assert.equal(pack.cash, 0)
  assert.equal(pack.roomKey, undefined)
  tick(t, 10, 1.5, 3, true)
  travel(Math.abs(following - site.s))
  assert.ok(t.water > 0)
  assert.equal(t.destination, destination)
  console.log(site.name, 'water at following shop', t.water.toFixed(2))

  // A resumed paid key, one remaining sip and no cash. Manual turn-in
  // still goes directly to sleep. Unpaid rooms never credit rest.
  for (const mode of ['assisted', 'manual', 'unpaid']) {
    const trip = { ...t, energy: 10, water: 19, hour: 22 }
    const bag = { ...empty, cash: 0, water: 1, ml: 125 }
    if (mode !== 'unpaid') bag.roomKey = { uid: site.uid, hours: 8 }
    const restored = JSON.parse(JSON.stringify(bag))
    const { visit, visits } = driver(trip, restored)
    if (mode === 'manual') assert.ok(visits.turnIn(site))
    else
      assert.deepEqual(visit(site.s), mode === 'unpaid' ? 'manual' : ['water'])
    assert.equal(restored.water, mode === 'assisted' ? 0 : 1)
    assert.equal(restored.ml, mode === 'assisted' ? 0 : 125)
    assert.equal(trip.water > 0, mode !== 'manual')
    assert.equal(trip.energy, mode === 'unpaid' ? 10 : 100)
    assert.equal(restored.cash, 0)
    assert.equal(restored.roomKey, undefined)
  }
}
