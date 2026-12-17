# Lighthouse Point

[Footprints and footpaths](../src/cliffFootprint.js) are in metres relative to the Surfing Museum pin in the [West Cliff Drive survey](cliffSurvey.md). [The renderer](../src/cliffLight.js) reuses those placements. The tower and museum are closed exterior scenery. The nearby surfer is an original stylized bronze figure with a longboard. Its position is inferred from a path loop and the coastal overlook.

## Survey and photographs

Use [the OpenFreeMap extract](https://tiles.openfreemap.org/planet/20261122_124456_pt/14/2638/6379.pbf), © [OpenStreetMap contributors](https://www.openstreetmap.org/copyright), ODbL. Decode the tile with Y south. The museum POI at (1757, 3730) is the anchor. The similarly named bicycle rental to the north is a separate place. Subtract this anchor from each footway coordinate and multiply by 0.477148585 for local X,Z metres east and south. The western loop, cross path and seaward walk follow the transportation layer, with a fitted sidewalk continuation and spur to the entrance. Widths and paving are estimated. The footpaths total 337.29 m, including those links.

The building layer supplies a tower ring passing through (1746,3723), (1753,3718), (1758,3725), (1751,3730). Rotate the tower's long axis toward the museum by atan2(5,7) radians from south toward east. In this frame the tower is a 4.1 m square. The main hall corners (1759,3721), (1769,3736), (1758,3744), (1747,3729) fit an approximately 6.7 × 8.8 m building. Local +X faces the green door. Local +Z follows the ridge away from the lantern. Edited full-size plan and paths are in the footprint module.

The [Surfing Museum overview](https://en.wikipedia.org/wiki/Santa_Cruz_Surfing_Museum) gives the 39 ft tower and a five-second white flash. The profile and color studies used three pictures on Wikimedia Commons. No photographic content is packaged.

- [Northwestern profile](https://commons.wikimedia.org/wiki/File:IMG_9846Santa_Cruz_Lighthouse.jpg) for tower taper, sight slots, gable and pole.
- [Lighthouse and Surfing Museum](https://commons.wikimedia.org/wiki/File:Santa_Cruz_Lighthouse_and_Surfing_Museum_(8321929497).jpg) for gallery rails, white octagonal lantern, weathered brick and window proportions.
- [Front door](https://commons.wikimedia.org/wiki/File:Santa_Cruz_Surfing_Museum.jpg) for shutters, barred sashes, panels, mouldings, door lettering and dedication plates.

Roof pitches, gallery, optical housing, access apron and flag placement are artistic fits. The plinth, salt wear and beacon timing envelope are authored. The parking court, bench rows and adjacent fence are omitted.

## Reuse and tests

Existing Three.js geometry batches, the shared Malibu pier pennant, street glass, Poly Haven concrete, street paving and the common cliff terrain sampler provide the material and movement. The matching frontage and cast relief are original geometry. The brick texture is generated once using seeded canvas noise and running bond. No asset download or new dependency is needed.

Run `node lab/cliffLight.mjs`. Set REVIEW to a directory to retain the 1000 × 640 headless renderings. The isolated rig checks camera views at both budgets against a sampled ground patch, validates flash states and tests the actual approach and promenade centerlines with 2,158 body-clearance probes. A translated fixture checks the contact and door clearances. The table includes shadow passes and excludes the test patch. Frame rate remains unmeasured.

| View | Calls | Triangles | Reduced triangles |
|---|---:|---:|---:|
| Profile | 11 | 17,048 | 5,608 |
| Museum entrance | 8 | 16,872 | 5,432 |
| Beacon lit | 12 | 17,050 | 5,610 |
| Bronze figure | 4 | 4,208 | 2,312 |

The two source modules total 26.6 kB before bundling. Lower detail retains the façade, masonry, gable, figure and working beacon while reducing roof, millwork, path and sculpture geometry.
