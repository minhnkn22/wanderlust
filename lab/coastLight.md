# California light and route review

Press **T** while driving and choose **Compare here**. The web build sends the image of the road or cabin to the field viewer via an ephemeral same-origin BroadcastChannel. It takes a single frame from the WebGL canvas on demand. HUD, map and embedded browser panels are separate DOM layers and stay out of the frame. There is no capture upload. The receiver revokes its local image URL when the position changes. Without channel support the route and bearing still open, with manual file selection. The portable file offers outbound Earth and Street View links. Map coverage and panorama availability depend on the external provider.

## What is measured

* The 727.16 km game alignment passes every integer milepost from 0 through 451. All 452 now resolve to a road class in the smoothed OpenStreetMap name table. The raw 48 m query still has six unmatched samples. This test checks the route label, and cannot establish a particular tree, frontage, lane, vista or camera position.
* 39 photographs have separate captions and credits. 19 have reported camera coordinates. 99 of the 452 integer samples fall within at least one picture's editorial radius following the registration correction. Similar scenery in a neighboring valley is insufficient evidence for an individual view. See [photo evidence](sightlines.md).
* A strip of the Malibu route was authored with an independent local coordinate system. The correction ties its 20 m samples to the main reference along the mapped road, interpolating road distance through overlap zones. The player, route lab and aerial tracing use the same transformation. Town locations invert the local Web Mercator rotation. The directly opened map links use the player position. The reference viewer centers on the corresponding road station, including when standing off the road.
* [Two replacement centerlines](alignment.md) cover 6.64 km of road near San Simeon and in southern Big Sur. The game keeps original save distances and stop indices. Agreement with the fitting source is within 2.5 m at sampled points. The Big Sur vertical road remains inferred, including a conspicuous embankment. The number measures horizontal agreement with that particular OSM line, without a surveyed accuracy guarantee.
* The previous northern Big Sur join brought the road down to sea level at 507,200 m. It now measures about 39 m in the blended height model. At 506,200 m the small seaward hill remains because the terrain supports it. The isolated orange silhouette at night came from lighting applied to distant geometry. The view in the report is a nearby reconstruction using the HUD mileage and 19:04 time, with the original player camera angle unknown.

## Light, materials and life

The floating streetlamp was baked into a sunset panorama. The in-world sky and water now use pure-sky captures, with explicit LOD across the azimuth wrap. The old photo remains a separate screen decoration. The sun follows the equinox at local solar time using the current latitude and district bearing. This is a simulation with no date, DST, weather feed or real moon ephemeris. Four distance bands sampled every 200 m, plus 100 m local skyline samples where available, attenuate sunlight behind the horizon. Terrain gets an extra normalized four-byte vertex attribute. A 20 m lattice samples the surrounding elevation in four directions out to 220 m. Three slopes follow the eastern, southern and western solar paths, and the fourth channel estimates occlusion of diffuse sky. These are broad soft shadows. Direct shading from nearby objects uses the existing shadow map.

The Bixby reference from the north shows a high cut, a steep dark brush-covered slope, broken rock and bright surf. This inspired the denser slope contrast, less regular patches, a second north-side camera, and low clustered shrubs around shared pullouts. The current canyon and distant hills still have smoother, more angular profiles. Pullout parking, seats and decking are game amenities. Existing CC0 cedar and concrete scans are reused. The new flock uses two calls and 17,280 triangles, down from 19,656, with flexing wrist, tapering outer feathers and different glide intervals. Lookouts reuse the route's chaparral atlas.

Related studies cover [terrain](terrainDetail.md), [ocean](oceanReview.md), [agriculture](fields.md), [architecture](facades.md) and [Model Y cabin lighting](driverLight.md).

## Repeat the checks

From geodata run the following after preparing source tiles, the original route and the cover and colour surveys.

```sh
python registration.py
python refine.py
python roadbook.py
```

Then from the project root run the checks below. The CSV refresh preserves the peak column from the broad elevation survey. Road estimates there use the actual smoothed game profile, including level stop pads and the local Malibu datum. They are unsuitable for elevation navigation.

```sh
node lab/refreshPositions.mjs
npm run lab:check
LOGIC_ONLY=1 npm test
node lab/cruise.mjs --refined
npm run build
node lab/mileReview.mjs
node lab/compareDrive.mjs
```

For matching captures, make an output folder, set REVIEW to that path and run `MILES=arcBluff,northRim,arch,west,valley,sur,road,farms,north,city PACIFIC=1 node lab/north.mjs`. The two provisional frames in the viewer, northRimBefore and arcBluffBefore, isolate intermediate terrain and turnout changes. Earlier landscape frames come from the prior fixed-camera series. Convert reviewed PNGs with `convert input.png -strip -quality 92 output.webp` into lab/miles/solar and rebuild the viewer. Updated 1200 × 760 renderer probes recorded 243–363 calls and roughly 636k–1,001k triangles per main scene. The final turnout measured 280 calls and 665,686 triangles. All ten fixed views had zero logged WebGL errors. The comparison report with photographs and aerial atlas is 22.36 MB and loads separately. The standalone game is approximately 65 MB. These software WebGL captures establish visual output and regression coverage. Everyday laptop GPU frame times are still unmeasured.
