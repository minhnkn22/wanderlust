import { specials } from './goldenRoute'
import { first, spacing, nearestStop, chargerZ } from './serviceLayout'
import { billboard } from './storefront'
import { plane } from './geometry'

const outlets = [
  [
    'Moonbucks',
    '#046142',
    '#fff6de',
    'COFFEE   •   BAKERY',
    'Iced latte & banana bread',
    '☾',
  ],
  [
    'MacChirp',
    '#bd2421',
    '#ffce32',
    'BURGERS   •   FRIES',
    'Chicken burger & fries',
    'M',
  ],
  [
    'Coop Fried Chicken',
    '#f2ede5',
    '#bd1c20',
    'HOT   •   CRISPY',
    'Fried chicken & biscuits',
    'CFC',
  ],
  [
    'Taco Chime',
    '#4a287c',
    '#ffc760',
    'TACOS   •   BURRITOS',
    'Fish tacos & guacamole',
    'TC',
  ],
  [
    'Crust Hut',
    '#b62324',
    '#fff3d6',
    'PIZZA   •   WINGS',
    'Margherita slice',
    'CH',
  ],
  [
    'Eight Twenty',
    '#136052',
    '#ff9b49',
    'OPEN   •   24 HOURS',
    'Hot dog & chips',
    '8',
  ],
]

export function brand(s) {
  return (
    specials.get(nearestStop(s)) ??
    outlets[
      (((Math.round((s - first) / spacing) - 3) % outlets.length) +
        outlets.length) %
        outlets.length
    ]
  )
}
export function neighbors(p, length) {
  return outlets
    .map((o) => {
      const base = first + (outlets.indexOf(o) + 3) * spacing,
        period = spacing * outlets.length
      let best
      for (
        let s = base + Math.ceil(-base / period) * period;
        s <= length;
        s += period
      ) {
        if (specials.has(s)) continue
        if (best === undefined || Math.abs(s - p.s) < Math.abs(best - p.s))
          best = s
      }
      return best === undefined
        ? null
        : { id: 'route', s: best, name: o[0], service: true }
    })
    .filter(Boolean)
}
export function marquee(shop, brand, m, bulbs) {
  const sign = billboard(brand)
  for (let s of [-1, 1]) {
    const z = 12 * s
    m.box(9, 5.72, z, 5.35, 1.84, 0.34, 0x26303b)
    plane(shop, sign, 9, 5.72, z + 0.18 * s, 5.25, 1.73, s < 0 ? Math.PI : 0)
    bulbs.box(9, 4.78, z, 5.32, 0.053, 0.385, 0xffe2a3)
    // Twin fast chargers with red returns, status bar and looped lead
    const station = s * chargerZ
    m.box(11, 0.18, station, 0.82, 0.29, 1.18, 0x887e76)
    m.box(11, 0.055, station, 0.85, 0.095, 1.21, 0x504b44)
    m.box(10.88, 0.346, station, 0.404, 0.052, 0.832, 0x363a3d)
    for (const a of [-1, 1]) {
      m.box(10.59, 0.18, station + a * 0.466, 0.014, 0.113, 0.154, 0xf4b852)
      m.box(10.68, 0.457, station + a * 0.301, 0.04, 0.21, 0.025, 0x494843)
    }
    for (let a of [-1, 1]) {
      m.box(10.88, 1.13, station + a * 0.337, 0.37, 1.87, 0.146, 0xfaf5eb)
      m.box(10.862, 1.13, station + a * 0.251, 0.335, 1.48, 0.059, 0xd2232e)
    }
    m.box(10.88, 1.914, station, 0.371, 0.38, 0.8, 0xfff5eb)
    m.box(10.88, 0.47, station, 0.371, 0.55, 0.8, 0xfff5eb)
    bulbs.box(10.68, 1.904, station, 0.016, 0.054, 0.52, 0x43edbd)
    const pt = (t) => [
      10.622 - 0.074 * Math.sin(t * 3.142),
      1.61 - 1.32 * Math.sin(t * 3.142),
      station + 0.399 * Math.cos(t * 3.142),
    ]
    for (let j = 0; j < 16; j++)
      m.pole(pt(j / 16), pt((j + 1) / 16), 0.025, 0.025, 0x161b22, 5)
  }
}
