# streets

A town made by `tools/streets`: shown in sections, walked on and driven through. Metres, Y up, north is -Z, seconds. No town is in here.

```gdscript
const Town := preload("res://addons/anka_world/streets/town.gd")
const Traffic := preload("res://addons/anka_world/streets/traffic.gd")

func _ready():
	town = Town.new()
	add_child(town)
	town.materials = {"road": scans.surface("asphalt_02"), "wall": plaster}    # by finish. The rest gets a plain colour
	town.open("res://data/town")
	town.fill(start)                          # all that is near, at once
	walker.setup(town.footing)                # walking/walker.gd: kerbs, slopes, house walls to slide along, no walks into water
	traffic.setup(town.network(), 7)          # the same number gives the same traffic
	traffic.fill(40, [{"length": 4.75, "width": 1.92}, {"length": 1.9, "width": 0.7, "axles": 1.3, "share": 3.0}])
	label.text = town.credit()                # the map's licence asks for it

func _process(dt):
	town.follow(camera.position)              # fetches the next section on another thread, drops far ones
	traffic.step(dt, [{"at": walker.body, "radius": 0.4}])
	for i in traffic.vehicles.size():
		cars[i].transform = traffic.pose(traffic.vehicles[i])
		cars[i].visible = not traffic.vehicles[i].away
```

`Fleet.beside(folder)` makes `models` of every car that lies beside this one, and `ride.gd` does so unasked: another `engine.py add ENGINE assets/cars/...` and it drives there.
Show `fleet.credits()` somewhere in the game. `credits(false)` leaves the addresses out where there is little room. Then they must be in a file that the player gets with the game, and the
game says where. If the game moves its cars by rules of its own, use `fleet.dress(models)` and `fleet.show_rows(rows, …)`. A row says where the middle of the body is. A car that turns up
far from where it was drives on from there without a jolt. After loading a save call `fleet.settle()`, for it may be a few metres only. No two cars have the same number while there are enough plates.

`fleet.drivers = Fleet.people("res://assets/people")` seats somebody in every car, the same one each time, on the side that the town drives from. Set it before `setup` or `dress`. A model with a `driver` of its own keeps that one. `ride.gd` does all this
if `assets/people/rocketbox` is there. Without anybody the glass is dark.
A parked row with `awake` false hides its driver. For the player's own car, put `driver` and `driver_wheel` in
`ride.setup`'s `with` options as in [vehicles](../vehicles#who-is-at-the-wheel). The ride supplies occupancy
independently of the lamps, including after the player gets out and leaves the hazard lights on.

`Fleet.plates(folder)` reads the number plates that `tools/vehicles/plates.py` drew for your country. `ride.gd` takes the folder as `plates`.

A street with more than some thirty of them: `fleet.near = 34.0` before `setup`. Then the `most` that are largest in the picture, eight if you do not say, are whole cars (none behind the eye, see `eyes` for mirrors, and `waits` for whoever takes a picture), and all others of a
folder that has a `far.glb.bin` are **one draw for every 80 m of street**, with paint, lamps, blinkers and number. Richer light copies (`mid.glb.bin`) are read first on another thread and come all together, then the bodies one after the other, those nearest to the eye first. `fleet.waits` is above 0 until the last one is there and nobody waits for a turn. `fleet.prepare()` waits for them, for a picture. `fleet.standing` are
rows for cars at the kerb. A model may borrow another's shape at its own `size`, and one whose sheet has a `rider` leans into bends and is ridden:
`crowd.show_people(eye, strollers.people + fleet.riders)`. A folder may even have a far copy and no body.

`fleet.gd` does the last three lines with whole cars: `traffic.fill(30, Fleet.kinds(models))`, `fleet.setup(traffic, models)`, `fleet.show_at(dt, camera, {"daylight": rig.day})`.

