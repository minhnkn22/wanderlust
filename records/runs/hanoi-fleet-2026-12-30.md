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
