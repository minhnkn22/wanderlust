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

Both the standing visitor and the root returned by `book.spawn(look)` face −Z with the origin
between the soles. Place the root directly. Its `figure` is the +Z actor under a half turn, with
`walks` off. Set `floor_at` and call `mingle` and `snap` on that figure. The root adds one
`Node3D` per prepared visitor. It has no clock, skeleton or collision of its own. A missing body
or clip set gives null. Check `offers` for a complete outfit before requesting a look.

Use this root for standing visitors only. Getting up or leaving a seat can move the figure
away from its root even with `walks` off. Direct callers of `book.person(look)` still receive
the original +Z actor. With a library that only has `person`, visitors apply the old turn.

`tests/anka_cast.gd` exercises both libraries, missing files, cancellation, hide and show, late
loads and removing someone during a change of outfit. `tests/anka_person.gd` checks facing,
root motion and the return trip on the real actor using two invented bodies without private files.

## One step on foot

Use [Controller](controller.gd) when a host owns the walk. A library can supply both the still
figure and its clips. A game can also supply its own +Z figure with one humanoid skeleton.

```gdscript
const People := preload("res://addons/anka_world/people/people.gd")
var person := People.Controller.new()

func start(book: People, look: Dictionary, ground: Callable) -> bool:
    var body := book.figure(look)
    if not body: return false
    add_child(person)
    person.setup(body, body.player.get_animation_library(""), ground)
    return true

func move_person(at: Transform3D, dt: float) -> void:
    person.global_transform = at  # −Z ahead, origin between the soles
    person.step(dt)               # once, after moving
    # person.palm("right") is ready here
```

- Supply in-place `Idle`, `Walk` and optionally `Run` in an `AnimationLibrary`. Fit track paths to
  the skeleton's name, positions to hip height and set `speed` metadata in m/s on each gait.
  The figure contains the only skeleton. `book.figure` stops its player and disables its own
  blinks and contacts. The controller advances a manual player. Leave visitors on `book.spawn`.
- `floor_at(world_point)` gives world Y or `NAN`. Set `air` while jumping. Call `reset()` after a
  cut, including short ones. For a crowd change, call `goes_on(world_velocity, clip_fraction)`
  at the last distant transform. The first picture follows the clip. The shoes anchor at once
  and the hip and planted ankle heights settle over 0.14 s. Use upright, unscaled roots on fixed ground.
- `look(world_point)` turns the head, `look(null)` releases it. `act("wave")` starts a gesture,
  `doing()` names it and `rest()` lets it go. Use `sits("sit_kerb", fraction)` for a held pose,
  `sits_at` for seat height above the soles and `sits("")` to clear it. Optional `table_at`,
  `wall_at` and `wall_gap` (all `NAN` by default) pass caller-supplied table height and wall
  height/distance to `"table"` and `"wall"` gestures (`lean`, `stool`, `chair`). Gesture rows
  marked `"carries": true` keep running while walking even when held indefinitely. `serve(tray)` carries a
  tray level on both palms, standing and walking, until `rest()`. It stays in the right hand afterwards.
- For moods and speech, attach a configured [Face](face.gd) directly to the figure before setup.
  The controller takes over its clock. Set `talking` or supply `says` and advance the line yourself.
  Without a fitted face only simple blink and jaw shapes move. Set `poses = false` to run gesture
  timing without posing bones.