| File | Is |
| --- | --- |
| `lot.gd` | A car park, forecourt or yard made by `tools/streets/lot.py`: its ground and paint, where one can walk and drive, how a car stands there and who is parked |
| `lot_cars.gd` | The cars in it, or beside a road where a photograph has them (`beside`): whole ones near the eye, light copies beyond, solid for whoever walks or drives. Give `bodies()` to `ride.gd` as `parked`: traffic keeps out of a lane that they leave no room in. Hundreds along a road: `still = true` before `beside`, and they are walls of the ground |
| `worn.gd` | The surface of a real road off a photograph, by `tools/streets/worn.py`: `worn.open(path)`, `worn.bind(material)`. `worn_road.gdshader` is a road with it, a mesh whose UV is metres along and metres to the left. A shader of your own includes `worn.gdshaderinc` and multiplies by `anka_worn(at)` |
| `middle.gd` | Where the middle of a through road runs, out of a network's lanes, or of its streets where no such road is, as two small pictures for a shader: `Middle.of(net)`, `bind(material)`, `aged(material, how)`. With it `aged_road.gdshader` lays [wear](../landscape/README.md#a-road-that-has-been-driven-on) along the lanes of meshes that carry no lane of their own. Needs picture reads in the vertex shader, which WebGL2 has |
| `kerb.gd` | Gutter, kerb and pavement along a line, lowered for driveways and for people (with yellow bumps), and painted red, yellow or any colour with as much of it left as you say: `kerb.open(path)`, `kerb.height(x, z)` (the top begins at the foot of the face, for one steps up), `kerb.weather(rain)`. For a road that is drawn by itself. A town of `town.gd` has its own pavements |
| `suspension.gd` | A hung bridge made by `tools/streets/suspension.py`: `bridge.open(folder)`, then turn and place the node (x across, y up, -z along). Solids are one painted surface; ropes, rails and far bars are strands. `bridge.strand` is their material: `lamps` lights the lamps among them at night. `bridge.lamps` and `bridge.beacons` say where real light may stand, `bridge.measures` what it measures |
| `roadside.gd` | The edge of a country road as `tools/streets/roadside.py` wrote it: gravel that thins out grain by grain (`roadside.gdshader`), tufts of grass, steel rails on posts over a drop, delineators, loose rock at the foot of a cut bank (`stones/stones.gd`, if a folder of stones is told). `side.open({"gravel": picture, "stones": folder})`, `side.lay(sheet, ground)`; `Roadside.along(road, {...})` gives every stretch of an `onward/road.gd` that brings a `roadside.json` its own, as it comes. Squares of 96 m, one mesh a kind, none drawn beyond its `reach`; sizes and tones are words of `DEFAULTS`, California's unless told. `laid` counts what was made Its rails are walls of the stretch's ground (`walls(sheet)`, handed over by `along`): nobody drives through one. |
| `strand.gdshader` | Thin things far off without flicker: two triangles a strand, turned to the eye, never thinner than `least` dots of the screen and fainter instead. NORMAL is the way it runs, UV.x its side, UV2.x half its thickness, UV2.y 1 for a lamp, COLOR its paint. It writes no depth and throws no shadow: before something that reads the picture behind it, such as clear water, it may be painted over |
| `kerb_standards.json` | How high, how steep and how broad: `caltrans A2-6`. Any number can be another in the plan's `style`, down to a granite edge without a gutter. Add your road authority's as another entry |
| `letters.json` | Words as American roads have them, eight feet long, as strokes |
| `town.gd` | The picture. `came(id, node)` and `left(id)` tell when a section is there, to dress it with fronts, trees and lamps |
| `sheet.gd` | All ground of a town that was built with `"sheet": true`, in one draw call for each section, with the colours of an aerial photograph and grain, cracks, joints and tufts on top: `Sheet.new().dress(town, {"grain": ..., "relief": ..., "slab": ..., "cracks": ...})` |
| `footing.gd` | The ground for a walker. `kind(x, z)` says what lies there. A room inside a house is a rectangle in `floors`, and its door an opening in `gaps`. `room(at)` says whether somebody can stand there among walls, blocks and cars. `places` are grounds of their own in a hole of the town. What it answers, and what a ground of your own has to for `driver.gd` and `traffic.gd`: [underfoot.gd](../underfoot.gd), `WHEELS`. Hundreds of trunks and posts go into `add_posts`, what has four sides into `add_boxes`: they cost nothing until somebody is beside them. What comes and goes stays in `blocks` |
| `directions.gd` | Metres left by road, and the side, distance and street of the next turn. Shares the driver's choice of lanes. |
| `network.gd` | Lanes and turns. `nearest(point, heading)` finds the lane somebody is in, `route(from, to, wide)` the quickest way, `pace(lane, s)` how fast one drives there |
| `traffic.gd` | Who drives. No drawing, no nodes |
| `signals.gd` | Traffic lights: masts with arms, heads, walk signs, buttons and street lamps, from rows, or for every crossing of a town that has lights: `signals.setup(Signals.of_town(town.network()))`, then `follow(traffic)`. Also amber lamps that blink and signs with a walker |
| `signal_clock.gd` | When a light with a button shows what, from the speed, width and slope of the road, and `must_stop` for who drives. No drawing |
| `signal_cycle.gd` | When the lights of a crossing change where nobody drives but the player: `Cycle.new([Cycle.turn(speed, wide, green), ...], offset).at(seconds)` gives lamp, walk, hand and seconds left for each direction. No drawing |
| `signal_standards.json` | The sizes: `caltrans` for California, and a plain post where a place has no drawing of its own yet. Add your road authority's as another entry |
| `furniture.gd` | Road signs, bus stops, lamps, hydrants, benches, bins, bollards and utility poles built by `tools/streets/furniture.py`: one near and one low-poly far mesh per kind in block MultiMeshes (`roadside/spread.gd`), signs in one atlas (`roadside/plate.gdshader`), night lamp pools (`roadside/lamps.gd`), exact `footing` solids matching drawn obstacles, and opt-in car knock-over via `roadside/furniture.gd` and `blow.gd` |
| `furniture_standards/` | Country rule JSON files (`vn.json`, `us.json`, `gb.json`): sign shapes, sizes, colours, heights, kerb offsets, driving side, speed unit, language templates and furniture styles, each number with its published/estimated/stand-in source |
| `driver.gd` | The player's car: by hand, by itself, and out of trouble |
| `wayside.gd` | Data-driven register of roadside stops (fuel, chargers, views, cafes), apron/bay/fixture construction (or derived shoulder bay where there is none), entry/bay/exit and pedestrian walk-in planning, and floating-origin `carry_over`. Prices and energy rules stay with the game |
| `ride.gd` | All of it as one thing, with the cars drawn: parked at a kerb, walked up to, entered, driven, left again, saved. Start with this one |
| `solid.gd` | Bodies for the town out of what is drawn, each finish of its matter, so that bullets, grenades and rubble meet it. `solid.of.wall = "brick"` for what your place is built of. Joined blocks get one live body per frame. Completed jobs for departed blocks do not count against that limit. Check `whole()` or wait with `finish()`. |
| `hulls.gd` | The same for cars that drive or stand: glass is glass, a tyre is rubber. `struck` tells which car was hit, where and how hard. `prepare(folders)` reads every kind beside the game, or the first of each holds a picture for 50 ms |
| `sorter.gd` | Has Jolt sort the triangles of large shapes on another thread, for whoever makes such bodies while a game runs |
| `bumps.gd` | What a car runs into that can feel it: people, crates, walls that break. `ride.bumps = bumps`, or `run()` for a car of your own |
| `wrecks.gd` | Cars that are wrecked: the player's own and the traffic, by walls, each other, shots and blasts. `wrecks.join(ride)` |
| `ruins.gd` | Houses that break: walls that a car or an explosion opens, bare rooms behind them, storeys and whole houses that come down. `ruins.take(town, solid)` |
| `dash.gd` | The car's screen: speed, gear, indicators, the streets around, the time, the music |
| `around.gd` | Keeps the traffic near whoever looks, in a town far larger than anybody sees |
| `parked.gd` | Cars along the kerb, the same ones at every visit |
| `buses.gd` | Buses that go round from stop to stop |
| `strollers.gd` | People on the footways of the map, who wait at crossings and go round each other |

The start of a walk comes from `town.footing.standing(near)`: the nearest place from which one can walk to a public street, so not in a house, a pond or a
closed yard, however large. In open country, where cliffs cut hillsides off from every road, a hectare of ground to walk on is enough.

## A suspension bridge with a curved approach

In the sheet for `tools/streets/suspension.py`, the optional `deck.approach_offsets` gives the position of the centre of the deck in plan. Use pairs of metres along the original bridge axis and metres to its right, in increasing station order. Use both ends of the deck as the first and last stations. The entire interval between the outer cable saddles must stay straight at zero offset. A change of direction belongs beyond that interval.

For example, a deck from −70 to 344 with its last saddle at 280 can turn onto the bank with the following table.

```json
{"approach_offsets": [[-70, 0], [285, 0], [310, 3], [344, 19]]}
```

The converter uses SciPy's shape-preserving cubic interpolation. Put samples at each change of curvature. Each sample adds a cross section of the slab and edges. The converter turns those cross sections with the centreline, carries over the local normals, and computes each thin bar's direction from the final endpoints. Lamp positions, the box used for culling and the near to far change all use the built geometry. Keep footing levels and the height of the roadway in their existing fields. Check them against the ground at the **new** positions.

Keep the zero portion of the table through any rigid anchorage, cable tail or pylon beyond a saddle. Only the interval between the saddles is checked automatically. Structures outside that interval follow the survey, including the spaces between lamps measured along the old axis. The physical gaps between posts can therefore lengthen on a bend. Check the new truss joints when changing deck length, since that length determines the panel count. Keep approach hardware within the deck ends to avoid extrapolation.

The axis must run forward throughout, with enough radius for the inside edge. A loop, an S bend within one straight sample interval or a turning suspension span needs another model. This is a visual bridge. The tool supplies no new traffic lanes or collision. Omitting the table keeps the original build path and does not require SciPy.

