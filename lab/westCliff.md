# West Cliff Drive

The drive starts on the existing Highway 1 route. Take the Laurel Street turn in Santa Cruz, turn onto California Street, take Bay Street down to the ocean and follow West Cliff Drive to Swanton Boulevard at Natural Bridges. The full coastal street model is 4.24 km. Bay Street joins about 200 m west of the eastern end. The connected route includes the approach through town.

## Try it

Open Travel with **T**, select **Explore the coast**, then choose **Drive from here** under West Cliff Drive. **Start on Highway 1** skips to 245 m before the exit. The large image starts on the coast. Select a link below for an isolated start that leaves a normal journey save alone.

* [Sunset from the car](../?westcliff=drive&hour=17.3&view=driver) or [start before the turn](../?westcliff=turn&hour=16.9).
* [Walk to the Surfing Museum](../?westcliff=light&hour=17.45) or [watch the breakers at Mitchell’s Cove](../?westcliff=mitchell&hour=15.75).
* [Sunset at Natural Bridges](../?westcliff=arch&hour=17.36) or [compare the six views](../benchmarks.html#cliffArch).

**G** toggles automatic driving. **F** steps out when stopped. On foot, **L** offers the Surfer Monument, Lighthouse Point, Lighthouse Field, Mitchell’s Cove, Whale Point and Natural Bridges. Select a destination to follow the coast path. Hold **Shift** to run, or press **G** during a walk to take over. **E** uses a nearby bench. When standing at the final overlook, **G** returns to the car and starts the drive back to Highway 1. From earlier stops the automatic drive can continue toward Natural Bridges.

## How it fits together

The [survey](cliffSurvey.md) anchors the coastal drive to the existing Santa Cruz road graph. [Road sampling](../src/cliffRoute.js) provides a centre line, tangents and elevation. The [walkable cap](../src/cliffGrade.js) samples the triangles that the game actually draws. The [stop recipe](../src/builder/cliffStops.json) supplies the entry, named streets, turn indices, points of interest, seats, foot approaches and geographic frame. The on-screen map and Travel links use this frame.

[Driving](../src/cliffDrive.js) uses the existing vehicle arcs, multipoint turn planner, side road entry and highway merge. Three paths cover both sides of the Bay junction and a through drive. Drivers slow for bends and follow street directions. The HUD also identifies upcoming landmarks. The highway traffic controller now reserves space at the intersection when returning from a side street, allowing vehicles in the crossing to clear it. [Walking](../src/cliffWalk.js) follows the curb and uses reversible approaches for the museum and arch. The rendered gravel path uses the same waypoints. An earlier straight approach cut across a cove.

Reuse the [building](cliffHouses.md), [tree](cliffTrees.md), [lighthouse](cliffLight.md), [rock and surf](cliffCoast.md) and [people, wildlife and sound](cliffLife.md) modules. Each study lists the references, tests and what was estimated. For a new area, supply a new street survey, local coordinate frame and approach, re-bake the data, configure the landmarks and check the turn geometry. The current coastal renderer assumes a generally south-facing shore. It still needs an adapter for a differently oriented coast. The Santa Cruz scene is registered directly in the highway world.

## Validation and cost

Run `npm run lab:cliff` for geometry, drivable clearance in both directions, parked cars, the two eastern starts, planting, landmark access, shore and activity tests. `npm run lab:cliffTrip` drives the real game loop in Chromium with rendering suppressed. The trip checks the highway turn, stop, car exit, walking menu, arrival at the arch, save and restore, return to the car and rejoining traffic. A relocation throws. A second run starts at the lighthouse. These scripted checks use fixed simulation steps. They cannot certify every traffic arrangement.

Run `node lab/benchmarks/capture.mjs cliffBluff cliffRoad cliffLight cliffArch cliffHomes cliffSurf` for fixed cameras. Each previous frame uses the same lens and position in the waterfront build. Select **After** in the gallery for the new scene. The six frames measured 107 to 218 draw calls and 457,289 to 674,697 triangles on the main render. The complete chase camera including other passes reached 469 calls and 1.93 million triangles in a sample near Bay Street. These are geometry counts. Everyday laptop frame rates still need hardware testing. The geographic and scene recipes occupy about 0.9 MiB before compression. The standalone game grew from 69,212,946 to 70,628,912 bytes. The optional comparison gallery loads separately.

The mapped coastline, building footprints and road grades constrain this interpretation. Façades, rooms visible through windows, plants, the arch opening, pedestrian activity and waves are estimates. The museum and homes are exteriors. The new side streets provide visual context. Free walking is along the bluff and path, with the beach coves below as scenery. Moving local traffic on the new coastal street and real-time road closure information are outside this build. See [data and licences](../DATA.md).
