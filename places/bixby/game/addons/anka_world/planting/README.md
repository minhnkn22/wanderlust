# planting

Hundreds to tens of thousands of trees, palms, shrubs and hedges that `tools/planting` has grown, and blades of lawn at the feet. Metres, Y up.
For plants that are known by place and kind, such as street trees. `vegetation/` is for wild ground read from a map of cover.

| File | Is |
| --- | --- |
| `grove.gd` | Every plant in one of three forms by distance: leaf by leaf, a tenth of that, two panes. Forms trade places pixel by pixel |
| `leaf.gdshader`, `stem.gdshader`, `far.gdshader` | Their looks. `far_air.gdshader` is the last with its own air, for `thicket.gd`: whatever writes FOG loses the haze of its surroundings. `sway.gdshaderinc` holds the wind and the change of form that all share |
| `thicket.gd` | The same plants by the hundred thousand, such as the scrub on a hillside. They grow round the eye on other threads, each with its own height, breadth and tone. `open()` again begins anew, and the new materials want light and air again |
| `growth.gd` | Tells `thicket.gd` what `tools/landscape/growth.py` found in a survey, birds where they can sit (`perches`), the wind how many leaves are near (`leafy`), which picture shows the ground under trees (`below`), and where ferns and their like stand below them (`under`), if the plan of the tool asked for any |
| `lawn.gd`, `lawn.gdshader`, `turf.gdshader` | A grid of tufts that travels with the eye, wherever a map from above says lawn or weeds. With `"turf": FOLDER`, made by `tools/planting/turf.py`, they are photographs of scanned blades, 3 to 5 cm high, thin over the closed picture of the ground, in its mean colour, a few longer ones at kerbs, for three quarters of the triangles. Give `low` and `high` as the row of the ground has them. Patches one sees from afar are the ground's own (`patches`) |
| `leaf.gdshader`, `stem.gdshader`, `far.gdshader`, `far_fogged.gdshader` | Their looks. `sway.gdshaderinc` holds the wind and the change of form that all share |
| `thicket.gd` | The same plants by the hundred thousand, such as the scrub on a hillside. They grow round the eye on other threads, each with its own height, breadth and tone. `open()` again begins anew, and the new materials want light and air again |
| `growth.gd` | Tells `thicket.gd` what `tools/landscape/growth.py` found in a survey, birds where they can sit (`perches`), the wind how many leaves are near (`leafy`), which picture shows the ground under trees (`below`), and where ferns and their like stand below them (`under`), if the plan of the tool asked for any. `span()` is the ground from its first tree to its last |
| `hedges.gd` | Hedges and clipped bushes, each as long, broad and high as it was measured ([bounds.py](../../../tools/houses/bounds.py)) |
| `lawn.gd`, `lawn.gdshader`, `turf.gdshader` | A grid of tufts that travels with the eye, wherever a map from above says lawn or weeds (`"lush": true` opts into richer per-tuft variation, root-to-tip brightness, matte specular and `set_lamplit()` night green balance; `Lawn.clear_mask()` clears blades over paved plots) |
| `tufts.gd`, `tufts.gdshader` | Three concentric tiled distance rings of procedural grass tufts extending lawns out to ~60 m beyond `lawn.gd`, culling tiles that contain no lawn pixels (`setup(lawn.material)`, `set_lamplit()`, `set_temporal()`, `update(eye)`) |

Calling `tufts.setup()` again replaces the old tiles and materials. Bind the new `tufts.looks` after each successful setup.

### Rich evening foliage and temporal dither (`grove.gd`)

Opt-in profile keys on `grove.open(folder, more)`, all `false` by default so existing shaders compile unchanged:

- `"rich_foliage": true`: organic tree-to-tree green drift, night lamp leaf balance, night desaturation/backlight restraint (no neon greens under warm street lamps), wax specular suppression, stronger sunlit backlight, close-up leaf normals/edge fade, clipped-hedge shaping and gap discard (auto-marked on kinds with `far < 0`), and weathered bark.
- `"foliage_bunches": true`: far crown clump contrast, night saturation drop and AO (leave `false` on low-cost tiers).
- `"round_crowns": true`: volumetric depth, bunch-by-bunch transitions across the diagonal, and world-space `LIGHT_VERTEX` lighting on far tree panes (skips bunch math in `IN_SHADOW_PASS` and uses explicit `textureLod`; leave `false` on low-cost tiers).
- `"temporal_dither": true`: per-frame dither phase and camera-speed calm factor (`grove.set_temporal(turn, Grove.calm_for_speed(speed))`) for temporal upscalers. Adds zero samplers; works in both Forward+ and Compatibility.

```gdscript
var grove := Grove.new()
add_child(grove)
grove.open("res://assets/plants")                         # what tools/planting wrote
grove.bark("bark_palm", scan, 1.0, 0.11)                  # a packed scan, its height in metres, metres between leaf scars
grove.plant("royal", rows)                                # x, y, z, turn, size: five floats a plant
grove.finish()
grove.update(camera.position)                             # every frame
```

```gdscript
var hedges := Hedges.new()
add_child(hedges)
hedges.open("res://assets/plants", {"near": 40.0})
hedges.plant("fig", line, wide, high, Color(0.25, 0.28, 0.2))   # places along its middle on the ground, metres at each, its colour in a photograph
hedges.update(camera.position)                                    # every frame. light() as for a grove
```

A town has more hedges than anybody sees at once. `hedges.note(...)`, with the same words as `plant()`, only remembers one, `hedges.follow(eye)` each frame instead of `update()` grows those within `far`, one a frame, and lets go of those behind,
and `hedges.fill(eye)` grows all that is near behind a curtain.

