# fronts

Fronts and roofs for every building of a town, from outlines and heights alone: balconies, recessed windows, rooms behind the glass that light up at night, shops, party
walls, tiled roofs, tanks and plant rooms. Metres, y up. No style, colour, name or place is in here: they are data. `tools/fronts` makes the records.

```gdscript
const Fronts := preload("res://addons/anka_world/fronts/fronts.gd")

func _ready():
	fronts = Fronts.new()
	add_child(fronts)
	fronts.setup(styles, "res://data/fronts", scans)     # styles: the dictionary that the records were made with. scans: environment/scanned.gd, or null
	fronts.fill(camera.position)                         # everything near, at once

func _process(_dt):
	fronts.follow(camera.position)                       # builds the next section on another thread, drops far ones

func new_hour():
	fronts.light(rig.sky_light() + rig.sun_light() * 0.25, rig.sun_direction, 0.5, 1.0)    # the share of rooms with a lamp on, and how far the lights on the outside are up
```

A town by `streets/town.gd` draws plain walls and roofs in the same places. Take the finishes `wall` and `roof` out of each section that `came`, or both will flicker.
Feet and cars keep the town's outlines: balconies stop nobody.

## How it works

| File | Is |
| --- | --- |
| `fronts.gd` | What is shown where |
| `cells.gd` | One cell as geometry: a wall, its opening, frame, glass, slab, rail. Also the bodies on roofs |
| `cell.gdshader`, `clear.gdshader` | Draw those cells. Rails are blended, everything else is solid |
| `shell.gdshader` | Draws a whole strip as one quad and works out each cell, with the depth of its opening |
| `front.gdshaderinc` | Paint, scanned skins, grime, rooms and shops behind glass |

A wall is cut into upright **strips**, each one **kind** of cell repeated up some storeys. A record of 20 numbers holds a strip: place, kind, palette, storeys, size and a
seed. It serves twice. The whole town is always there as one quad a strip, 2 triangles, with parallax rooms. Within `near` metres across the ground (110 unless set)
the strips are cells of real geometry, about 60 to 200 triangles each. Both shaders measure the distance to the foot of the strip, so exactly one of the two is
drawn, also in the shadow pass. Windows, curtains and lamps come from the same seed on both sides and stay when somebody comes closer.

Every point of a cell is a share of its size plus metres. So a kind has one mesh for every width and height, and a frame stays 5 cm wide.

## Styles

One dictionary, usually a JSON file:

- `skins`: how a finish reflects. `metres`, `rough`, `metal`, and with `scan` a surface of `tools/polyhaven.py`, `own` being the share of its own colour that shows and `mean` its mean linear colour, so that paint keeps the colour that was measured. At most 12.
- `palettes`: for each slot a colour (sRGB as a hex text) and a skin. Slots: `wall accent trim frame rail base roof sign door louvre glass clear deck plant steel light led led b`. Glass, clear and the lights name no skin. Glass says what share it mirrors seen straight on: 0.12 for two plain panes, 0.3 for a coated curtain wall. `lived` from 0 to 1 is how many of its rooms ever have a light on, `curtains` how many of them have any at the window (1, and 0 for offices and flats not yet let), `age` from 0 to 1 how long rain has run down its paint, `flood` how strongly lamps on the ground shine up it at night in the colour of `light`. `like` takes over from another palette.
- `kinds`: cells. `left right sill head` cut the opening, `deep` sets it back, `out` hangs a balcony in front, `rail` is `glass`, `bars`, `solid` or `balusters`, `back` is `glass`, `louvre`, `shutter` or `blind`, which is a plain wall. `cheeks` 0 leaves out the side walls of the opening, for a recess behind pillars that runs on from cell to cell. `courses` cuts grooves across the wall every so many metres, `flutes` up a pilaster, and `panel` sets a framed lattice under the window. `pleat` with `pleat_high` folds a `blind` cell into sails of `wall` and `accent`. `proud` moves the whole cell out of the wall, for piers and bays. `line` and `line_top` are strips of light along its left edge and its top, `led_wide` and `led_high` the spacing of points of light on glass, every second row half a step aside. They shine by the last number of `light()`. `pleat` folds a blind wall like sails. `cells.gd` lists the rest with what is usual. With `body` a kind is a thing on a roof: `box`, `hip` (`inset` 0 is a gable), `shed`, `lean` (a roof with one slope, up from its front, on walls that are there already), `canopy`, `tank`.
  For classical fronts a kind may also have:

