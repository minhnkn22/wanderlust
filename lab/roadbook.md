# Roadbook · A day on Highway 1

## Try the trip

[Drive to Ragged Point](/?vista=ragged). Take the footpath at the south end of the bay to the bluff. Press **0** to stay until the light changes or to pick the next stop. The [notebook](roadbook/notes.webp) includes Piedras Blancas, Ragged Point, Gorda, Julia Pfeiffer Burns, Bixby Creek Bridge viewpoint and Point Lobos. The route positions are approximately 388, 406, 425, 468, 504 and 521 km from the start in Santa Monica. These bays occupy the same continuous scene as the highway.

[Take a seat on the terrace](/?district=creek&table=outside) or [try an indoor table](/?district=sm&table=inside). Press Q and order a latte and a turkey club with 15% tip. The combined charge is $18.63. Press 4 to drink, 3 to eat and E to get up with the leftovers. A café table serves the player's order. An ordinary bench lets the player use items they already have.

## Routing evidence

Street coverage alone cannot choose where to exit. The assisted driver previously favored continuing forward when there was no target. G now chooses the district's highway gateway after a drop-off or when no destination is set. The planner precomputes a reverse cost from the exit for the directed street graph and avoids unreachable streets when choosing a route. An explicit highway destination sets the outbound direction. Join highway overrides a previous destination. The transition at Cross Creek is physically driven. The Santa Monica and San Francisco end districts still transition between coordinate systems after the local drive.

The shipped extracts have 313, 789 and 625 nodes with computed routes to the exit in Cross Creek, Santa Monica and San Francisco respectively. All exit chains terminate within eight metres of the target. These counts describe the graph and do not guarantee collision-free passage. A synthetic fixture moves and reorders a one-way road, a bridge, a restricted link and a disconnected spur. The tests use both levels and exclude false shortcuts.

The assisted runs start facing away from the exit at local z = 0 and −89 m in all three districts. They verify that the car reaches the highway and continues moving toward the interior of the route. The longest observed return was about 173 simulated seconds in Santa Monica. The game can reposition a blocked car on a clear path. The source lacks complete turn restrictions and detailed lanes. Tunnels are omitted and long detours remain possible. The drive uses simplified junctions and scripted yielding.

## Fixed views

| Camera | Draw calls | Triangles |
|---|---:|---:|
| Ragged approach [before](roadbook/base-raggedDrive.webp) / [after](roadbook/latest-raggedDrive.webp) | 279 → 254 | 1,087,025 → 741,694 |
| [Ragged Point bay](roadbook/latest-raggedLook.webp) | 128 | 267,750 |
| [Bluff landing](roadbook/end-bluff.webp) | 99 | 250,750 |
| [Cross Creek terrace](roadbook/final-creekTable.webp) | 211 | 662,843 |
| [Santa Monica interior](roadbook/final-smTable.webp) | 287 | 776,746 |

These are headless Chromium software WebGL frames with zero reported render errors. Visibility and actor timing change the counts. The decline in calls on approach includes suppression of generic roadside scenery. The fixed camera views illustrate composition and service poses. They do not measure laptop frame rate. The offline file grew from 35,939,117 to 36,058,089 bytes. Vite reports 25,431.60 kB for the compressed main script, up 29.58 kB.

Run `npm run lab:check`, `npm run lab:coast` and `node art/light-view.mjs /tmp/roadbook raggedDrive raggedLook bluff creekTable smTable`. The browser test exercises both dining rooms, portions and payment, six district returns, twelve pull-ins at full traffic density, walking clearance along the authored bluff path, a bench, a guide, waiting for light and setting a destination.

## Geographic limits

The [data notice](../DATA.md) documents the elevation sources and marker references. The projected markers are 6–93 m off the route before projection. Ragged Point adds a 121 × 121 height sample and 27 imported footprint outlines. Only a selected strip of them is rendered as simple lodges. The approach is flattened to the driving surface and the distant ocean is compressed toward the horizon. The road grade and horizon still need refinement. The boardwalk, bays, people, place tips, scenery and local interactions are authored. The other five stops share a lookout recipe. The named bridge, waterfall, wildlife colony, reserves and full visitor facilities are not individually modelled. The game has no live access or closure information.
