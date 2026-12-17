# Junction · PCH to the café

Start [145 m before the turn](/?drive=creek&near=1) or [3.24 km out](/?drive=creek). The demo takes the signed turn, follows Cross Creek Road and stops near Solstice Café. G toggles assistance. To try the other direction choose a highway destination from Travel. Walk to Robin with F, WASD and E, place an order and return to the car.

## Fixed views

Headless Chromium using software WebGL, one frame per camera including shadows. All six reported zero WebGL errors. Counts depend on actor phase and visibility. The two streets use the same local poses and lighting as Boardwalk with the corrected route station for Cross Creek.

| View | Draw calls | Triangles |
|---|---:|---:|
| [PCH approach](junction/creekJunction.webp) | 203 | 967,399 |
| [Facing inland](junction/creekInland.webp) | 216 | 915,958 |
| [Return to PCH](junction/creekReturn.webp) | 98 | 797,682 |
| Cross Creek crossing [before](boardwalk/after-creekCross.webp) / [after](junction/creekCross.webp) | 253 → 253 | 515,208 → 553,926 |
| Santa Monica street [before](boardwalk/after-smStreet.webp) / [after](junction/smStreet.webp) | 294 → 296 | 617,657 → 622,569 |
| [Service pose](junction/creekServe.webp) | 147 | 477,596 |

Run `node art/light-view.mjs /tmp/junction creekJunction creekInland creekReturn creekCross smStreet creekServe`. [Checkout at 1200 × 760](junction/menu.webp) is an additional UI capture. The standalone game grew from 35,922,615 to 35,939,117 bytes. Vite reports 25,402.02 kB for the gzipped main bundle, up 6.43 kB. Keeping the adjacent scene visible increases junction cost. First entry can still hitch as geometry is built. Laptop frame rates have not been measured.

## Simulation

- `node lab/town.mjs` checks the three street networks at 24 and 60 Hz, stopping for a crossing, clearing obstacles, transforming positions and headings, order validation, funds, rounding, duplicate charges and older inventory.
- `node lab/districts.mjs` drives with manual input through the opening both ways, bounds assisted travel per frame on two round trips, tests a start inside a blocked footprint and drives the longer approach with traffic. The checkout test orders a latte and a turkey club, checks the second preparation before debit and verifies $16.20 plus a $2.43 tip. The three districts also test a cold brew handoff.
- Only Cross Creek currently joins a through highway. Traffic populations reset at the frame boundary. The PCH junction is simplified and has no coordinated intersection signals. The simulated pedestrian signal is farther into the shopping street. Map segments are undirected and can contain gaps or service roads. Recovery can move a trapped car directly onto a checked stretch of road. A nearby drop-off may require a walk. The three product meshes represent categories. Recipes share hand motion and inventory slots.
