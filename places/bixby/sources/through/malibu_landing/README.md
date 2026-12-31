# Malibu Pier on the southern road

The pier of the browser game, `src/pier.js`, stands beside the surveyed Pacific Coast Highway at 16.31 km of the southern
profile: gate and sign, the two shore houses and their court, 158 m of walk on its piles, the two houses at the end with their
gallery, flag, tables and strings of bulbs. Nothing was modelled again. `bake.mjs` runs the original source in Node and writes
down every solid it draws.

| File | What |
| --- | --- |
| `site.json` | where it lies, what it replaces, palms, lamps, distances. The one place to change any of it |
| `make.py` | runs `bake.mjs` (shapes, contact) and `art.py` (signs, flag, planks) into `game/data/story/malibu_landing/` |
| `shims.mjs` | stands in for the page: no walkers, dolphins, surfers or streamed pictures |
| `check.py` | the pier against the road's own packets, without an engine |
| `views.json`, `views.py` | seven fixed cameras, and plain pictures of them without an engine |
| `game/story/places/malibu_landing.gd` | the node, with `pier.gdshader` beside the script |
| `tests/malibu_landing.gd` | the same questions put to the engine |

```sh
NODE_ROOT=/a/folder/with/node_modules python3 sources/through/malibu_landing/make.py     # node 22, three 0.187, Inter, Pillow
python3 sources/through/malibu_landing/lot.py
python3 sources/through/malibu_landing/check.py game/data/through/south                  # numpy, Pillow
python3 sources/through/malibu_landing/views.py /tmp/views game/data/through/south
godot --headless --path game --script ../tests/malibu_landing.gd
```

## Hang it on the road

Only **`south_004`** needs it. The nearest join is about 1,579 m away.

```gdscript
const Landing := preload("res://story/places/malibu_landing.gd")
var landing: Node3D

func _on_came(part):                          # road.came. It may come twice for one stretch
	if Landing.stands_on(part):
		landing = Landing.new()
		landing.setup(part)                   # adds itself to the stretch and goes with it
		landing.light(night)

# whenever the hour changes
if is_instance_valid(landing): landing.light(night)       # 0 by day, 1 in the dark
```

- `stands_on` asks whether this stretch has the pavement abreast of the gate and whether any resident stretch already has a pier.
  Two neighbours cannot both get one. `setup` on a wrong or second stretch returns false and frees the new node.
- An evicted stretch takes the pier along. The next copy of the stretch emits `came` and gets a new one.
- `setup` binds its one material through `road.look.bind`, and adds it to `part.materials`, so that `lie()` keeps its patterns still.
  Hand `landing.materials` to the weather if rain is wanted on it.
- It builds in bits of 2.5 ms (`budget_ms`). Call `landing.all()` behind a curtain when the trip starts beside it. `whole` tells.
- The planks are paint and wood in `pier.gdshader`. `display/simple_files.gd` can turn it for the web copy like every other.

## What is what

- **From the original source, unchanged:** all houses, gate, sign, rails, bents, awnings, tables and gallery. That source was fitted
  to photographs and to the OpenStreetMap outline of the two end platforms. Its houses are photo proportions, not surveyed plans.
- **Measured:** place and bearing (OpenStreetMap), the highway and the ground (the road's packets), the 15 palms (laser survey in
  `godot/regions/malibu_trees`), the benches and the reflectance of the planks (`godot/regions/malibu_waterfront.json`).
- **Inferred:** the deck at 7.30 m, about 20 cm above the highway's crown. Piles go on to 11.5 m below the planks, since the
  surveyed bed lies deeper than the browser's sea. The three metres to five of paving between highway and planks.
- **Invented:** the 20 white posts across the front, which keep cars off. The names DAYBREAK and TIDE & TACKLE and the menu, as in
  the browser game. Barnacles, lamplight, sway of palms and flag.
- **Left out:** walkers, the two shopkeepers, pastries, dolphins and surfers, and every purchase. The clerk and the menu
  belong to the browser's game, which this drive does not copy.

