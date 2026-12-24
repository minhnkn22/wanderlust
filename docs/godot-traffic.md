# Malibu One native passing

Local controller checkpoint against 0eacabf, 19 December 2026. The coordinator owns integration, release and review. No browser or route data changes.

## Source and scope

* [Traffic](../src/traffic.js#L46) and the [road adapter](../src/play.js#L4800) supply lane occupancy, signalling time, lateral motion, following distance, braking and the 210 m exit approach. [Journey](../src/journey.js#L176) supplies pure pursuit and emergency braking. [Vehicle checks](../vehicle.test.mjs#L64) supply the two-way manual pass and side-by-side exit cases.
* The [route compiler](../godot/route.mjs#L20) already imports both lane offsets and writes directional bend speeds. [Road](../godot/malibu/road.gd#L42) owns projection and poses. The existing Godot transforms, steering controller, traffic nodes and contact tests cover the required path. No new engine, navigation dependency, asset, download or conversion is needed.
* [Flow](../godot/malibu/flow.gd) orders each direction front to back without moving the saved slots. A fresh stream starts in the main lane. Positive station-frame X is inland. Both lane and goal are signed by direction. Target remains desired speed in m/s. Blink is relative to travel, −1 for a pass and +1 for a return. Each mover reserves the destination lane for the 0.78 s signal and the lane change, accounting for the player's physical offset while steering catches up. Heading and position move together.
* [Motor](../godot/malibu/motor.gd#L82) follows that lane, including steering preview and the traffic planner's urgent brake request. Changing destination during a pass keeps the car in its original traffic stream until there is a gap for the return and room for the existing 4.4 m radius turn. Turning immediately alongside a car 6 m ahead reproduced a rail strike during development.
* The game still cycles 0, 6 and 12 cars with the existing finite corridor and wrap. Reactivation checks the car, pedestrian and occupied node slots. A blocked entrance retries after it clears. Pedestrian yielding remains conservative and opposing traffic yields upstream of cross-road pullouts.

## Assembly

Integrated into the coordinator branch on 19 December. Starting assist clears the prior manoeuvre. Version 1 snapshots now include a copy of the driver's lane plan. Older snapshots default to no active plan and their traffic cars acquire the missing fields on placement. [The check runner](../godot/check.mjs) generates the traffic vectors alongside handling and runs the full approach matrix in a temporary project.

The cars themselves are [real ones since 23 December](#the-cars--23-december-2026). What follows describes their simple predecessors.

The native traffic body now receives the existing fleet surface ID and travel-relative side in its unused UV channel. [The shader](https://github.com/minhnkn22/wanderlust/blob/6352357/godot/malibu/fleet.gdshader) lights the corresponding indicator during the same 0.425 s of a 0.78 s cycle as src/fleet.js. The traffic cars share one material with separate instance parameters. A speed drop over 1.12 m/s² holds brake lights for 0.29 seconds. Rebuild the scenery cache before rendering. The old cache has no part IDs. [The lamp check](https://github.com/minhnkn22/wanderlust/blob/6352357/godot/tests/lamps.gd) compares four rear views without accessing player progress. The headless syntax and simulation checks passed. The [Metal lamp check](../records/runs/engines/shore/lamps.log) lit 1,074 left pixels and no right pixels for a left signal, 1,082 right pixels and no left pixels for a right signal, and both sides for braking. This checks the exported mesh in isolation. The [combined rendered drive](../records/runs/engines/shore/drive.log) reached the pier with 150 samples.

## Reproduction

Set `GODOT` to the 4.7.2 executable and `FIX` to the existing read-only release data directory. Use the integrated scripts. The temporary project and test-only save prefix isolate the real player profile.

```sh
stage=$(mktemp -d)
mkdir "$stage/data" "$stage/tests" "$stage/malibu"
printf '[application]\nconfig/name="Traffic test %s"\n' "$$" > "$stage/project.godot"
cp godot/malibu/*.gd "$stage/malibu/"
cp godot/tests/*.gd "$stage/tests/"
cp "$FIX"/route.json "$FIX"/beach* "$FIX"/people-* "$stage/data/"
node godot/tests/traffic.mjs "$stage/data/traffic.json"
node godot/tests/handling.mjs "$stage/data/handling.json"
"$GODOT" --headless --path "$stage" --script res://tests/traffic.gd -- --matrix
"$GODOT" --headless --path "$stage" --script res://tests/handling.gd
"$GODOT" --headless --path "$stage" --script res://tests/gameplay.gd
"$GODOT" --headless --path "$stage" --script res://tests/resume.gd -- write
"$GODOT" --headless --path "$stage" --script res://tests/resume.gd -- read
```

## Evidence and limits

* [Source vectors](../godot/tests/traffic.mjs) use production trafficStep and the compiled corridor's bend limits. [Native replay](../godot/tests/traffic.gd) compared 4,000 frames of a 31 m/s car overtaking a 16 m/s manual driver in both directions, dry and fully wet. Maximum absolute difference across relative station, speed, lane, goal, signal, steering and cap was below 1.5 × 10⁻⁹. Minimum longitudinal separation while sharing a lane was 37.875 m.
* In four separate physical assist runs, minimum shared-lane separation exceeded 59 m. Other cases exercise delayed signalling, a fast rear car, emergency braking, both exit orders, reversing destination during a pass, yields, all density settings, a blocked entrance, manual takeover, v1 load and exact state after replaying two seconds from a mid-pass save.
* All 80 approaches from preset 3 arrived across four stops, both initial headings, speeds of 0, 10, 20, 30 and 38 m/s and traffic off or full. The existing gameplay test passed, including the wet return, beach walk and both moving U-turns. All 954 manual handling comparisons passed with maximum absolute error below 0.000000973. Separate processes matched both automatic and manual saves.
* These are headless simulation checks. The native corridor still uses its own density, initial spacing and wrap. Visible turn lamps, sound, junction signals, single-lane ridge rules, the full California route, rendered performance and parity beyond the exercised scenarios remain unverified or outside this slice. The lane-change equations are hand-translated and need comparison again when the source changes.

## Pulling out · 23 December 2026

Leaving a bay or turning round, the assisted car used to set off at once. A car too near to stop still tried to, and the two ended abreast, each stopped for the other, with every later car queued behind them until the player took the wheel. In 300 random departures through traffic several times denser than the game's, 57 never got away.

The assisted car now waits until every car that could reach it has gone by or has room to stop. Cars too near to stop keep going, and those that do stop leave 4.5 m more for the swing of the turn. After the change 4 of 1,000 stuck in the same dense traffic, when a car was changing lanes as the turn finished. The longest wait was under 5 s. Touching any driving key still takes the wheel. `departures()` in the traffic test repeats 33 near misses and fails on the old code.

## Combined real-time sample

[One isolated drive](../records/runs/engines/shore/realtime.log) on M2 Metal with the new shoreline and traffic policy, before the café handoff. The ordinary game clock, HUD and traffic delivered 4,539 post-draw callbacks over 74.50 seconds, p95 19.22 ms, worst 59.47 ms and no gaps over 100 ms. The car stopped at station 17,697.45 m. Preloading took 7.24 s, and the OS measured 1.84 GB peak process footprint. The previous native edition followed a slower vehicle instead of passing. The trip times are not a direct renderer comparison. These measurements do not establish throughput on other machines.

## The cars · 23 December 2026

The twelve slots of `flow.gd` held one hand-made car in twelve colours. They now hold six real ones: the Model Y, a Volvo S90, a 1975 Porsche 911 Turbo, a Land Rover
Defender 110, a Volkswagen T1 bus and a two-door Jeep Wrangler. [malibu_traffic.json](../godot/regions/malibu_traffic.json) says which car in which colour has which slot. Which cars pass here is our
choice and not a count.

- The cars, their drawing and their recipes are Atum World's: `assets/cars`, `streets/fleet.gd` and `tools/vehicles/adopt.py`. Wheels roll and steer, bodies ride on springs, indicators, brake lamps,
  headlamps and tail lamps are the car's own, and older cars show no lamps by day.
- Authors shared the five under CC BY 4.0. Their names stand under the key list (`?`), in [DATA.md](../DATA.md) and, with every address, in NOTICES.txt beside the app in the ZIP. Pass both on together.
- Every car is within 5% of the published length, width and height of the real one.
- `flow.gd` still keeps one size for all, 4.80 by 2.04 m. Each body stands with its middle in that room, though its axles are not in the middle: a Defender's tail reaches 63 cm farther than its nose. The Volvo is
  5.00 m long and may overlap by 10 cm at each end when it is shoved. `road_cars` measures the drawn bodies and fails if one reaches farther.
- After loading a save or a long frame, a car drives on at its speed. Its wheels and brake lamps do not take the jump for driving.
- Each has its own number, drawn by Atum World's `plates.py` from [malibu_plates.json](../godot/regions/malibu_plates.json) in a pattern that California does not issue.
- Since 24 December [somebody drives each of them](#people-at-the-wheel--24-december-2026).

To add one: put it into Atum World as its [guide](https://github.com/anka-ventures-labs/atum-world/blob/main/tools/vehicles/README.md) says, name its folder in `godot/engine.mjs`, and give it a slot.

## People at the wheel · 24 December 2026

Nine people of Microsoft Rocketbox (MIT) drive the twelve cars. One sees them through the windscreen and the front windows, up to 80 m away. Their heads follow the bend and glance at the door mirror every
seven seconds. The rear windows of the Volvo, the Porsche and the Model Y stay dark, as tinted glass does.

- All of it is Atum World's: `assets/people/rocketbox`, `people/seated.gd`, `tools/people/seat.py` and the `driver` of `vehicles/car.gd`. Here only `malibu_traffic.json` says who drives what. Nobody drives who also
  walks about in Malibu, and nobody drives two cars in a row. `road_cars` checks both.
- With all twelve in view they cost [about 0.3 ms a frame or less](../records/runs/engines/drivers/README.md#cost) on the M2 mini, and 3 MB.
- They look the way people in traffic do, not like the cast: no blinking, no speech, and the hands keep still on the wheel.
- The notice that the MIT licence asks for is in NOTICES.txt.
