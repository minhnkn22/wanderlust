# Hanoi vehicle checkpoint · 30 December 2026

Use matching `feat/fleet-fidelity` branches of Atum World and Wanderlust
for vehicle work. The `feat/ocean-park` pair also includes the local map
and visitors. Check the exact Atum revision in `hanoi/atum.lock.json`.
Place both clones side by side and follow the [Hanoi build guide](../../hanoi/README.md).
A branch tip may have advanced since the lock was made. From `hanoi`,
restore the missing binary assets and verify their hashes with

```sh
python3 engine.py fill ../../atum-world
python3 engine.py
```

The checked-in tools, assets and recipes in Atum are the source of truth.
For a new vehicle follow [the generator guide](../../hanoi/atum/tools/vehicles/PIPELINE.md).
Use a separate work directory for released models and previews. Never copy
a partially written bake over the playable assets.

## Verification record

Atum `fdb363a` and Wanderlust `f35fbe3` were tested in Godot 4.7.2 on Linux.
Reproduce the two 26-second runs with [the route script](../../hanoi/tests/vehicles.md).
Both used the Sapphire plan with the driver's destination set to the lagoon.
A short run checks the first junction. It does not reach the destination.

| Start | Frames simulated | Distance | Peak speed | Peak steer | Bumps | Stuck |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 09:42 | 624 | 144.57 m | 29.99 km/h | 24.59° | 0 | 0 |
| 19:39 | 624 | 91.19 m | 29.96 km/h | 24.60° | 0 | 0 |

The VF 7 driver could see 5.67% of the old left mirror. With the case
behind the glass, the packed assembly measured 99.93% left and 99.01%
right. The tyre cleared the liner by 17.3 mm at the tightest sampled
pose. The wipers missed no samples out of 10,530. Peak offset was 0.32 mm.
The middle and far copies have 11,999 and 2,500 triangles. All seven
stages reused their verified outputs on a second invocation.

The street sign and seat test reproduced the bad texture samples on the
earlier Vulkan scene. It passed with the corrected shader. Rendering used
a software driver. These runs do not establish a frame rate on a player’s
computer. The VF 6 still needs a review of rear outboard brake visibility.
The centre lamp alone cannot verify those separate surfaces.

## VF 7 through Sapphire

The Middle setting produced seven 960 × 540 frames on the day run.
The [trace](hanoi-fleet-2026-12-30/drive.jsonl) records the simulation
at 24 steps per second. A tree obscures part of the passenger view.
Godot reported seven texture handles still allocated on shutdown.

| Frame | Step | Street | km/h |
| --- | ---: | --- | ---: |
| [takeoff](hanoi-fleet-2026-12-30/00000.png) | 0 | Hải Đăng 5 | 0.00 |
| [turn](hanoi-fleet-2026-12-30/00001.png) | 132 | Hải Đăng 5 | 0.00 |
| [front](hanoi-fleet-2026-12-30/00002.png) | 258 | Hải Đăng 1 | 24.51 |
| [cabin](hanoi-fleet-2026-12-30/00003.png) | 348 | Hải Đăng 1 | 29.73 |
| [passenger](hanoi-fleet-2026-12-30/00004.png) | 408 | Hải Đăng 1 | 29.96 |
| [back](hanoi-fleet-2026-12-30/00005.png) | 492 | Hải Đăng 1 | 29.99 |
| [passing](hanoi-fleet-2026-12-30/00006.png) | 552 | Hải Đăng 1 | 29.79 |

## Installed fleet at Atum ddf6fa5

The [per-model results](hanoi-fleet-2026-12-30/fleet.csv) cover all 33
models, 104 packed meshes and 118 tyres. Run these in the Atum checkout
with the vehicle dependencies installed. The audit reads installed assets
and does not launch Blender.

```sh
python3 -m tools.vehicles.fleet --report /tmp/installed.json
python3 tests/vehicle_meshes.py
python3 -m tools.vehicles.arches assets/cars/* --report /tmp/arches.json
python3 -m tools.vehicles.outlines assets/cars/* assets/bikes/* --mid 18 --far 40
```

The earlier and final columns count audit findings and packed mesh bytes.
The largest contact shift at the two distances fell from 13.048 and 46.117 mm
to 1.463 and 1.367 mm. No tyre failed the rolling test and no wheel retained
an unintended light. Clearance covers 179 poses on four-wheel models,
capped at 25 mm. The outline columns add missing and extra silhouette
area at the worst of eight azimuths for each distance.

The bend test ran for 60 steps per model on Đường Tiên Dung, lane 1036,
starting 32 m in. Maximum per-step tread error was under 0.006 mm.
To repeat with all 33, make a separate copy of the built game. Copy
`vinfast_ecvan_taxi`, `defender_110`, `volvo_s90`, `wrangler_jk`,
`porsche_930` and `vw_t1` from Atum's `assets/cars` into that copy's
`assets/cars`. From the Hanoi folder, set GAME_COPY to the absolute path
of the copied game and run

```sh
models=$(tail -n +2 ../records/runs/hanoi-fleet-2026-12-30/fleet.csv | cut -d, -f1 | paste -sd, -)
godot --headless --path "$GAME_COPY" --script "$PWD/tests/vehicle_pass.gd" -- \
  --capture "$(mktemp -d)" "$models" --parts life --lane 1036 --at 32 --bend
```

Next inspect the VF 6 outer brake lights, the missing rack on the distant
Defender, the narrow silhouette discrepancy on the Porsche 930 and the
Honda Wave Alpha at 40 m. A headless steering run cannot judge paint,
lighting or the change in outline when the traffic mesh switches.

Both short Sapphire drives were repeated headlessly after pinning ddf6fa5.
Distance, peak speed and steering matched the table above. Both runs ended
with zero bumps and zero stuck events. The seven pictures above came from
the earlier graphical run. The 33-model bend test used the final assets.