| Words | Make |
| --- | --- |
| `pilaster`, `pilaster_out`, `capital`, `plinth` | A flat pillar on the left edge of the cell, half of it in the cell before. Give two neighbours the same and it is whole |
| `ribs`, `rib`, `rib_wide` | So many flat pillars in the middle of the cell, under one capital |
| `course_at`, `course_high`, `course_out`, `course_slot` | A band across the wall. With `course_out` over 0.5 and `arms` it is a sheet of steel over the shops, on brackets |
| `cornice`, `cornice_out`, `dentil` | Three steps under the head of the cell, with teeth. A balcony of the storey above may stand on it |
| `surround`, `crown`: `flat`, `triangle`, `arch`, `crown_high` | A frame of stone round the opening, and what lies on it |
| `lights`, `lights_up` | Thin bars that cut each pane into so many small lights across, and the window into so many up |
| `slats` | Metres between the grooves of a `shutter`, 0.08 for a rolling one. 0.5 makes the sections of a garage door, and more than the door is high a plain leaf |
| `quoin` | Corner stones, long and short by turns |
| `awning`, `awning_drop`, `awning_plain` | Cloth over a shop, striped, on arms. With 1 for the last it has the one colour of `accent` |
| `rail: "iron"`, `bracket` | Bellied bars every 0.13 m, and stones under the slab |
| `body: "cone"` | The pointed roof of a round house, from the middle of its square to a circle that fills it |
| `body: "mansard"`, `"dormer"` | A steep roof with `inset` below and `inset_deep` above, and a window in it. In `roof` of a style `"every": 3.0` sets one for each three metres of the front |

  Near by these are geometry with a shadow. As a strip far off they are drawn into the quad, with the shade below them, at no cost in triangles. `dry_coast` has `palazzo` as an example.
- `styles`: see `tools/fronts/README.md`.

A `room` deeper than 7 m is drawn as a shop or an office, less as a home. `shelves` is the share of them with goods.

## Weather, hours, shops

Off until a place asks, so that older ones look as they did:

```gdscript
fronts.weather(1.0, streaks)                         # streaks under sills and roofs, dirty feet, joints, mended render. A wet city up to 2
for mat in fronts.materials(): still.bind(mat)       # environment/field.gd or still.gd: where the ground lies, how high the house is, how much sky it sees
fronts.across(13.0, 9.0, Color("b9ae98"))            # panes mirror a street 13 m away, and goods stand behind shop windows
fronts.goods("res://assets/goods/shops")             # what stands behind panes: shelves and shop fronts by trade. Before signs()
fronts.guests("res://assets/guests")                 # people with faces in cafés, restaurants, salons and clinics, if the place has pictures of them. After goods()
fronts.signs(["TO LET", {"say": "Bakery", "under": "since 1998", "trade": "bakery", "font": "lobster", "look": "letters"}], Fronts.Boards.fonts(FOLDER))   # boards.gd says what else an entry may hold
fronts.signs_by_day(0.5)                             # lit lettering burns by day as well
fronts.open_shops(0.85, 0.3)                         # the share of shutters that are up now, and of bills on blind walls
glow = Glow.new(); add_child(glow); glow.setup(fronts)   # fronts/glow.gd: lit windows light the street. glow.follow(camera.position, cut) each frame after light()
```

- **Trades**: `bakery`, `books`, `clothes`, `electronics`, `grocer`, `hardware`, `kitchen` and `pharmacy` have shelves, `cafe`, `restaurant`, `salon` and `clinic` whole rooms: a counter, and two rows of tables, chairs and guests at 1.5 and 3.2 m behind the pane, which shift against each other as one
  goes by. The guests come from a coarse crowd at 160 pixels a metre and have hardly a face from the footway: `guests(folder)` takes `KIND.near.bin` and `KIND.mid.bin` of any finer size in place
  of both rows, no more pictures to look up than before. `KIND.near.2.bin` and `KIND.mid.2.bin`, for all kinds or for none, are a second company: shops next to each other never have the same one in front, and it takes four shops in a row until both rows are the same again. `counter.bin` and `counter.json` put somebody finer over whoever stands at the back wall, up to twelve, another one in each shop of a row (`guests()` says how they lie). 12.6 MB on the card for eight of 1536 by 768 once `tools/play/pack.gd` has run (50 without). Under ceilings of 2.9 m and more lamps, ducts or fans hang, and over 2.4 m come menus, more shelves or pictures (`UPPER` says which). All of it is flat pictures in the pane's own shader: no geometry and no passes. `plain` and the simple renderer, which is the browser's, use the simpler trades instead: `rooms.gdshaderinc` with its two textures is no part of their programs, which keeps them within the browser's eleven. `goods()` and `guests()` never change a program, so a place may give the walls shaders of its own, made of this text, in `_tables()`. A place that names none of them is drawn by lot among those with shelves and the café.
