// All amounts use the same integer minor units as the general store.
export const stock = {
  barber: ['hair', 'hairColor'],
  boutique: ['top'],
  outlet: ['denim', 'shades'],
}
export function items(o) {
  return {
    top: 'top/' + o.top + '/' + o.jacket,
    denim: 'denim/' + o.denim,
    shades: o.shades ? 'sunglasses' : '',
  }
}
export function quote(live, draft, shop, wallet) {
  const owned = new Set(
    [...live.owned, ...Object.values(items(live))].filter(Boolean),
  )
  const first = !live.created && !shop
  const next = items(draft)
  const changes = Object.keys(stock).flatMap((kind) =>
    stock[kind]
      .filter((k) =>
        k in next ? next[k] && !owned.has(next[k]) : draft[k] !== live[k],
      )
      .map((k) => ({ kind, k })),
  )
  const missing = !shop
    ? null
    : changes.find((c) => shop?.kind !== c.kind)?.kind
  const cost =
    missing || !shop ? 0 : changes.reduce((sum, c) => sum + shop.rates[c.k], 0)
  return {
    missing,
    cost,
    first,
    ok: !shop || (!missing && wallet.cash >= cost),
    owned: [...new Set([...owned, ...Object.values(next).filter(Boolean)])],
  }
}
export function offer(plan, v, pack) {
  if (pack.job || v.parking || (!v.retail && v.kind !== 'cafe') || !plan.mall)
    return null
  const choices = v.retail
    ? plan.venues.filter((b) => b.kind === 'cafe' && !b.parking)
    : plan.shops
  if (!choices.length) return null
  const b = choices[(pack.deliveries || 0) % choices.length]
  return {
    from: v.uid,
    to: b.uid,
    parcel: v.retail ? 'Pickup parcel' : 'Coffee carrier',
    pay: plan.region.trade.delivery,
    destination: {
      delivery: true,
      id: plan.id,
      name: b.name,
      s: plan.station,
      ...b.door,
      venue: b.uid,
    },
  }
}
export function handOff(pack, uid) {
  const j = pack.job
  if (!j || j.to !== uid) return 0
  pack.job = null
  pack.cash += j.pay
  pack.earned = (pack.earned || 0) + j.pay
  pack.deliveries = (pack.deliveries || 0) + 1
  return j.pay
}
