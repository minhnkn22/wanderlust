# Malibu One · Assisted long drives

## What went wrong

In the [continuous run at 1eb1ac4](../records/runs/california/fort-point.jsonl) the patio guest walked straight back to the car. The indoor restroom trigger in `play.js` never fired. Comfort was already zero at the first gateway. Later, cruise kept a distant lodge as its next stop even when water or comfort fell on the way. Water reached zero after Solana and comfort reached zero before Sequoia. The final district used 526 seconds at the full town clock, starting with just 21 water and 42 comfort.

## Changes

- After an assisted meal with a pin outside the district, a guest below 65 comfort walks to the café counter if its catalog offers a restroom. The existing indoor interaction runs there and credits comfort on completion. Local meal routes keep their usual return to the car.
- Cruise rechecks the next reachable shop while a more distant room is planned. It keeps a committed approach when there is no earlier shop within braking range. The ordinary water and comfort thresholds rise from 22 to 30 to cover the approach, walk and checkout. The last shop before a planned stay allows 48 water and 36 food, including the potential eight-hour sleep debit of 20 water and 16 food.
- The last eligible shop before a district pin uses the existing directional station grid and destination clearance. It checks for 88 water, 60 food and 80 comfort. This allows about ten minutes in town at the rates in `journey.tick` plus some approach and interaction time. Shopping there aims for 110 combined hydration points in the player and bag, counting open bottles. The existing portion loop stops drinking at 83 or above, leaving surplus in the bag for use in transit. A tight budget can cover one bottle and chips for $4 before buying more water.
- The same shop path, shelves, register, prices, room keys, consumption actions and restroom service apply. The driver can take over as before. The pin, save format, travel clock, need drain, fuel model, difficulty settings and manual controls are unchanged. No new assets, libraries or location-specific rules.

## Focused checks

Node 24.18.0 on macOS. `node lab/restStops.mjs` covers both directions, earlier shops versus a room, braking, a shortened route, district versus highway pins, partial containers, no cash, constrained budgets and full baskets. The existing Golden Journey, lodges, opening, living, guide and California Morning Node checks passed.

Run `dev-server run --name wanderlust-needs -- env NEEDS=1 FRAME_W=640 FRAME_H=400 npm run lab:morning` for two accelerated Chromium segments. The second sets a separate approach state. Both use game frames with most rendering suppressed.

| Segment | Food | Water | Comfort | Energy | Observed payment |
| --- | ---: | ---: | ---: | ---: | --- |
| Fresh Dewey departure through the first gateway | 37.41 | 36.17 | 40.99 | 63.30 | $20.13 at the patio, restroom action at the café counter |
| Last 3.5 km of highway through Fort Point | 39.61 | 28.19 | 43.22 | 8.97 | $12.25 at the shop from a $15 wallet, excluding mileage credit |

The second fixture started with empty supplies and 41 food, 28 water, 47 comfort and 33 energy. Its lowest need over the entire segment was 8.97. After the run the payment assertion was tightened to the observed value, the planner's existing-stop check was bounded by the route end, and the low-budget rule was narrowed to affordable snacks. Node checks cover the latter two cases.

The reserves are estimates. Long delays, depleted starts after the last reachable service, or insufficient funds can still exhaust supplies. An unaffordable room can still require manual help. No free replenishment or guaranteed arrival minimum is implied. Continuous replay, real-time performance, full regression and production build belong to the assembled milestone.
