# Highway to the waterfront

## Repeating the drive

Attach a waterfront to a surveyed highway junction and a connected block anchor. Its `approach` carries the junction `n`, the outward side street `a`, preferred station `d` in metres and the sign of curb offset `u`. The street frame measures distance away from the junction and positive offset to the right. The first point of `site.walk` is the pedestrian handoff. Keep the highway navigation pin at `site.approach.n.s`. Inland-facing parking needs a clear turning area, an open driver's door and space to pull out again.

The [arrival controller](../src/arrival.js) gives the regular cruise controller a temporary target before the stop line. It waits for the inbound green, finds a tangent into the branch from the actual lane, scans curb positions and validates the return approach. It handles a shift to the right curb and a three-point turn to face inland when feasible. Each movement reuses recovery steering arcs and the usual three body probes. Persistent obstruction returns control to the game. Traffic, live sidewalk objects and blocked doors can change the available positions.

The pedestrian leg follows the shortest connected streets by length to the anchor. The local walker checks each stretch and the driver's exit against collision geometry. The resulting world coordinates can be reversed on return. This is an estimated route along safe space in the game, with no claim of exact legal parking or surveyed pedestrian right of way.

## Checks

Run `node lab/arrival.mjs` in Node 24. Eight runs approach from 188 m away in both lanes and both directions on the Pomeroy Avenue and Laurel Street approaches. Checks cover signal and obstruction holds, continuous position through gear changes, parked vehicles from the street catalog, door clearance, pedestrian access to the first waypoint and a valid return to the road. `node lab/sideReturn.mjs` and `node lab/signalDrive.mjs` exercise other junctions. The fixture uses a conservative road envelope and static parked cars. The live edition also checks streamed objects and moving road users.

On Laurel Street, a parked car at 20.68 m along the branch could trigger roadside recovery on the way back. The old return path passed its 1.02 m planning probes but failed the live 1.09 m centre check. The [return controller](../src/sideReturn.js) now uses the same reserved curb row as [street parking](../src/curbBays.js) and adds 34 cm of steering clearance. The regression samples the return at intervals of 9 cm or less. A separate Chromium check drove to each waterfront, parked, saved on foot, reloaded, reboarded and resumed cruise through the intersection without relocation. Moving traffic was disabled for that check.

## Boardwalk sound

[Midway audio](../src/midwaySound.js) reads the ride configuration, elapsed ride seconds and speed in metres per second, plus normalized midway proximity and a restaurant flag. A cable car passes pairs of rollers at the spacing of the tower bays in both directions. The coaster estimates lift chain engagement from speed and wheel impacts from integrated distance. Existing Web Audio wind, low road noise and oscillator buses supply air, wheel rumble and motor hum. The shared coffeehouse conversation loop also runs outdoors without its door chime or equipment. The occasional prize, passing train, grill and dish sounds are original ambient effects. They represent a busy street independently of guest count or the timing of a particular food order.

Run `node lab/midwaySound.mjs` to compare two configurations at 15 and 60 updates per second, including different cable lengths, tower counts, seat speeds and ride IDs. The test checks scheduled events, gain and mute. Perceived loudness and speaker balance need a separate listening pass.

## Reuse and cost

Existing systems supply the route graph, traffic-light phases, braking model, kinematic arcs, reverse manoeuvres, A* walker, door landing, spatial audio and noise buffers. See the [reuse review](reuseReview.md) and [pier sound catalog review](wharfSound.md). The [three-pathfinding package](https://registry.npmjs.org/three-pathfinding/latest) version 1.3.0 measures 368,010 bytes unpacked and allows local browser distribution with the [MIT notice](https://github.com/donmccurdy/three-pathfinding/blob/master/LICENSE). It would require a navigation mesh and still leave turn radius, reverse gears and signal timing to the game. The installed Rapier package adds no route or curb selection. The shipped solution reuses the live collision queries with no new library, recording, graphics asset, media request or persistent audio node.
