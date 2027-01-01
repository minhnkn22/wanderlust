# People

See [Player](PLAYER.md) for the close figure, boarding and sheet-driven scooter rider and passenger poses.

Skin, hair, eyes and cloth for a skinned character that arrives as a few
painted atlases, and garments cut to its body. Forward+. No character
assets are included.

## What it does

| Part | Model |
| --- | --- |
| Skin | Light wraps round a curve by free path over radius, further for red than for blue (Jensen et al. 2001, skin1: 3.67, 1.37, 0.68 mm). The wrap keeps energy. Two gloss lobes, F0 0.028. |
| Hair | Three fibre lobes after Marschner et al. 2003 in Karis's 2016 fit, along strand directions read from the texture. Cards are cut by alpha with a blended edge, and lit as the scalp under them from either side. |
| Eyes | A cornea of 7.8 mm on a ball of 12 mm for the highlight, and lids that shade the white. |
| Painted cloth | Lambert with GGX, gloss from the source. |
| Garments | Cloth pulled taut round the body, hanging from what holds it out, skinned to the same bones, with a stitched hem at its real size. |

Everything stands in the environment field and in bounced room light like
any other surface. Bind each material, and its `next_pass`, with
`field.bind()` and the room.

## At arm's length

[`performer.gd`](PERFORMER.md) draws whoever one talks to, in Forward+ and in a browser: a face that blinks, looks and speaks, strips of hair, woven clothes. It brings no head of its own.

## Seen in passing

Somebody behind glass, on a scooter or across the street needs none of the above. `seated.gd` draws one still mesh with one picture, in one draw, and only the head
turns. `tools/people/seat.py` makes it from a rigged person and a pose: see [tools/people](../../../tools/people). Ten drivers are ready in
[assets/people/rocketbox](../../../assets/people/rocketbox).

```gdscript
driver.open("res://assets/people/rocketbox/f05")
driver.position = eyes    # the origin is between the eyes, -Z is ahead
driver.look(0.4)          # radians to the left
```

One texel in the bottom strip colours a traffic seat or wheel. The shader uses linear mipmaps since
an anisotropic lookup with both gradients zero can produce invalid colours on Vulkan llvmpipe. Check
both seated people and shop signs with `godot --audio-driver Dummy --script tests/atlas_colours.gd`.

Use `driver.open(folder, true)` in an already furnished interior. On the first request the loader omits the steering
wheel faces on the bottom 16 rows of the atlas made by `seat.py` and caches that second set of indices and vertices.
It shares the original texture. The traffic pose keeps its wheel. Keep the atlas convention if you change the packer.
The Rocketbox licence notice travels with the game and must be readable outside the game data pack.

## Standing about

`standing.gd` draws somebody who looks round, talks or takes a picture as a real person did when it was recorded: one mesh, one draw, bent on the graphics card. `visitors.gd` puts several on
the ground, solid for who walks. Ten are ready in [assets/people/lookout](../../../assets/people/lookout). They hold up from three metres on. Between this and the player's own company
lies whoever is seen close: use the skinned character above for that.

```gdscript
visitors.set_down(rows, "res://assets/people/lookout", town.footing)     # [{"at": [x, z], "yaw": 0, "who": "f17", "habits": {"look": 2, "picture": 1}}, ...]
visitors.step(delta, camera_position)
```

Six of the ten can walk. `walking.gd` takes one along a path with recorded steps, out of the stance and back into it. `crossers.gd` lets such people come along the pavement, press the button of a
light, wait and cross, only where somebody is near enough to see it. It needs to know what the light shows and which cars come, from whoever has them, such as `streets/signals.gd` and `streets/traffic.gd`. Both say at the top how they are used.

Six who sit are in [assets/people/chairs](../../../assets/people/chairs): `visitors.gd` takes them too. Their hips are over the origin and their seat is 0.46 m high.

## Close visitors from a library

Give `set_down` a fourth argument, a [People](people.gd) object, to use the same character
library for nearby visitors and actors. Keep the ordinary `who` in every row. Supply `like`
on selected standing people for whom the library has a corresponding look. Optional `group`
chooses the actor's animation group. Use `talk` for a conversation or leave it at `idle`.
A place may open an authorised local collection. The ordinary crowd works on its own. Keep
private files out of public games, imports and saved sessions.

