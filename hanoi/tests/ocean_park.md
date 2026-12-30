# Checking Ocean Park 1

Start in `hanoi` with a complete build. [The build guide](../README.md) covers the
engine pin, dependencies and keyboard controls. Use the same renderer and quality
setting for both runs. Change nothing in `game/addons` or `atum` by hand.

## From the road to the water

Start in Sapphire and look up at S1.02. Count the balcony stacks and find the
gold line under the building number. Take the dashboard route to TechnoPark
and then the salt lagoon. Look for the breaks in the luminous strips, the
canopy's downlights and the star from across the lake. The holiday light
pattern is a fixed state. A daytime visit shows the entrance fins more clearly.

Walk along the posts and across a gap in the line. Each run stops a pedestrian
only where the cords are drawn. Check the timber tops and the ground at both
ends. Continue past the huts to the planted end of the lawn. The young palms
and the band of canna leaves have a separate photo study. Take a close look
at the beach groups and return from across the water.

At the primary school, check both gates, the board and the guard room, then
walk through the courtyard. The four pillars are solid and carry the deeper
part of the roof. Look at the supports around the young trees. Check the
kindergarten separately. The small building partly concealing its left side
remains in the map. In the villa districts, compare gates near a party wall
in Sao Biển with the outer gates on a pair of houses in Ngọc Trai. Shops on
the same streets need an open frontage.

## From the measured drawings to the built town

Run the following on the generated data. Keep the directional light tests
alongside the visual checks. A point in a map can be behind an occluding wall.

```sh
python3 tools/check_bay.py
python3 tools/check_lagoon.py
python3 tools/check_lawn.py
python3 tools/check_tower.py
python3 tools/check_court.py
python3 tools/check_gardens.py
python3 tests/school_fronts.py game/data
python3 tests/techno_points.py game/data/finish
python3 atum/tools/play/check.py tests/checks.json
```

Use `tools/counts.py` only after inspecting the changed areas. It records what
the next build should compare against. A count alone cannot detect a window
on the wrong wall, a shifted tree or a lamp shining through its own building.

## Matching the camera

```sh
python3 tools/beside.py views
mkdir -p build/after
godot --path game --audio-driver Dummy -- --capture "$PWD/build/after" all --middle --views "$PWD/build/beside.json"
python3 atum/tools/play/compare_views.py build/before build/after --match-camera
```

For the ten views from the December checkpoint, run
`python3 tools/beside.py checkpoint` and use `build/checkpoint.json`
in place of `build/beside.json` in both runs. Leave `ATUM_HUMANS`
unset. The last view checks the public visitors at the waterline.

For `build/before`, capture the same list in the earlier game. Supply the
same dimensions per view. If that game takes only a global size, split
the list by size and use `--size` on those runs. The registered views
include a portrait tower, tilted lenses and two different school photographs.
A global 16:9 output crops some of that evidence. The comparison reads the
actual camera axes, eye, frame dimensions, hour and field of view in each
folder's `metrics.json`. Keep the original camera records with the PNGs.

The [sources and rights](../CREDITS.md) point to the references. Keep any
permitted local copies in `private/beside`. The `photos` and `join` commands
in `tools/beside.py` help compare them locally. Neither the comparison sheet
nor source images belong in the game or repository. A fitted lens is an
estimate. Check the errors of individual features as well as their median.
The farther pair of pits in the second school view was left out of its camera
fit. The references for the houses identify a building type, with no known
street address. Room uses, plot boundaries and the exact date of landscaping
remain uncertain.

## Optional close characters

The ordinary build draws people from Atum's distributable standing and crowd
assets. The additional close models are read at runtime from a separately
authorised copy of the character library. Set `ATUM_HUMANS` to the absolute
parent of `library/looks.json` on that machine. A missing library or incomplete
outfit leaves the ordinary figure visible. No absolute folder is written into
the game. Leave the variable unset when making public captures.

```sh
env -u ATUM_HUMANS godot --headless --path game --script "$PWD/tests/shore_people.gd" -- --parts life --plain
godot --headless --path game --script "$PWD/tests/shore_people.gd" -- --parts life --dressed
```

The second command expects the complete external library. It checks both
views of each group, playback, orientation, one obstruction per person and
the return to the simpler mesh when the viewer leaves. Private resources
stay outside all public build and review folders.

## Drive the complete loop

From the built Hanoi directory, select the two stops in order and inspect
the traffic log. The camera changes at the named moments in the route.
The dashboard and traffic determine when the car arrives. Watch for
queues on Nguyễn Quý Trị. A stop at a junction can outlast a shot.

```sh
out=$(mktemp -d)
godot --path game --disable-vsync --fixed-fps 24 --audio-driver Dummy \
  --script "$PWD/tests/vehicle_route.gd" -- --capture "$out" \
  --plan "$PWD/tests/ocean.json" --middle --stills
```

Check both arrivals, zero bumps and zero stuck events in the log. Repeat in
another empty directory with `--night`. Use `--headless` before `--path` and
`--parts driving,life` after `--` for a simulation without pictures.
See [vehicle captures](vehicles.md) for the shorter run and movie option.
