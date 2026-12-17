// Optional local rig and geometry regression under Node 22.15+.
// Use the application's packed rig data, stub only the browser drawing APIs.
import { registerHooks } from 'node:module'
import fs from 'node:fs'
import assert from 'node:assert/strict'
import * as T from 'three'
import { waterfronts } from '../src/waterfronts.js'
import { worldAt } from '../src/boarding.js'
const hooks = registerHooks({
  resolve(s, c, k) {
    if (s.startsWith('.') && !s.includes('.js') && !s.includes('?')) s += '.js'
    return k(s, c)
  },
  load(u, c, k) {
    if (u.includes('?inline')) {
      const value = 'data:,' + fs.readFileSync(new URL(u)).toString('base64')
      return {
        format: 'module',
        source: 'export default "' + value + '"',
        shortCircuit: true,
      }
    }
    if (u.endsWith('.json') && !c.importAttributes.type)
      return {
        format: 'module',
        source: 'export default ' + fs.readFileSync(new URL(u), 'utf8'),
        shortCircuit: true,
      }
    return k(u, c)
  },
})
const ctx = new Proxy({}, { get: () => () => ctx })
globalThis.document = { createElement: () => ({ getContext: () => ctx }) }
T.TextureLoader.prototype.load = () => new T.Texture()
const { wharfPeople } = await import('../src/wharfPeople.js')

const { communityTrails, advanceCommunity } =
  await import('../src/community.js')
const { strandLayout } = await import('../src/strandWalk.js')
await (
  await import('../src/crowdDetail.js')
).initialized
hooks.deregister()
for (const site of waterfronts) {
  const trails = communityTrails(site, strandLayout(site))
  for (const low of [true, false]) {
    const g = new T.Group()
    g.rotation.y = site.deck.angle
    g.position.set(site.deck.x, site.level, site.deck.z)
    const step = wharfPeople(g, site, low)
    let time = 0,
      peak = 0,
      maxTri = 0,
      calls = 0
    const pack = { water: 1 }
    const go = (p, hour = 12) => {
      time += 0.06
      const local = step(p, time, 0.06, hour, pack)
      g.updateMatrixWorld(true)
      let nodes = 0,
        tris = 0
      g.traverseVisible((o) => {
        assert(
          o.matrixWorld.elements.every(Number.isFinite),
          o.name + ' transform broken',
        )
        if (o.isMesh) {
          nodes++
          tris +=
            (o.geometry.index?.count ?? o.geometry.attributes.position.count) /
            3
        }
      })
      calls = Math.max(nodes, calls)
      maxTri = Math.max(maxTri, tris)
      peak = Math.max(peak, g.children.filter((o) => o.visible).length)
      return local
    }
    for (const shop of [...site.shops, ...site.vendors]) {
      go(shop.desk ?? shop.window)
      const actor = g.children.find((o) => o.name === shop.uid + '/staff')
      assert(actor?.visible, 'missing ' + shop.uid)
      const q = actor.getWorldPosition(new T.Vector3())
      const actual = shop.clerk ?? {
        ...worldAt(shop, 0, 0.6),
        y: site.level + 0.4,
      }
      assert(Math.hypot(actual.x - q.x, actual.z - q.z, actual.y - q.y) < 1e-5)
    }
    for (const row of trails) {
      const midday = row.hours ? (row.hours[0] + row.hours[1]) / 120 : 12
      let actor
      for (const f of [0.1, 0.5, 0.9]) {
        const q = row.locate(row.length * f)
        go(worldAt(site.deck, q.x, q.z), midday)
        actor = g.children.find((o) => o.name === row.id && o.visible)
        if (actor) break
      }
      assert(actor, 'no actor ' + row.id)
      if (row.drink === 'water') {
        const cap = actor.children.find((q) => q.userData.cap)?.userData.cap
        assert(
          cap && cap.children.length < 6,
          'Bottle cap draws should be batched',
        )
      }
      const pos = actor.position.clone()
      const p = worldAt(site.deck, pos.x, pos.z + 0.3)
      if (row.frame === 'beach') p.strand = site.id
      const local = go(p, midday)
      assert(local?.community, 'missing contact ' + row.id + ' in ' + row.frame)
      const message = local.talk(pack, 'Jamie Lane')
      assert.equal(message.count, 1)
      assert.equal(message.tip.id, row.id)
      const progress = pack.locals.meeting
      // The pure test walks every metre. Here sample both endpoints
      // to exercise the actual pose and contact code on each surface.
      progress.meters = progress.end ? row.length - 0.42 : 0.42
      const goal = {
        x: progress.x,
        z: progress.z,
        strand: row.frame === 'beach' ? site.id : undefined,
      }
      for (let i = 0; i < 45; i++) go(goal, midday)
      assert(advanceCommunity(pack, goal, midday), row.id)
    }
    console.log(
      'PASS',
      site.id,
      low,
      'sampled peak before camera culling',
      peak,
      calls,
      maxTri.toFixed(0),
      'locals',
      Object.keys(pack.locals.friends).length,
    )
  }
}
