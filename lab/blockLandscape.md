# Planting the connecting streets

Run `node lab/blockLandscape.mjs`. This checks the five surveyed districts and a new street with a grade, a crossing, a blocked frontage, 9 m survey segments, and an independent palette. Reversing its records, rotating it and moving it by hundreds of kilometres must preserve every accepted site's local position, recipe and seed.

## Placement

`streetPlanting(edges, clear, profile)` takes the compiled block network in metres, X east, Z south. The longitudinal axis follows each edge and the transverse axis points toward the building. Each segment gets a private random sequence keyed by its stable ID. The street name influences the canopy across successive blocks. The frontage pack's district sets the dominant tree, palm frequency, flower colour, metal finish and lantern type. Supply a different `profile(edge)` for other regions. The test demonstrates the data fields.

A 14 m setback at gates, crossings, sharp corners and street ends carries across short, nearly straight fragments. Street furniture occupies the first metre of the sidewalk, leaving at least 1.45 m to pass. Soft planting sits on the apron beyond it. The caller rejects locations that intersect occupied land or roads via `clear(x,z,r)`. Trees and long beds probe their ends too. Each tree, lamp or hydrant has a circular solid. A pair of solids fits each low planter. Ornamental shrubs remain permeable.

`plantStreets` takes the absolute deck height before the 12 cm sidewalk step. The planting boxes and wells sample it at all four corners. Palms use the coastal `palmForm` crown with a reduced set of 16 folded fronds. Broadleaf trees and garden groups share the existing grove. Fixtures, soil, flowers and palm silhouettes enter the street's existing vertex-colour batch. The placement callback sends each light position to the existing street lighting system. Its halos and pavement pools follow the game clock and the nearest illuminated lamp borrows the shared point light. The tilted pool is an approximation of the local grade.

## Reference and limits

Use the [town reference gallery](benchmarks/townPhotos.md) for comparison. Check the silhouette and collars of the dark green lamp against Guadalupe Royal, the airy tall row of palms against Pismo Cypress, and the warmer, narrower verge at Oxnard Transit. Use the Lompoc corner to check open sightlines across the intersection. The street network supplies the centres and bearings. Fixture positions, planting species, heights and colours are artistic inferences from regional cues. These are original procedural meshes with no imported photography, new texture payload, material or draw pass. They reuse the project's existing grove atlas and palm recipe.

The test counts both verges across the network without any lot exclusions. A 17.12 km input produced 51,666 batch triangles, 853 grove placements and 1,393 collision circles. The script reports current totals whenever the survey changes. It guards the budgets of five batch triangles and 0.068 grove placements per linear metre. These counts exclude the grove's internal vertex expansion. The source module is about 9.5 kB before bundling. The test exercises generated geometry in Node and does not measure GPU time.

## Pedestrians and directions

Run `node lab/townWalks.mjs` together with `node lab/blocks.mjs`. The connected streets added 391 candidate walks to the 562 existing approach walks in this survey. These are candidate routes for the shared cast of four, with two visible at most in economy mode. The local map is indexed by both world coordinates. It generates routes for a block on first approach and retains their IDs when meshes unload. A person who is speaking holds their place for five seconds, including when dusk reduces the crowd.

The centre of a walk lies 1.71 m beyond the asphalt edge, outside the tree wells. Each turn stays at least 14 m from the segment ends. The planner splits at buildings, occupied roads and coastal cuts, and rests actors' feet on the local deck plus the 12 cm sidewalk step. The lab probes every 25 cm against street furniture, roads and registered building rings. An additional test rotates and translates a graded street with an obstruction across its middle. These checks cover static obstacles. The walks do not provide dynamic avoidance of vehicles that mount the curb.

Directions use the shared conversation text and the actual street name. A distance search from the connected highway entrances supplies a reachable main street for the return journey. This is an orientation hint. Pedestrians turn around before crossings and do not escort the player through the network.
