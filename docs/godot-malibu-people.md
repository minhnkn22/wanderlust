# Malibu One native people · 19 December 2026

Materials, tangents and aprons changed on 23 December. See [skin, hair, eyes and aprons](godot-people-look.md).

Local implementation checkpoint for the native port on the assigned Malibu
base `95a07e9`. Gameplay and rendered visual parity remain open. The
worktree and origin/main diverged, so the engine comparison at
`22c3e14:lab/engines/bake.js:235` was read directly from Git. No browser
source, dependency, save format or project settings changed.

## Asset and motion inventory

- [The asset register](../ASSETS.md#microsoft-rocketbox-avatars) and
  [production manifest](../src/data/rocketbox.json) identify the original
  [Microsoft Rocketbox commit](https://github.com/microsoft/Microsoft-Rocketbox/tree/0943055db6ec570bcef9f2c8b41c9e5467c808f9).
  The exporter copies the [MIT notice](../src/assets/rocketbox/LICENSE.md)
  with the generated files. Retain it in distributions. Existing GLBs and
  WebPs include the game's repainted pf and pm variants, head and body normals,
  hair cutouts and staff masks. No new external assets or packages.
- [cast.js](../src/cast.js) supplies the avatar templates, captured idle, walk,
  run and seated poses, calibrated travel and two-bone leg correction.
  [rocketboxLab.js](../src/rocketboxLab.js) shows how the game exercises the
  two players, drinks, staff and seating. [hold.js](../src/hold.js) solves the
  real arm and fingers. [cabinBody.js](../src/cabinBody.js) fits the same
  avatars to the Juniper wheel, pedals and driver eye. [refreshments.js](../src/refreshments.js)
  supplies the cup. The standalone Node process adapts Vite asset URLs,
  identity, texture loading and the canvas label only for this export.
- [people.mjs](../godot/people.mjs) bakes the local bone transforms with
  Three's existing GLTFExporter. [people.gd](../godot/malibu/people.gd) uses
  Godot's GLTFDocument, Skeleton3D, AnimationPlayer and StandardMaterial3D.
  The GLBs and unchanged WebPs carry a .bin suffix for direct runtime loading.
  Preserve immutable tracks so changing pose restores the cupholder and
  wrist transforms. No JavaScript runtime, browser or network in the game.
- The content adapter follows [pier.js](../src/pier.js), [landingCafe.js](../src/landingCafe.js),
  [services.js](../src/services.js) and [Malibu](../src/builder/malibu.json).
  It transcribes the OSM pier tie points and authored lane, counter, guest,
  seat and pedal offsets. Shop position comes from the route sampler.
  One metre per unit, +Y up, subtract (-15000, 0, -3000) from route XYZ.
  The model faces +Z, rotated by π from the car's forward -Z. Distances
  drive gaits. Elapsed seconds drive the remaining loops.

## Integration and checks

Use Node 24 with the repo dependencies. From the root, run
`node godot/people.mjs "$project/data"`. Keep the resulting **people-**
files in that directory. Copy the runtime script beside the native main
scene. Add the node, call `setup(game)` once, then
`update_people(game, delta)` after the player and camera update. F6
toggles the two defaults in memory. E within 2.25 m of a pier local shows
their existing tip and pauses them to face the player when the game's
own action is empty. The game retains ownership of inventory and timing.

To repeat the isolated check with GODOT set to the executable, run

```sh
project=$(mktemp -d)
printf 'config_version=5\n' > "$project/project.godot"
node godot/people.mjs "$project/data"
cp godot/malibu/people.gd godot/tests/check_people.gd "$project/"
"$GODOT" --headless --path "$project" --script check_people.gd --quit-after 100
```

Require the final “Passed both drivers” line and no script errors. Godot can
exit successfully even on a script assertion when using a frame limit.

- Godot 4.7.2 headless on this Mac ran both defaults, F6, locomotion, carrying,
  bench and cabin poses, steering limits, first-person head visibility,
  sip and holder transitions, the eight moving locals, a conversation and
  both café groups. The two staff and two guests reuse production cast
  choices. Each player has 12 animations and three skinned meshes with 9,208
  triangles for pf or 7,588 for pm. A visible cup adds nine mesh instances.
- Repeated exports matched byte for byte. The final fixture contains seven
  distinct avatars, 46 files and 13,215,769 bytes. One local headless setup
  sample took 541 ms. The second player loads on first selection.
- Mid-sip cup rim to lip midpoint measured at most 0.125 mm on foot or
  seated. At 31 steering samples per player the source solver reported under
  0.001 mm of target error. The native test checks camera, cupholder and
  wrist proximity separately. An initial integrated CPU skin check found a
  seated toe 29.7 mm below the floor. Fitting the ankle from each shoe's
  skinned vertices brought both sampled seated soles within 0.001 mm of
  the local plane. These are sampled geometry checks.
- An isolated copy of the concurrent gameplay scripts and route compiler
  exercised presets 1–5 with each avatar and a complete sip in each preset.
  Focused Node runs passed for lab/rocketbox.test.mjs, lab/frames.mjs,
  lab/pierLayout.mjs and lab/vehiclePackage.mjs. The coordinator owns full
  regression, build, release and fixed-view comparison.

## Remaining differences

The seated fit uses the 0.43 m pier bench throughout. The cup uses a plain
green sleeve in place of canvas lettering. The staff use a tint layer over
the production apron mask. They idle at the counter. A pickup follows game
state with no handoff animation. Driving uses sampled steering and a separate
straight-wheel sip. Sipping on foot temporarily uses the idle or seated
body. Continuous body lean, shoulder checks, individual pedal pressure,
jump, door transfer, active surfing, detailed counter gestures, custom
characters and saving the selected avatar are outside this checkpoint.
NPC motion and dialogue are transient. Headless tests leave shader fidelity,
camera occlusion, duplicate unskinned accessories in the scenery export,
visible skin contact throughout motion and GPU performance unverified.
