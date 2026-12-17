# Ocean Avenue to the Pacific

[Start at the crest](/?incline) · [Seven comparisons](/incline.html)

The guest room, café, Ocean Avenue and the California Incline share the Santa Monica street graph. At the end of the decline the steering controller hands off to the coastal route. The through lane has an exit speed target of 15 m/s, subject to bends, signals and clearance. A real destination still ends at rest. The district and highway overlap geographically near the join. The gateway is a game connection and mileage there is approximate.

## Reproduce

Use npm ci and the driver preparation in README.md when starting from the downloadable source. From the project directory run these checks in sequence. The image directory must exist before capture.

```sh
mkdir -p lab/new-incline
node lab/incline.mjs
MORNING=1 node lab/north.mjs
SCENIC=1 REVIEW=lab/new-incline node lab/north.mjs
BLUFF=1 REVIEW=lab/new-incline node lab/north.mjs
DRIVER=after REVIEW=lab/new-incline node lab/north.mjs
LIVE=1 REVIEW=lab/new-incline node lab/north.mjs
LOGIC_ONLY=1 npm test
npm run build
node lab/companionReview.mjs --incline
```

The full morning run reached the highway after the paid table order, with 60 mph peak town speed and zero rescue attempts. A second drive at 16:33 exposed a stop at the gateway. After changing the controller it crossed at 15.02 m/s and reached station 509 m at 38 m/s fifteen seconds later. The two runs start from different positions. The shortcut and both manual and assisted junction tests supplement the full morning check.

The live panel check measures time and displacement while in the bag, keyboard, travel planner, journal, studio, expanded CarOS and cabin. It verifies that the pause action freezes both quantities, the maps zoom and reset, the walking keyboard describes Space, and a stopped vehicle can pay at the meter and transfer supplies. The independent geometry test checks translated and unshifted ramps, two viewport shapes, turns in both directions, named portions and a rotated parking strip. The interactive chart shares the route geometry with the phone. The route line across towns uses the highway frame. Surrounding coastline outside the road corridor is simplified and the decorative margins are hand drawn.

## Fixed views

Chromium with SwiftShader, 1200 × 760, forced render quality 1. These are submitted draw calls and triangles for a full capture including auxiliary passes. All shown captures reported zero WebGL error. The first terrain baseline is the expanded map before the slope and scenery work. The crest comparison isolates the grass clipping repair. The last two baseline frames use the old HUD. The road HUD viewpoint starts on the verge, close to the Pier Avenue crossing.

| View | Earlier calls | Earlier triangles | Revised calls | Revised triangles |
| --- | ---: | ---: | ---: | ---: |
| Ocean Avenue | 241 | 1,312,649 | 289 | 2,634,333 |
| California Incline | 230 | 1,200,774 | 259 | 2,212,708 |
| Pacific light | 283 | 1,479,057 | 305 | 2,392,065 |
| Crest repair | 207 | 2,215,679 | 207 | 2,217,875 |
| Road HUD | 368 | 1,503,529 | 371 | 1,633,451 |
| Pause menu to keyboard | 246 | 970,896 | 308 | 1,422,795 |

The full route frame recorded 329 calls and 1,527,280 triangles. The new Ocean Avenue frame roughly doubles submitted triangles. Use adaptive graphics for smaller devices. No hardware frame-rate claim follows from software rendering. The production JS chunk grew from 45,397.96 to 46,483.33 kB, or 29,064.90 to 29,413.40 kB gzip. Standalone size grew from 46,021,746 to 47,114,773 bytes.

These views retain the original game art direction. The building footprints and streets are derived from map data. The height profile, textures, trees, balcony details, people, service interactions and parking rate are approximations. The meter issues an expiring receipt without enforcement. The shower is a timed interaction with audio. The trunk is an inventory per vehicle model, with no lid animation. Navigation uses lane geometry and nearest street labels. It does not have live routing, lane closure or traffic feeds. Some ambiguous forks may still need additional authored signs.
