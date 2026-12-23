# Vehicle Lab · Juniper exterior

This is the browser game's car. The native game's is measured from photographs and lives in [godot/vehicles/model_y](../../godot/vehicles/model_y/README.md), pinned from Atum World.

Use the [reference file](reference.html) for comparison and source links. Our test subject is a US refreshed five-seat Model Y Performance with left-hand drive. This is original fitted game geometry, separate from the official publications. The existing cockpit master in juniper.blend remains the fascia and rim study. FormDrive demonstrated grouping by hinge, part and vehicle. No FormDrive code, third-party mesh or manufacturer images were imported.

## Calibration

The JSON package supplements the wheel, fascia and display with a versioned body specification. Local coordinates are metres with the origin on the ground halfway between axles. +X points right, +Y up and −Z forward. Each axle row gives track in metres, tyre section in millimetres, aspect ratio in percent and rim in inches. Wheel radius uses the unloaded nominal tyre formula. The game applies a separate 4 mm vehicle lift. Weight, tyre deformation, steering geometry, slip and suspension still involve estimates.

[Tesla's US manual](https://www.tesla.com/ownersmanual/modely/en_us/GUID-1E76B638-7B12-4D9A-8767-94B7F1E92A0E.html) informs the wheelbase, staggered axles, tyre sizes, extended mirror width and overhang targets. The arch profiles, taper, lens shapes, port offset, hinge angles, 14 mm glass movement, pull grip, door timings, speaker ribs and interior details are artistic fits. In particular the wheel-arch width, mirror optics and camera origins should be checked against measured geometry before reusing this rig for production photography. Neither the suspension nor the optical assembly has been instrumented on a real car.

A compatible alternative uses the same schema and a new metric rig profile. The package is passed to crossover, which creates the front hinges, panes, levers, charging door, wipers and wheel groups. Set the steering side, mirrors and camera, then test the exterior and cabin together. A different silhouette still needs original sheet metal. Supporting right-hand drive in the full boarding animation will also need a mirrored driver rig. Rear doors, liftgate and front trunk remain fixed. The socket takes its lead from the closest station pedestal, including a behind-the-bumper path when parked on the opposite side. There is no physics simulation of cable tension. The hand does not grip a live plug during insertion.

## Reproduction

From the repository root run the following checks.

```sh
node lab/vehiclePackage.mjs
node lab/hero.mjs
```

The first runs pure kinematic checks against two axle sets, both front doors and an alternate charging hinge. The second uses Chromium and a static Three.js RoomEnvironment to isolate the player car. Compare review/ with before/ using the same camera and lights. Side and boarding show door and wheel changes. Rain shows the blade position only. Charging uses a stand outside the frame. Reverse checks visibility of the rear lamps. These are synthetic comparison views. The tyre, blade and panel geometry, floor and contact shadows count toward render.json. Exclude live game reflections, traffic, terrain and UI from this comparison. No laptop frame rate was measured. The game generates meshes locally and loads no new binary car assets.

To produce an editable body with named pivots and separate front glass, specify a writable output path. The GLB and Blender scene are development artifacts. Neither is shipped in the game.

```sh
EXPORT_GLB=/tmp/Juniper.glb node lab/hero.mjs
blender -b -t 2 --python-exit-code 1 -P lab/vehicles/editable.py -- /tmp/Juniper.glb /tmp/Juniper.blend
```

The export carries material batches, original geometry, decals, groups and their neutral transforms. Three.js shader patches and procedural animation logic live in the game. Changes made in Blender require an explicit import or transfer back to the generator.

## First comparison

In the fixed side view, draw calls grew from 58 to 72 as panes, levers, port and wipers became separate parts. Triangles fell from 182,654 to 167,226 by reducing bevel subdivisions on small hardware. The connected charge lead raises that to 77 calls and 168,662 triangles. The measured closed scene bounds after fitting are 4.7962 m long by 2.1290 m across the mirrors, with the roof 1.6131 m above the chassis datum. The initial calibration exposed a 56 mm rear overhang error and a cable in front of the test camera. The second fit moved rear attachments with the panels and relocated the fixture stand. These bounds measure the overall model envelope and do not prove the local curves match a scan.
