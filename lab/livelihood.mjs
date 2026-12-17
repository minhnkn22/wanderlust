import { quote, offer, handOff } from '../src/livelihood.js'
import { crossing } from '../src/crossing.js'
import assert from 'node:assert/strict'
import { compile } from '../src/builder/compile.js'
import { readFileSync } from 'node:fs'
const read = (name) =>
  JSON.parse(readFileSync(new URL('../src/' + name + '.json', import.meta.url)))
const rules = read('builder/regions/california')
for (const id of ['creek', 'sm']) {
  const spec = read('builder/districts/' + id)
  const data = read('data/' + id)
  const make = () => compile(spec, rules, data, 1e6)
  const plan = make(),
    [barber, top, outlet] = plan.shops
  const live = {
    hair: 2,
    hairColor: '#221f1e',
    top: 0,
    jacket: '#34455c',
    denim: '#5c7080',
    shades: false,
    owned: [],
    created: true,
  }
  const wallet = { cash: 5000 }
  const q = (diff, store, base = live) =>
    quote(base, { ...base, ...diff }, store, wallet)
  assert.equal(q({ hair: 0 }).ok, true)
  assert.equal(q({ hair: 0 }, top).ok, false)
  assert.equal(q({ hair: 0 }, null, { ...live, created: false }).cost, 0)
  assert.equal(q({ hair: 0, hairColor: '#755320' }, barber).cost, 2100)
  assert.equal(q({ body: 2, gender: 3 }).cost, 0)
  assert.equal(q({ denim: '#ae8f66', shades: 1 }, outlet).cost, 2400)
  const purchase = q({ top: 2 }, top)
  assert.equal(purchase.cost, 2400)
  assert(q({ top: 2 }, null, { ...live, owned: purchase.owned }).ok)
  assert(
    q({ top: 2, jacket: '#ffffff' }, null, { ...live, owned: purchase.owned })
      .ok,
  )
  wallet.cash = 2399
  assert.equal(q({ top: 2 }, top).ok, false)
  wallet.job = offer(
    plan,
    plan.venues.find((v) => v.kind === 'cafe'),
    wallet,
  )
  assert(!offer(plan, top, wallet))
  assert.equal(handOff(wallet, outlet.uid), 0)
  assert.equal(handOff(wallet, barber.uid), 1250)
  assert.equal(handOff(wallet, barber.uid), 0)
  assert.equal(wallet.cash, 3649)
  assert.equal(
    offer(plan, barber, wallet).to,
    plan.venues.find((v) => v.kind === 'cafe').uid,
  )
  spec.mall.shops.reverse()
  spec.mall.front[0] -= 1
  const moved = make()
  assert.deepEqual(
    moved.shops.map((s) => s.uid),
    plan.shops.map((s) => s.uid),
  )
  for (const v of moved.shops) {
    assert.equal(
      v.counter.x,
      plan.shops.find((s) => s.uid === v.uid).counter.x - 1,
    )
    assert.equal(moved.locate(v.x - 3, v.z).venue.uid, v.uid)
    assert(moved.blocksCar(v.x - 1, v.z, 1))
  }
  spec.mall.shops[0].bay = spec.mall.shops[1].bay
  assert.throws(make, /overlap/)
}
for (const step of [0.01, 0.025]) {
  const c = crossing({ edge: 6, opposite: -6, z: -4 })
  const traffic = [1, -1].flatMap((sign) =>
    [106, 135, 170].map((d) => ({
      sign,
      d: 4 - d * sign,
      speed: 8,
      enabled: true,
    })),
  )
  let waited = false,
    walked = false
  for (let t = 0; t < 33; t += step) {
    c.tick(step, traffic, { x: 22, z: 3 })
    for (const v of traffic) {
      const cap = Math.min(8, c.cap(v))
      v.speed += Math.max(-7 * step, Math.min(2.4 * step, cap - v.speed))
      v.d += step * v.speed * v.sign
      if (c.phase === 'walk') {
        assert(Math.abs(-v.d - c.z) > 4)
        if (v.speed < 0.1) waited = true
        if (Math.abs(c.x) < 1) walked = true
      }
    }
  }
  assert(waited && walked && c.dir === 1 && traffic.every((v) => v.speed > 7))
}
console.log(
  'Retail fixtures, fitting quotes, delivery settlement and crossing cycles passed',
)
