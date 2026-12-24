# Native Malibu Pacific · 19 December 2026

Local component test for Godot 4.7.2 Forward+ on macOS. The browser game and its assets stay unchanged. Full-scene comparisons and play testing belong to the assembled Malibu One project. Visual and gameplay parity remain unproven.

## Integration

From the repository root with Node 24, run `node godot/pacific.mjs "$PROJECT/data"`. Package the resulting `data/pacific.bin` and copy `godot/malibu/pacific.gd` and `godot/malibu/pacific_sound.gd` together into the project. Include the binary in the export filter. Keep generated fixtures outside Git.

Add a Pacific instance as a child of the untransformed scene root, call `setup()` once after entering the tree, then `update_world(camera, hour, rain)` each process frame. The node supplies the WorldEnvironment and sunlight. Use the current Camera3D, local solar hour and rain from 0 to 1. A far plane of 1 km or more gives the surface room to fade into the sky. Override `data_path` before setup for a different fixture location. Call `set_muted(true)` to stop just the four environment streams. Muting before setup works too. Unmuting starts the loops with a gain ramp.

## What carries over

- The [adapter](../godot/pacific.mjs) uses Node's zlib for the existing signed tide raster and four-band skyline. It rebuilds the 4 m triangular bed from [tide.js](../src/tide.js), imports the production [wave functions](../src/swell.js), samples the [road](../src/drivePath.js) and regional [water profile](../src/builder/pacificWater.json) every 100 m along the horizon survey, and packs the existing WebPs unchanged. The pack uses a PAC1 signature followed by little-endian length-prefixed chunks. It contains metadata, two shader sources, three rasters and seven images in load order.
- The browser shader modules also create Three textures on import. The adapter reads bounded GLSL sections directly from [breakers](../src/breakers.js), [panorama](../src/panorama.js), [sky](../src/coastSky.js), [weather](../src/weather.js), tide and [environment](../src/environment.js). Missing boundaries or JS interpolation in extracted sections stop the bake. Recheck the adapter after editing those templates. This retains the actual swash, shoaling, broken foam, caustics, depth absorption, solar glitter, moon path and analytical pier shadow. A stock flat water plane or sky alone lacks this survey and motion. No new plug-in, third-party data, hosted dependency or download. See [Pacific water review](../lab/oceanReview.md), [engine lab](../lab/engines/README.md) and [source and license notices](../DATA.md#pacific-light) for the existing surveys, CC0 panoramas and sand, and original spindrift.
- [Pacific](../godot/malibu/pacific.gd) adds (−15000, 0, −3000) m to native positions for survey lookup. Y points up, the highway is at 0 m and the local sea datum is −5.2 m ([sea.gd](../godot/malibu/sea.gd), −2.4 m until the coast had its [real heights](godot-coast-heights.md)). A camera-centred 352 × 352 cell mesh has 0.5 m spacing within 30 m along either axis, then widens toward the horizon. It draws 247,808 water triangles. Rain adds 1,850 moving segments. Sky reflection updates follow hour, weather and estimated highway station. The light uses the equinox arc, elevation-dependent extinction and surveyed ridge mask. Four shadow splits, fog, ambient fill, SSAO, glow and ACES replace the browser film treatment.
- [Sound](../godot/malibu/pacific_sound.gd) synthesizes four seeded 22.05 kHz mono loops, 661,500 bytes of PCM in total. The tide gradient steers spatial wash, breakers and foam. Offshore the deeper sounds move below the listener while foam turns back toward land. Gain follows the delayed wave phase and group in [surfMix](../src/swell.js). Wind remains centred. The mixer uses no system volume controls.

## Checks

Run `node shoreline.test.mjs`, `node lab/ocean.test.mjs` and `node lab/spatialSound.mjs` with the repository dependencies. All passed locally, covering 648,000 clearance cases, 27 regional profiles, tide pan and browser mixer controls. The checkout lacked Three locally, so the spatial test and raster comparison resolved the existing installation in the parent checkout. The Pacific bake itself needs only Node and tracked inputs.

Two final bakes matched at 3,965,062 bytes, SHA-256 `99981b8367aaa87c07ad6c1753506601f66442c8896b9d51728b4730aecdf0c3`. The decompressed survey and ridge bytes matched the inputs, and all 763,491 bed bytes matched the browser beachMap. A temporary headless Godot scene loaded both shaders and exercised Carbon Beach, Malibu Pier and an inland point at 11, 17.5 and 22 hours, including rain. Signed distances at the first two eyes were −4.29954 m and −0.48002 m, within 0.001 m of the browser sampler.

To repeat the native smoke check, save this temporary script as `check.gd` alongside both scripts in a disposable Godot project with the generated data folder. Run `godot --headless --path "$PROJECT" --script check.gd --quit-after 60` and check for script or shader errors.

```gdscript
extends SceneTree

func _initialize():
    call_deferred("run")

func run():
    var sea = preload("pacific.gd").new()
    var cam = Camera3D.new()
    root.add_child(sea)
    root.add_child(cam)
    sea.set_muted(true)
    sea.setup()
    for point in [Vector3(980.305, -0.015, 12.837), Vector3(-1260.004, 1.67, 106.523), Vector3(0, 1.7, -128)]:
        cam.position = point
        await process_frame
        for weather in [Vector2(11, 0), Vector2(17.5, 0), Vector2(22, 1)]:
            sea.update_world(cam, weather.x, weather.y)
            assert(sea.sun.visible == (weather.y == 0))
            assert(sea.drops.visible == (weather.y > 0))
        print(sea.sound.distance_at(point.x - 15000, point.z - 3000))
    assert(sea.sound.get_child_count() == 4)
    for mute in [true, false, true]:
        sea.set_muted(mute)
        await physics_frame
        for ch in sea.sound.get_children():
            assert(ch.playing != mute)
    for i in 6:
        await process_frame
    quit()
```

A separate temporary AudioEffectCapture on the dummy driver measured the surf with the camera facing west and east at Carbon. Left/right RMS changed from 0.00866/0.00613 to 0.00585/0.00826. Both channels measured zero after mute and resumed above zero. The initial pause-on-start approach let spatial players start later on the physics frame. Stopping and restarting fixed that test.

One short Metal 4.0 run on Apple M2 rendered seven 720 × 405 views at 54° with the generated bed and a temporary sand material. It used the [Carbon and pier camera records](../records/runs/malibu-shore/after/views.json), open water, rain and moonlight. A 64 × 48 patch at (249, 229) changed by 34.45 mean absolute RGB levels between 2.0 and 4.6 seconds at Carbon. The dry patch at (500, 260) stayed unchanged. Sunset showed a warm path and night showed the moon aligned with its reflection. The isolated dry sand had a hard edge and grazing-light shadow speckling. Final shadow bias and anisotropic ripple filtering were adjusted after that run and checked headlessly. Verify them with the assembled terrain.

## Limits

The test bed omits the exported ground material, props, pier geometry and vehicles. The ground owner controls the wet-sand band. This port lacks the browser terrain's shared backwash history, wader and boat inputs, cabin filtering, shelter detection and discrete pier impacts. The camera supplies the listener location and X estimates the nearest coastal station. Offshore sound exposure is inferred from the tide field. The mapped ocean clamps at the survey edge. Clouds, noise spectra, ridge tint, fill, native shadow settings and exposure are artistic approximations. No subjective listening, hardware frame-rate benchmark, full regression, production build, release or parity sign-off was performed in this component check.