- `hold(thing, "right")` takes a node (reparenting cleanly if needed); `holding("right")` returns it,
  `release("right")` detaches and returns it without freeing, and `hold(null)` frees it. Read
  `palm()` and `eyes()` in world space immediately after the step. Call `lays(place, share, hand)`
  then too, with the destination in the +Z figure's frame. For synchronized two-person gestures
  (`handshake`, `fist_bump`, `give`/`take`, `toss`/`catch`), see [gestures](../gestures/README.md#two-person-gestures).
- **Stand-in cast (`standin.gd`)**: before real rigged characters exist, `StandIn.new(specs)` subclasses
  `People` and builds rigged humanoid figures (`figure()`, `spawn()`, `Idle`/`Walk`/`Run`/`Sit` clips,
  configurable `height` and per-zone colours `body`/`hair`/`top`/`legs`/`shoes`, plus an attached `Face`)
  with zero external files. Replace `StandIn.new(...)` with `People.new("res://people", "game")` once
  real characters arrive. Verified by `tests/anka_standin.gd`.
- On an M2, one close test figure took 0.180–0.280 ms per headless step with the same shoe shadows
  as the source (0.175–0.300 ms). The ranges overlap. The game supplies those shadows. No phone timing.

## Riding

On the same controller, let the machine supply the contacts after moving and settling its springs.
The host still places the upright −Z root on the ground and calls `person.step(dt)` once.

### Two wheels (`astride.gd`, `seat.gd`, `boarding.gd`)

`astride.gd` puts a `Controller` (or a bare `Actor`) on a scooter, moped or motorcycle as rider or pillion passenger, using the shared two-sided mount/dismount/ejection state machine in `boarding.gd` (also used by `horses/rider.gd`).

```gdscript
const Astride := preload("res://addons/anka_world/people/astride.gd")

var astride := Astride.new(bike, person)        # car.gd, streets/ride.gd, or null + set_frame() for a light street copy
astride.floor_at = ground_fn
astride.set_helmet(Color("e0b93c"))             # Color, Dictionary spec, game Node3D, or null
astride.mount(-1.0)                             # -1 left, +1 right; reversible mid-way without a jump
# Each frame after moving the bike:
astride.step(dt)
astride.dismount()                              # picks a clear standing spot with guaranteed fallback
```

- **Rider pose (`Seat.pose`)**: hips, feet, grips, bar direction, lean and knee splay from `sheet.rider`, hands closed round the bar and turning with `car`'s fork, back leaned, head up. Works with a whole `vehicles/car.gd` (`springs`, steered `fork`), a `streets/ride.gd` (automatically connects `fell(at, kick)` to `eject()`), or a light street copy (`set_frame(at, speed, sheet)` with straight bar and no springs).
- **Foot on the road when slow**: lowers one foot smoothly from the footboard/peg to real ground height (`floor_at`, with shoe sole height from `feet.gd` and flat road alignment so the sole does not sink in; short legs that cannot reach flat-footed from a tall saddle stand on the ball of the foot via `Seat.lacks()` and `Seat.tiptoe()` with the heel lifted and the toes flat on the road) and lifts it again once moving. Which foot, lateral/longitudinal offset, speed threshold and lift arc are data in `sheet.rider.stand` (`side`, `out`, `speed`, `rate`, `lift`) or properties on `Astride`.
- **Passenger (`pillion: true`)**: sits from `sheet.pillion` with hands cupped at the rider's hips, or closed in a grip round a grab rail when `sheet.pillion` gives `rail` / `grab` (`{"at": [x, y, z], "bar": [dx, dy, dz]}`).
- **Boarding and never stuck (`boarding.gd`)**: `mount(side)` and `dismount(side)` are reversible at any point with zero jump (`Seat.climb`). Checks clear standing spots (`spot_clear`, `ride.town.footing`, 3D physics) and falls back to the opposite side, behind, ahead or bike origin so nobody gets stuck. Freeing the bike, freeing the person or receiving `fell(at, kick)` / `eject(at, kick)` releases both bike and person on the ground. `sit_now(stands)` begins a ride already in progress; `give_back()` releases and restores a borrowed bare `Actor`.
- **Helmet**: `set_helmet()` attaches a procedural half-shell or a game-supplied `Node3D` to `Head` and updates `covered` and `shell` on any hair `ShaderMaterial` offering them (`person.gdshaderinc` and `performer_hair.gdshaderinc` press grown/strand hair under the shell).
- **Cost & limits**: headless on a shared Linux host (Godot 4.7.2, 4 alternating turns × 800 steps): `Seat.pose` baseline `217.6–288.3 µs/step`, `Astride` riding with helmet `264.8–366.8 µs/step`, `Astride` stopped with foot on road `296.0–362.2 µs/step` (ranges include shared-host noise). Procedural half-shell helmet is a stand-in until a game passes its own `Node3D`; `StandIn` figures use `StandardMaterial3D` rather than the hair shader, so hair pressing only takes effect on characters using `person.gdshaderinc` or `performer_hair.gdshaderinc`. No in-game motion review or phone timing here.
- **Direct `Seat.pose()`**: still usable directly on `person.seat` as before:

```gdscript
# On the machine. fork_turn is the local rotation about the fork pivot.
const Seat := preload("res://addons/anka_world/people/seat.gd")

func riding_pose() -> Dictionary:
    var pose := Seat.pose(sheet.rider, global_transform * springs.body(), fork_turn)
    pose.w = share
    return pose

# When lending the person to this machine
func borrow(person) -> void:
    person.seat = riding_pose
```

- Give [the rider or pillion sheet](../vehicles/README.md#two-wheels) and the final world transform.
  Use identity for a straight bar. The sheet is in metres, right side given, lean in degrees.
  The fitted pose adds 2 cm at the hip and 0.05 rad of lean. Check the fit through both steering
  locks for each body. A joint or grip past the comfortable reach of that body can miss.
- Or supply `seat()` directly. Give world points `hip`, `L` and `R` (wrists), `lf` and `rf` (ankles).
  Give world yaw `ahead`, extra body `turn`, forward `lean`, chest `twist` and head `nod` in radians.
  Optional `slope` is the bank and pitch basis after yaw, before turn. Elbow and knee directions
  `le re lk rk` are in the seated +Z figure. Optional `fist` sets finger closure, normally 0.8.
  Sheet poses seed the thigh and shin with `leg_bend` and use the knee directions for splay.
  They target `grips` (two world palm centres) with `palms` (two pairs of world directions,
  palm normal then fingers), left first, in place of the wrist points.
- Drive `w` from 0 (on foot) to 1 (seated) or back, reversing anywhere. Only a partial weight
  solves both poses. At full weight the road is never sampled. The machine owns any boarding
  path. Return `{}`, clear `person.seat = Callable()` or free the provider to stand in the next step.
  Save and restore a previous callable when borrowing. Use a bound method for a provider that can disappear.
- Optional `person.perform` receives `dt` after hands and held objects. Pose bones there, leave the
  root alone. Wrist limits and face follow. Read palms and eyes on return as on foot.
- One seated test body on M2 took 0.162–0.240 ms per headless step including the sheet,
  against 0.159–0.208 ms for the original seat solve. No phone timing.

## Feet, wrists, words and faces

Four engine modules serve any character controller on a skeleton with Godot humanoid bone names:

| File | Does |
| --- | --- |
| `feet.gd` | Anchors weight-bearing shoes on flat ground, slopes, kerbs and turns, lifting swing feet clear of edges and lowering hips only as far as the shorter leg needs |
| `wrists.gd` | Places a palm with an elbow pole and palm/finger direction, regrips a bar, shapes fingers from `SHAPES`, and clamps wrist flex, side and twist last of all |
| `words.gd` | Turns spoken sound rows from a game-supplied `reader(text)` callable and `pace` (syllables/s) into deterministic mouth shapes (`SHAPES`), brow lift and head nod at any moment `t` |
| `face.gd` | Drives eye glances, blinks (bone lids `LIDS` or shape lids `LID_SHAPES`), timed and resting moods (`MOODS`), and speech from plain `says` and `talking` fields inside `near` and `seen` metres |

```gdscript
var feet := Feet.new(rig)
var gait := Feet.gait(walk_clip, rig)                              # once per walk clip and skeleton
feet.step(dt, figure.global_transform.orthonormalized(), floor_at, velocity, {"gait": gait, "phase": phase, "stretch": 1.0})

var wrists := Wrists.new(rig)
wrists.place("right", target, elbow_pole, palm_dir)                # in skeleton space
wrists.shape("right", Wrists.SHAPES.grip)
wrists.limit()                                                     # always last, after every arm pose

var line := Words.line(text, reader, seconds, pace)                # reader(text) -> [{word, sounds: [{of, long}], ...}]
line.at(clock)                                                     # line.mouth, line.brow, line.nod, line.over()

var face := Face.new()
face.setup(rig, eye_centres, lifted, face_meshes, seed, skin_mat)  # supports both lid bones and lid_half/lid/wide shapes
face.near = 8.0                                                    # blinks, gaze and mouth stop past near
face.seen = 22.0                                                   # no blend shape written past seen
face.says = line                                                   # or face.talking = true for unscripted speech
face.mood("worried", 1.2)                                          # returns to the previous mood after 1.2 s
```

- **Order and frame.** Call `feet.step()` **after** advancing the animation clip and pass the unscaled **+Z figure** transform, not the −Z root. Call `feet.reset()` after a teleport or cut. Call `wrists.limit()` last in the step so nothing bends a wrist past its limits afterwards.
- **Cost.** On the made-up test body, one rough step takes ~0.16 ms for `feet.gd` and ~0.10 ms for one hand with limits in `wrists.gd`. On Compatibility/WebGL each active blend shape adds a pass, so `face.gd` writes no blend shapes beyond `seen` and skips any mood shape absent from the mesh.
- **Limits.** `feet.gd` and `wrists.gd` expect Godot humanoid bone names and an unscaled figure; `feet.gd` holds world anchors, so a moving deck needs `reset()`. `words.gd` carries no spoken-language rules or cast names—each game provides `reader` and `pace`. `face.gd` defaults eye and lid bone names to `EYES` and `LIDS`.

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
`tests/anka_person_contacts.gd` checks `feet.gd` and `wrists.gd` from bone poses and skinned shoe vertices on both made-up body sizes across flat ground, a 0.15 m kerb, standing, turning, jumping, arm reach and wrist limits.
`tests/anka_person_talk.gd` checks `words.gd`, `face.gd` (bone lids, shape lids, partial shapes, distances and timed moods) and `gestures/play.gd` with two invented languages.
`tests/anka_person_walk.gd` checks travel, foot contact, crowd handoff, gestures and the final pose at draw time.
`tests/anka_person_seat.gd` checks moving seats, fork travel, interrupted blends, a late wrist turn and the return to planted feet.
`tests/anka_two_wheels.gd` checks `astride.gd`, `boarding.gd` and `seat.gd` on two invented two-wheelers (right-hand electric scooter and left-hand tall motorcycle) at 20, 60 and 144 Hz: palm-to-grip, sole-to-board, sole-to-ground without sink, short-rider tiptoe on the ball of the foot, pillion hips and grab rails, reversible/interruptible boarding, boxed-in dismount fallback, ejection, freed bike/person cleanup, light street copies, bare `Actor` borrow and helmet hair pressing.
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