**Frames.** `eye` is counted in the frame of the node that holds the plants, so a place that stands turned somewhere in a town needs nothing more. Until 28 December 2026 only the lists were, and the shaders took the same numbers for the world's:
every plant of such a place was its picture from afar, however near one stood.

A `hedge` of `grove.gd` is a metre of one breadth and height, for a town whose hedges nobody has measured, by the thousand. `hedges.gd` is for those that stand somewhere: every one is a mesh of its own, and a kilometre of them is
70,000 twigs. What bumps into one, a place says itself.

**On a slope** a tree stands upright, but a bush or a fern lies along the ground: its rows and panes are sheared, so that its stems stay upright and its lower side touches the soil. Up and down the slope it also gets narrower
on the map, by the fourth root of 1 + the climb squared, or its leaves would be drawn out like threads. `growth.gd` says how the ground climbs under each (`slopes()`), over the breadth of the plant and to 1.8 at most. Another source of rows may do so as well, or not.

**Behind the curtain** call `rehearse(eye)` of a grove, a thicket and hedges. Whoever starts where no plant stands near has none of their shaders made, and in a browser the first tree at the kerb stopped the picture for 0.2 s.

**A tree has its own height and breadth**, from a laser or a city's list. `thicket.gd` stretches the kind to them, and picks the one of its `shapes` ([tools/planting](../../../tools/planting/README.md)) that is pulled out of shape least. Single trees want `"level": 0.12` in
`open()`: with the 0.62 of scrub that closes into a cover they are lit like flat ground.

One plant of the far form is four triangles, and it turns to whatever looks at it: the eye, or the sun in the shadow pass. So the shade of a whole
avenue costs little. A hedge (`far` below zero in `planting.json`) keeps its plain body instead.

`grove.light(rig.sky_light() + rig.sun_light() * 0.3)` after each change of the light lets some of it through the leaves, so that a crown seen from below is green and not black. Without it crowns are as dark
as they were. The share is chosen by eye, not measured under a tree.

**Far plants and the air.** A shader that writes `FOG` gets none of the scene's own, whatever it writes. Where `lighting/light_rig.gd` is bound to a grove's materials and `anka_air_share` is up, far plants fade into its air.
Where the air is the fog of the `Environment`, open the grove with `"scene_fog": true`. With neither they stand clear and dark at any distance, which shows least in sunshine and most in rain.

**Cost.** Ocean Park in Hanoi has 24,900 trees, palms and shrubs of six kinds and 10,700 metres of hedge. In its streets 11 to 38 plants stand near and 150 to 500 a street away:
0.2 to 0.5 million triangles, sorted again in under a millisecond whenever the eye has moved by `step`. Setting all of them takes a third of a second. Near plants throw the shade of the
simpler form. Triangles and draws were counted there, not frame times.

On an Apple M2 at 1280 x 720 with 4x multisampling and SMAA, open country at Point Sur (3,400 bushes within 80 m, 83,000 in sight) took 16.9 ms a frame from inside a car, and 10.5 without the bushes. The number of triangles hardly
mattered. Half of it was one line: `ALPHA_ANTIALIASING_EDGE` makes Godot draw leaves with the transparent things. Without it, and with `"shade": 50.0`, the frame takes 13.7 ms. Among cypresses it fell from 13.1 to 11.3.
In still pictures nobody could tell, and between frames that move by 3 cm the leaves flicker no more than before (7.0 against 7.2 of 255, trees 4.8 against 4.8). **So a game needs SMAA or the like over the whole picture**: the
edges of leaves are no longer smoothed by the leaves themselves.

In a wood the shade is the price. Between tall redwoods in Big Sur a frame took 38 ms and 11 without any shade. A map of 4096 for the sun is painted over by every bough on the way to it, and with
`lights_and_shadows/directional_shadow/size=2048` the same frame takes 17, and 15.6 with `near` at 24 m. The spots of light on the road become a little softer. Fewer triangles in the shade, by letting the pictures of far trees throw it, saved 0.3 ms
more and was not kept: from 40 m on it turned spots of light into patches. Godot goes to the next power of two, so 3072 is 4096.

Ferns below those trees, up to one on a square metre and drawn for 80 m, cost 0.4 to 0.6 ms there, with a scanned litter on the ground (69 near, 410 farther, 171,000 triangles).

`shade` is how far plants throw shade, for `thicket.gd`. Bushes need 50 m. It ends at `mid` at the latest, and nothing beyond throws any, `far_shadows` or not. Trees need it as far as they are drawn, which is what happens without the setting.

`tone` is three numbers that multiply the red, green and blue of every leaf, near and far: what photographs of a place say of its plants against the pictures they were grown with. Give the ground the same with `"green"` (landscape), or plants stand as dots on it.

`variants` is how many variants of each kind are taken at most, 0 for all. Every variant is a mesh of its own near, farther and as shade, each with leaves and wood: nineteen variants of seven kinds were 250 draws along a highway in Chrome, and one of each bush with two of each tree is under half of that. Turn, size and tone still tell two plants apart.

**Limits.** Level ground for the lawn. Nobody pushes a branch aside. The wind is one clock, `anka_cloud_clock` of `lighting/`, and `breeze` is a setting, not the
weather. Between 27 and 34 m two forms share the pixels, which shows as grain in a still picture without anti-aliasing over time.

Checked by `tests/planting.py` and `tests/anka_planting.gd` on invented leaves. Never compared with a filmed tree in wind.

## Revisiting a growing square

While a square grows in steps, a second request from the moving eye leaves that work in place. Clearing the thicket forgets the active square and its offset. The next visit may begin in that same square, even on a different ground.

### Restoring a view during setup

A browser may reach the saved view before the last step of `begin_bits`. Both `follow` and `fill` leave the partial species alone. Keep advancing the bits and following the eye. The first call after setup can safely populate the view.
