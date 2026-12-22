# Skin, hair, eyes and aprons

The two players, the café staff and the pier locals used one plain material
for everything, and their normal maps were pointing the wrong way. They now
use Atum World's [people module](../godot/malibu/addons/anka_world/people/README.md),
and both members of staff wear a cloth apron with straps and a tie.

![Before above, after below](../records/runs/engines/people/before-after.webp)

| Layer | Where | What |
| --- | --- | --- |
| Shared engine | `people/` and `tools/person_maps.py` in Atum World | Shading, shade bake, garment cutting, map tool |
| Recipe | [`godot/people/maps.json`](../godot/people/maps.json) | Which atlas areas are skin, hair or cloth, for seven characters |
| Maps | [`godot/people/maps`](../godot/people/maps) | 45 WebPs made from the original MIT Rocketbox textures |
| Bake | [`people_bake.gd`](../godot/malibu/people_bake.gd) | The rig's frame and eye bones, and the shape of the café apron |
| Adapter | [`people.gd`](../godot/malibu/people.gd) | Loads maps and bake, binds sky and room light |

## What was wrong

- **Tangents.** The exported files have none, and Godot's importer invents
  them unless told to compute them. Every normal map on every person leaned
  about 90 to 125 degrees the wrong way. They are now within 18. Economy
  gets this fix too.
- **Hair cards.** Cards facing the head were lit from inside it, and areas
  the artist never painted were drawn as black slabs.
- **The player's chest.** An old recolour had skipped a rectangle of skin.
- **Aprons.** They were painted on, so their edges followed the texture.
- **Eyes.** The rig rests wide-eyed. An awake lid now covers the top of the
  iris, and a smile lifts the lower one.

## Fallback

`--economy` and renderers other than Forward+ keep the standard material
path and painted apron and skip the bake. On Forward+, Economy still uses
the existing landscape shader to apply outdoor shade to standard materials.
Only full quality on Forward+ raises the sun's shadow filter one step.

Rebuild the cast for version 2 bakes. A missing map, a missing or outdated
bake, or a mesh fingerprint mismatch keeps the entire actor on the standard
path. Only apron wearers tuck the shirt in, even when a guest shares the
same mesh. Full quality now loads 63 distinct textures with both players
selected in turn, down from 80. The 17 unused fallback maps would take
about 63 MiB as RGBA8 with mipmaps, estimated from their dimensions.

## Another character

Add its atlases to `maps.json`, run the tool, look at every surface map, then
build. `people.mjs` requires the maps listed in each atlas's `size` record.
The build checks that this run baked every actor, even in a reused folder.

```sh
python3 ../anka-world/tools/person_maps.py godot/people/maps.json SOURCE godot/people/maps
node godot/build.mjs OUT
```

SOURCE holds the TGAs listed in
[`SOURCES.sha256`](../godot/people/SOURCES.sha256), from
Microsoft-Rocketbox at commit 0943055. They are 616 MB, so they stay out of
Git. The tool needs numpy and Pillow. The game build does not.

## Checks

- `anka_people` cuts one garment to two bodies in different frames and units.
- `people_look`, also with `--economy`, checks tangents, eyes, lids and
  aprons on the whole cast.
- `node godot/check.mjs PROJECT --metal` adds the rendered skin and hair checks.
- `hero_views.gd` renders 14 portraits. `people_cost.gd` measures cost.

## Cost and limits

Apple M2 with 8 GB at 1280 x 720, against standard materials:
[raw medians](../records/runs/engines/people/cost.txt).

| Scene | People | Softer shadow filter |
| --- | --- | --- |
| Barista filling the view | +1.1 ms | +0.1 ms |
| Pier | +0.5 ms | +0.3 ms |
| Street | not measurable | +0.4 ms |

- Aprons follow the bones. They do not swing.
- Ears do not glow with the sun behind them.
- Hair silhouettes are still as blunt as the original cards.
- Mouths barely move and expressions stay close to neutral.
- The barista keeps the printed hoodie of the original character.
- People in cars and the browser game are unchanged.