```gdscript
var book = People.new(root_of_library)
var row = {"at": [3.0, -2.0], "yaw": 0.3, "who": "f17", "like": look_id, "group": "talk"}
visitors.set_down([row], "res://assets/people/lookout", town.footing, book)
# Each tick, with the eye in the same frame as the blocks
visitors.step(delta, eye)
```

The folder holds `looks.json` and a version directory (`game` by default). Use the library's
own inventory of complete bodies, clips, hair, accessories and outfits. An absent entry or a
missing component leaves the inexpensive figure in place. The loader prepares one look at a time,
nearest first inside 85 m. Ordinary gameplay keeps moving. A still can wait for `visitors.loading`
to clear, stepping the visitors each frame. The detailed actor takes over inside 30 m, stays until
36 m and is released beyond 120 m. Both poses share a single position, facing and obstacle.
Walking, sitting and vehicle mounts need their own poses.

A skinned actor costs an extra rig, materials and animation work. Only the displayed actor plays.
Moving away drops the group's cached textures and parts once the last detailed actor has left.
A camera that teleports to a new group can briefly see the regular people while the new ones load.
Standing people face −Z, close actors +Z. Check both the arrival and the return trip. The test
`tests/anka_cast.gd` exercises missing files, cancellation, slopes, hide and show, late loads and
removing someone during a change of outfit without the private collection.

## A place that fills and empties

`gathering.gd` holds the people of a beach, a park or a market together with what they bring. When it is full, most are there, in the evening and in the rain nobody. They come and go only where the
camera does not look, in groups that belong together, so nobody sits on a chair that has gone. What stands there is solid, and gone as well.

```gdscript
gathering.set_down(plan, "res://assets/people", town.footing)     # tools/people/gathering.py makes a plan of what an aerial photograph shows
gathering.step(delta, camera, Gathering.full(hour, rain))
```

Malibu's beach with 170 people, 32 parasols and 280 other things costs 0.4 to 1.6 ms a frame on an M2 and 0.2 ms of a processor, and takes 0.9 s to set down.

## Steps

1. **Maps, once per character.** `tools/person_maps.py SPEC SOURCE OUT` tells
   skin, hair and cloth apart, keeps the source's gloss, finds strand
   directions, spreads hair colour under transparent texels, and removes
   card areas nobody painted. Look at every surface map: cloth in a skin hue
   needs an outline in the spec. Needs numpy and Pillow.
2. **Bake, once per build.** `Person.bake(parts, bone_names, frame, eyes,
   limbs, on, cut)` returns the colour of every vertex (open sky, curvature,
   eyeball, covered), card normals, the iris and the garment. Store it with
   `store_var`. About 0.7 s a character on an M2, 2 s with a garment.
3. **Load.** `Person.material(card, maps, iris)`, `Person.shaded(mesh, part)`
   and `Person.dress(mesh, garment, color)`.

`frame` is `{up, ahead, metre}` in mesh space. A garment is a callback that
draws on a `Drape`: `panel` for a bib and skirt, `belt` for a tie, `strap`
over a shoulder. Heights and widths are metres on that body. Leave the arms
out with `limbs`, or cloth will catch on them.

**Ask the importer for tangents.** `GLTFDocument` invents them when a file has
none, unless given `IMPORT_FLAG_GENERATE_TANGENT_ARRAYS`. Normal maps then
lean about 90 degrees the wrong way, with no warning.

## Cost and fallback

Four textures, one draw per part, one more for card edges and one for a
garment. On an M2 at 1280 x 720, 1.1 ms over standard materials with one
person filling the view, 0.5 ms with a few on a pier, nothing measurable on
a street. The low tier should keep standard materials and need not load the
bake. Version 2 records a surface fingerprint for each part. Rebuild older
bakes. If `shaded` returns its input mesh, keep the original materials for the
whole actor and skip its garment. Where only some actors with the same
bake wear the garment, set the others’ body material `tuck` to zero.

## Fewer passes

In the simple renderer (Compatibility, WebGL 2) each surface of a figure costs one pass for every blend shape that is not zero and one for its bones, in every frame, also for somebody who lies still. In a fight in a browser the shapes alone took 4.3 ms of a frame of 18.3, and shapes and bones 5.1, up to 12.6 late in a round, when the ground lay full of the beaten (M2, 1280 by 720). `passes.gd` takes out what never changes and leaves the picture as it is. It is off until a game calls it.