- `glow.gd` puts a lamp without a shadow behind each lit pane near the ground within `near` metres (55) of the eye, as strong and in the colour of what the pane shows. It throws light on cars, people and hedges as well as on the pavement.
  A picture shows a window far darker than it is beside a road by night, or it would be a white hole. `strength` makes up for that: 6 in the first place that has it. A shop is a kind whose `room` is deeper than 7 m; `lit` above 1 leaves more of its rooms lit than of the homes around.
- `fronts.written(picture, rows)` in place of `signs()` for a place that comes on the way: `python3 -m tools.fronts.boards styles.json FONT OUT.webp` has drawn the names beforehand, 70 KB for twelve.
- `"signs"` in the styles, the same list as `fronts.signs()` gets, has the baker look for another name where one would hang twice within `signs_sight` metres (40; more on an open road), or two shops of one trade side by side. With few names, or many shops, some still do.

- `fronts.rooms(daylight, tones, floors, homes, afar)`: how light rooms are by day, which share of lamps is warm, middling and white, which share of whole storeys is dark, how many lamps of a home burn beside those of `light()`, and how much a lit window
  gives beyond the size of a pixel. A window a kilometre off is smaller than one, so its light went missing and towers were black. A pack says all of it in `night` and `walls.daylight`.
- `fronts.rehearse(camera.position)`: once, behind the curtain. It draws the shaders of the near cells before anybody looks. Without it a browser stops for up to a second where the first balcony comes near.
- `fronts.boxes(outlines)`: past `shade` metres a house throws the shadow of a plain box, two triangles for each wall. `finish/` calls it with `footing.outlines`. With `together`, cells more than `tall` metres (24) over the ground leave it to the box near by as well.
  Their balconies throw none on the wall then, as past `shade`.
- `"true_colour": true` in the styles reads scans as what they are. **Without it walls with a scan come out too bright**, by about 1 + `own` in the case of pale plaster: their colours were divided by the mean in linear light
  without being linear. It stays off for places that chose their paint by eye with it. Turn it on in new ones.
- What the years do to a wall is said once, in `architecture/wall.gdshaderinc`, for this module and for buildings of their own.
- A `shutter` whose `room` is deeper than 7 m has a shop behind it when it is up.

## Relief from afar, and homes behind glass

```gdscript
fronts.beside = FileAccess.get_file_as_bytes("res://beside.bin")   # before setup(): python3 -m tools.fronts.beside STYLES FOLDER OUT
fronts.carved(1.0, "plaster")                                      # shadows of what stands out, worn edges, and the waves of that skin on every wall
fronts.homely(1.0, 1.0)                                            # veils, curtains and blinds, and panes that mirror the houses that stand there
```

Both are off unless asked for. With `plain` they are left out of the programs (`ANKA_PLAIN`) and asking does nothing. `carved` draws no shadow map: each point of a wall asks how far it lies from the edges of its own cell and how far its neighbours stand out. Shadows of things further off, of another house or a tree, come from the
engine's shadows as ever. The mirror of houses needs the materials bound to a map of heights, and shows each house as one colour with rows of windows.

Measured in *Novino* on a MacBook Air M2 by turning each off and on within one run, a window of 2560 by 1440 drawn at half its lines: relief 0.3 to 0.6 ms a picture where walls fill half of it, dressed windows and the mirror of houses
next to nothing (0.2 ms at most, with a control of 0.3). With all lines both cost four times that.

## Programs of their own for walls and panes, and fittings

```gdscript
fronts.apart = true      # both before setup()
fronts.fitted = true
```

`apart` changes no picture. Panes and shutters become a surface of their own, blind strips a draw of their own, and plain wall runs a program without rooms. A card keeps room in each pixel for the longest way through a program, so this counts wherever walls fill much of the picture: 7 ms of 74 in a street of villas at all lines (MacBook Air M2, walls alone), about a quarter of that at half the lines, for five draws more and ten in the shadows. A place that puts shaders of its own into `_solid` or `_shell` has to do so for `_panes` and `_blind` too; `materials()` names all four.

