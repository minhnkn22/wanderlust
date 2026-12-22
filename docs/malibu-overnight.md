# Assisted water stops before a motel

## Reproduction on 06385e2

The [earlier stop policy](malibu-needs.md) allowed 48 water for an upcoming
stay only after energy fell below 34. A driver with 34.4 energy and 31 water
could pass the last reachable shop, become tired enough to stop at a motel
and lose 20 water during a full night.

The [Node regression](../lab/overnight.mjs) starts 430 m before the shop at
22:00 with an 85 mph cruise setting, an empty bag and $55.75. It advances
the actual trip clock at 14 m/s with the 0.2 highway rate. It allows 18 s
on foot before reception, the desk and sleep actions, and 10 s to return.
It dispatches shop actions at their anchors and advances their durations.
Walking between shop shelves, traffic, mileage credits and rendering are
excluded. These are representative cases. The original review's 4,000
inputs were unavailable in the checkout.

| Direction | Shop / motel / next shop in route metres | Water at next shop on 06385e2 | Water after fix |
| --- | --- | ---: | ---: |
| North via Solana | 413844 / 416322 / 418644 | 0 | 38.22 |
| South via Sequoia | 490644 / 488298 / 485844 | 0 | 38.22 |

Both baseline trips ended this interval with $1.75 unused. Both corrected
trips bought one 500 ml bottle for $1.75, took four 125 ml drinks, paid $54
at reception and woke with 100 energy and comfort. The onward pin stayed
in place.

## Decision and limits

* [Stop selection](../src/roadBreak.js) checks the gap from the last
  reachable shop to a lodge before the destination. It skips the extra
  stop when the two approaches are too close to brake twice. It projects
  fatigue and caffeine decay between braking points at 14 m/s or the lower
  cruise setting. The actual driver still selects a lodge at energy below
  34. The projection can select an earlier shop only.
* The estimate uses the longer sleep possible now or at projected check-in,
  allowing 30 s for braking and walking. It keeps the ordinary 30 water
  and planned stay or overnight 48 water allowances. Only slow drives with
  a reachable stay can require more, based on one shop interval, the
  [sleep debit](../src/rest.js) and 10 water for walking and service. Keep
  the estimate aligned with the highway clock in play.js and drain in
  journey.js. Queues, low starting supplies and unusual delays can still
  exhaust water.
* Shopping leaves enough for the projected room or the existing $18 nap
  fallback when affordable. A paid key needs no second reservation.
  The shelf, register and desk remain responsible for actual transactions.
  With exactly $54, no stock and a planned full night, buying even one
  bottle would sacrifice the full stay. The planner preserves the room.
  The road controller cannot see the wallet, so a car may pull in even
  when no purchase is possible.
* At the bed, [assisted visits](../src/roadVisits.js) can finish real
  sips before surrendering a matching key. They cover sleep plus five
  water for the return to the car, when stock permits. Manual sleep,
  key storage, prices, sleep benefits and save fields are unchanged.

Run `node lab/overnight.mjs` directly or as part of `node lab/restStops.mjs`.
Both passed on Node 24.18.0, including the $19.75 nap and bottle, empty
wallet, serialized key with one open sip, manual turn-in, shorter route,
slow cruise, dusk, caffeine and moved lodges. The lodges, Golden Journey,
living, guide, California Morning and opening Node checks also passed.
Full regression, browser driving and production build passed in the combined release. The original 4,000 generated cases were not available.

## Integration

The planner and game now share routeClock, including the lower-speed curve. The regression checks forward and reverse clock rates and completes desk payment and sleep in both directions with exactly $54. That case buys no water, finishes with zero cash and no outstanding key, and restores energy to 100. It cannot guarantee hydration without supplies. The two $55.75 examples still reach the following shop with 38.22 water. Node checks passed with the new sound and exit-queue changes in place.
