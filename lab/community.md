# Coastal walks and local people

Approach someone on foot and press E. A local can take the lead on a walk, a short run, a dog walk or a surf check. Follow them in either direction. They slow down and wait if you stop. Arrive together to hear their personal recommendation and receive one bottle of water. The reward is available once per person. Return later for a greeting by first name and an occasional wave. An invitation never limits movement. Talking to another walker can start a different walk immediately.

The routines are fictional. Streets, planks and sand come from the waterfront and beach plans. Names, conversations, walking times and particular paths are authored for the game. Runners and surfers share the existing body rig. The surf check involves carrying a board along the beach. It does not grant a board or start a lesson. The recurring routines are local schedules. They do not simulate an unseen commute between districts.

## Reproduction

Add an entry keyed by the district's stable ID in `src/builder/community.json`. The existing waterfront `people` rows also work. Preserve their names because they form part of the legacy IDs. New trails require an ID, name, two points in metres, a frame, a kind, a reply and an additional local tip in `again`. A label and local opening window in minutes are optional. Use `walk`, `run`, `surf` or `dog`. Ordinary walkers can carry `coffee` or `water`. The optional couple and angler use the existing sign and fishing placements. Each staffed shop supplies its own world-space clerk position. The kiosk position follows the opening in the existing trailer.

| Frame | Coordinates |
| --- | --- |
| deck | X and Z in the original pier frame, including any sideways displacement at a bend |
| street | X and Z in the district plan, on the graded approach or plaza |
| link | Distance from the start of the approach, then signed perpendicular distance from the centerline. Both points must lie on the same graded segment. |
| boardwalk | X and Z in the amusement park's frame |
| beach | X along the beach, Z measured from the local shoreline, negative on dry sand |

The game keeps social history in `pack.locals.friends` and one optional invitation in `pack.locals.meeting`. The save contains plain values including progress in metres, walking direction and world destination. The movement logic stays in `community.js`. Character poses, terrain contact and clothing are local to the Three.js scene. Schedule transitions currently happen at the defined local minute. Active invitations persist past closing. Pedestrians make space for the player when the adjacent lane is clear. This is not a general crowd navigation system.

## Art and cost

The [existing reuse review](reuseReview.md) covers the body, motion, rights and the available alternatives. Use the game's dressed skinned actors, fixed portraits, CMU walk and jog clips, café gesture timeline, bottle, coffee cup, dog and longboard. These share the grip and ground contracts. Importing a second skeleton from a character catalogue would require new skinning and grip validation. The existing Three.js Meshopt integration retains the same detail levels. Its [BufferGeometryUtils](https://threejs.org/docs/#BufferGeometryUtils) extension groups rigid bottle-cap details by material. The new visor is original procedural geometry in head-local metres facing +Z, 120 triangles and one mesh. No new network assets, rigs or dependencies are required. The combined encounter code and data including the existing wharf coordinator are about 12.9 kB gzipped before bundling.

## Verification

Run `node lab/community.mjs`. The two sites supply 54 walking contacts plus optional photographers and anglers. The test covers 23,293 clearance samples, 108 outings with save and restore, both ends of each trail, waiting, surface separation, repeat greetings and a translated, rotated and reordered fixture. Additional regressions are `node lab/crowd.mjs` and `node lab/living.mjs`.

Run `node lab/communityActors.mjs` separately for the slower Node 22.15+ rig check. It stubs texture drawing, loads the application's skeleton and checks world matrices, both graphics settings, each walking contact, six clerks and four trailer staff. It prints the peak sampled actor count, visible mesh count and triangles after mesh simplification is ready, before camera culling and shadow passes. This measures submitted geometry candidates, not a hardware frame rate.

| Site and graphics | Peak actors | Peak meshes | Peak triangles |
| --- | ---: | ---: | ---: |
| Pismo, economy | 9 | 80 | 75,397 |
| Pismo, normal | 13 | 125 | 105,647 |
| Santa Cruz, economy | 5 | 73 | 77,974 |
| Santa Cruz, normal | 10 | 115 | 93,136 |

The seven city walkers use the Laurel Street, Pacific Avenue, Front Street and Second Street segments of the Santa Cruz approach. Their path sits 5.8 metres from the roadway center. A sidestep remains between 5.61 and 5.99 metres to avoid edge furniture and the travel lane. The regression checks both extreme offsets against the link's grade. Use the `cruzPacific` benchmark at 15:42 to inspect two of these walkers.

For other repeat views use local noon. In the plaza look from street (38, 98) toward (38, 88). On the midway look from boardwalk (136, 34) toward the station at (136, 21). On the beach look from the first surfing route's midpoint plus six metres toward the sea back toward that walker. Compare at eye height, then stand still to check the guide's turn, return, first and repeat greetings, cap lift, cup tilt and ankle placement. Numeric tests do not assess the final lighting, framing or animation quality.
