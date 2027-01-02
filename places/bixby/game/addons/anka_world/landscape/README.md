# landscape

- `lot.gdshaderinc` and `worn.gdshaderinc` give the country road, town roads and car parks the same scanned surface. The old includes in `streets` forward to these files.

- `land.gd`: ground from a grid of heights, drawn to the horizon in pieces that other threads make, and walked on. Cells that somebody else draws, such as roads, stay open.
  `farther = [[420.0, 0.6], [1300.0, 2.0]]`, set before `take()` together with `incremental`, draws pieces coarser in the distance: past 420 m the mesh may leave the heights by 0.6 m, past 1,300 m by 2 m, and by up to twice that where a large cell meets finer ones. Edges between pieces and cells that somebody else draws keep every corner, so nothing gapes, and walking asks the heights as before (`far_piece.gd`). Empty, which is the default, changes nothing. A stretch takes it as `look.far_land`.
- `heights.gd`: the heights alone, `land.heights`. Whoever asks on another thread asks these, since they outlast the land.
- `ground.gd`, `ground.gdshader`: its surface. The colour comes from an aerial photograph, the grain near the eye from four scans that change with slope and green. `scrub` lets domes stand in for bushes too far off to be drawn.
  `below()` gives it `floor.webp` of `tools/landscape/growth.py`: under trees that are drawn, the ground has the colour of the open ground around and not that of their crowns.
  A fifth scan, `litter`, lies there: needles, dead leaves, twigs. Its colour comes from `floor.webp`, where every kind of tree may have its own (`litter` in the plan of the tool). It never shows its tiles, as from place to place another part of the scan lies there. Without it nothing changes.
  Two words among the names are numbers from photographs taken on the ground, not scans. `"green": [r, g, b]` multiplies the photograph where it is green: scrub seen from a road is darker than from an aeroplane. `"dry": [r, g, b]` does the same where it is not green: haze turns dry grass and dirt grey and blue. `"stone": [r, g, b]` or `[r, g, b, share]` is the region's own rock, linear, and how much of a cliff is that and not what the photograph has (0.55 untold, with a grey stone). `"brightest": 0.42` is the most that the ground reflects, as dry sand does: brighter spots of the photograph beside a road were paint, roofs or glare, and lay there like snow.

Along a road of many stretches `own` keeps a land to its part, hills give way to the finer ground that is there (`gives_way`), and [onward](../onward/README.md) sees to both.

[tools/landscape](../../../tools/landscape/README.md) says how to make the files, in order, and shows the whole in use. Checked by `tests/country.py` and `tests/anka_country.gd`.

## Following a road by distance