## A car to get into

Where Life already owns the street, pass both `"traffic": life.traffic` and `"fleet": life.fleet` to Ride.setup. This shares the model indices used by Hulls and Wrecks. Life retains and draws the fleet. Call `life.think(dt, eye, others, false)` and let Ride alone step traffic, passing `life.on_the_road()` as the last argument. When using wrecks do this in the physics tick. With a separate renderer and no wrecks, the original `traffic` and empty `models` array still work. Ride saves the named view and the legacy bonnet flag, and accepts older saves with only outside and bonnet.


```gdscript
ride.setup(town, {"own": "res://assets/cars/model_y", "cars": 24})      # after add_child. `models` for other cars, `kinds` for riders
ride.park(walker.body)
if ride.near(walker.body): ride.enter(camera)

func _process(dt):
	ride.step(dt, wish, handbrake, rain, walker.body)                   # traffic as well
	if ride.seated: camera.global_transform = ride.eye(dt, yaw, pitch)  # ride.next_view(): behind it, farther behind, over the bonnet, in the seat
	ride.show_at(dt, camera, {"daylight": rig.day, "rain": rain})
```

`ride.wander()` drives to some far place, `ride.go(point)` to one of yours. `ride.leave()` gives the place beside the car where whoever gets out stands, or INF while it moves. Nobody
walks through cars: those near by are in `town.footing.bodies`. The starter's `main.gd` does all this in some twenty lines.

More that a game may want: `ride.indicate(-1)` for its stalk, which goes back by itself after the bend, and 2 for the hazard lights. `ride.hands = 2.6` for keys, so that the wheel takes a moment.
`ride.bonnet` looks from over the bonnet, `ride.walk_out(dt, from, to)` brings the eye out of the car as softly as it went in, `ride.rescue(point)` sets it down where a
way leads there, for when `go` found none. A game with traffic of its own gives it as `traffic`, with `models` [] if something else draws the others. In reverse the screen shows what is behind.

## Changing vehicles on foot

Call `ride.take(v, opts)` with the actual Traffic vehicle or Fleet standing row. Use the same Fleet instance as Life. For a separate parking system pass a stable `id`, `folder`, axle transform `axles`, optional `paint`, `plate` and a no-argument `remove` callback. It must leave the owner unchanged on false, or detach its controller and reservations and return true. Use that id for the block in Footing. A Fleet row's `at` is the body centre. Options can supply the callback, a drive dictionary and the maximum boarding speed `max_speed` in m/s (default 0.6). The place decides reach, permission, occupant behaviour and input.

A successful take leaves the player on foot beside the new vehicle. Call `enter()` to board. The previous vehicle becomes an empty Fleet row, a Footing block and a traffic reservation. `give_up()` returns that row or an empty dictionary on refusal. With no own vehicle, `folder` is empty and traffic continues. Seated players, flight, pending launches, moving donors, blocked footprints and missing detailed bodies refuse before removal. Taking a vehicle loads its body synchronously and changing reservations can recompute lane access. Prewarm nearby models and hulls. The drive uses the sheet wheelbase and its optional `drive` block. Unspecified values use Drive's family car defaults, or estimates for a 115 kg electric scooter.

Join Wrecks once. Save both `ride.state()` and `wrecks.state()`. Call `ride.restore(saved, walker)` first, then `wrecks.restore(damage, ride.folder)` when the saved model is available and owned. The Ride save includes claimed slots, remaining parked vehicles, their damage and plate pixels. Use stable slot ids across streaming. A third-party adapter must also honour `fleet.claimed` on repopulation. `restore()` opens the saved car anew, so the dash and whatever else a game has hung on it goes: set them up again afterwards. A game with one car leaves out `folder` and keeps it.

