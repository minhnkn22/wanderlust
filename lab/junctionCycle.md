# Signalised highway junctions

The [California signal plan](../src/builder/cornerSignals.json) selects 22 four-way crossings by stable road survey ID. Four are in Oxnard, one in Lompoc, two in Pismo Beach, two in Santa Cruz and thirteen in San Francisco. [Ocean and H, Lompoc](benchmarks/highwayPhotos.md) has photographic evidence of signal control. The 2009 image informed the tapered poles, curved profile of the boom, hooded lights, near-side low heads and green signs. The other 21 controls are **inferred** at selected intersections in the street data. The controls do not establish an official signal inventory. Geometry, street abbreviation, lamp mounting, cycle lengths, pedestrian buttons and timing offsets are artistic choices. The gallery credits the photograph separately. All new 3D hardware and atlas lettering are generated locally.

## Adding a site

1. Pick a live node from [the registered street network](../src/townNetwork.js) with two highway legs and two side arms. Use the crossing's station in route metres and the same X east, Z south and Y up frame as the roadway. The incoming highway legs use angles pointing out from the crossing. At a highway turn these directions can be perpendicular.
2. Give the plan a record with its ID, a cycle offset in elapsed seconds and an evidence key. Use `inferred` for a plausible but unconfirmed signal. Keep abbreviations in the regional plan. Check all approach names, mast clearances and surrounding trees. For sharply skewed or multi-leg junctions establish a new tested placement recipe before enabling signals.
3. The [controller](../src/junctionCycle.js) pairs the opposing approaches geometrically. It schedules 12 seconds of green, 3.5 of amber and 1.5 of all-red in each direction. It advances with the simulation clock independently of the visual streaming radius. At Ocean and H the two directions of travel along Highway 1 use different phases.
4. Automated traffic and cruise ease toward the intersection, queue at the 13 m stop bars and resume at green. They can proceed through amber if too close to brake. The player can take control at any time. A stopped queue near a red light suppresses the old three-second recovery timer. The controller runs along the highway. Side-street traffic, actuated pedestrian requests and protected turn lanes are outside this implementation. A manual approach at extreme speed can overrun a light if assistance is engaged inside the braking distance.

## Costs and validation

The [signal model](../src/cornerSignals.js) batches four corner assemblies into three draws per main view. The structures, signs and 24 lens instances total 2,392 triangles per intersection. Each active site has one 512 × 384 canvas atlas, about 1 MiB in RGBA8 with mipmaps. The renderer releases its private GPU resources with the road cell. The two new modules and California settings together are about 4.7 kB of compressed source.

Run `node lab/junctionCycle.mjs` for all active approaches, 44 bidirectional queues, light agreement, assembly ownership, a relocated and reordered fixture and a check against the rounded road path. The closest tested mast is 7.34 m from the highway path. Run `node vehicle.test.mjs` for existing overtaking and following behaviour.

The `node lab/signalDrive.mjs` test uses Node 22.15+ or 24. It exercises the game's actual steering and cruise controller with the Model Y top speed supplied in place of the visual car model. The test covers four junctions, both directions, 10–69 m/s approaches, twelve starting phases and mixed dry and wet conditions. All 384 runs cleared the crossing, with 147 full stops and 237 passes without a stop. The test does not simulate rendering or manual steering.

For a visual check compare the southbound H Street and westbound Ocean Avenue views, then the dusk scene in the [comparison gallery](../dist/benchmarks.html#hSouth). Verify that the mast facing each driver agrees with that approach's phase even during an automated turn.
