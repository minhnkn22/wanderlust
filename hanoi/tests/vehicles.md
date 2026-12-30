# A vehicle on the road

Both checks use Hanoi's main scene logic, the built town, traffic, real vehicles and a fixed 24 steps per second.
They use the game's capture path, which skips saving, loading and player input. They never change the normal traffic mix.
Start in `hanoi/` with a built copy and Godot 4.7.2.

## Check motion without a graphics device

```sh
python3 engine.py
python3 atum/tools/play/check.py tests/checks.json --only vehicle_pass
python3 atum/tools/play/check.py tests/checks.json --only vehicle_route
```

The first test runs one of each installed traffic model and the Model Y fallback along the bend of
Đường Tiên Dung, lane 1036, 32 m in. Each has 60 steps to travel and steer. A detailed car, driver or
bike and rider must stay visible. The forward movement of the chassis, track, wheelbase, steering
angle and rolling radius predict how far each wheel should have rotated. The maximum difference
allowed per step is 0.3 mm of tread. The check reads rotation from each visible wheel mesh after cancelling the body's motion
and the steering axis. It compares that with the spin accumulator and the distance travelled.
It detects a frozen or backwards wheel even if the speedometer is correct. The tyre's shape
over a complete turn is checked separately in Atum World. These tests do not measure skidding.
If the town network changes, verify the named streets and lane numbers again.

The second test asks the VF 7's dash to drive to Salt lagoon beach from Sapphire. Day and night each
run for 26 seconds in ordinary game traffic. The first bend must be taken under the game's control,
without a bump or rescue, with a driver visible from outside and hidden from the driver's seat.
We check the low beam in both runs. This covers the start of the trip. The longer `places` tests
check complete journeys. These tests do not ask for or change a player's save.

## Record a matching pair

Run the same command from each built copy with different empty output directories. The checks
above use separate temporary copies. For a picture, keep the original assets and the rebuilt
assets in separate game folders. Keep the same ordered ID list for the same colours, plates and traffic.

```sh
out=$(mktemp -d)
godot --path game --disable-vsync --fixed-fps 24 --audio-driver Dummy \
  --script "$PWD/tests/vehicle_pass.gd" -- --capture "$out" vinfast_vf3,vinfast_vf7,toyota_vios \
  --parts finish,ground,landmarks,furniture,life --size 1280x720 --middle
```

Run once with `--middle` and once without it. Leave out the list of IDs to take every installed traffic
vehicle and the backup. For a previous copy without traffic drivers, give the script `--previous` only
for the earlier run. Additional cars can be brought into a separate comparison copy, then requested by
folder name. They are selected for this test alone. Missing models fail the run.

The camera follows a single ordinary traffic vehicle along Đường Hải Đăng, lane 804, 39 m in,
at 09:42. Generated through traffic is paused here for a clear view. Pedestrians, parked cars and the
bus service may still cross the frame. Set `--lane 1036 --at 32 --bend` for the curved check.
The default draws the front quarter, side and rear quarter at steps 0, 30 and 59. Add `--movie` to save
every step. `pass.jsonl` records all of them, including pose, camera, paint, steering, wheel turns and
occupancy. Match these records before judging the panels. The test draws the near model. It does not
force a distant traffic copy to steer.

## Record the player's drive

```sh
out=$(mktemp -d)
godot --path game --disable-vsync --fixed-fps 24 --audio-driver Dummy \
  --script "$PWD/tests/vehicle_route.gd" -- --capture "$out" --plan "$PWD/tests/sapphire.json" --middle
```

Use `--night` for 19:39. Use `--movie` for every frame of the selected shots or
`--stills` for the first frame of each shot. Both keep the full simulation log. The plan sets image
size, game time, and start and end times in seconds for each camera. A seat uses the game's camera.
An offset in metres follows the car or stays by the street when `fixed` is true. Only the camera
is scripted. `drive.jsonl` includes the whole trip window, even the gaps between shots.
A saved clip can be encoded at 24 fps from `%05d.png` in frame order. Check the visible result
at driving speed, including moving highlights, contact, rider poses and any obstructions. Elapsed
render time on a software graphics device is not the frame rate of the game on a player's computer.

Use `python3 tests/vehicle_frames.py "$out" --against "$original"` with Pillow to check the saved
pictures and log. Add `--movie` if the current pass has all 60 frames. The original should have the
three matching stills. The check catches an incomplete run, a mismatched camera, weather, time, paint, quality or
image size, blank pictures and large black silhouettes in daylight. It will not catch every small
reflection error. Inspect the side windows, painted faces and windscreen by eye too.

For a long run, split both sets at the same vehicle and start each group in a fresh game process.
The traffic controller assigns drivers and spacing by arrival order. Restarting partway down one
list alone can change the subject's speed and rider. Check each pair with `--against` before joining
files in the same order. Time advances in 1/24 s steps even when only three images are saved.

For a partial pass, keep the original log in a separate folder. Copy the completed PNGs to a new
empty output folder. Use that folder for `--capture`, pass `--resume /absolute/path/to/previous/pass.jsonl`
and leave the other arguments, game, test, rendering device and assets unchanged. The same vehicles
will travel again from the start. A frame with an existing picture and an identical log entry costs
only the simulation. A missing frame is drawn. A change of recorded state stops the pass. The log
does not identify every mesh, shader or texture, so start a fresh pass after any edit. Check the new
set with `vehicle_frames.py` and inspect the join for a lighting discontinuity.