Exterior-only vehicles have chase and wide views. For `ride.bike`, use [Astride](../people/README.md#two-wheels-astridegd-seatgd-boardinggd) (`people/astride.gd`, which connects `fell(at, kick)` automatically for `Controller` or `Actor`), or the legacy [Player astride](../people/PLAYER.md), after stepping. `ride.anchor(true)` gives the pillion hip frame or an infinite origin if absent. Steering and banking use the Fleet lean filter and Scooter tyre settlement. With Wrecks joined, a collision closing at 5 m/s or a blast delta-v of 5 m/s (estimates) ejects once at the end of the step. Connect `fell(at, kick)` to your on-foot fall controller. The position is the hip and the kick is world delta-v, so convert by rider mass for an impulse API. The bike keeps road damage and bypasses the four-wheel chassis. The host owns the fall, recovery and passenger behaviour. See `tests/anka_take_ride.gd` for both traffic sides.

## Shadows of vehicles

Every vehicle that is drawn throws exactly one shadow, by a copy that is not seen itself (`vehicles/distant.gd`): a light one up to `plain_shade` (45 m), past that a hull of 140 triangles at most in twelve slices, out to `far_shade` (400 m).

| Shadows of everything in view, million triangles | lagoon | Sapphire | Hải Âu |
| --- | --- | --- | --- |
| Without vehicles | 1.33 | 3.92 | 0.46 |
| Each light copy throws its own, whole ones theirs | 8.04 | 8.68 | 5.01 |
| Copies near by, hulls past 45 m | 1.74 | 4.53 | 0.69 |
| The same, each node with the box of what stands in it | 1.53 | 4.21 | 0.58 |

230 to 330 vehicles were in reach. Compared at 15 to 200 m by a sun at 13°, through a long lens that makes them equally large, less than 1 % of the picture differs by more than a tenth of full brightness: the edges of the shadows. The light copy is drawn in by 25 mm, and by 12 mm on two wheels,
or it would fall on the whole body that borrows it at 3 to 10 m. A bus lets no light through its windows onto the ground. `fleet.light_shadows = false` gives whole ones their own, and `crowd.light_shadows` does the same for people, who throw none past 26 m. A car that somebody drives (`ride.gd`) throws its own.

Godot draws a node into each of the sun's four maps that its box reaches into. It does not ask for each copy in a MultiMesh, so a vehicle 200 m off is still drawn into the near maps if one of its kind stands near.

## Fewer draws

A town of 64 m sections is some 900 draws of level ground in a street view, and 600 more for shadows that level ground throws on itself. In Ocean Park this took them to 21 and 13:

```gdscript
town.block = 256.0                                       # sixteen sections are one mesh for each finish, read on another thread
town.together = paving.together({"road": ["road"], "ground": [""], "line_lane": ["road", Color.WHITE, 0.7]})      # and all of these are one
town.without = ["wall", "roof", "water"]                 # drawn by fronts/ and lagoon/
```

Set them before `open`. Only kerbs throw shadows then, near the eye (`throws`, `throws_to`). `came` and `left` tell of squares instead of sections.

`footing.furnish(boxes, rounds)` stands posts, benches and trunks in the way of feet and wheels, by the ten thousand: only those within a few metres are looked at.

## The player's car

```gdscript
driver.setup(town.footing, traffic, {"mass": 1980.0, "top": 69.3}, {"length": 4.75, "width": 1.92})    # vehicles/drive.gd names the rest
driver.place(net.point(lane, 20.0), yaw)

func _physics_process(dt):
	driver.step(dt, pedal, wheel, handbrake, rain)      # each from -1 to 1, wheel 1 is left
	traffic.step(dt, people + driver.seen())
	car.transform = driver.stand(dt)                    # on slopes and over kerbs
```

It is made for driving, not for crash tests. Others are shoved aside with a wave of their indicators, wait a moment and find their way back. House walls are slid
along, water and the edge of the map stop it. `bumped(closing, normal)` is for the sound and the springs.

`driver.go(point)` drives by itself until a key is pressed: out of a corner in a few moves, into the nearest lane that leads there, then as one of the traffic, and
`arrived` at the end. It returns false when no lane leads there, as in a street cut off by the edge of the map. `stuck` comes after 2.6 s of pushing without getting
anywhere, or 45 s of standing by itself (`queued`: give a busy town more). Then darken the picture, call `driver.rescue()`, which finds a free place in a lane, and lighten it.

`driver.cruise` is the speed that it holds while it drives itself, in metres a second, whatever the signs say. 0, as it begins, goes by the signs. It can be changed at any time and eases down to a lower one. It still slows for bends, to 3.2 m/s² sideways instead of 2.2, and stops for lights, for whoever stands in the road and for its goal, because it looks as far ahead as it needs to stop. Cars that it comes up behind go along at its speed until it has left them, as nobody overtakes here, and are back to the signs some seconds later. Told to pull in when it is too fast for that, it goes on and says `pull_in_aborted("too_fast")`. `driver.nudge_cruise(steps)` / `set_cruise(mps)` / `clear_cruise()` step cruise in configurable SI increments (`cruise_step`, `cruise_min`, `cruise_max`), and `cruise_hold` holds speed via `pedal_for()` while the player steers manually until braking or handbrake cancels it at once. Where the car has driven itself to its goal, it ends too, so that it stays there. `Parking.turnout_progressive()` searches tight-to-wide radii within `max_bay_distance`, `Parking.approach_before()` walks incoming lanes inside a stretch's own rectangle, a bay blocked mid-approach automatically shifts to a clear bay ahead before aborting, and continuous traffic in `wait_gap` shows courtesy nose-out intent after `gap_courtesy_after` and settles safely back to `"parked"` with `pull_in_aborted("no_gap")` after `gap_wait_max`. Any player input mid-pull-off or mid-rejoin hands the wheel back immediately with continuous velocity (`pull_in_aborted("player")`). `tests/anka_cruise.gd` drives a country road of 6 km at 12, 20 and 60 m/s and a street with lights, and `tests/anka_pullout.gd` checks progressive pull-outs, blocked bays, continuous no-gap traffic, mid-manoeuvre player takeover, nudged cruise and `story/mechanics/drive.gd` `stop_at` / `pulled_over`.

After two rescues on one trip the third sets it down at the goal. It stops with its nose behind the end of a lane, so up to 4.4 m short of a point at the very end. It
does not go round corners where its body would touch a house, which can leave narrow old streets without a way.

For a sign, keep one `Directions.new()` per driver and call `follow(driver, goal, dt)` with the same point as `go(goal)`.
The result gives `left` in metres to the stop and the next turn's `side` (`left` or `right`), `distance` in metres and `street`
(empty if unnamed). With no turn left, the side is empty and distance infinite. No reachable lane, or a goal of
`Vector3.INF`, gives an empty dictionary. For the path alone, `driver.route_to(goal)` gives lane IDs in `path` and
how many metres along the last lane in `stop`. Neither starts the car.

The driver and sign use the same lane search. The sign stores a distance per lane and a record per turn.
With the wheel in hand it projects onto at most five nearby parts of that path each step. Once in traffic it
reads the actual route and position. Changing goal or network takes effect immediately. Off course, a new
search waits until the previous one is a second old. The 4 m tolerance, a 2 m change of position or about
26 degrees of heading to search again, and the 8 degree minimum for a shallow fork are estimates for city streets.
The sign counts lanes and junctions, omitting the way out of a driveway and across a car park. It skips
same-name bends and straight crossings, and combines two turns in the same direction through an unnamed
link shorter than 30 m. It gives no instructions for reversing or going round a roundabout.

In `tests/anka_driver.gd` a careless player holds random keys for half a minute, asks to be driven somewhere, and does so six times in a row. In the two invented quarters
and on the maps of Naples, London, Amsterdam and Saigon it always arrived.

## What gives and what does not

`solid.gd`, `hulls.gd` and `bumps.gd` join a town and its cars to [blow.gd](../blow.gd). A car slides along what does not give, as along a house, and stops when it runs straight into it. With the pedal down it then eases past the nearer end. A wall that breaks costs it the
weight of what it set in motion, a person 4 % of its speed. At a walking pace nobody is hurt: they are shoved along, a crate too, and between a car and a wall one steps aside. The car that drives itself cannot leave its lane, so it stops, and `ride.stuck` says so if that lasts.

Costs on the cloud machine, nothing measured on a Mac: 0.006 ms a frame for a car on an empty road, 60 to 100 hulls 0.1 to 0.2 ms, 0.2 ms to make one. **These can be seen as a hitch:** the first car of each folder takes
25 to 60 ms, so call `Hulls.shapes(folder)` while loading, and the frame in which a car breaks a wall of 650 bricks takes 20 to 50 ms.

**Wrecks.** `wrecks.join(ride)` once, and `wrecks.sync(ride)` after each `ride.step()`. Without it nothing changes and no car is ever dented.

With wrecks enabled the driver and other car exchange momentum at their first contact. A centred hit pushes straight ahead. Off-centre hits can spin both vehicles. The tyres slow the resulting slide. A shunted vehicle can hit a third one, and blasts can move parked cars. Ordinary driving stays on the road plane.

**Rolling and landing.** A joined ride finds the road layer automatically while `Solid.take(town)` is active. Set `wrecks.flight_mask = 0` to keep road-plane motion, or supply a positive mask for a separately built static road. Update all three systems in the physics frame.

```gdscript
wrecks.feel(hulls)
hulls.layer = 2                    # keep car hulls separate from the static road
wrecks.breakable_mask = 4         # optional, match the layers used by props
# Once per physics tick
ride.step(dt, wish)
wrecks.sync(ride)
hulls.sync(Hulls.driving(ride.traffic, ride.models) + ride.hull_rows(), eye)
```

A blast that changes speed by at least 5 m/s or a hard collision at a closing speed of 17 m/s or more with that much kick transfers the affected cars to Jolt. These are estimates. The transfer needs a visible model and a static road directly below it. Other vehicles keep their lane simulation. `wrecks.flying` maps the active IDs to their rigid bodies. Ride and Fleet pause their movement of those models. Hulls withdraws the duplicate bullet bodies. Four wheel rays, the road and the remaining velocity determine how the car lands. Doors can separate under a lateral load. The estimated suspension and tyre forces live in `vehicles/free_chassis.gd`.

A car resting upright on the street for 0.35 s returns to the road simulation with its dents. Steering, entry and assisted parking pause during the tumble. A seated driver’s `ride.pull_in()` returns the reason `in_flight` until handoff. A shunt during a pull-in cancels the manoeuvre and preserves the car’s current velocity before applying the impulse. A stranded player car emits `ride.stuck` after 2.5 s at rest. Connect that signal to a transition calling `ride.rescue()`, which works even for an empty overturned car. A stranded traffic car waits for removal. A save restores a road pose and the damage. It does not replay a tumble or recover loose parts. Static lot displays and two-wheelers do not enter four-wheel flight. During a tumble a lane car's bullet hull acts as a static obstacle until that car itself changes to Jolt.

`tests/anka_street_flight.gd` exercises a small blast, a missing road, automatic landing, a rollover, a rescue and a two-car handoff on an invented street. Pass `-- /path/to/town_right` to exercise a generated street instead. With a warm wreck on Linux, the launch and damage call took typically 5–20 ms with one 51 ms outlier in shared headless runs across right-driving, left-driving and elevated streets. This can hitch. GPU and target-device costs remain unmeasured. See also the [impact lab](../../../tools/impact/README.md).

**Persistent driving damage (6.0, optional).** Set `wrecks.living = true` **before** `wrecks.join(ride)`. Keep the solid road and the tick order above. The same launch thresholds now switch on the deforming collision hull, independent axle damage and loaded tyres in `FreeChassis`. A severe road impact damages the drivetrain at its original contact patch, including when a shunted car immediately runs into a third vehicle.

The lane solver resumes when the car rests upright on at least three wheels. It uses the surviving drive fraction for acceleration, with steering pull, drag and a speed cap for wheel damage. A car missing one wheel can limp at up to 6 m/s. A car missing two or with no drive stays disabled. Hinges and a tethered front cover rest on the road and resume swinging on the next launch. Detached wheels keep rolling. Detached doors, mirrors and the supported front cover stay missing, though their loose parts leave with the free body.

`wrecks.state()` includes the player's running gear. Restore with `wrecks.restore(saved, ride.folder)` after joining the ride with the same model. A loaded car and loose wheels start at rest. The wheel bodies reappear when restoring with the car in the scene tree. Older saves still load. Ordinary traffic keeps damage only until it leaves. `ride.rescue()` repairs the player car.

Living damage includes [cooling and steam](../vehicles/README.md#steam-and-blunt-stalls).
Before joining, optionally set `wrecks.electric = func(folder): return ...`
to select the electric circuit per model. Without a callback the sheet's
`electric` flag defaults to true. Rider sheets skip cooling. For a repeated
heavy-strike stall set `wrecks.blunt_stall_joules` before the first wreck.
Zero leaves this rule disabled. Keep these settings the same across reloads.

Call `ride.step(dt, wish)` once per physics tick and then `wrecks.sync(ride)`.
Ride steps each circuit once, including in flight. The free chassis borrows
the circuit and returns it before retiring. Lane drive gets the thermal factor
once on top of remaining mechanical power. Traffic demand is estimated from
requested acceleration, free-body demand from drive force at 8 m/s² full pull.
Only visible close models get a plume. `wrecks.snapshot(id)` stores the live
circuit separately from the landed gear so it continues cooling after landing.
Restore Ride before Wrecks and use `wrecks.heal(id)` for a full repair.

This option also enables `ride.traffic.watch_wrecks`. Approaching drivers allow another half second of braking distance for a loose traffic car moving below 0.5 m/s. If stopping is impossible they exchange momentum at first contact. They still follow their lanes. In `tests/anka_street6.gd` a driver approaching at 17 m/s brakes clear at 34 m and strikes the obstruction at 11 m. The same generated towns as above also work with this test. Three shared Linux headless runs took 18–45 ms for a warm launch and damage call. That timing includes scheduling delays and can exceed a frame.

**Ordinary road damage.** With the default settings a wall impact at about 40 km/h disables the car. `ride.stuck`
says so after 3.6 s, again whenever somebody gets in, and `ride.rescue()` gives a whole one. Set `wreck.mortal = false` to let it limp on. A disabled traffic car stands with its hazard lights on for `wrecks.wait` seconds and until nobody looks, at most four times as long.
Lane traffic tries to avoid a crash. Loose traffic can cause a secondary impact. House walls are asked at a few places only, so how square a car meets them is known to some 15 degrees.

**Houses.** Nothing is made until something hits. Then a stretch of wall, about 4 m of one storey, is cut out of what is drawn and of what stops a body, and blocks take its place, with a bare room behind:

```gdscript
var ruins := Ruins.new()
ruins.looks.wall = plaster; ruins.looks.inside = brick       # the rest is plain
add_child(ruins)
ruins.take(town, solid)                                      # the solid.gd of the town, or bullets still meet the whole wall
ruins.join(ride)                                             # before wrecks.join(ride)
ruins.impact = lands.impact; ruins.report = lands.report     # dust and noise
ruins.fell.connect(func(house, at): if ruins.inside(me) == house: ...)    # hurt me, or town.footing.standing(me)
```

- An explosion of 100 kJ/m² at the wall opens it, by the `breaks` of its sheet: a rocket, a launched grenade or a charge at the wall does, a grenade in the street does not. A rocket leaves a hole of some 1.7 m. A bullet leaves a mark on bare masonry. On a glazed front a direct hit can [crack and release a pane](../breaking/pane.md). A smaller blast can break the nearest exposed window bay even when the blocks stay in place.
- The player's car goes through from 7 m/s, straight on, and keeps three quarters of its speed. It gets into the room and out again backwards. Slower, or into `concrete`, it stops as before.
- Over an opening a triangle of blocks comes down and the rest carries itself. Wider than 5.5 m the wall above comes down too, and with half the walls of a storey gone so does the house. From four storeys on a house stands on columns and only loses walls: say what is true of yours in `ruins.framed`.
- One walks in from the ground outside into the storey whose floor lies there. Where that floor is up to 1 m farther down, rubble makes a ramp. Farther, as beside a cellar on a hill, the hole is there and nobody gets in. A car breaks no wall whose floor lies more than 0.4 m off the street, but it drives through a hole that an explosion left there. Rooms that meet become one.
- Of houses wall to wall each keeps its own. Nothing opens the wall between two of them until one is gone. Such a wall carries its share of both, so a narrow house in a row does not fall for losing its front.
- Feet and wheels follow what still stands. `ruins.state()` goes into a saved game and `restore()` into a town that was opened anew: the same blocks stand, and a house that fell is a heap. One `Ruins` for each town, for good, and only where the town lies at its own zero, not on a long road that moves the world.
- With fronts do not name `wall` and `roof` in `town.without`, or nothing stops a bullet and nothing breaks: `town.materials = {"wall": Ruins.nothing(), "roof": Ruins.nothing()}` keeps them, not drawn. Say `fronts.breaks = true` before its `setup()` and `ruins.fronts = fronts`. The wall gets the colour of its front, its windows and doors stay where they were and break, and nothing of a house that fell is drawn any more.

What is measured: nothing. That a wall over an opening carries itself but for a triangle of 45 degrees is what builders reckon with, taken from summaries of a search. What a car, a blast or a missing wall does here is an ESTIMATE by eye, each beside its number in the file. How wide a hole real
explosives tear was not looked up. Cannot: rooms with furniture or a way on into the house, stairs, roofs with holes, fire, neighbours that are pulled along, rubble one can climb (feet go round it, bullets and cars meet it), traffic that breaks walls, panes of an opened stretch
after a saved game is read, mouldings and balconies on the blocks. Of a very large house 320 pieces fall at the most, so some are missing. People in the way of falling pieces are not hurt by them: listen to `fell`.

Costs on the cloud machine without a graphics card: 3 ms for `take()` in a town of five houses, **23 to 40 ms for each stretch that opens and up to 29 in a frame after it, which can be seen as a hitch**, 14 to 18 ms for the frame in which a house begins to fall and up to 27 for the worst after it. After some 14 s the pieces
are one thing and cost nothing. Nothing was measured on a Mac.

Traffic does not run into people or walls by itself, only when it was shoved and rolls. A wall of triangles needs the metadata `box`, or a car drives through it. Whoever feels blows and sits in the car is named in `bumps.exclude`.

## Traffic

Everybody keeps a distance that grows with speed, slows for each bend and speeds up after it, gives way by rank and by who came first, obeys lights, and does not enter a junction before
there is room behind it. A car stays out of a two-way street in which two
cars cannot pass, and everybody out of streets that the map closes to them (`as`: `car`, `motorcycle` or `bus`, by width if not said). Narrow vehicles pass wide ones where the lane leaves room, and gather in front at a red light. Whoever stands in the road is waited for:
name them in the second argument of `step`, the player's car as well, with a `radius`.

A kind of vehicle is a dictionary: `length`, `width`, `axles` apart, `pull` and `brake` in m/s², `pace` against the limit, `gap` and `headway`, and its
`share` of the crowd. The numbers in `KIND` suit an ordinary car. **Count a film of the real street** for the shares, the gaps and the pace: how people drive
is most of what makes a place recognisable.

A vehicle has, for the drawing: `v` in m/s, `blink` (-1 left, 1 right), `brake`, `away`. For a taxi or a bus, `add(kind, lane, s, route)` and `stop`, a
place on its lane in metres. One that leaves at an edge of the town turns up at another where `unseen` says that nobody looks:

```gdscript
traffic.unseen = func(at): return at.distance_to(camera.position) > 120.0 or not camera.is_position_in_frustum(at)
```

Whoever has waited 25 seconds for room tries another turn. After 90 seconds one leaves the town, if `unseen` allows it. At the edge of the map vehicles leave in any case,
so keep that edge out of sight.

On an M2, a step costs 0.3 to 0.7 ms for 25 to 60 vehicles and 1.2 ms for 120. Checked in the invented quarter of `tests/streets.py`, right-hand and left-hand, with
nobody touching, and for 30 minutes on five real maps with as many vehicles as they hold and nobody allowed to vanish inside the town: none locks. The longest anybody
stood was 35 s in Naples, between two and four minutes in London, Amsterdam and Saigon, and six in Malibu with 120 cars. Where vehicles may leave out of sight it is 90 s.
In Saigon they pass through each other's sides on two avenues whose halves the map draws too close together, which the builder reports as `overlap`. In London one turning car
came 0.2 m into the corner of one that waited.

## A street with life in it

```gdscript
around.busy = {"secondary": 3.0, "residential": 0.7, "service": 0.2}      # by the map's kind of road
around.count = 80
around.setup(traffic, [{"length": 4.4, "width": 1.8, "model": "van", "share": 2.0}, {"length": 9.0, "width": 2.5, "as": "bus", "roads": ["secondary", "tertiary"]}], 7)
parked.setup(net, town.footing, 7, {"residential": 0.3}, [{"length": 4.4, "width": 1.8, "model": "van"}])
strollers.setup(paths, town.footing, 7)                                   # paths: {"lines": [{"kind": "sidewalk", "points": [x, z, ...]}]}

func _process(dt):
	around.step(dt, eye)
	strollers.step(dt, eye, traffic)
	traffic.step(dt, strollers.on_the_road() + driver.seen())
	if parked.follow(eye): stand_them_up(parked.cars)
```

`life.gd` is all of this in one node, with rows of scooters that stand before shops, for a place that has not counted anything yet: `life.setup(town, finish.life(camera))`.

Every car that stands has one owner there, whoever put it: the rows at the kerb by the hour, those before shops (`cars_at`), and those that a photograph shows (`stood`, as `lot_cars.gd` takes them for `beside`). `fleet.gd` draws them out of one
budget of whole cars, the footing stops people and wheels, and the traffic learns what room they leave: `traffic.stand(parked.news(), true)` adds those of a street that somebody has just come into. Their places stay taken while they are out for the day.
`lot_cars.gd` is for car parks, and for roads without such a life.

- A vehicle keeps its `kind` with every key you gave it, so `v.kind.model` says what to draw. `vehicles/fleet.gd` draws them and `people/crowd.gd` the people.
- `traffic.unseen` and `strollers.unseen` decide where one may appear. A kind with `roads` keeps to those kinds of road.
- **A bus comes past whoever is parked.** Wherever one `passes` metres wide (2.5) could drive before, it still can: a car in its way stands up to 0.6 m further back, or is not there. It is reckoned as the traffic reckons it, round bends and from the lane next door as well.
  Cars that a rule or a list of your own sets beside a road go through `Parked.make_way(net, footing, at, half)`. In Ocean Park 23 of 39 stops were out of reach without it, and none is with it. In `life.gd` it is off where cars park with all wheels on the road
  (`"park": "road"`), since many streets would lose their cars for a bus that never comes: `"passes": 2.5` turns it on. Cars that a photograph shows (`stood`) are never moved.
- **Along the kerb on the road**, as in most towns: `parked.ways` gives the shares by kind of street, and `parking.json` beside `network.json` names the lanes along which a strip of the road is theirs, `{"strip": 2.1, "lanes": [12, 40]}`. Traffic of both ways moves over there. A road of 7 m takes cars on one side. See `Network.give_way()`.
- A parked car stands half on the pavement, `room` metres clear of a car that drives in the middle of the lane, and wholly nearer to its own lane than to any
  other. `clear` is for trees and lamps. Tell the walker's ground about the near ones as `blocks`.
- Footways come from the map, split where they meet. Those that lead through a house or a pond are not walked. Where a map has no footways this
  does nothing.
- Set `strollers.avoid_furniture = true` with a town's `Footing` after `furnish(boxes, rounds)`. Both companions need a clear start. They look 2.8 m ahead, prefer raised ground, fall into single file and turn back at an impassable row. A narrow edge can take them briefly below the kerb, where `on_the_road()` tells traffic. Keep `blocked` for moving obstacles.
- Shares, numbers and densities are yours to count from a film.

Each walker keeps the fixed shapes within 5 m until they have moved 1.5 m. Finish placing those shapes before filling the crowd. Steering is local and does not plan a route through a maze. Estimated shoulder room is 49 cm from the centre of the body, with 30 cm required at each step. Distant figures interpolate between checked steps, up to a pace update behind. On an M2, 95 walkers at four views took 0.53–0.80 ms per frame including this work, down from 0.98–1.09 ms after rejecting distant pairs earlier. `tests/anka_pavement.gd` checks a kerb, an aisle and a blocked exit.

`tests/anka_street_life.gd` runs all three in the two invented quarters: nobody turns up in view, no two cars in one place, the same cars after a walk
round the block, nobody in a wall or in water, and soles that do not slide. In Vinhomes Ocean Park (2,842 lanes) with 75 vehicles and 45 people a
step of all of them took about 5 ms on one core of a busy server. Not measured on a Mac yet.

## Not here

Overtaking on the other side, changing lanes between junctions, roundabout manners beyond giving way, parking manoeuvres, trams, physical falls for traffic riders. No lights or wheels
are drawn: see `vehicles/`. A tap on the ground (`walker.go`) needs the grid of `tools/walking`, which is made for rooms, not for towns.

## A car park

```gdscript
lot.finishes = {"asphalt": {"colour": Color("77756f"), "scan": {"grain": picture, "relief": slopes, "metres": 2.0}}}     # the rest gets a plain colour
lot.open("res://data/lot/lot.json")
standing.setup(lot.parked(7, 0.6, models), models, plates)      # lot_cars.gd. The same cars every time, `models` say how common each is
standing.sync(eye)                                              # every drawn frame
```

`open` is `read` and `draw`. A game that simulates before it draws, or in tests without a picture, needs only `read`. `height(x, z)` is the ground there and NAN beside it. `walks` and `drives` tell whether a circle lies on ground for people or for cars, `stand` tilts a car as its four wheels stand. Hand its `materials` to
`weather/wet.gd` with `adopt` and to the sky's shade as you do with the ground. `lot_cars.gd` stands the cars there: whole ones within 26 m of the eye, ten at the most and one more a frame, and beyond them light copies by `vehicles/distant.gd` at one draw a
model and 80 m. Up close such a copy looks crumpled. `blocked` keeps walkers and other cars out of them, and `hits` does the same for any box that stands in the way. `Lot.place(thing)` puts a lamp, a bin or a
bench of the plan where it belongs: `props/street_lamp.gd` and `props/bench.gd` build two of them.

Hundreds of cars along a road are the same: `place(rows, models)` makes them solid without a picture, `draw(plates)` shows them. With `reach` those further off are not drawn, and beyond `plain` (90 m) a car has no number.
Shadows past 45 m are those of a hull. Beside a wide road in Malibu 341 cars cost 1.5 to 3.5 ms a frame on an M2 at 1280 x 720, half of it for the three or four whole ones: with `near` at 14 m on foot and 9 m at the wheel nobody saw a difference to 30. `blocked` looks only at the cars in its own square of the ground, so it costs the same for ten and for a thousand.
One file may hold the yards of a whole street (`tools/streets/yards.py`). What is longer than 250 m is drawn in squares, so `reach` counts from each, and `walks` and `drives` only ask the outlines that are near.
On an upright face, a kerb or a low wall, the scan lies in the face.

Hundreds of cars along a road are the same: `place(rows, models)` makes them solid without a picture, `draw(plates)` shows them. With `reach` those further off are not drawn, and beyond `plain` (90 m) a car has a tenth of
its triangles and no shadow. Beside a wide road in Malibu 341 cars cost 1.5 to 3.5 ms a frame on an M2 at 1280 x 720, half of it for the three or four whole ones: with `near` at 14 m on foot and 9 m at the wheel nobody saw a difference to 30. `blocked` looks only at the cars in its own square of the ground, so it costs the same for ten and for a thousand.

## Pulling off the lane (`parking.gd`)

`parking.gd` represents a roadside stop as plain data (`{lane, leave_s, bay_s, join_lane, join_s, bay, offset, kerb, clear_of_lane}`) or derives the nearest clear kerb-side shoulder turnout from a point (`Parking.turnout()`), checking `ground.body_clear()`, water, cross-slope, grade, parked cars (`traffic.parked`), and driving lanes. When no clear shoulder exists and traffic is behind, it declines (`no_shoulder`) rather than stopping in a busy lane.

`driver.pull_in(target, opts)` approaches on-lane, signals toward the kerb, transitions smoothly off-lane along a $C^3$ septic Frenet curve (bounded lateral acceleration and jerk, zero steering jump) while `driver.seen()` keeps traffic informed so following cars pass cleanly. `driver.rejoin(to)` signals back toward the lane, waits for a safe TTC gap in `traffic`, and merges smoothly back onto the lane. Any manual input immediately hands the wheel back to the player. Verified by `tests/anka_parking.gd` on right-hand straight and left-hand sloped winding networks.

For assisted stops along a planned drive, pass `{"on_route": driver.route_to(goal), "continue_to": goal}` to `driver.pull_in(point, ...)`. A closer spur without an exit is left alone. Both a shoulder and a kerb stop must rejoin the same route before its goal. An empty route declines even if the spur is reachable. Compute a fresh route for this request in the active network. The extra route search is only at planning time. Omit this option for a free choice of nearby roads. A caller supplying an explicit bay still owns its route.

A car that moves brakes first and then begins: `true` means that it will try. For low-speed narrow-road turnarounds and parking-lot bays, `driver.turn_round(opts)`, `driver.park_in_bay(bay, opts)` and `driver.leave_bay(exit, opts)` delegate to `vehicles/manoeuvre.gd` using the driver's own vehicle dimensions, `ground.body_clear()`, `traffic.parked`, `traffic.touched()` and `Underfoot.stand()`. While active, `driver.seen()` includes the upcoming swept corridor so approaching traffic yields; any manual pedal, steering or handbrake input cancels the manoeuvre immediately.

## A roadside on the way

Set `near` before `lay(sheet, ground, true)` to assemble the nearest pieces first. Both a single rail and a sheet with multiple edges use the same ground check. Rings default to 300 m. Use `more_left()` to count pending work, including a ring awaiting a piece of ground. `Roadside.along` arranges this and cancels outstanding requests if the road abandons the stretch.

## A stop on the ground

Use `venue.gd` with a local Land grid and the output of [tools/shore](../../../tools/shore/README.md) for a walking or driving stop. A stop has one ground, a foreground model, optional water, and independent props. This part of shore uses the shared landscape, streets, water, planting and props modules.

```gdscript
const Venue := preload("res://addons/anka_world/streets/venue.gd")

func arrive(folder: String, id: String, look: Dictionary, eye: Vector3):
    var stop := Venue.new()
    add_child(stop)
    if not stop.open(folder, {"id": id}, look):
        stop.free()
        return null
    stop.follow(eye)
    return stop
```

`open_from_bytes(text, bytes, survey, look)` takes the same manifest and binary already fetched. Add the stop at the local origin, Y up. Call `follow(eye)` in local metres and `light(day)` for daylight on the trees. Land finishes its work incrementally. The parent can check `stop.land.near_complete(eye, metres)` before revealing the scene. Free the node when leaving. Each instance can be opened only once.

- `stop.ground` implements the terrain, foot and wheel interfaces in `underfoot.gd`. `height_at(x, z)` samples the surveyed soil or inferred bed. `base(x, z)` adds decks and steps. Use `floor_height_at(point)` and `opens` for feet and `body_clear(pose, half)` for wheels. The edge of the surveyed grid, deep water and the interiors of solid shells are closed.
- `stop.seats[id].seat` is a Transform3D on the actual seat slats. Its negative Z axis points towards the table. Bring a walker to `approach`, beside the bench. The entries `cup` and `food` sit on the top. `cup_rest` and `food_rest` place those same objects by their centres, ready for the hands. `stop.doors[id]` gives the opening of a building, facing out.
- `look` takes the same scans, ground names, finishes, sea settings, plant folder, compression and light binder as an onward road. `water = false` lets a neighbouring scene keep its sea. Without shared looks, simple finishes are used. The place must provide the named plants to draw them. The writer keeps trunk contacts by species. The ground receives a trunk only for a plant that the grove can draw.

The ground colours here are a map palette. The terrain shader takes a vegetation weight in alpha, so the venue estimates it from the green channel relative to red and blue. Bare soil and sand get the soil scan. The shore gets its local water level even if a neighbouring scene draws the sea. This estimate has no infrared or species data. In a disposable Compatibility export, run Atum's [shader conversion](../display/simple_files.gd) once as for other landscape scenes.

The runtime checks the height header, grid size, contiguous byte ranges and binary digest before constructing the venue. A venue covers at most 4,194,304 terrain samples.

The writer combines the opaque foreground by finish. Nine local stops took three to seven foreground surfaces and 11,698 to 57,355 triangles each. Their manifest and binary were 0.34 to 1.29 MB per stop. With the same regional planting collection, one at a time, Godot 4.7.2 headless reported an additional 55 to 70 MiB of static memory. Count Land, water, labels, props and plants separately for draw calls. Scans and GPU buffers are outside those figures. The first sea prepares a shared ripple texture. `Sea.ahead` can do that work earlier.

Run `python3 tests/venue.py /tmp/venue-example` followed by `godot --headless --path . --quit-after 600 --script tests/anka_venue.gd -- /tmp/venue-example`. The two contexts are a garden with a stair and a door, and a pier over water. The platform is closed below. Individual steps have one continuous walking grade. Water depth is a visual estimate wherever the survey records only a flat surface.

## From the road to a bay

Load [access.gd](access.gd) as `Access`. Use `Access.setup(ground, survey, options)` with the live footing from a venue. Supply `approach.points` from the road to the aisle and `depart.points` back out, both arrays of [x, y, z] in site metres. They must share the aisle point. Heights come from the mounted surface. Lines end at the last surveyed sample before a gap. `bay.at` is the parked centre [x, y, z] and `bay.nose` is a nonzero forward direction [x, z]. The optional `title` labels both lanes. Set `side` to left or right, `speed` in m/s, and `width` in metres. Defaults are right, 7.5 and 3.4. Read `net`, `entry`, `parking` and `exit_pose` on success. Place the vehicle in the bay or drive the approach. The parking manoeuvre, directions and next map remain the caller’s choice. Run `tests/anka_access.gd` for a level pier and an uphill service road.

### Pick up a route while moving

Set the car on its new ground and carry the measured forward speed into `driver.drive.speed` before `driver.go(to)`. This works after loading a new map or handing over from the wheel. A speed of at least 0.5 m/s, a lane centre within 35 cm and a forward heading within 0.12 rad allow the driver to follow that lane immediately. The initial centre, orientation and speed survive the handover. There is no change to steering or top speed.

A car at rest, a car pointed across the lane and a car whose rear may still occupy a contested turn use the ordinary low-speed approach. For active traffic on a continuous road use `carry_over` to retain tails and reservations. This is for a newly placed driver or a fresh route. The approach uses one projection on the lane the driver has already selected and one route lookup. Only a start within half a vehicle length plus three metres of a lane entrance checks nearby predecessors. Nothing runs per frame. Run `tests/anka_directions.gd` and the two maps of `tests/anka_profile_drive.gd` for clearance at a junction, both driving sides and the heading at a bend.

## Street furniture and road signs (`furniture.gd`)

```gdscript
const StreetFurniture := preload("res://addons/anka_world/streets/furniture.gd")

var furniture := StreetFurniture.new()
# Optional: furniture.breakaway = true before open() to let cars knock over lamps, sign posts and bins via roadside/furniture.gd.
add_child(furniture)
furniture.open("res://data/furniture", town.footing)
furniture.lit(sun_elevation)          # lamp emission, sign retroreflection and night pools
furniture.step(dt, camera.position)   # nearest SpotLights and ground contact shadows
```

Reads `furniture.json` and `signs.bin` produced by `tools/streets/furniture.py`. Each upright kind builds one full-detail near mesh and one low-poly far silhouette mesh (12–48 triangles) batched per `96 m` block via `roadside/spread.gd` with seamless `visibility_range_end` / `visibility_range_begin` handoff. All road signs, bus stop plaques and street nameplates draw from the single `signs.bin` atlas via `roadside/plate.gdshader` (`INSTANCE_CUSTOM` UVs). Upright items register identical footprints in `town.footing` (`furnish()` by default, or keyed `footing.blocks` + layer-16 `StaticBody3D` triggers when `breakaway = true`); flush drainage covers (`manhole`, `drain`) do not block walkers.

**Cost (Apple M2, Metal Forward+, 4x4 invented town with 529 items and 84 signs, 3 alternating runs):** `+65` visible draw calls (`111 -> 176`), `+1.5–1.9 MB` VRAM (`117.1–117.5 MB -> 119.0 MB`), `+3.2–3.6 MB` static RAM (`88.8–89.2 MB -> 92.5 MB`). Run `tests/street_furniture.py` and `tests/anka_street_furniture.gd`.

**Limits.** Breakaway mode swaps a struck lamp, sign post or bin into `roadside/furniture.gd`'s generic breakaway mesh (no custom per-country broken sign face mesh). Signal lights use a free-running phase shader until wired to `streets/traffic.gd` or `streets/signals.gd`.