`fitted` draws rain pipes and the caps of kitchen fans on walls without windows, in cells from 1.7 m wide and storeys from 2.3 m high (caps up to 3.7 m, so not on schools and halls). Where they are is drawn by lot from the place of the column, so all storeys agree. They need `carved`. They are paint and light, without an outline against the sky.

## Lit shops by day, weathered paint, pane shading and camera culling

All off by default so existing places compile the same shader programs and keep their look:

```gdscript
fronts.shops = true                                   # before setup(): clear shop glass, ceiling tubes, reflective tile floors, softer opposite windows, sharper goods lookups
fronts.weathered_paint = true                         # before setup(): large-scale bleached/damp wall fields and painted-over render patches
fronts.dull_glass = true                              # before setup(): ignore specular highlights from lights with light_specular == 0 (bounce fills)
fronts.occlude_panes = true                           # before setup(): clamp grazing-angle glass AO by sky visibility so occluded panes do not mirror bright sky
fronts.sparing = true; fronts.watched = camera        # before setup(): cull near cells behind/outside the view into a flat shell fallback (`_flat`) for mirrors and probes
fronts.upper_walls = {"books": "plain", "clothes": "plain"}   # before goods(): override over-2.4 m room wall layer (or [over_name, ceiling_kind]) per trade
fronts.living_guests = true                           # before setup(): animate shop guests (lean, head turn, hands) from heads.json beside guest pictures or fronts.guest_heads()
fronts.calm_strips = true                             # before setup(): calm exterior light strips near by (capped by `strip_near`, cylindrical rolloff) while keeping full skyline brightness afar
fronts.trading(open_share, shop_lamp_energy)          # per hour/lighting update: share of shops open and daytime lamp brightness (also synced to adopted spill.gdshader)
```

- `fronts.named()` returns `true` once `signs()` has finished hanging boards (or in headless mode / without signs).
- `Fronts.sign_row(seed, rows)` computes the sign row index in 32-bit float math matching `anka_row()` in `front.gdshaderinc`; `fronts.shop_strips()` and `fronts.strip_place(i)` return ground-floor shop strip indices and outward-facing world transforms so place code does not read private `_records`.
- `fronts/spill.gdshader` accepts `anka_spill_reach` (default `1.0`), `anka_spill_lift` (`0.0`), `anka_spill_strength` (`0.32`) and `anka_front_trading` (`0.0`).
- `fronts/light_strip.gdshader` draws standalone exterior light strips or fins that stay calm and segmented with 2 cm tube joints near by (`near_cap`, `segment_length`, `detail_span`, `strength_span`) and shine at full `strength` across the skyline (zero samplers; works in Forward+ and Compatibility).
- `living_guests` reads head positions from `heads.json` beside the guest pictures in `guests(folder)` (either a flat `rows` array of up to 16 layers × up to 4 `[u, v, facing]` tuples, or keyed by room kind `{near, mid, near_2, mid_2}` plus optional `counter`), or from `fronts.guest_heads(rows, counter_head)`. No guest coordinates are hardcoded in the shader, and zero extra texture samplers are used (`ANKA_ROOMS` remains omitted in Compatibility).
- **Renderer notes.** All of these settings work in Forward+ and Compatibility (`gl_compatibility`), except ceiling light tubes inside `rooms.gdshaderinc` (`ANKA_ROOMS`), which Compatibility omits to stay within its 11-sampler cap.
- **Cost & limits.** When off, none of the `#define`s (`ANKA_SHOPS`, `ANKA_WEATHERED_PAINT`, `ANKA_DULL_GLASS`, `ANKA_PANE_OCCLUSION`, `ANKA_FLAT_SHELL`, `ANKA_LIVING_GUESTS`, `ANKA_CALM_STRIPS`) are emitted and the shader programs are unchanged. With `sparing`, `_flat` shares `_shell.shader` (no extra pipeline compile) and cuts sent near-cell geometry when looking along a street while keeping culled walls in planar mirrors and reflection probes. `sparing` may be toggled at run time after `setup()` to compare cost.

## People on far walls

```gdscript
fronts.lived = true      # before setup()
```

Past `near` a strip of wall is one quad, and what people add to their homes was not on it: a tower had washing, pots, blinds, window bars and air conditioners up to a line, and even squares of dark glass from there on. With `lived` the strips draw them too (`anka_lived()` in `front.gdshaderinc`, `ANKA_LIVED`): by the same dice, in the same size, place and colour as
`cells.gd` builds them, each on its own plane, so nothing changes where the strip takes over. Each is a share of the pixel and no point, and what is finer than a pixel becomes the mean of itself. So they stay calm in motion: seven cloths on a line are one pale band at 400 m. Whoever changes `_added()` in `cells.gd` has to change them there as well.