Sources and licences, for `CREDITS.md`:

| What | Maker | Licence |
| --- | --- | --- |
| The pier's shapes and layout | this repository, `src/pier*.js`, `src/landingCafe.js`, `src/terrace.js` | our own |
| Outline of its platforms, road | © OpenStreetMap contributors | ODbL 1.0 |
| Planks | Wood Planks Grey, Rob Tuytel, Poly Haven, already in `src/assets` | CC0 1.0 |
| Letters on the signs, drawn into a picture | Inter, The Inter Project Authors | SIL OFL 1.1 |

Nothing was downloaded.

## Feet, wheels and the survey's boxes

One can walk from the highway's shoulder between the posts to both far corners. The floor is the same rectangle as the drawn
planks, the forecourt is walked on through its drawn triangles, and the highest step on the way is 3 cm. Rails, houses, benches,
tables, planters and posts stop a walker. Cars stop at the posts, 1.42 m apart.

- Nobody gets in anywhere: houses are solid, as in the browser. Nobody climbs to the gallery.
- There is no stair from the beach, and no way under the landing, where sand and planks meet. Under the walk the sand stays open.
- Benches cannot be sat on. The walker needs to be told of seats by the story.

The source survey had five envelopes inside the two decks. The conversion filters their centres against `clear` in the pier frame. The packets no longer contain their drawn or physical copies. No graphics readback is required.

## Costs and checks

The five streamed pier files total 944,031 bytes. The shader is compiled with the game. The separate parking parcel contains 927,803 bytes of JSON. The pier takes three draws and 35,464 triangles by the gate, three draws and 17,614 triangles from afar. The forecourt takes one draw. The small fallback palms take another two when the regional planting is off. At night three short-range lamps turn on. See [the seven current cameras](views.json) and [Chrome measurements](../../../../../records/runs/california-through/README.md). The camera position is local to the section. Add `part.position` before looking from another origin.

The original road survey used a local coordinate frame in this region. Its two origins differed by hundreds of metres at the pier. The route now applies `src/data/registration.json` to the statewide frame and uses the local two-metre map in its own coordinates. To refresh the landmark, convert `source_at` in `site.json` to longitude and latitude with `-118.497 + x/90600` and `34.011 - z/111100`. Use `profile.locate` on the southern packets. Record its distance, global X and global Z as `station_m` and `at`. Rebuild and check deck clearance, camera coordinates and the approach. This version has a 3.6–5.1 m forecourt and all 15 palms on the ground.

The 31 December build passed the offline checks and 1,016 Godot checks on the M2 Air. A Chrome visit covered the approach, gate, beach, deck, ocean side and lights at two times of day with zero rendering errors. The packed mesh layout remains specific to the original browser pier. A second place using the same format would justify moving it upstream.

## Parking and access

`lot.py` reads the existing [parking survey](../../../../../godot/regions/malibu_lot/plan.json), reprojects every triangle, object, kerb, parking space and marking into the approach section, and restores the grade against the two nearest lane segments. The kerb cuts come from the surveyed pedestrian path. A narrow extension meets the new shoulder. The resulting JSON is about 0.93 MB. The precomputed surface answers height and walking queries through Atum's Lot. The shared parking selector and distant-car renderer use the trip's actual traffic assets. The same parked bodies supply the physical footprints.

The town's original lidar candidate trees take precedence over the standalone fallback palms. The parking and forecourt footprints keep plants and gravel out of the asphalt before the shared planting worker reads it. `tests/pier_parking.gd` drives across both lowered kerbs, checks the 86 bays, the parked bodies and lamps, leaves and re-enters the car. The 27 parked vehicles are one deterministic, invented occupancy.

The parking area and the planks carry the same journal label as the Malibu stop. They do not award visits, film progress or money. The latest parking fixture searches outward from a usable parking space using the player's 18.4 cm radius, 20 cm step and two-way clearance, all the way to the pier gate. The deck fixture then checks every step to the end and the rails.
