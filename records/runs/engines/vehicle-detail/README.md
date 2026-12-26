# Cars at the far end of the lot

These are the meshes that Malibu requests beyond 90 m at the pier and 60 m along the highway, brought up to the same camera so that missing panels and wheels are easy to see. The Porsche loses much of its nose and doors in the first column. Check the windscreen, tyre contact and the continuous roof on each car. The Defender retains the roof bars together with their supports. Its mirrors and front guard still lose fine detail.

Godot 4.7.2, Vulkan Mobile on Mesa llvmpipe, 640 × 400, 23° vertical field of view. Both columns use the same camera, paint from the car's sheet, sun and exposure. Run the [fixed views](https://github.com/anka-ventures-labs/atum-world/blob/ea00cb9ab76209689ade460d715bc5963946662e/tests/anka_distant_views.gd) against the two engine revisions. The view here is `plain`. The script uses the engine's own instance and mesh loader. These are controlled renders. Driving past a parked car and timings on the target Mac still need review.

| Model and credits | 4bda8bc | ea00cb9 |
| --- | --- | --- |
| [Porsche 930](../../../../godot/vehicles/porsche_930/CREDITS.md) | ![Porsche 930 before](porsche_930-before.png) | ![Porsche 930 after](porsche_930-after.png) |
| [Model Y](../../../../godot/vehicles/model_y/CREDITS.md) | ![Model Y before](model_y-before.png) | ![Model Y after](model_y-after.png) |
| [Defender 110](../../../../godot/vehicles/defender_110/CREDITS.md) | ![Defender 110 before](defender_110-before.png) | ![Defender 110 after](defender_110-after.png) |
| [VW T1](../../../../godot/vehicles/vw_t1/CREDITS.md) | ![VW T1 before](vw_t1-before.png) | ![VW T1 after](vw_t1-after.png) |
| [Volvo S90](../../../../godot/vehicles/volvo_s90/CREDITS.md) | ![Volvo S90 before](volvo_s90-before.png) | ![Volvo S90 after](volvo_s90-after.png) |
| [Wrangler JK](../../../../godot/vehicles/wrangler_jk/CREDITS.md) | ![Wrangler JK before](wrangler_jk-before.png) | ![Wrangler JK after](wrangler_jk-after.png) |

For the earlier revision, use a copy of the linked script and replace its `var paint` line with the following. That loader does not store the sheet in `models`.

```gdscript
var paint := Color(JSON.parse_string(FileAccess.get_file_as_string(car.path_join("sheet.json"))).finishes.paint.pigment)
```

## Moving camera

Add `--approach` to the engine view command, after the output directory. At 960 × 384 the camera moves between 102 m and 6 m at 16 m/s. The six cars use the real car park loader on an empty plane. The OpenGL Compatibility pass exposed a window shader error only when whole cars came in. All six switched without shader errors after the fix. This is an offline render at 24 frames per second of scene time.

## Cost

One of each car totals 66,740 triangles for the middle distance, down from 68,812. The last level totals 12,205, down from 12,263. This keeps the per-model instancing and replaces a runtime simplification with a file on first use. The six new files total 870,356 bytes. The change across car meshes, including bodies and the separate cabin, adds 1,019,668 bytes to the engine pack. [Per-car counts and build settings](https://github.com/anka-ventures-labs/atum-world/blob/ea00cb9ab76209689ade460d715bc5963946662e/tools/vehicles/README.md).

## Sources

The Model Y is Atum World's own work. The other cars use these [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) models, rescaled, reworked and reduced for the engine. The links in the table give the changes and the original terms.

- ["FREE 1975 Porsche 911 (930) Turbo" by lionsharp (Lionsharp Studios)](https://sketchfab.com/3d-models/free-1975-porsche-911-930-turbo-8568d9d14a994b9cae59499f0dbed21e)
- ["Land Rover Defender 110" by meeww](https://sketchfab.com/3d-models/land-rover-defender-110-5773ec04488b46148816b5f7a9f3f44f)
- ["VW Van" by jesseroberts](https://sketchfab.com/3d-models/vw-van-718f8f0185bb4ce1b34242796b19418c)
- ["Volvo S90 Recharge (Free)" by lazercar](https://sketchfab.com/3d-models/volvo-s90-recharge-free-9462b07c10244fd4a28d86846dc9e3a9)
- ["Jeep Wrangler 3D Model" by Suyogmodak](https://sketchfab.com/3d-models/jeep-wrangler-3d-model-531f120594d946be8cd9d87b5095f856)

## Wheel finishes at walking distance

The matched cameras in [Atum World d0dbdf2](https://github.com/anka-ventures-labs/atum-world/tree/d0dbdf220f22be71f4ab5d768e8b2167b718548e/recipes/cars/model_y)
use the Model Y’s existing photographic measurements. Both columns show renders with the same light,
paint, camera and exposure on Godot 4.7.2 Compatibility at 960 × 768. Photo references, credits,
sampling code and the Mac timing command are in the linked recipe. These are engine renders for
the same sheet and materials pinned in both places.

| View | ea00cb9 | d0dbdf2 |
| --- | --- | --- |
| Front | ![Front before](model-y-103-before.png) | ![Front after](model-y-103-after.png) |
| Rear | ![Rear before](model-y-104-before.png) | ![Rear after](model-y-104-after.png) |

Front and rear tyre bands went from 26 and 24 to 68 and 66 on an 8-bit brightness scale.
The photographs measured 76 and 69. The spoke bands still read darker. Exposure and the reflected
surroundings differ from the photographs.
