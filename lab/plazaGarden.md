# Waterfront gardens and chart

The planting is an inferred treatment for a maritime plaza. It uses the
existing bark and palm crown, chaparral atlas and spiral agave recipes
listed in ASSETS.md. The course work, timber slats, fasteners, cast contact
shade and aloe flowers are original procedural geometry. The source files
in this repository are the editable masters. No new files from a third
party, conversions, dependencies or texture downloads are required.

## Placement

Place a group at finished ground height, local Y up. The origin is the
centre of the footprint. X is width and Z is length, in metres. Supply
`plazaGarden(group, {width, length, seed, low})` with an integer seed.
Beds are sized for 3.8–6 m by 8–21 m. The contact shade stays inside the
bounds. Palm crowns overhang the bed and roots extend below the surface.
The surrounding walking surface and collision envelope belong to the
waterfront plan.

The pure `plazaGardenSeats` in `src/builder/gardenSeats.js` supplies both
geometry and interaction. Each 2.78 m bench faces outward. The seat top
is 0.46 m above the plaza. Each side has a central seat and, for beds at
least 12 m long, seats a further 30% of bed length to either side. To
approach, move one metre from a seat in its facing direction.

The phone and travel chart project the same promenade sections and
pedestrian waypoints as the deck and walking plan. The wharf has its own
spatial index entry so the label and path survive at the seaward end.
The teal dotted walk is drawn under the blue driving line. Closer zooms
add planter bounds, kiosk details and a photo marker at the letters.

## Checks and costs

Run the following checks with Node 24.

- `node lab/plazaGarden.mjs` builds the real geometry without browser images.
  It checks repeatability, the two- to six-seat boundary, clearances across
  156 additional layouts and ray intersections with rendered bench tops.
- `node lab/plazaGardenMap.mjs` checks the configured garden approaches
  and canvas commands in day and night at six orientations and four zooms.
- `node lab/townChart.mjs` checks the streets, active routes, labels and
  offscreen culling already used by both maps.

| Bed | Full triangles | Economy triangles | Full buffer bytes | Economy buffer bytes |
| --- | ---: | ---: | ---: | ---: |
| 3.8 × 8 m | 5,479 | 3,349 | 362,000 | 131,960 |
| 6 × 21 m | 15,060 | 9,370 | 973,156 | 358,636 |
| Eight Pismo beds together | 88,136 | 53,972 | 5,783,044 | 2,093,332 |

Each visible garden uses six meshes, including one agave instance batch
and a single vertex-alpha skirt. Economy keeps all seating, palms and
agaves while simplifying masonry joints, flower clusters and the fine
timber details. Counts include instanced triangles and instance matrices.
They exclude shared geometry and textures, shadow passes and CPU overhead.
These checks measure geometry and chart commands. In a rendered comparison,
inspect the side-facing seats and masonry from the walk, palm crowns above
the letters and phone legibility on the last fishing platform.
