# vehicles

## Structural vehicle physics 12.0

The [frame tests](../../../tools/impact/README.md#structural-vehicle-physics-120) combine these options. Existing cars keep their previous behaviour until the controller opts in. See `vehicle()` in `tools/impact/block_run.gd` for the setup.

1. Open the car and create a wreck from the same sheet. Enable `sheet_metal`, call `wreck.enable_sections()` before wear or restore, then call `car.wear(wreck)`. Fit the bay with `bay.setup(car)`.
2. Supply `shell.bay` and enable `structural`, `weighted`, `adaptive` and `dynamics6` before `shell.take()`. The street also sets `pair_crush`, `multi_crush` and `assemblies`. Set the road and yielding collider masks. Supply the final launch velocity to avoid applying an unintended acceleration to the mounts.
3. Save the wreck, missing panels and mechanical state together. Restore the wreck before taking the car, then restore its panels and mechanical state. Call `wreck.heal()` for repairs. Call `retire_mechanics()` before handing the car back to another controller.

[Frame sections](sections.md) share the available crush work between panels and front, centre and rear members. The grid also drives collision hulls and the support locations for the [drive unit](power_mounts.md). The support model limits wheel torque through a common multiplier. The EV retains half the drive contribution after losing its front unit, distributed across connected wheels. [Wheel loading](wheel_load.md) adds relative vertical hub motion, tyre compliance, travel stops and kerb sampling. The links include assumptions, calibration errors, costs and tests.

### Underbody contact

The four strips in `skid_plate.gd` estimate shield damage near the wheels. Each uses a 630 × 250 mm piece at a nominal 185 mm height. An estimated 26–113 mm of local shortening, shear and vertical bend lets a tip hang up to 360 mm. The visible strip and its probe share the same anchor and tip. Damage dirties the sample. The next physics step can cast a ray for each bent strip, up to four per car. Straight hardware needs no support queries. Only static surfaces facing the underside count. Inverted vehicles leave this contact to the body hulls.

A sliding tip resists motion along the surface at its contact point. The estimate uses 8.1 kN/m stiffness, 950 N maximum normal load and 0.48 friction. Each strip is limited to one quarter of the impulse needed to stop the slip. `drag` sums force magnitudes in N. `work` integrates estimated dissipated energy in J since spawn, restore or repair. Sag follows the saved frame. The strip cannot detach or carry the car's weight. An offset test saw two bent strips on the Model Y, 456 N peak drag and 272 J lost in 2.47 seconds. No scanned dimensions or measured fastener strengths are available.

These options keep one Jolt rigid chassis and the existing vehicle sheets. The built-in ray vehicle would replace the loaded tyre and release paths. A full network of jointed bodies would also need new per-car geometry, strength data and impact calibration. The present approximations use Godot queries, the existing grid and the [published measurements](../../../SOURCES.md#crashes). No external physics plugin is required.

## Weight and landings 11.0

[Six review trials](../../../tools/impact/README.md#vehicle-weight-110) use these options together. The existing car folders, installed games and earlier scenes keep their settings.

* For the free chassis, set `adaptive`, `dynamics6` and `weighted` before `take()`. Supply a worn car, mass in kg, launch velocity in m/s and centre height in metres. The street also uses `pair_crush`, `multi_crush` and `assemblies`. Jolt still integrates translation and rotation. Rolling and sliding are never keyframed.
* [Shell loads](shell.md) describe progressive roof compression and permanent rail lift. The same displacement grid supplies the visuals and the collision skin. The last grid remembers rail changes even with unchanged front, rear, side and roof depths.
* [Stock compartments](bay.md) add a fitted engine bay or front trunk and underbody. These follow the grid visually. Individual engine components have no separate mass, joints or collision bodies.
* [Secondary contacts](../../../tools/impact/debris11.md) document the review scene's handling of released hardware, damage limits and controlled launches.

### Estimating rotation and tyre support

`ride_load.gd` uses the fleet regressions from Allen, Klyde, Rosenthal and Smith, [Estimation of Passenger Vehicle Inertial Properties and Their Effect on Stability and Handling](https://doi.org/10.4271/2003-01-0966), 2003, [equation 17 and tables 2–4](https://www.jurispro.com/files/articles/RWadeAllen.pdf). Convert the wheelbase, mean track and vehicle height to feet, mass to the corresponding weight in pounds, and the result from slug ft² to kg m². X is pitch, Y yaw and Z roll. The 2,350 kg Defender with a 2.803 m wheelbase, 1.5932 m track and 1.962 m height gives approximately 4,566, 4,582 and 1,068 kg m². The inertia no longer changes when a convex strip replaces a box. A change in vehicle mass scales all three moments in proportion to mass, preserving the radii of gyration. Unusable dimensions fall back to the engine default.

These are estimates from historical fleet data. They cannot reproduce the actual mass distribution of a modern EV or loaded 4×4. We assume principal axes aligned with the car and fixed centre height. Losing a door does not relocate that centre. The metal contact material uses friction 0.34 and bounce 0.018. Loaded wheel grip remains separate. At their lowest compression the tyre rays gradually load over the first 90 mm of travel. Each sound corner uses a spring rate of 92 per second squared times quarter mass, compression and rebound damping rates of 12.8 and 18.8 per second, an anti-roll term from the previous tick, and a progressive bump stop between 69 and 125 mm. The support force cannot pull the car down. Gravity and the time step are unchanged. All suspension and contact settings are gameplay estimates.

### Cost and checks

The crush solver now samples the vertical strength profile once per face and packs only columns with nonzero resistance into the work integral. It preserves their order, all 18 bisections and all surface rows for displacement. Each column traverses the grid with a signed stride. The suspension reuses a ray query per chassis. A seeded comparison against commit `dd13bae` tried 32 sequences of 10 presses on each stock model across all five faces with varied angles, widths and loads. Hashes of the displacement grid, peak depths, columns and save state matched after each sequence was accumulated. One of the 960 strikes added no deformation in either build.

The ten-strike sequence from `tests/anka_metal10.gd` was timed headless with sheet metal, corner folds and continuous front enabled. For each run, discard four warmup sequences and measure 35 sequences per car with a repair before each sequence. Time the press only. The ranges below cover three runs per build alternating 10, 11, 11, 10, 10, 11 on shared Linux with Godot 4.7.2. The reference uses the actual previous commit. The in-game comparison changes vehicle settings and shares the faster calculation.

| Per press, ms | 10.0 median | 11.0 median | 10.0 p95 | 11.0 p95 |
| --- | ---: | ---: | ---: | ---: |
| Model Y | 1.86–2.24 | 1.35–1.61 | 4.67–4.84 | 3.54–4.23 |
| Defender | 2.42–2.53 | 1.99–2.13 | 6.12–6.23 | 5.44–5.53 |

Use `tests/anka_ride11.gd` to check the tensor reference, invented compact-car dimensions, mass changes, force direction, wear and travel limits. The companion tests are `anka_shell11.gd`, `anka_bay11.gd`, `anka_debris11.gd` and `anka_weight11.gd`. See the review trials for whole-scene timings.

## Vehicle destruction 10.0

The opt-in [sheet metal](metal.md), [progressive body mounts](parts.md) and [automotive glass](glass.md) use an existing car, damage grid and rigid chassis. Each linked note includes model coverage, estimates, tests and costs. The [wreck trials](../../../tools/impact/README.md#vehicle-destruction-100) show the combinations.

Set `car.layered_glass` before wearing the wreck, `wreck.sheet_metal` before any load and `shell.assemblies` before `shell.take()`. The Model Y driver can use `intrusion.gd` after opening the car in exterior mode and before `wear()`. Hold the returned object while showing the cabin. It adds the fixed interior only. A seated model provides the wheel, hands and seats. The two bulkhead probes lie 1.10 m behind the nose, 0.38 m either side. Their estimated travel minus 14 mm clearance bows the fascia up to 190 mm. A sliding column transmits 78% of the driver's side motion, capped at 128 mm. `column` moves the rendered steering wheel, wrists and airbag. The restraint force calculation still uses its original reference position. Dashboard displacement follows the deformation field through repair and reload.

For thermal damage attach `Cooling.new(wreck, Car.ends(car.sheet).x, electric)` to `shell.mechanics.cooling` after an adaptive handoff. Call `step(dt, speed, load)` once per physics tick with seconds, m/s and normalized drive demand. Five probes at 0.12 m behind the nose measure front compression. Fluid escapes at the most displaced probe. The combustion model checks three more points at sump height 0.55 m behind the nose. Rear-only damage cannot puncture either loop.

The estimates in `cooling.gd` use 9 L coolant and 6 L oil for combustion vehicles and an 11 L coolant circuit for the electric car. The thermal mass includes the remaining liquid. Loaded heating competes with airflow and thermostat-controlled cooling. A 13 °C rise starts derating and a 42 °C rise trips shutdown. Low oil pressure accumulates separately. The torque limit applies to both forward and reverse requests, including individual wheel drive. Passive braking and rolling still work. `mechanical_state()` stores leaks, temperature and latched failures. Repair resets them. The simplified fluid loss and heat transfer are gameplay estimates without pressure networks, burn simulation or manufacturer calibration.

Run `tests/anka_cooling10.gd` at fixed 60 Hz for cold and damaged circuits, a rear strike, radiator-only loss, severe oil loss, repair and restore. It also compares 60 and 120 Hz integration. `tests/anka_wreck10.gd` exercises the whole controller, including the moving steering hub and restored panels.

## Existing systems

For moving car impacts, see [progressive contact](pair_crush.md) and [permanent suspension damage](suspension.md). Both are opt-in features of the free chassis. The [motorway trials](../../../tools/impact/README.md#motorway-90) add simultaneous and angled loading with steering failures. The [Mercado junction](../../../tools/impact/README.md#mercado-junction-80) retains the earlier one-pair comparison.

Cars as whole things: drawn, lit, sprung, rained on, driven and knocked about. Metres, X right, Y up, -Z forward, seconds, yaw in radians. A car is a folder with
`body.glb.bin`, `sheet.json` and, for whoever may sit in it, `cabin.glb.bin` and `scans/`. `assets/cars/model_y` is one. `tools/vehicles/` builds others, from
photographs or from somebody's openly licensed model.

Want traffic, a driver and somebody who gets in as well? Then begin with `../streets/ride.gd`, which uses all this.

```gdscript
const Car := preload("res://addons/anka_world/vehicles/car.gd")

var car := Car.new()

func _ready():
	add_child(car)
	car.open("res://assets/cars/model_y", {"inside": true, "pigment": "#20304a", "plate": picture})   # the player's own
	# {"kerb": -1} as well where people drive on the left: the low beam then rises to that side.
	parked.open("res://assets/cars/model_y", {"throws": false})                                        # one to look at

func _physics_process(dt):
	car.transform = driver.stand(dt)                       # streets/driver.gd, or whatever moves it
	car.move(dt, driver.speed(), driver.wheel_angle, rain) # wheels, springs, wipers

func _process(dt):
	car.show_at(dt, camera, {"daylight": rig.day, "rain": rain, "turn": driver.blink(), "inside": seated, "cut": jumped})
	car.light(rig)                                         # daylight in the cabin
	if seated: camera.global_transform = car.global_transform * car.view(yaw, pitch)
```

`car.doors["door-fl"] = 0.6` opens a door, `car.windows["pane-l"] = 0.5` a window, `car.wiper_mode` is one of `wipers.gd`'s MODES. Draw what the screen shows into
`car.screen`. A second car of the same folder copies the first, so it opens at once. Without `inside` its glass is dark, as nobody sits behind it.
`open` again makes another car of it.

| File | Is |
| --- | --- |
| `car.gd` | All of the below for one folder |
| `distant.gd` | Any number of vehicles some way off at one draw a folder, each with its own paint, lamps and number, from the `far.glb.bin` that `tools/vehicles/far.py` makes, and beyond some tens of metres from the `plain.glb.bin` beside it. A corner's finish and colour ride in its texture coordinates, which both renderers deliver |
| `../streets/fleet.gd` | Such cars for everything that `streets/traffic.gd` moves |
| `../dressing/` | Finishes by name, from the sheet: paint, trim, glass, lamps, seats. `bodywork.gd` here only leads there |
| `cabin.gd` | The light that comes in through the glass, seats, steering wheel, screen |
| `lights.gd` | Daytime lamps, low beam with its cut-off, brake lamps, indicators and their light on the road |
| `mirrors.gd` | Live mirrors for whoever sits inside, one drawn each frame |
| `rear_camera.gd` | The picture behind the car for its screen, mirrored, with lines at one, two and three metres that turn with the wheels |
| `glass_rain.gd`, `windscreen.gd`, `wipers.gd` | Water that runs with the wind, and blades that clear it |
| `chassis.gd`, `surroundings.gd`, `lens.gd` | Springs, what the paint mirrors, the sight through lamp lenses |
| `wreck.gd`, `crumbs.gd` | What blows have done to a car, and the crumbs of its windows. See below |
| `free_chassis.gd`, `released.gd`, `fascia.gd` | Jolt body, front doors, wing mirrors and a tethered bumper cover for nearby wrecks |
| `drive.gd`, `contact.gd`, `way_back.gd` | How it moves, what a knock does, how it gets back to a lane |

## Low beams in a browser

The sheet's beam origin and aim still come from the car. Forward+ and Mobile project the asymmetric cut-off on the kerb side. Godot's [light projector](https://docs.godotengine.org/en/stable/classes/class_light3d.html#class-light3d-property-light-projector) is unavailable in Compatibility. On that renderer a narrow horizontal cone left a bright triangle on the pavement. A wider horizontal cone lit upper floors on both sides.

Compatibility uses the upper rim of one broad spotlight instead. The test car's original downward aim gets another 58 degrees of dip inside a 68-degree half-angle. The range remains 84 m. Angular falloff 1.8, distance falloff 0.41 and a power scale of 0.37 are visual estimates from street and cliff views. This approximates light on the road and has no asymmetric cut-off. It needs no projected picture or additional light. Switching off, daylight, rain and a broken lamp affect the same control in both paths.

When a browser gives each seat and driver its own shaded material, the fleet keeps the base skin with the reusable mesh. The next vehicle can reuse the person without inheriting another driver's head turn. `tests/anka_car.gd` exercises both traffic sides and `tests/run.sh things` also runs it in Compatibility.

Two night drives per version used the hood view at 1280 × 720 in Chrome on an M2 Air. The same 260 m of a city street gave 139 and 143 median draws with the earlier beam, 154 and 155 with the new beam and lit windows. The stopped car showed 76 and 77 draws respectively. A wider shadowed spotlight can affect more geometry even with the same light count. Median intervals were 16.7 ms in all four runs and the 95th percentiles were between 16.7 and 16.8 ms. This measures that view only. The headless tests exercise the two code paths and the browser captures check the actual pixels.

## What the sheet holds

`parts` with role, pivot and angle, `finishes`, `size` (long, wide without mirrors, high), `ends` (how far it reaches ahead of the origin and behind; without it half of `size` each), `plates`, `lights` (`beam`: where it starts, how far ahead and how high its edge meets the road;
`glow`: the corner lamps; `own_turns`: ends whose indicators are dark until they blink; `day` false: no lamps by day, as on older cars), `port`: where a charging plug goes in and which way it stands out, `driver`: where the driver's eyes are, without it `cabin.eye`, `paints` and `share` for traffic, `credit` that
a game must show, and `cabin`: `seats`, `eye`, `openings`, `mirrors`, `display`, `windscreen`, `rain` (spindles, stroke, which panes get wet and which way water runs).
A glass finish that covers a lamp says `"lamp": true`, or it goes dark with the windows of an empty car. A car made for the other side has an `arc` that starts on the left and a
stroke below zero. `body.glb.bin`, `sheet.json` with wheels, `size`, `cabin.eye` for whoever sits in it: a car needs these. Leave out whatever else it lacks. `tests/anka_car.gd` writes a van with the wheel on the right in 40 lines: read it before making a second car.

## Wrecks

```gdscript
var wreck := Wreck.new("res://assets/cars/model_y")
car.wear(wreck)                                                             # whatever happens to it shows from now on
wreck.press(Vector3(0, 0.5, -2.4), Vector3.BACK, 268000.0)                  # joules, from the front, in the car's own space
wreck.hit(blow, car.global_transform)                                       # a shot, a club, a blast: ../blow.gd
wreck.limits()                                                              # {top, drag, pull, dead} for whoever drives it
wreck.heal()
```

In a town `../streets/wrecks.gd` does all that. One coarse grid says where each place of the car has gone. The finishes bend the full model by it on the graphics card, and glass, lamps, tyres, wheels and the hull for bullets ask the same grid.

For a free 3D wreck, add a `free_chassis.gd` body beside a loaded car and call `take(car, velocity, kilograms)` once. Remove the road hull and stop updating that car through Ride first. Four rays provide suspension. Set `road_mask` for the ground and `breakable_mask` to sweep the bumper against breakables. The hull, spring rates and friction are estimates. For automatic handoff and recovery use [street wrecks](../streets/README.md) over a Solid road.

A chassis with a breakable mask records up to 64 contacts per physics step. Loose glass can otherwise fill the usual 12 slots ahead of a wall. The budget remains finite. The bumper sweeps five lines in the direction of travel. The 180 ms rebound interval belongs to the object struck, so separate windows and props can break in succession. A pane spends only the vehicle and sheet's reduced-mass energy. A pane cut running on a worker leaves a temporary exception for the striking car until the cut completes. A physical collision below 480 J leaves the bodywork alone. With `breakable_mask` enabled before `take()`, the chassis reserves 64 reported contacts so glass fragments are less likely to hide the following collision. In the shop, the old 12-contact limit filled with shards while the vehicle stopped against the cold cases. The 60 Hz replay in `tests/anka_vehicle_store.gd` exercises this sequence. A very dense pile can still exhaust the report limit. These thresholds are estimates. The sweep samples bumper height and can miss narrow objects between lines.

A wheel displaced by more than 8 cm begins to tilt and toe out. Steering, scrub and grip at that wheel change with intrusion. At 18 cm the suspension collapses at that wheel, bursts the tyre, loses drive torque, and has less damping. Check `wheels[key].failed` and `car.wreck.flat`. The trim shader flattens only the rubber against a contact plane so the rim stays circular. These thresholds, the compression of a flat tyre and the handling effects are estimates. The deformation grid folds a deeper diagonal crease into a badly crushed bonnet.

At a severe offset impact a door latch may fail while its hinge holds. `dangling` records the opening angle and angular velocity. The door moves about its bent pivot with gravity, spring resistance and vehicle acceleration. A later hard side impact can shear the hinge. The moving door has no separate collider until release. The body collision hull remains rigid through a crush.

On the supplied Model Y, `fascia.gd` separates the painted cover, grille and lower trim along existing part edges. The crush grid bends the cover, and a two-axis tether anchors it to the surviving clip. A probe limits the fall of the broken end at the road. `dragging` and `scrape_at` report contact and its world position. Ground drag affects the chassis. Mesh indices come from the connected components in the supplied `body.glb.bin`. Recheck those ranges after any repack. Unmatched meshes retain the grid-only lip sag.

On this cloud machine with Godot 4.7.2 headless, first preparation of that cover took 32 ms at `take()`. The next three took 34 to 42 µs each. Four releases took 74 to 335 µs each and the motion update averaged 4 to 7 µs without surrounding debris. These timings exclude drawing. `tests/anka_severe_damage.gd` covers a narrow post hit and a T-bone at 90 km/h with repair, tyre failure and hinge checks.

Set `latch_failure = true` before `take()` to enable swinging doors, the torn bumper cover and mirror release. The street controller warms the player's deformation grid and shared panel splits in `Wrecks.join()` during setup. A custom controller can call `FreeChassis.prepare_panels(car)` on a loaded car and `Wreck.shape_of(folder)` ahead of time. A mirror strike can occur outside the hull, including when passing another car. The Model Y cap and face come from its door meshes. The first preparation took 11 to 14 ms per side on this cloud machine in headless Godot 4.7.2. Cached separation took under 1 ms per side. Other models need a matching mirror finish and housing geometry. The small debris hull and launch speeds are estimates.

`panel_lost(key, panel)` reports newly released rigid bodies. Store `panels()` alongside the wreck and call `restore_panels(keys)` after restoring its state to preserve missing panels, broken hinges and torn bumper clips. Doors resume from a partly open position. Debris poses and the instantaneous hinge velocities are transient. When the free chassis returns control to street traffic, its cover and loose doors return to rest with the existing dents. The surviving car keeps any detached mirrors or missing doors until repair. Healing the wreck replaces the panels. `tests/anka_panel_damage.gd` covers a narrow post, a parked car, consecutive panes, one-sided steering damage and repair at 90 km/h.

A live dent updates the drive limits immediately. The renderer blends from the previous deformation grid for an estimated 115 ms. Loading an existing wreck shows the final shape straight away. Two contacts at opposite edges of the same static barrier share a footprint. A 56 km/h full-width rigid-body run produced a peak front displacement of about 42 cm. The crash-test table below uses a different measure, the average across the nose. The rigid collision hull stays approximate. This is a deformation grid on a rigid body, with extra suspension heave on the road model.

In street motion severe lateral loads can tear off a front door. The model estimates hinge strength from the contact position, speed change and damage around the hinge. The cabin is not a deformable safety cage. The separated panel has its own collision hull and inherits velocity. Repair replaces the door and frees that panel. Despawning the car also retires it. Loose panels and their motion do not persist in a save. `tests/anka_repair.gd` checks repeated detachment, rescue, despawn and spring settling.

Call `Released.door(car, key, inherited_velocity, kick)` after the dent to release a door. The caller owns the new rigid body and decides its lifetime. See the [impact lab](../../../tools/impact/README.md) for examples, costs and limits.

**Against crash tests** (US government, [SOURCES](../../../SOURCES.md)), held by `tests/anka_wrecks.gd`:

| | measured | here |
| --- | --- | --- |
| Model Y into a wall at 56.6 km/h, mean depth | 40.9 cm | 41 cm |
| its corners and its middle | 35 to 38, 42 cm | 31, 44 cm |
| its front wheels go back | 11 and 8 cm | 7 cm |
| its glass | whole | whole |
| another car, 58 cm deep | small cracks from the corners of the bonnet | the same from 57 cm on |
| Model X struck in its side at 62 km/h: door, window sill, roof | 19, 11, 1 cm, driver's window broken | 20, 15, 0 cm, broken |
| rear struck at 48 km/h, one car | 12 to 19 cm | 12 to 16 cm |

Nearly all of this was fitted, so it shows that the model can be like the tests and not that it foretells others: the strengths to the first row, the side and the rear, how far the squeezing reaches to the front wheels, how a dent runs out to the side
test, and when glass breaks to the three rows with glass. Only the shape from corner to middle was not, and there it is up to 7 cm off. The energy left in the car in the side test is an ESTIMATE. A sheet's `crush`
gives a car its own strength, `{"front": [82200, 1197000]}`. All others share the mean of 2,072 tests, so a Defender and a bus are as strong as a Model Y: STAND-IN.

Compared by eye with photographs of the same car after its test, from three sides: the outline, the bonnet's fold and the untouched cabin agree. The lamps remain in their housings, and the gap beside the bonnet shows a dark space without an engine bay. In a crooked crash a front tyre may look out past the corner of the bumper, and heavy blows from both sides can turn the metal between them over itself.

A crash takes 3 to 6 ms once on the cloud machine, a shot 0.02 ms, the first wreck of each folder 50 to 80 ms: call `Wreck.shape_of(folder)` while loading. The hull for bullets follows some 50 ms after a crash, and one frame then takes 15 ms. What the bent paint costs the graphics card is not measured.

## Adaptive collisions

For a nearby free vehicle, attach its `Wreck` and set `shell.adaptive = true` **before** `shell.take(...)`. This is opt-in. Keep that same wreck object until the controller retires. Use `wreck.heal()` or `wreck.restore(state)` in place. Save `shell.mechanical_state()` along with the wreck, pose and panel list. After a fresh handoff restore the pose, damage grid, panels and `shell.restore_mechanical(data)` in that order. Call `shell.skin.update()` if you need the rebuilt shapes before the next physics tick. Detached wheel transforms use world space. A controller releases its extra wheel bodies when retired.

A changed grid marks the contact skin dirty. The next tick replaces the lower box with convex strips sampled from the rendered displacement field. An end hit normally needs seven strips. Damage on both axes can use 42 lower cells plus up to 12 cab cells with a roof dent. Repair reuses the original boxes. Fine folds, overhangs and underbody impacts remain approximate. The car is one rigid body with individual wheel supports. Its chassis mass distribution does not follow each folded sheet.

Steering, drag, drive, damping and tyre grip depend on cumulative wheel damage. A separated wheel removes its mass and suspension support and emits `panel_lost` with a wheel key. The hub and drive budgets, recoil, cylinder dimensions and response curves are gameplay estimates. A sustained impulse through a trapped movable object can add crush even while repeat contact sounds are suppressed. It uses a fraction of the loss of normal kinetic energy, selecting one strongest estimate per tick. Multiple simultaneous obstacles can make the attribution approximate.

`tests/anka_skin.gd` probes rotated side, frontal, roof and narrow door damage, repair and the legacy path. `tests/anka_mechanical.gd` drives damaged and healthy cars, releases a wheel, checks mass and restores a saved state. See the [timed lab trials](../../../tools/impact/README.md#50-timing-checks) for CPU ranges in several settings. These features are enabled by the 5.0 crash lab. Street controllers can opt in separately.

## Loaded tyres and split drive

Set `shell.adaptive = true` and `shell.dynamics6 = true` before `take()`. For a controller that normally cuts drive at 30 cm of frontal crush, set `car.wreck.mortal = false` to let the powered wheels decide whether the car can still pull away. This bypass is optional. Pass the full signed demand in newtons to `drive_force`. The wheel solver applies drive loss itself. Multiplying by the dashboard reading a second time would reduce the torque twice.

* `tyres.gd` applies the road force at the ray contact, so the free body's pitch and roll change spring compression. A cross-axle anti-roll spring, different rebound and compression damping and a progressive bump stop change the load at each corner. Lateral and longitudinal forces share a load-sensitive grip limit. The signed tread speed drives the visible wheel rotation. A wheel in the air coasts and carries no road load.
* `wheels[key].load` is in newtons, `tread` in metres per second, `slip` a signed longitudinal ratio and `squash` the estimated normal tyre compression in metres. The contact plane follows the road normal in the rotating mesh. The rubber deforms and the rim stays circular. Flat tyres use the existing larger sag. The solver still has one suspension ray per wheel. It approximates tread inertia, brake modulation and traction control, with no tyre temperature or finite sidewall simulation.
* `mechanics.axle_power.x` and `.y` are the remaining front and rear drive fractions. `mechanics.power` includes individual wheel losses. A second impact can disable the surviving drive or damage their common supply. The two driven axles and initial equal torque split are gameplay assumptions. The existing mechanical save stores accumulated damage to both drives. Spin and dynamic tyre loads are transient.
* With `latch_failure`, a second frontal strike can separate a hanging bumper after the rebound window. `torn_cover.gd` samples the existing cover indices, applies the crush field, and uses a small convex hull for its paint, grille and trim. The `bumper-free` panel key restores the missing cover. The loose object and its momentum last for the lifetime of the controller, or until repair. Its 8 kg mass and 8 m/s clip threshold are estimates. As for a shed door, the body retains its nominal mass.
* For deferred controller removal, save the damage first and call `retire_mechanics()` before another controller adopts the same car. This clears tyre materials and mechanical state. Follow immediately with retirement of the body.

`tests/anka_dynamics6.gd` uses the Model Y and S90 on a flat test road with Jolt at 60 Hz. It checks load transfer, brake slip, airborne support, landing, reverse after a 63 km/h post hit, repeated impact failure, the second clip breaking, restore and repair. A separate four-car headless run on a shared cloud host measured 1.71–1.78 ms median between ticks with the new dynamics and 1.24–1.90 ms with the prior settings. Each setting ran twice for 180 samples at 60 Hz in opposite orders. The timing ranges overlap and exclude drawing. Vehicle geometry and wheel radii come from each pack. All additional force curves are estimates.

## Costs

On an M2 at 1280 x 720, 24 Model Y in a street of Naples take 5.8 ms of a frame, with their shadows. Further ones use lighter copies by themselves. The first car takes 0.4 to 0.7 s to
read, the cabin included. A cabin adds 1 to 2 ms at the wheel.

## Not here

A filled boot and distant copies that show dents are still missing. The [impact trials](../../../tools/impact/README.md) supply their own occupants, restraints, leaks, smoke and fire. The rear camera is in `rear_camera.gd`. Roadside pull-in and rejoining live in the [street driver](../streets/driver.gd).
The screen's picture is `../streets/dash.gd`, the sound `../audio/car_sound.gd`.

## Progressive frontal contact

For an adaptive free chassis, set `shell.yield_mask` to the layer of the fixed supports you want to handle before `take()`. Include the same layer in the chassis collision mask. The default is zero. Give the car a Wreck. The 7.0 street uses layer 8 and combines this with `dynamics6`. Road contact stays with the suspension.

For eligible frontal contacts, `crush_pulse.gd` samples 13 positions along the actual lower contact skin and bisects the two footprint boundaries. The normal speed of the struck point and its rotational effective mass determine how much work is available. The active pair gets a temporary collision exception. Each tick integrates the increasing force A + B x over small steps and applies a corresponding impulse at the offset point. Plastic work goes into the mesh and contact grid as it accrues. A small elastic reserve produces rebound. A single collision event at the end of loading reports the initial closing speed and plastic work. A hard stop hands any remaining approach back to Jolt. This is a gameplay approximation to compliant contact. The barrier is stationary and no pose is prescribed.

`wreck.continuous_front` weights partially covered columns both in the work integral and in the local residual displacement. Transfer between neighbouring columns accounts for surface recession and evaluates contiguous load from both sides. Keep this flag consistent across save and restore. Use `wreck.press()` with the ordinary total work for direct impacts. The internal `plastic` patch flag is reserved for incremental work after elastic recovery has already been accounted for. Only these updates suppress the visual time blend.

### Evidence and bounds

* Run `godot --headless --path . --fixed-fps 60 --script tests/anka_impact7.gd`. It checks a 1 mm width sweep, saved grid state, two mirrored quarter strikes, a frontal barrier, a rotated S90 and a compound obstacle. The pulse is limited to upright single-shape static targets above 4 m/s with the normal close to the front axis. Compound buildings, direct car pairs, sides, roofs and loose objects still use rigid-body contacts. A sufficiently narrow object between probes can miss the pulse and still meet Jolt.
* The full wall probe uses the 2,163.5 kg test mass, a free roll from a 10 m origin and a 57.394 km/h launch. The 60 Hz six-point weighted mean is 401 mm. The 120 and 240 Hz probes produced 402 and 403 mm. The 60 Hz car goes through four grid updates. The six positions use the sampling convention in `tests/anka_wrecks.gd`. [NCAP 11288](https://nrd-static.nhtsa.dot.gov/reports/vehdb/v10000/v11200/v11288R001.pdf#page=26) gives a 409 mm mean for a 2020 vehicle, used to calibrate the 2025 asset. Its 65.1 ms separation measurement and rear sensor velocity change are distinct from our chassis velocity samples.
* Offsets use the [IIHS 2021 protocol VII](https://www.iihs.org/media/ec54a7ea-1a1d-4fb2-8fc3-b2e018db2082/Ztykhw/Ratings/Protocols/current/small_overlap_test_protocol.pdf#page=5) as a geometry reference. Inward load spread, rail width, the 0.85 m end stop, unload time and belt response are estimates. The J.S. Held study cited above began with 2,072 cases. Table 1 reports stiffness after filtering to 1,944 tests.
* Moving toward a support adds up to 13 base ray queries a tick, with up to 10 more to refine an active hit. Each plastic increment updates damage, including skin and mesh, so the previous one-shot timing is not a bound for this path. Keep this mode for nearby vehicles. The [Drake contact notes](https://drake.mit.edu/doxygen_cxx/group__compliant__contact.html) and [CrashVector contact validation](https://github.com/ArrowSK/crashvector/blob/main/docs/M19_CONTACT_FIDELITY_VALIDATION.md) are references only. Atum keeps its own Jolt integration, assets and damage format.

### Live mirror glass

A camera with the default visibility mask already sees all panes. A custom mask for the driver should include `Surroundings.MIRROR` (layer 19). Leave this bit off mirror cameras and car reflection probes. While inside, each live pane moves to this layer. On exit it recovers its original material and layers. This prevents sampling a render target while drawing into it, including during a simultaneous mirror refresh on a camera cut.
