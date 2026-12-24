# Real sand, and what grows on it · 24 December 2026

The native game's dry sand was drawn by a formula, and its dunes had tufts of brown spikes. Now the footprints, the ruts and the wind ripples are scanned ones, and the plants are the two
that people really find there, grown from photographs.

![Before, left, and after. The last row is the plants near](../records/runs/engines/sand/before-after.webp)

| Part | Where | From |
| --- | --- | --- |
| Footprints with ruts, ripples | [`godot/fixtures/sand`](../godot/fixtures/sand), Atum World's `assets/sand/beach` | Two Poly Haven scans, CC0 |
| Leaves and flowers | [`godot/fixtures/beach_plants`](../godot/fixtures/beach_plants), Atum World's `assets/plants/beach` | Four iNaturalist photographs, three from Malibu and one from Ventura, CC BY 4.0. Their makers stand in the game's notices |
| Where trodden, where rippled | [`ground.gdshader`](../godot/malibu/ground.gdshader) | Rules, see below |
| Which way it lies | [`coast.gd`](../godot/malibu/coast.gd) | The road's own line: ruts keep their distance from it round every bend |
| Where plants stand | `sand_plants.json`, written by the bake, and [`flora.gd`](../godot/malibu/flora.gd) | The 112 places where the browser game has its tufts |

## Measured, looked up, invented

- **Measured:** the shape of every print, rut and ripple. Their depth in metres follows from the normals of the same scans. Outline and colour of the leaves, by the sand beside them.
- **Looked up:** what grows here. Within six kilometres of the pier people have reported sea rocket 79 times, beach bur 4 times and none of the tall dune grasses. Saltbush (126) and saltgrass (29)
  are missing here still.
- **Assumed:** how bright the sand in the photographs is, and so how bright the leaves are. How large the plants grow.
- **Invented:** where each plant stands, and that three of five are beach bur, the reverse of what the sightings say. Mats hold a dune and are what one sees of it from afar. Also where nobody has walked since the last wind.
- The ripples were scanned at a larger size and are drawn six times smaller.

Dry sand is trodden nearly everywhere, most of all where people get onto it. Quiet patches of some 17 m keep a third of that and carry ripples, as far as 26 m from the eye. Single grains show
within 8 m. The truck's ruts that a formula used to draw are gone, because the scan has real ones.

Beach towels were 9 cm thick and are 2 cm now, in the browser game as well. It keeps its sand and its tufts.

## Cost

A frame on an M2 Mac mini, each the middle of three, in milliseconds. Not a frame rate. One run each. Two runs of an earlier version agreed within 0.08.

| Place | Before | After | Economy before | Economy after |
| --- | --- | --- | --- | --- |
| Along the dunes | 21.4 | 22.4 | 17.7 | 18.7 |
| Sand at one's feet | 13.1 | 13.6 | 9.8 | 10.1 |
| Beside the pier | 13.1 | 13.4 | 9.7 | 10.1 |
| Dunes, low sun | 17.5 | 18.6 | 14.3 | 15.2 |
| Beach from the road | 14.4 | 14.5 | 11.6 | 11.7 |

It adds 1.6 MB to the download. The dunes were the slowest of these places before and are now. The plants there are most of what was added.

## Checks

```sh
node godot/check.mjs PROJECT --only coast                                   # scans, their direction at both beaches, plants on dry sand
"$GODOT" --path PROJECT --script "$PWD/godot/tests/coast_views.gd" -- OUT   # tones against photographs
"$GODOT" --path PROJECT --script "$PWD/records/runs/engines/sand/sand_views.gd" -- --capture-trial OUT [--economy]
"$GODOT" --path PROJECT --script "$PWD/records/runs/engines/sand/pace.gd" [-- --economy]
```

A `MALIBU_CACHE` from before this day holds the tufts. The build refuses it, so bake again without one.

## Still wrong

- A foot does not sink in, and the player's own prints are drawn and not scanned.
- The mats lie on the sand like a cloth. Real ones catch sand and stand on small mounds of it.
- Umbrellas, posts and towels sit on the sand without a hollow round them.