Three things come with it. Curtains throw back as much daylight as they get (`anka_front_curtains`, 0.26 of the light outside in place of 0.16), near and far alike. The glass of one window mirrors up to half more or less than the next one's. A kind of opening without any of these things, like the wall of an office tower, has an eighth of that, for its panes came together and a patchwork of them looks wrong. And past `near` walls have wide stains as long as a house is high, where the streaks are finer than a pixel. Not with `plain`.

## Walls that break

`breaks = true` before `setup()` is for `streets/ruins.gd`: `open(place, size)` leaves a stretch of wall out of the picture, 64 at the most, `seen(place, size)` says what colour it had and where its windows were, and `raze(outline)` takes a whole house away. The shaders then throw
pixels away, which costs a graphics card something everywhere, so it is off. What it costs was not measured.

## Limits

- Flat walls only. A leaning or curved wall needs its own model. `facet` folds panes into flat diamonds by their normals, which mirrors show and outlines do not.
- Beyond `near` a balcony that hangs out is drawn as if it were set in, and cornices and pilasters are light and shade on a flat wall: against the sky they have no outline.
- Lettering uses linear mipmaps. An anisotropic lookup with no texture gradient at a clamped corner
  gave invalid colours on Vulkan llvmpipe. One bad pixel can spread across a vehicle via the street
  reflection probe. Very oblique lettering can look softer. Check the atlas with a graphics device
  from the project root using `godot --audio-driver Dummy --script tests/atlas_colours.gd`.
- Signs are drawn once at the start, 96 at the most (`Boards.MOST`, and the length of `anka_front_trade` in `front.gdshaderinc`), and without a list they are plain boards. The rest of a longer list is left out with a warning. The same word may hang twice in a street.
- Names cost memory and nothing in a frame: a row of 1024 by 128 each, 0.7 MB on the card with mipmaps, so 32 MB for 48 names and 60 MB for 90. They are set two in a frame and hang together when the last one is done, 46 frames after the start for 90. Everything stays on the card. Without a RenderingDevice it goes through main memory and is handed over in one frame.
- On Metal, giving back a uniform set, or a texture that is bound in one, waits for the card: one picture took 45 ms longer. So `signs()` hangs the picture while it is still empty, and keeps the two small sheets (2 MB) and what binds them. Fonts are the same: each keeps textures of its letters, and the last one to let go of them makes the picture wait, be it one font or all. Names are therefore cut in four sizes (`Boards.CUT`) and scaled, 72 MB for ninety names where a size for each took 430, and those stay until `fronts.signs_done()`. Call it where the view cuts to another.
- `Boards.fonts(folder)` wants the files as `face.part.bin`. The part named `vietnamese` is asked first, because the plain one would set letters with two marks together from pieces. Ink that would leave its row is moved or made smaller.
- Goods, bills, mended render and the street in the panes are invented.
- A room behind glass is one cell wide, and its lamps throw light on the street with `glow.gd` only. They have no shadow, so a wall or a hedge does not stop it. A shop behind a shutter that is up throws none. About one room in three hundred is lit without its lamp, or the other way round, as compilers round the dice differently.
- Glass mirrors the sky and a street that is the same everywhere, unless `homely()` is told to mirror what stands there. Trees and cars are in neither.
- `beside` is worked out for one set of records. Made again, they want it made again too; `setup()` warns.
- A new set of kinds or palettes needs the records made again. `setup` says so.

## Checked

`tests/anka_boards_views.gd`, with a screen: the picture of the names made on the card and in main memory, and all of its sizes.
`tests/fronts.py` and `tests/anka_fronts.gd`: a terrace on a slope and a turned glass block with a yard, both invented. Strips cover the walls to a thousandth, look away
from their house, repeat byte for byte, have no window against a neighbour, every triangle of every kind shows its face at three sizes, and far sections go.
`tests/beside.py`: piers, bands and cornices beside and over strips of walls turned four ways, and the file itself.
`glow.gd`: `tests/anka_fronts.gd` without a screen, and `tests/anka_glow_views.gd` with one, which looks straight at 426 panes of homes, shops and houses with dark storeys, and asks whether those that are drawn lit are those with a lamp, and as bright.