| | |
| --- | --- |
| `Passes.bake(mesh, weights)` | Shapes that stay as they are for a figure's life, such as build or the cut of a coat, go into the mesh. Same mesh and weights, same result, and it is freed with its last wearer. 7 to 10 ms for the first of a mesh, 2 ms for another build, 0.02 ms after that, 0.5 to 1.5 MB each |
| `Passes.merge(mesh, keep_first)` | Surfaces whose materials are the same in everything but name become one, and their blend shapes stay alive. A face of 11 surfaces became 4, a body of 16 became 6. `keep_first` leaves surface 0 where it is for code that reads it |
| `Passes.new(skeleton, parts)`, `step()`, `wake()` | Somebody who has come to lie still keeps the pose without bones: one part a frame, 1 to 4 ms each |

- Ask `Simple.needed()` first. In the full renderer reading a posed mesh back stops the game for about 60 ms, and bones cost little there.
- Keep what moves out of it: a face that speaks or blinks stays as it is until the figure rests.
- Call `wake()` before anything that carries, strikes, dresses or redraws the figure, and before changing its level of detail. It may be called halfway.
- A mesh that went into `bake` or `merge` is finished. After changing one, and when a place is left, call `Passes.clear()`.
- Hold on to a merged mesh while baking from it. If nobody does, it is made again for the next figure, and so is what was baked.
- A mesh with shapes whose corners were compressed on import comes back as it was, because Godot 4.7 does not hand those shapes out. Turn the compression off for it. Without shapes such a mesh merges, and its corners then take more room.
- The lighter copies inside a mesh (its levels of detail) are lost in `bake` and `merge`, since Godot does not hand them out. Use it on figures whose lighter copies are meshes of their own.
- Code that compares `part.mesh` with the file it came from has to remember the original itself.

## Limits

- Supply one indexed triangle surface per part with normals, UVs, four or
  eight weights, and a common skin bind order. Split multi-surface meshes
  first. Blend shapes are unsupported. Regenerate after changing bind names,
  frames or cuts, which are separate from the mesh fingerprint.
- Shade is baked at rest. It does not change as an arm covers the chest.
- Garments follow the bones. They do not swing.
- The wrap past the edge of the light is lost where the shadow map already
  calls the skin dark, so back-lit ears do not glow.
- Hair is as good as its cards. A blunt silhouette stays blunt.
- Skin is found by hue. The tool was checked on seven characters and three
  drawn skin tones, not on every complexion or on make-up.

## Tests

`tests/anka_people.gd` (headless) checks shade and curvature against known
shapes and cuts one garment to two bodies in different frames and units.
`tests/person_maps.py` checks the maps on a drawn atlas. `tests/stand_person.py` and `tests/anka_visitors.gd` check who stands about, and `tests/anka_visitors_views.gd`, which needs a GPU, that nobody leaves their way
between two recorded frames.
`tests/anka_passes.gd` holds baked and merged meshes against their sources. Run it once more with a window and `--rendering-method gl_compatibility` for the pose at rest, which needs a graphics card.
`tests/anka_people_views.gd` needs a GPU: skin returns what paint does, the
edge of the light is red, hair shines across its strands, and a card looks
the same from behind.

`refine.gd` rounds a part seen close up, such as hands on a wheel, by Phong tessellation. It splits the neighbouring triangles too, so the skin does not crack.

## A crowd

`crowd.gd` draws a hundred walkers and riders of a few characters in two draws for each character. Bones are rows of a small picture that the vertex shader
reads. `tools/people/crowd.py` makes the files from skinned models and recorded clips, reduces them to about 5,600 and 1,500 triangles, works out seated
poses for a rider and a pillion from points in metres, and fits a helmet to every head. See the heads of both files.

```gdscript
crowd.open("res://assets/people")
crowd.show_people(eye, [{"who": 0, "clip": "walk", "phase": metres / crowd.travel("walk", 0), "at": at, "tint": Color(1, 1, 1, 0)}, {"who": 3, "clip": "ride", "helmet": true, "at": seat}])
```

- The hands of a rider close round the bar, the four fingers of each as one, where the scooter's sheet says `grips`. Otherwise fingers go as the clip has them, and faces do not move. Skin is an ordinary surface here: for somebody close by use `person.gd`.
- A pose may move: `keys` in the sheet of `tools/people/crowd.py` give the points at some moments, and the body goes from one to the next. The walkers eat, talk and serve that way.
- A pose that suits one scooter reaches past the handlebar of another. Shift the rider by the difference of the hip points.
- Tried with seven characters of Microsoft Rocketbox (MIT). `tests/crowd.py` checks clips, reach and lengths on a body of sticks, and a bar in its fists.
