# Pacific light

The air of the California coast for the story: a marine layer that comes in at night, lies against the cliffs in the morning, stands off as a bank at noon and turns gold in the evening, with haze and moving cloud. It works from latitude, longitude, solar hour and eye height, so Santa Monica, Big Sur, Gorda, San Francisco and any road between them need no code.

![Before and after](pacific-light.webp)

Left to right, top to bottom: Bixby at 8:36 before and after, Bixby at 6:00, sunset from Bixby, the Golden Gate at 8:00 and at 18:36. Real ground, sea and bridges out of Git, with plain stand-ins for the scans and no plants. **These pictures are from just before the last changes**, listed under Not verified.

## Files

| File | Is |
| --- | --- |
| `places/bixby/game/story/pacific_light.gd` | What the air is like there and then, and what the light rig is told |
| `places/bixby/game/story/pacific_veil.gdshader` | The marine layer, one triangle over the picture |
| `places/bixby/game/data/story/pacific_light.json` | Coastline, six places along it, the curve of a day, sources |
| `places/bixby/game/story/skies/` | Two cloud decks and [their credits](../places/bixby/game/story/skies/CREDITS.md) |
| `places/bixby/tests/pacific_light.gd` | Checks without a screen, also listed in `checks.json` |
| `places/bixby/tests/pacific_light_views.gd` | Draws views by hour, and times them with `TIME=1` |
| `places/bixby/tools/pacific_coast.py` | Makes the coastline again out of `geodata/`, and says whether the file has the same |

## In the story

The story configures the existing lighting rig and asks for a new reading when the sun changes. It follows the camera every frame. The current section supplies a geographic reference even when the world origin moves. In the profile sections a measured point near the middle of the packet is the reference.

| Call | When |
| --- | --- |
| `PacificLight.place(row, at)` | Latitude and longitude of a point, from a row of `road.json` or a town's plan |
| `air.reading(where, hour, height, day, declination)` | The numbers alone. Changes nothing |
| `air.tell(...)` | The same, handed to the rig. Asks for no update itself |
| `air.follow(dt, eye, where)` | Every frame: wind, and where the layer lies |
| `air.veiled = false` | The cheap way: haze and clouds, no layer |

Two effects to expect. The cloud clock runs in the story for the first time, and plants sway by the same clock. The new shader is not in `story_programs.json.xz`, so record that list again.

## How it works, and why so

Shared first: sun, sky table, haze, both cloud decks and exposure are the pinned rig's. Godot's own height fog was the first choice for the layer. It cannot be used here, because the pinned ground, sea and far trees write `FOG` themselves and so get none of the scene's, and volumetric fog does not exist in the Compatibility renderer. The rig's haze reaches them but knows no height.

So the layer is one triangle that reads the depth of the picture. Four pieces of each line of sight are summed through a slab with a soft foot and head, exactly in height, with drifting lumps between them. Lumps lie on the map of the country, so they stay put when the road's zero moves. The shore is taken as a straight line fitted over 10 km, which says how far inland the layer comes.

Changes to the rig's profile: less glare round a low sun (`sun_disc` 22 for 60, `mie_anisotropy` 0.72 for 0.8) and `glow_meter` 0.12. Without them half of an evening picture was white. Aerosol depth stays at 0.06.

## Measured and judged

Measured: the coastline, within 200 m of the map. Published: 17 hours a day of fog and low cloud over the ocean in July and 9 along the coast ([USGS](https://www.usgs.gov/news/state-news-release/new-california-fog-maps-reveal-pictures-planning)), June cloudiest in the south and July in the north, inversion lowest at Bodega Bay and highest at Los Angeles and San Diego ([Clemesha and others](https://doi.org/10.1002/2015GL067081)). **Judged by eye, within that order:** height, foot, thickness and reach of the layer at each place, the curve of the day, wind and cloud. Replace them with soundings from Oakland and Vandenberg when somebody has them.

## Cost

- Download: 1.77 MB for the clouds, 16 KB of data. Memory on the graphics card: about 11 MB.
- Each frame: one draw, one more shader, 9 texture reads and a few of the sky's table for each pixel that the layer covers. In the Compatibility renderer a shader that reads depth also makes Godot copy the depth buffer. **What that costs in a browser is not measured.**
- One reading took 0.16 ms on an M2 and is made when the clock already moves the light, every 0.02 hours.
- Sky tables over 12 hours: 588 without the air and 589 with it.

## Verified

The first headless run found a jump in the fog base, an incorrect Gorda test point and three objects retained on exit. After corrections, 142 lighting checks passed on the M2 Air. The comparison recorded 588 sky updates in clear air and 589 with the marine layer. The integrated browser drew the southern and northern approaches, Fort Point and the city drive at several hours. The historical comparison image uses simpler materials.

## Check on the MacBook

```sh
cd places/bixby
$GODOT --headless --path game --import
$GODOT --headless --path game --script ../tests/pacific_light.gd          # PACIFIC LIGHT OK
mkdir -p build/air; V=36.37125:-121.90275; Q=37.8095:-122.4747
L="--audio-driver Dummy --disable-render-loop --disable-vsync --script ../tests/pacific_light_views.gd"
for how in before lean after; do mkdir -p build/air/$how
TIME=1 $GODOT --path game --rendering-method gl_compatibility $L -- $PWD/build/air/$how $how morning:$V:8.6:-500:300:900:-29:-9 sunset:$V:18.8:240:150:895:75:-2; done
FORT=1 $GODOT --path game --rendering-method gl_compatibility $L -- $PWD/build/air/after after gate:$Q:8:300:55:-60:62:6 evening:$Q:18.6:300:55:-60:62:6
```

Repeat with `--rendering-method forward_plus`. Then apply the patch and look at the story: the first step out of the door at Dewey Street, the bank at noon from Bixby, a drive through the layer, a night. If the layer costs a browser too much, set `air.veiled = false` there.

## Seen in the pictures and not solved

- With the sun low and in view, at 6:00 and at sunset, a broad part of the picture is still white. Try a lower `glow_meter` or `sun_disc` first.
- Low clouds sometimes form rings, from the way the engine dissolves the deck.
- San Francisco's morning was more a blue haze than a bank of fog. The later change makes it greyer, on paper.
- Land is dark at dusk.

## Limits

- The shore is a straight line for 5 km each way. In a cove or round Point Dume the edge of the layer does not follow it.
- The two cloud decks hang on the eye, as the rig draws them: they move with the wind but not with a drive. Only the marine layer lies on the map.
- The layer casts no shadow and does not fill mirrors. It dims the sun by its mean, not lump by lump.
- Glass is drawn over it, so what glass shows is not veiled again.

## For Atum World

The layer, `place()` and the readings know nothing of the story and take another coast as data: the test has an invented one that faces east. They stay here until a second place wants them. Malibu's native game or a coast with sea fog would be the reason to move them, and the rig's `air.gdshaderinc` could then take the layer for all shaders and spare the depth.
