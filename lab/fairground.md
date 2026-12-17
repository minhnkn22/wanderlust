# Santa Cruz fairground

Walk to the Ocean Dipper ticket stairs or the **western** Sunset Glide terminal. Press **E** to ride. Press **E** again to get off early, or finish the circuit and return to the same entrance. The second cable terminal is a turnaround. The carousel pavilion and arcade fronts are exterior scenery.

## What the place is based on

The [waterfront survey](../src/builder/cruzWaterfront.json) and existing OpenStreetMap tile 2638-6379 supply the Boardwalk frame and approximate Giant Dipper and Looff Carousel locations. Map data © OpenStreetMap contributors, ODbL. The [Main Beach photograph](../src/assets/journey/cruz.webp) has its own [source record](../src/builder/pacificPhotos.json). Compare the [white timber bents](https://rcdb.com/204.htm#p=589), [platform](https://rcdb.com/204.htm#p=7040) and [overhead chairs](https://rcdb.com/204.htm#p=41013). The RCDB images were inspected as visual references only. No photos, logos, track files or third-party meshes are bundled by this addition.

The [Giant Dipper specifications](https://rcdb.com/204.htm) give a 2,640 ft track, 70 ft height, 65 ft first drop, 1 min 52 s trip and two six-car trains. The playable tribute fits 804.67 m of rail to six nested passes. The 21.34 m crest, 19.81 m first drop and 112 s circuit target those published figures. The footprint, bends, camber, acceleration limits, signs, booths, portals, bulbs, props and surrounding concession buildings are interpretations. One six-car train moves. Its peak speed is about 44.7 mph in this layout, below the reported 55 mph. The cableway's span, 24 seats and 165 s circuit are design choices. Seats have no animated passengers. Boarding cuts directly to the rider's view.

## Reuse and cost

- Author a versioned [fairground pack](../src/builder/fairground.json). For a second waterfront, embed the new pack in its `boardwalk.fairground` data. Set the entrance arcade by label. Use metres in a horizontal frame with local +X along the frontage, +Z seaward and +Y up. Set yaw in radians and durations in seconds. Supply stable ride IDs. The builder checks pose, dimensions, lane ordering, minimum fitted length, height continuity and the entrance. Also review the new layout for intersections and sightlines.
- [fairground](../src/builder/fairground.js) accepts a world frame, elevation and pack. It derives collision footprints, entry anchors, camera and vehicle motion from one definition. The coaster solves straight lengths against the total 3D path, propagates braking and acceleration through curves, and banks the rider and train together. The glider stays upright while crossing a sagging cable.
- [boardwalk](../src/boardwalk.js) renders under a group placed at the frame and returns an update function for world time and optional active ride with ID and elapsed age. The [moving geometry](../src/boardwalkRides.js) uses two instanced fleets. Off-ride motion resumes from the active trip's phase. Lasting visits belong to gameplay.
- Reused the project's Batch, paint, frame transforms, lighting uniform and [Three.js](https://github.com/mrdoob/three.js/blob/dev/LICENSE) (MIT). Its [coaster addon](https://threejs.org/docs/#RollerCoasterGeometry) creates a fixed rail profile. The project needed metre-scale banked timber, station contacts and a shared rider path. The local asset catalog and available [Kenney](https://kenney.nl/assets) and [Quaternius](https://quaternius.com/) listings offered no verified matching complete kit. [Poly Haven](https://polyhaven.com/license) licenses assets under CC0, but its model index was unavailable during review. This implementation uses original geometry. There are no new paid, remote or install dependencies.
- The four runtime source files total about 36.1 kB unminified, 12.0 kB gzipped together. One generated 768 × 1792 sign atlas, three batches and two fleets. Geometry checks count five color draws, 146,062 triangles on high and 87,648 on low before multipass rendering or culling. Frame rate requires separate hardware testing.

## Checks

Run `node lab/fairground.mjs` for both approaches, a rotated and reordered fixture, rejected malformed layouts, circuit length and continuity at 24 Hz including station departure and braking, rider and fleet alignment, nearby forward-view obstructions and finite geometry in both detail levels. Run `node lab/benchmarks/capture.mjs cruzDipper cruzGlider cruzCrest cruzArcade` for fixed-camera comparisons. Full-frame costs are stored alongside each image.

| View | Earlier | Current |
| --- | --- | --- |
| Ocean Dipper station | [Before](benchmarks/previous/cruzDipper.webp) | [After](benchmarks/current/cruzDipper.webp) |
| Chairs and carousel | [Before](benchmarks/previous/cruzGlider.webp) | [After](benchmarks/current/cruzGlider.webp) |
| Sunset from the crest | [Before](benchmarks/previous/cruzCrest.webp) | [After](benchmarks/current/cruzCrest.webp) |
| Evening marquee | [Before](benchmarks/previous/cruzArcade.webp) | [After](benchmarks/current/cruzArcade.webp) |