`profile.gd` reads one section of a measured road at a time. The [converter](../../../tools/landscape/README.md#a-road-sampled-across-its-width) describes the survey, units, limits and offline search. Read the index in survey order. One section is self-contained. An app can open a local file or pass the bytes of a completed download to `decode(bytes)`. Both return a boolean and leave a previous section intact on failure. Use only a trusted survey. The digest detects accidental damage.

```gdscript
const Profile := preload("res://addons/anka_world/landscape/profile.gd")

func deck(path: String, distance_m: float) -> Vector3:
    var part := Profile.new()
    if not part.open(path): return Vector3.INF
    var i := part.interval(distance_m)
    var t := clampf(inverse_lerp(part.s[i], part.s[i + 1], distance_m), 0.0, 1.0)
    return part.points[i].lerp(part.points[i + 1], t)
```

Keep that object for as long as its section is in use. Each section contains **both ends**. The last row of one is the first of the next. Draw spans `[i, i+1]` once per section. When placing props or counting stations, take the last row only on the final section. To express a point from `a` in `b`'s frame add `Vector3(a.base_x - b.base_x, 0.0, a.base_z - b.base_z)`. Subtract the two scalar bases before constructing the vector, so the subtractions retain double precision. A vertical shift, if used, is up to the caller.

- The `id` and bases match the index. `s` holds global distance in metres. `interval(distance_m)` gives the lower row, clamped to valid spans or −1 before loading. `lon` and `lat` are geographic doubles. `points` gives local east, deck height and local south.
- Each row has `flags`, `lanes`, `width`, `shoulder`, `bearing` and `shore`. No known shore gives `is_nan(part.shore[i])`. Use `part.forward(i)` and `part.forward(i).cross(Vector3.UP)` for along and right.
- For offset `j` of row `i` take `k = i * part.offsets.size() + j`. The sample at signed distance `part.offsets[j]` gives `heights[k]`, `colors[k]` (0xRRGGBB), and an ASCII byte `cover[k]`. The deck can lie well above or below this ground. Far samples may overlap on a bend. Cull or stitch such ground in the renderer.
- Each building takes six floats of `buildings` (local east, local south, length, width, bearing, height). The matching pair in `building_lonlat` gives centre longitude and latitude.

For `n` stations, `m` offsets and `b` buildings, the arrays use `n * (54 + 9 * m) + 4 * m + 40 * b` bytes on the usual single-precision Godot build. Opening temporarily needs the compressed file, uncompressed data and some column copies. Uncompressed sections are capped at 8 MiB. Offsets and flags are shared conventions with the converter. The land cover codes and any vertical datum belong to the survey. Checked by `tests/land_profile.py` and `tests/anka_profile.gd`.

## Building the surroundings

A [packed survey and its terrain](../../../tools/landscape/README.md#optional-ground-beside-a-road) can produce the land, roadway, bridge sides, a tunnel shell and building envelopes from a single definition of the ground.

```gdscript
const Land := preload("res://addons/anka_world/landscape/profile_land.gd")

func section(parent: Node3D, part, terrain: PackedByteArray, look: Dictionary):
    var land := Land.new()
    var options := {"land": terrain, "plants": {"T": 8.0}, "water": "OW"}
    if not land.begin(part, options): return null
    while not land.advance(4000): await get_tree().process_frame
    if not land.ready: return null
    var view := land.draw(parent, look)
    return [land, view]
```

Use one `Land` per section. `land` in the options can also be a path. Behind a curtain `build(part, options)` does the same work synchronously. `advance` takes a microsecond budget and finishes the current small batch before returning. `cancel()` drops outstanding preparation. Schedule `draw` on the main thread. Budget separately for the first use of shared scans, creating meshes and uploading them. The caller owns the resulting node and decides when it leaves. The section and every returned position are in profile-local metres.

- `deck(station, offset)` gives the road position in metres. `half_at(station)` includes the shoulder. `half_at(station, false)` reaches the outer lane. The measured centreline is a real edge in the mesh. Each side is made from two triangles per span. Heights for shoes and wheels come from these triangles.
- `height_at(x,z)` gives bare ground, `base(x,z)` the deck or traversable land, `floor_height_at(p)` uses the height of the body to tell the bridge from the ground below it. Give `base(x,z,near_y)` or `road_height(x,z,near_y)` the occupied level where a road passes over itself. Unknown or unwalkable floors give NAN. `kind_at(x,z)` gives `road`, the local cover character or the empty string. The same box as a drawn building goes into `blocks`. A spatial grid keeps feet and wheels from having to ask every face or box.
- `plants` maps cover letters to spacing in metres. `foliage` gives candidate positions, one per occupied square and cover type, as a PackedVector3Array. Candidates follow measured ground samples. A survey may describe an area of trees without locating each trunk. The place supplies the species and models. `green` maps letters to the green fraction for the scanned ground. The defaults are 1 for T, 0.55 for G and A and zero elsewhere. `water` names the non-walkable cover letters, by default O and W.
- `walls` goes directly to `Footing.add_walls` for the tunnel and bridge barriers. The facade shader estimates simple window bays and keeps the exposed foundations solid. Use `look.facade` to supply another wall finish.
- When `has_sea()`, pass `sea_level`, `picture()` and `frame()` to the existing `water/sea.gd`. Translate the frame by the section's position in the scene. `picture` is the bed elevation in metres, stored as a single half-precision channel (FORMAT_RH). Call `Sea.ahead(bits)` before the first coast on a slow machine.
- `paint` takes `line_centre` (`width`, `apart`), `line_edge` (`width`, `in`) and `line_lane` (`width`, `dash`, `gap`), all in metres. Paint is part of the surface shader, avoiding a second mesh that fights for depth. The fallback marks are 0.15 m wide with a 0.08 m centre gap, edges inset 0.2 m and dashes 3 m long every 12 m. `slab`, `rail` and `clearance` are the bridge depth, barrier height and tunnel clearance. Defaults of 0.8, 0.82 and 5 m are estimates. Supply the local standards and surveyed dimensions.
- The survey gives the total lane count. With an odd total, the extra marked lane is placed on the driving side. Set `odd_lane` to `"left"` or `"right"` to override that estimate. Both halves retain the same measured width. The Y component of UV2 carries each side’s lane count at the edge and their mean at the centre.
- Pass the shared onward `look`. The builder uses `ground`, `scans`, `finishes`, `bridges` and `bind`. Optional `terrain` and `asphalt` replace the two main materials entirely. Without scans the fallback ground shows its observed vertex colours. The road shader reuses the car park's aggregate and wetness. Surface texture, building finish, local atmosphere and all source credits still belong to the place.

The ground has three floats each for position and normal, a colour and the cover byte per vertex, plus three indices per triangle. The contact index stores a pair of integers per face in each overlapping grid cell. The road uses three vertices per station. The basic layout has up to five draw groups before vegetation and the sea. A surveyed approach can add up to three more for paving, markings and footways.

### Finishing a surveyed approach

The following settings in `Land.begin` and `Land.build` are optional. A place supplies observations, local practice and credits. No building colours or species are encoded in the road packet.

```gdscript
var home := {"pattern":"home", "wall":"#e4ddcd", "roof":"#615957", "trim":"#dcdcd6",
    "door":"#435946", "frame":"#ece6df", "skin":"boards", "window":[1.6,1.4],
    "bay":2.9, "sill":.94, "sash":true, "rise":.9, "eave":.31, "canopy":.55}
var flats := {"pattern":"flats", "wall":"#b0a89d", "roof":"#715d56", "balcony":.75}
var options := {
    "land":bytes,
    "fronts":{"styles":[home, flats], "known":{"hill_0":1}, "tops":{"hill_0":42.65},
        "rules":[{"height":6.0, "area":220.0, "pick":[0]}, {"pick":[1,0]}], "detail":80.0},
    "reflectance":{"G":[.85,.92,.68]},
    "aprons":{"hill":{"paving":[[12,1, 24,1, 24,8, 12,8]],
        "paint":[[15,2, 15.1,2, 15.1,7, 15,7]],
        "walks":[[12,8, 24,8, 24,10, 12,10]]}}
}
```

- `fronts.styles` accepts up to 250 finishes. `known` associates the section id, underscore and zero-based building index with a style index. Keep the order of the measured envelopes stable or regenerate these keys. For other buildings the first rule that fits gives a pool to pick from at the building's centre. Limits are inclusive. `height` and `width` use metres, `area` uses square metres. Without a match the first style applies.
- `tops` gives absolute roof elevations in metres in the survey's vertical datum. Otherwise the envelope height starts at its highest sampled corner. If the terrain is too coarse to fit a measured roof, the eave is kept at least 26 cm above that corner. The box used for collisions ends at the drawn ridge. The original footprint stays fixed.
- `pattern` accepts `home`, `flats`, `shop`, `office` or `hall`. The street side faces the nearest sampled alignment. The builder uses its own ground sample under the door. `bay`, `window` (width and height), `sill`, `rise`, `eave`, `canopy` and `balcony` are metres. `sash` chooses the glazing bars. `rail` and `accent` are colours like `trim`, in sRGB. Openings and added details are estimates. Projections are limited to the `detail` distance from the road in metres, by default 90. A canopy or balcony projects at most 95 cm and needs 2.2 m clearance under its outer corners. Interior rooms and access through the doors need a local asset.
- The existing `look.finishes.wall` and `look.bridges.concrete` diffuse maps supply boards and plaster. Provide `fronts.wood_mean` and `fronts.plaster_mean` with their three mean linear channels to retain the chosen paint. Trim, frames and openings share a small RGBA8 lookup of 16 bytes per style. Trim and projections join the roof batch. The builder releases the CPU staging arrays for decorations once a mesh is uploaded. Any additional views share that mesh.
- `reflectance` multiplies individual cover colours by linear RGB gains. The builder uses the original observation when choosing a plant and applies the correction after that. It changes neither ground height nor the green fraction.
- `aprons` contains one optional entry per section id. Each layer lists disjoint simple polygons as flat x,z pairs in section-local metres. Split across section ends and cut out the main road and holes before export. A polygon spans at most 4096 m on either axis. A lot is a finish over the same triangles that carry the player. The builder skips faces with an upward normal component below 0.55. The parking marks sit 3.2 cm above the terrain. Paving and footways sit 1.8 cm above it. `kind_at` reports `lot` on the apron and `pavement` on a footway. Supply `road`, `line_edge` and `pavement` under `look.finishes` for their materials. Routing through an aisle needs a separate local network.

See the [profile road](../onward/README.md#plants-on-a-profile-road) for vegetation, and `tests/anka_profile_land.gd` for fixtures on a hillside and an estuary.

In a five-section headless check with Godot 4.7.2, retained static memory after building and drawing one section ranged from 3.3 to 8.8 MB with the optional appearance and 3.3 to 7.7 MB with the earlier simple finish. The busiest section had 1,692 buildings. Its geometry grew from 40,443 triangles to 69,779. That measurement excludes graphics memory for scans, cars and the shared Thicket. An 880 × 496 comparison from a car with 187 adjacent buildings and a parking survey used 112.7 MB in textures with a GPU-packed atlas, against 104.2 MB without planting. Actual frame times depend on the renderer and hardware.

### Photographed asphalt on a profile

A profile can use the same `landscape/worn.gd` survey as a car park or town. Existing users of `streets/worn.gd` keep the same API. The existing profile lane shader still supplies the anti-aliased markings. One optional texture array supplies the variations in the asphalt beneath the paint. Load it once per road, outside the section loop.

```gdscript
var wear := preload("res://addons/anka_world/landscape/worn.gd").new()
if wear.open(surface_survey):
    road.look.road_wear = wear
    road.look.wear_start = 13000.0
    road.look.wear_strength = 0.7
```

`wear_start` is the station in profile metres corresponding to station zero of the photograph. It defaults to zero. If the sheet's `from` is 100 and `wear_start` is 13000, the first photographed pixel starts at metre 13100. The sheet extends by reflection outside its measured interval. Lateral metres on the right of the road are negative in the photo. Align the centre of the survey to the road and document the difference in widths.

A section begins its own dash coordinates. The material receives the corresponding offset into the reflected pair of sheet lengths, computed before conversion to GPU floats. No road geometry or extra draw is needed. The photographed shader adds one array sampler and one filtered texture read. A plain profile keeps its old shader. A caller's `look.asphalt` still takes precedence. The same wear field can be reused in a second place as an explicitly labelled estimate.

### A road that has been driven on

Scanned asphalt alone is one clean material, equally dull everywhere, and reads as flat from a car. `road_age` in the look lays twenty years of use over it: two wheel tracks worn smoother than the rest, so that a low sun catches them, an oil line between, repairs, sealed and open cracks, dust at the edge, paint worn where tyres cross it. Everything is reckoned from the metres along the road and across it, so it needs no picture. It goes on from section to section and starts again after 30 km.

```gdscript
land.look.road_age = {"age": 1.0, "rough": 0.72, "marks": Vector4(0.75, 0.7, 0.3, 0.2), "dust": Color(0.56, 0.49, 0.39)}
```

Without `road_age` a road is new, and `age` 0 is the same. `marks` are four shares: lengths of 11 m with a crack across, cracks that are sealed, lengths of 43 m with a repair, and how strongly dust lies along the edge. `dust` is the colour of that dust. `rough` is the roughness of the open surface. `bleach` is the colour that sun gives old asphalt, as a factor. Everything is drawn, not surveyed: say so where a place has no photograph of its road. `worn.gd` above lays a real one. A road made of a network's meshes takes `age`, `marks`, `bleach` and `dust` too, through [streets/middle.gd](../streets/README.md). There `half_width` is half the asphalt in metres, `lines` names the finishes that are paint with the colour of the asphalt below them, and `wet` is the place's `weather/wet.gd`, without which the worn road stays dry in the rain. Each network begins at 0 m.

### A town from a few styles

With `fronts` in the look, a style may hold more than one of everything, and each building takes its own by its place, the same on every visit.

| Key of a style | Meaning |
|---|---|
| `walls`, `roofs`, `accents` | Lists of tones in place of the single `wall`, `roof`, `accent` |
| `spread` | How much lighter or darker one house may be than the next, up to 0.5 |
| `unit` | Metres of one tenant. A long block is cut into several, each with its paint, door and awning. 4 or more |
| `board` | A painted board over a shop window, without a name on it |
| `form: "hip"`, `tiles`, `arch` | A hipped roof, which may take a third of the height, courses of tile, windows that end in an arch |
| `tall` | `[low, high]`: what to draw where the survey has only its stand-in |

Beside `styles` and `rules`, `unknown` is the height in metres that the survey writes where it knows none, `sets` holds lists of rules by name, and `sections` says which set a section follows. A height from `tall` is an estimate and also what a walker meets. `growth.yards` puts trees and shrubs beside the houses: `trees`, `shrubs` by kind, `every` metres, `share` of the places used, `near` and `far` from the wall, `reach` from the road. None stands on a road, in a house or in the crown of a surveyed tree.

### Windows at dusk

Pass `window_light` in the land options to give the built-in wall materials light behind the glass. A profile road forwards its options to each section. Zero is the default. Start around 1 and judge at night with the place's exposure. Bind the daylight rig to the wall shader as usual. The falling sun controls the transition. Without that binding the default sky stays bright.

The tint, face and bay give each room a stable lamp when the world origin moves. Shopfronts have a higher estimated share of lit panes. The detailed model respects its recess, frame, mullions and blinds. The simpler model uses its pane mask. Foundations, roofs and solid doors stay dark. This costs shader arithmetic on the existing surfaces, with no extra geometry, lights, picture downloads or per-room state. An occupied room here is a visual estimate. A place with real interior lighting can keep its own facade.

### Ground colour streamed over the vertex survey

A profile section can carry one optional orthophoto. The road keeps its measured ground colours and heights. It opens as soon as its two survey packets are ready. When the picture arrives the shader fades it over the original colours in 0.65 s. A missing picture or mismatched digest leaves the original ground visible. Each section should have a distinct filename. A picture waits behind the driving data, tries once and never counts against the connection health. A custom terrain material supplied by a game is left alone.

Add four fields to a section in the profile index. `photo` is a simple filename beside the two packets, `photo_bytes` the positive length up to the same packet limit, `photo_sha256` its lowercase digest, and `photo_frame` the local corner X and Z followed by positive width and depth in metres. Use the frame of that section, before rebasing. The first texel lies half a pixel inside the corner. East runs to the right and south down. RGB is sRGB reflectance with alpha as coverage over the ground. For a straight overlay use 255 alpha. Fade out painted roads and image borders in the source so they do not appear twice. The original survey still supplies green cover for the scanned surface and all contacts.

Set `ProfileRoad.options.photo_strength` from 0 (skip the request) to 1 (full coverage, the default). The section owns its texture and cancels any outstanding request on retirement. The existing ground sampler is reused. Account for the decoded cost, about 21.3 MiB for an RGBA8 square of 2,048 pixels with mipmaps. Only residents need textures. `look.ground.scrub` can set the existing ground shader's distance and expected scrub diameter in metres as two positive numbers. Keep both off if the mapper has no cover data.

The local hairpin and streamed estuary in `tests/anka_profile_drive.gd` exercise both paths, a shift of origin, early retirement, bad data, bad metadata and the opt-out.

## Fields and villages to the horizon

`far_country.gd` fills the countryside beyond the mapped town or road out to the horizon in **4 draw calls** (plus optional 1 draw call each for 3D dykes and major canals): crops in warped parcels with farm tracks, water ditches, arterial canals and unloaded town-plan continuity (`fields.gdshader`), far villages with data-driven roof/house silhouettes, window rows and night lights (`villages.gdshader`), far tree lines and village shelterbelts (`far_trees.gdshader`), an eye-following horizon haze band (`horizon_rim.gdshader`), and optional 3D dykes/canals (`far_band.gdshader`). All shaders bind to `lighting/light_rig.gd` and share graded air via `far_air.gdshaderinc`.

```gdscript
const FarCountry := preload("res://addons/anka_world/landscape/far_country.gd")

var country := FarCountry.new()
add_child(country)
var stats := country.setup(rig, {
    "ground_y": 0.0,                                 # base plain elevation (metres); or pass height_fn(x, z)
    "extent": 40000.0,                               # width of the surrounding field plane (metres)
    "exclude": [Rect2(-1600, -1300, 3200, 2600)],    # areas kept clear of far villages and tree lines
    "loaded_rect": Rect2(-420, -340, 840, 680),      # dynamic cutout where loaded town sections draw
    "depth_safe": true,                              # graded horizon melt, depth_draw_never rim, flat plane follow
    "graded_air": true,                              # match LightRig evening grading, dusk/city sky glow and depth air_fog
    "wet": true,                                     # rain darkening/roughness via set_wet() or adopt_wet(wet)
    "still": still, "canyon": canyon,                # environment/still.gd sky share + environment/canyon.gd shade/bounce
    "town": {"frame": town_rect, "lies": lies_bin, "land": land_bin, "drifts": drifts_bin,
             "rows": rows, "row_of": ["grass", "road", ...], "water": "discard", "blend": 140.0},
    "fields": {"block": [330, 250], "widths": [0.5, 6.0, 3.0], "detail": true, "furrows": 0.58},
    "dykes": {"lines": [dyke_pts], "width": 24.0, "crest": 7.0, "height": 3.8},
    "canals": {"lines": [canal_pts], "width": 28.0, "bank_width": 8.0},
    "villages": {"count": 40, "density": 0.55, "kinds": house_kinds, "avoid_water": true},
    "trees": {"along_fields": 30, "spacing": 18.0, "varied": true, "forms": ["dome", "conifer", "shrub"]},
})
# Each frame / lighting change:
country.follow(camera.global_position)
country.sync_light(rig)
country.set_wet(wet.amount)
```

All new settings (`depth_safe`, `graded_air`, `wet`, `still`/`canyon`, `town`, `fields.detail`, `dykes`, `canals`, `villages.kinds`, `trees.varied`) are **off by default**: existing calls compile the stock shaders unchanged and render identically (`0.000/255`).

- **One map frame & town continuity.** `FarCountry.map_frame(v)` converts `Rect2`, `Vector4` or `[x, z, w, d]` to the frame shared with `paving/lies.gdshaderinc` and `paving/laid.gdshader`; `FarCountry.still_frame(v, ref_y)` converts it to `environment/still.gd`'s `[cx, cz, 1/side, ref_y]`. Pass `town.finish` (reads `tell_lies`, `book.maps.town`, `how.ground.rows`, `drifting()`, `still`) or explicit `town` maps (`lies`, `land`, `drifts`, `rows`, `row_of`). `town.water = "discard"` leaves water to `lagoon/`; `"draw"` shades unloaded water directly. `town.blend` softens unmapped town borders into surrounding fields. `set_loaded_rect()` / `set_loaded_circle()` cut out active town sections to prevent Z-fighting.
- **Data-driven village silhouettes.** Supply `villages.kinds` (up to 16 house kinds, 16 roof tones, 4 night lamp hues) with `width`, `depth`, `storeys`, `storey_height`, `roof` (`"flat"`, `"gable"`, `"hip"`, `"shed"`, `"parapet"`), `roof_rise`, `hip_inset`, `wall_tones`, `roof_tones`, `side_color`/`side_mix`, `windows` (`"front"`, `"long"`, `"all"`, `"none"`), `window_grid` and `lit_share`. All five roof silhouettes share one 24-triangle deformable mesh in **1 MultiMesh draw call** (`use_colors` + `use_custom_data`). Centres support `"cluster"` (with optional `core_boost`), `"ribbon"` (along roads/dykes/canals) and `"scattered"` (farmhouse + outbuildings). `avoid_water` checks `lies`, `water_exclude`, explicit `canals`, `dykes`, and the exact CPU match of `fields.gdshader` ditches/arterial canals so no house or tree lands in water.
- **Varied trees, dykes, canals and slopes.** `trees.varied` uses a 49-triangle organic crown mesh with a 6 cm root skirt below `y = 0` so trees never float on sloped `height_fn` terrain, clumping hedgerows and village shelterbelts into natural copses and clearings. `dykes` and `canals` each add 1 batched `ArrayMesh` draw call (`far_band.gdshader`, 0 when omitted).
- **Evening grading, sky share, canyon shade, wetness and depth stability.** `sync_light(rig)` pushes `LightRig` white balance, city dome glow, blue-hour dusk glow, `FOG_MODE_DEPTH` air fog match and night village glow; `fields.gdshader` reads `still` (`AO`) and `canyon` bounce identically to `paving/laid.gdshader`; `set_wet()` / `adopt_wet(wet)` darkens and polishes wet ground/roofs/foliage. `depth_safe` snaps flat plains to the camera in grid steps, sets `depth_draw_never` on `horizon_rim.gdshader`, and melts outer fields/villages/trees into `anka_graded_haze` ahead of `rim.radius` so 10–40 km edges stay flicker-free in Forward+ and Compatibility.
- **Compatibility (`gl_compatibility`).** Every shader stays within Compatibility's 11-sampler cap (`fields.gdshader` = 9 counted / 6 runtime; `villages`, `far_trees`, `horizon_rim`, `far_band` = 4 counted / 1 runtime). As in `fronts/` and `paving/`, `anka_canyon_map` directional opposite-wall height falloff stays off in Compatibility (`#if CURRENT_RENDERER != RENDERER_COMPATIBILITY`), while `anka_field` sky share, `anka_canyon_sees` darkening, ground bounce, town maps, silhouettes, dykes, canals, wetness and graded air all run in both renderers. Runtime `#define` variants adapt via `Simple.adapt()` automatically in Compatibility.
- **Cost & limits.** Legacy calls: 4 draw calls. Full upgraded plain with 3D dykes and canals: 6 draw calls (0 cast shadows). Measured in `delta_plain` (3,651 houses + 2,887 trees + 3 dykes + 2 canals): 6 draws, 235,517 tris. Designed for views beyond ~300 m (no collision, no near doors/details, no wind sway). On hilly `height_fn` terrain, set `ground_y` to the minimum hill elevation and `camera.far` to at least half `extent` (e.g. 20,000 m).

Checked by `tests/far_country_data.py` + `tests/anka_far_country.gd` (187 checks across legacy compatibility, `delta_plain` and `dry_upland`, missing-data rejection, zero houses/trees in water), `tests/shader_places.py`, `tests/shader_pictures.py`, `tests/anka_far_country_views.gd` (0.000/255 off-mode parity), and `tests/anka_far_country_suite.gd` (Forward+ and Compatibility ground/roof/air captures & fault injection). See the far country measurements in [the project plans](../../../docs/plans/).
