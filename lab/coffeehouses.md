# From the street to a table

Use **T → Explore the coast → Coffee stops** for a direct visit. The three quick starts below open the game on foot with a car parked nearby. Normal driving still passes the same open doors. Walk with W, use E at the counter for takeaway or E at an empty table, then Q for table service. C switches to the seated view. Use 3 to eat, 4 to drink and G to leave with Auto. A check mark in Travel means the player has paid for an order there.

| Play | Street | Signature order | Distance from mapped café point to game door |
| --- | --- | --- | ---: |
| [Paloma](../?coffee=paloma) | South H Street, Lompoc | Orange blossom latte and garden brioche | 6.2 m |
| [Saltline](../?coffee=saltline) | Pomeroy Avenue, Pismo Beach | Sea glass latte and a breakfast roll | 28.3 m |
| [Canopy](../?coffee=canopy) | Highland Avenue, Santa Cruz | Redwood maple latte and an orchard bowl | 39.4 m |

The distances are measured in the game projection, from the café point in the [tenant extract](../src/data/townTenants.json) to the centre of the selected front wall. A point can belong to a space deep inside a large building. None of the three establishes a particular door, current tenancy or measured interior. The [street and building survey](townBlocks.md) supplies nearby roads and Microsoft footprints with OpenStreetMap business hints. Door placement, floor elevation, business identities, art, menus, hours, people and service routes are authored or inferred. Gallery photos are neighborhood context. They cannot verify these interiors.

## What gets reused

- The [venue file](../src/builder/coffeehouses.json) selects lots by stable ID and sets appearance, schedule, regular, staff and specials. The existing frontage planner picks the street face. [Layout](../src/builder/coffeehouses.js) uses the existing metre transforms behind car boarding to rotate contacts, seats and service paths. Door and parcel checks work before anything is drawn. The sidewalk apron meets the actual road angle on each side.
- The wall batch cuts a real opening through a standard storefront when the close version is visible. The [front](coffeeFront.md), [room](coffeeRoom.md) and tables use that frame. Existing pastry scans, walnut, oak and stone, the espresso machine, planters and print renderer are shared. Paloma keeps the upper Art Deco trim. Distant buildings retain the closed, less expensive façade.
- The existing game menu, wallet, tips, receipt, usual order, stock and consumption, opening-time wait, table delivery and Auto walking systems own the interaction. Regulars use the existing schedules, skinning, seated motion, book, mug and laptop. An occupied table is held for the local visitor. The barista turns toward the player, the mobile server brings table orders and the counter order uses the existing preparation timer. There is no simulated brewing process.
- [Room audio](coffeeSound.md) adds synthesized sounds to Web Audio. The machine pans with the player's view. Nearby street sound is muffled inside. Hours control the café bed and staff. This remains an approximation. No sampled conversations or new external media are required.
- [House fronts](houseFront.md), [garden placement](lotGardens.md) and [window depth](windowStudy.md) also work outside the coffeehouse towns. House doors and most shop windows are decorative. View the [reuse review](reuseReview.md) for primary sources, asset candidates, integration checks and runtime cost.

## Extending the set

Choose a mapped storefront on an accessible branch. Use an unobstructed rectangular shop bay at least 8 m wide and 7 m deep with 3.24 m headroom. The façade must permit ordinary shop units and a centred entrance. Retain pedestrian routes and a free parallel bay. Set a unique ID, city, hours in minutes, prices in cents and supported meal presentation. A regular's hours must fall within service hours. Tables are numbered by their position in the room file, two chairs per table. The room accepts a rotated or translated footprint. Changing the dimensions or switching to a corner entrance needs a new compatible layout and clearance tests. Keep any special architecture in the building layer.

The three visits share one barista. Room groups are created within 190 m and kept for return visits. Interior and actor visibility is limited to 70 m and 38 m respectively. Near-door lookups reuse the block spatial index. For a larger rollout, pool patrons, evict distant room groups and their unique signage while retaining shared scan buffers. Measure GPU memory on target hardware before expanding coverage.

## Repeatable checks

- `node lab/coffeehouses.mjs` checks all three lots, eight chairs per room, payment once, schedule, sidewalk skew, audio transition and 4 cm samples of the staff paths. A fourth synthetic lot changes position, orientation, winding, corner, menu and table order.
- `node lab/coffeeTrip.mjs` runs a real browser with a controlled clock and presentation suppressed. It checks Travel, a regular, walking, blocking, counter and seated ordering, exact debit, table camera height, waiting until opening and Auto boarding. The on-foot test places the player beside the regular to check the greeting. It uses walking input for entering and moving between counter and table.
- Run `npm run lab:neighborhoods` for prior driving and walk checks as well. See the [comparison procedure](benchmarks/README.md) for rendered frames and costs. Use `COFFEE=paloma node lab/benchmarks/portable.mjs palomaRoom` for the self-contained game.
