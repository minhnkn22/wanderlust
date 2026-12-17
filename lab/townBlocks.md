# From highway to main street

[Approach Lompoc](../dist/index.html?mile=137.16&hour=14) and follow the turn from Ocean Avenue onto North H Street. Switch to manual for a detour down West Ocean. The phone draws the return to Highway 1 at street zoom. Stop, get out and use **E** near someone on the sidewalk for directions. Use **G** in the car to resume the journey. The [northwest corner comparison](../dist/benchmarks.html#lilley) shows the change from the same camera, with an independently photographed view nearby.

## Coverage and confidence

The [road survey](townStreets.md) found 191 junctions on 20 named main streets. Reserving service pads, viewpoints and entrances leaves 185 junctions with 283 short branches. The mapped position and initial bearing guide each branch. Lengths range from 22 to 80 m. Their width, median, grade and straight continuation are estimates. The [connected block survey](blockNetwork.md) extends 60 branches in five towns, with 173 street segments over 17,123 m and 18 independent loops entirely off the main route. The other 223 arms still end after a short detour. Moving traffic follows the original route. These are selected sections of the street grid.

[Drive West Ocean](../dist/index.html?block=lompoc-14~lompoc-7) or [ride back from King Street](../dist/index.html?block=cruz-1~cruz-2&auto=1). The block parameter takes two node IDs in travel order. Reversing them places the car on the opposite side facing the other way. These test links start in the middle of a segment at least 25 m long. Keep long-lived saves keyed to stable stops, because adding a new junction may change node numbers on the next bake.

The [building survey](townLots.md) uses five 1.5 km windows. The following counts apply **after** screening for roads, water, services and access. Up to 375 m either side of the main route is in scope. Model-derived heights are estimates. The exterior design is inferred. Buildings beyond these windows still use earlier data and recipes.

| Corridor | Accepted footprints | With a height estimate |
| --- | ---: | ---: |
| North Oxnard Boulevard | 992 | 782 |
| East Ocean Avenue and H Street | 863 | 467 |
| Guadalupe Street | 298 | 251 |
| Dolliver Street | 561 | 501 |
| Mission Street | 1,402 | 1,344 |
| Total | 4,116 | 3,345 |

The [street photo ledger](benchmarks/townPhotos.md) records each camera's relation to the driving route. Lompoc has the strongest evidence. Look for the green projecting canopy, pale cornice and corner return on the northwest side, and the different parapet across the avenue. The downtown block still differs in setback, corner curvature, window proportions, tree size and shop names. The [frontage pack](blockFaces.md) uses two hand-authored accents here. Other frontages use inferred palettes, mapped business categories where available and original signage. The new doors are scenery. The existing playable businesses keep their entrances and services.

## Using the same street system elsewhere

1. Register the road in the regional survey. Preserve station distance in metres and X east, Z south, Y up. Follow the [branch extraction recipe](townStreets.md) and [footprint recipe](townLots.md). Keep Microsoft and OpenStreetMap inputs separate, with their [terms](../DATA.md).
2. Use the shared [drive path](../src/drivePath.js) for through traffic and elevation. The [network](../src/townNetwork.js) stores junctions against the unsmoothed geometry. Local distance is measured away from the junction and lateral offset to the right. [Cross streets](../src/crossRoads.js), sidewalk height, [map](../src/townChart.js), [building collisions](../src/townBlocks.js), parked cars and pedestrians all refer to those axes. The road stays rounded for steering. The flat branch surfaces approximate local grade and need checking on steep terrain.
3. Supply frontage settings and optional landmark accents by stable footprint ID. Reserve approach clearances for [curb furniture](townWalks.md) and [signs and signal control](junctionCycle.md). Of 22 signalized junctions, one has photographic evidence and 21 are inferred. All timings are simulated. The traffic controller and G use the same clock as the lamps. Manual drivers retain control.
4. [Curb bays](../src/curbBays.js) use the district vehicle renderer and shared contact and displacement model. The 224 approach positions and 285 [local street positions](blockReturn.md) are invented and reproducible. A displaced car keeps its position while the scene streams during a session. [Sidewalk paths](../src/streetPaths.js) keep 562 approach and 391 [local walk segments](blockLandscape.md) clear of buildings. The [cast](../src/builder/sidewalkLife.json) supplies four appearances and the wording for directions. Four people at most are visible, or two in economy mode. They stay on the sidewalk and can pause for a conversation. They have no per-person daily schedules.
5. [Neighborhood Auto](blockReturn.md) chooses a reachable highway entrance and steers through street segments in sequence. The HUD and maps follow the selected route. [Side street return](../src/sideReturn.js) reuses the car's forward and reverse manoeuvres. The car follows the branch to the stop line, checks its signal, then tests continuous arcs into the outgoing lane. A bounded search handles awkward turns. If boxed in, the established fade to a clear gap remains the last resort. When facing out, the car can reverse a substantial distance.
6. Repeat the [gallery procedure](benchmarks/README.md) for both approaches, an overhead clearance view, walking height and dusk. Keep measured inputs and any assumptions in separate notes. Capture honest blanks in the baseline. Retain the earlier cameras when comparing a later build.

## Checks and costs

Use Node 24. Run these checks from the project root.

```sh
npm run lab:blocks
REVIEW=/tmp/streetQA node lab/streetTrip.mjs
node lab/neighborhoodTrip.mjs
npm run build
node lab/benchmarks/browse.mjs
node lab/benchmarks/portable.mjs hWest
```

The geometry checks cover every active crossing, body clearance along branch axes, irregular polygons, moving a parked car, its persistence and the sidewalk paths. The signal suite exercises 384 approaches and 44 queues. The side street suite tests 566 inbound and reversing approaches and 176 unobstructed exits across 22 signalized junctions. Those tests isolate the planner from live obstacles. The browser test checks actual collision geometry and animated gameplay on West Ocean Avenue and San Luis Avenue, including the lane rejoin without relocation, the street label and a local's reply.

The [integration test](neighborhoodTrip.mjs) checks the public street start in Lompoc and the approach in each of five districts. Auto must follow the local path and continue at least 70 m on the main road without a recovery fade. The same run checks leaving and reboarding the car, directions on Price and King Streets and both lanes every 2 m against real collision and deck queries. The geometry suite also tests 340 street starts, clearance to both bumpers and 50 cm deck samples. It checks the two straight approaches at a four-way bend with a rotated fixture. Run with the default traffic-free fixture and repeat with DENSITY=1 for moving traffic. Both runs passed at all five entrances. The largest observed deck error in the 50 cm samples was 3.42 cm. The steering test covers another 1,038 starting poses with parked vehicles.

The four town survey packs together occupy 833,422 bytes of JSON. Local buildings stream in 124 m cells around the camera target with a 45 m margin before detail drops. Economy reduces both the near and far radii. Existing hillside architecture uses 600 m sectors. Local streets use 198 m cells with a radius enclosing the whole segment and each junction assigned to only one cell. Highway approaches use 288 m road chunks. All use local mesh origins. Parked cars share one pooled renderer with the district system, reducing detail at 31 m and 69 m. The [frame costs](benchmarks/README.md) count all render passes. Measure the motion and frame pacing separately on a target laptop.
