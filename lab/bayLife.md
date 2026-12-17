# Life along Monterey Bay

From the Cannery Row waterfront, look out for paired kayaks. The heavy surf gives way to lapping water here. Walking from Lovers Point towards Point Piños, listen for the louder breakers and watch the offshore rocks for harbor seals and cormorants. Visitors walk dogs, jog and stroll in pairs along the sea side of the road.

## References and limits

* The [survey](baySurvey.md) supplies the road, shoreline, mapped rocks and named anchors. Retain the survey's attribution and ODbL notices for placement data. The new rock ledges, vessel positions, animal paths and walking schedules are illustrative. These are background actors, with no boarding, dialogue or wildlife encounters for the player. The repeated groups model activity and do not predict sightings, safe navigation or visitor counts.
* [NOAA Fisheries](https://www.fisheries.noaa.gov/species/harbor-seal) and the [Monterey Bay Aquarium](https://www.montereybayaquarium.org/animals/animals-a-to-z/harbor-seal) show the short foreflippers, muzzle, whiskers and mottled coats. [Adventures by the Sea](https://www.adventuresbythesea.com/kayaking/) documents local boat trips, launch areas and colours of the touring boats and flotation vests. The [Lovers Point reserve](https://en.wikipedia.org/wiki/Lovers_Point_State_Marine_Reserve) illustrates the perched dark bird silhouette. These are observational references. No pictures are distributed.
* Reuse review covered the existing [asset catalog](../ASSETS.md), Three.js geometry and IK in the game and the [Quaternius CC0 animal pack](https://quaternius.com/packs/ultimateanimatedanimals.html). The pack did not demonstrate an appropriate harbor seal pose. The small custom geometry in [inletKit](../src/inletKit.js) reuses the existing Batch, walker, grip solver, likeness presets, wetsuit, granite shader and rock geometry. The existing Adobe Mixamo rig stays in game. Its terms and those of the original material sources remain in [DATA.md](../DATA.md). The kit adds original procedural vessels, equipment, animals and motion. No added model, recording, fee, runtime request or dependency.
* The shapes favour silhouettes from the shore. Close inspection can reveal simplified faces, small gaps at hand grips, coarse flippers and foam that follows the analytic wave height instead of the rendered low-resolution triangles. Seals nod and breathe on land. The cormorants perch. Neither swims. At night the kayaks and walking crowds withdraw. The gull calls follow a daytime clock.

## Recipe

[The data pack](../src/builder/bayLife.json) adds one entry per surveyed site. Locations use local east and south metres. Angles use radians about Y. A vessel or animal faces its local +Z before rotation. The sailboat uses its existing −X convention. Clocks use seconds. The [West Cliff guide](cliffLife.md) describes the common systems for paths, vessels and dolphins. Positive road offsets face the water here. The Santa Cruz pack uses negative offsets. The two sides share pedestrian motion, grade, foot placement, visitor pool and player avoidance.

* Each rock row specifies an ID, survey anchor, east and south offsets, heading and uniform scale. A downward ray samples the shared granite kit under each animal. The authored ledges sit about 24 m offshore. Keep at least 412 m between centres for the current pool.
* Each kayak row uses an ID, anchor, east and south offsets, heading and starting phase. The paddlers traverse a 66 by 26 m oval with a delay between them. The 4.15 m hull samples five water heights for elevation and pitch and roll. Blade rotation drives hand targets, torso and heel. Keep 416 m between route centres and 30 m clearance from shore.
* The exposure interval in road metres blends sheltered water with open headland surf. Perch depth in metres from shore constrains the cliff gull flock. The audio reuses stereo pan, swell phase, room and car treatment, noise filters and the gull call scheduler. No extra continuously running sound source.

## Checks

Run `node lab/bayLife.mjs` for the layout, shifted and reordered fixture, clearance, motion and audio inputs. The 120-second trace at 10 Hz gave a minimum 4.99 m between paddlers, peak speed 2.24 m/s and 32.69 m sampled minimum distance from the waterline. The 27 walking groups schedule 57 visitors, reduced to 46 at low detail. Tests check the aquarium footprints, seating strip and player lanes. Also run `node lab/cliffWalks.mjs`, `node lab/cliffLife.mjs`, `node lab/gulls.mjs` and `node lab/wharfSound.mjs` for the shared assets.

Run `REVIEW=/dev/shm/baywild node lab/bayLifeView.mjs` for fixed close views and offline stereo tests. Results for isolated actors on a flat water proxy at 910 × 512 in Chromium follow. The rest of the game is excluded. Counts reflect other visible groups from the same system, including distant birds. These figures do not measure frame rates.

| View | Full calls | Full triangles | Reduced calls | Reduced triangles |
| --- | ---: | ---: | ---: | ---: |
| Lovers Point ledge | 13 | 23,714 | 6 | 2,470 |
| Kayak stroke | 15 | 20,740 | 8 | 2,880 |
| Sidewalk | 35 | 42,791 | 21 | 13,307 |

The pack is 3,071 bytes of JSON. Three new source modules plus the pack total 22,709 bytes before bundling. The reduced view keeps one kayak and two seals. It skips bow foam, gulls and cormorants. Two consecutive passes through all groups retained the same object counts. The audio test renders the two new near-shore layers offline, checks left and right energy, indoor silence, cabin attenuation and nighttime suppression of calls.
