# California motor courts

The 19 fictional lodges in `src/builder/motorLodges.json` range from Tidepool on the Malibu stretch at 27,456 route metres through Fogline on the San Francisco approach at 718,656 m. Each is at least 2 km from the nearest pump plaza. An active lodge offers a marked parallel pull-in, separate office and room 01 entrances, a staffed reception desk and a guest bed. The other three rooms are façade detail. These sites represent a playable adaptation of a California motor court and have no claim to a real land parcel, business or current availability. The driveways also simplify access from limited-access roads.

## Add another location

Supply a stable local key, display name, station in metres and a palette ID in the versioned pack. Keep the station a multiple of six to align with the highway strips. Base each on a straight 84 m interval with clearance to both sides. Keep at least 180 m to other access points, avoid existing parks and elevated crossings, and check for service links and measured buildings behind the pad. The current pack's stricter tests require the nearest fuel plaza over 2 km away. The chosen stations are near the midpoints between the game's fuel stops with small adjustments for grade, curvature and off-road destinations.

The road frame is right-handed with +X inland, +Y up, +Z back towards the start of the drive. World transforms use the same functions as vehicle boarding. All lengths are metres. The nearest pad determines grade constraints, guard openings, terrain cuts, foliage and local building exclusions. The inn never changes the fuel or rental station search. Room 01 is to the right as you face the office. `lodgePlan` owns the desk and guest-room targets and collision footprints. A 30 cm apron transition accommodates the 5 cm rise onto the covered walkway. The outer parking pad blends back into the road shoulder.

The original motor-court recipe in `src/motorLodge.js` uses the project's existing geometry batches, stock textile maps, shared coastal prints and plants, animated walker and road-stop lighting. No additional asset downloads, outside art or separate licenses are needed. The façade is shown within 360 m. Entering a 61 m radius builds the guest room, desk furniture and clerk and enables the close-up details. The game can evict the entire render group. Saved room keys belong to the journey.

## Checks

- `node lab/lodges.mjs` validates pack reordering and relocation, straightness, grade, spacing, bridge and guard clearance, wall and furniture contacts, the ramp every 25 mm, and 5,624 movement samples at all 19 sites.
- `ALL=1 PROBE=1 node lab/motorCourts.mjs` exercises the streamed road and tests the ground height plus pedestrian clearance from the shoulder to both rooms in Chromium. It does not drive the agent.
- `REVIEW=/tmp/motor-courts node lab/motorCourts.mjs` captures the Malibu exterior and lobby at dusk and a darker Big Sur room. It reports mesh triangles and frame totals. Keep camera poses and matching light fixed between variants. The initial 1120 × 680 review recorded 402 calls and 1,094,108 triangles for the first exterior, 294 and 1,063,452 for the desk and 214 and 610,386 for the Big Sur room. These figures predate the split doors and clerk update. The full scene contributes to each total. A software-rendered image cannot establish laptop frame rate.

## Fixed review after the first pass

The first lobby view showed a trader's sunglasses and a clipping apron on the front-desk clerk. The second uses the fixed portrait and skinned staff uniform. The moving doors now remain visible and slide side to side. The room ceiling has a warm finish. These views preceded the last adjustment to the projection exclusion for the rear eave. Each updated motel accounts for at most 46,382 visible geometry triangles in these checks. The two modules and placement file total about 17 KB before bundling.

| 1120 × 680, software Chromium | First pass | Revision | Revision frame calls | Revision frame triangles |
|---|---|---|---:|---:|
| Malibu exterior | [Before](motorCourts/before/entry.png) | [After](motorCourts/after/entry.png) | 443 | 1,106,704 |
| Malibu reception | [Before](motorCourts/before/office.png) | [After](motorCourts/after/office.png) | 324 | 1,081,098 |
| Big Sur guest room | [Before](motorCourts/before/bed.png) | [After](motorCourts/after/bed.png) | 227 | 604,208 |

All three captures reported zero WebGL errors. The 19-site probe checked both room approaches at each lodge. Separate trip tests exercise purchases and walking. The first geometry review alone did not catch a walking controller rejecting the abrupt step onto the forecourt. The ramp now has a dedicated grade test.

### Arrival and rest

A route stop is a handoff. Cruise has to reach zero speed before returning the service event. The normal door animation and the foot pathfinder then carry out the visit. The independent road-only endurance harness in driveFixture.mjs models the human stop boundary with unlimited groceries. Never use that harness to validate shop reachability, the economy or stop frequency.

Run `npm run lab:stops` for decisions, navigation and an accelerated Chromium replay. In both travel directions a hungry driver with an empty bag, low charge and urgent restroom need should exit, attach the cable, shop, pay $12.25, take bites and sips, use the bathroom, disconnect, board and pass the original stop by 138 metres. The two motel replays verify the wallet, energy and resumed destination after one night and one nap. The exhausted manual driver brakes from 11 m/s to rest before passing out. Interactions use simulated time. The browser replay omits most rendering.

The [bed view](motorCourts/after/sleep.png) uses the shared skeleton, a fitted reclining pose and two dissolves. Ground contact remains by the bed so waking up restores a walkable position. The cover stays fixed. The sleep frame reported 329 calls, 1,207,256 triangles and no GL errors on software WebGL. Beds at older town hotels are still represented by the front desk transition. The clerk and pump poses do not simulate a hand gripping a card or a cable. This is a gameplay model of tiredness, independent of real sleep or caffeine physiology.
