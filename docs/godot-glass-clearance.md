# Driver glass at the B-pillar

> Describes the car used until 23 December 2026. The one that replaced it is in [godot-car.md](godot-car.md). The scripts named below are in Git history.

20 December 2026 · Local checkpoint on 73644b4 with the 02d517f MalibuOne cache. Headless checks passed. Full-scene Metal comparison and integration remain with the coordinator.

## What changed

In the [closed shop view](../records/runs/engines/cabin-rain/shop-Driver-on.webp) the water and tint end together, leaving a clear vertical strip. The [Model Y shell](../src/modelY.js#L284) has a different post from the [detailed interior](../src/trim.js#L109). In the generated door mesh the trailing edge spans z = 0.211–0.269 m. The front of the interior pillar is at z = 0.3505 m. Positive z points aft.

[Scenery](../godot/malibu/scenery.gd#L237) keeps all 168 door triangles and fits one extra column of six quads on the cabin copy. Its seven new vertices follow the side pane dimensions and tilt from [trim.js](../src/trim.js#L175), ending inside the post at z = 0.425 m. This is an inferred fit. The 0.19 m selection threshold lies between the last two columns in this cache. Recheck the seven distinct edge positions after a vehicle rebake. An unrecognized edge keeps the old mesh. There is no cache migration, added node, new material, external asset or dependency. The four runtime sources grew from 21,242 to 23,322 bytes. Each visible layer gains 12 triangles.

The [cabin tint](../godot/malibu/window.gdshader) and [rain](https://github.com/minhnkn22/wanderlust/blob/aefa1c1/godot/malibu/windshield.gdshader) use the same fitted mesh, car-space coordinates and [moving edge](../godot/malibu/window_edge.gdshaderinc). The drop stays at 0.722 m. The exterior hinge and door mesh are unchanged. A constant 1.22 depth multiplier is insufficient at the upper rear of the window when the camera turns. At vertices aft of the car origin, the depth test now reaches at least the outer face of the tilted pillar, approximated by x = −0.98 m. The forward vertices retain the original multiplier. The tint scales homogeneous eye w so the projection and perspective interpolation of the moving rim match the rain layer. Rain uses the interpolated reciprocal multiplier plus its original 8 cm margin. Nearby scenery can still suppress the effect.

## Headless evidence

The [geometry check](../godot/tests/glass_clearance.gd) imports the actual cockpit and vehicle, skips texture decoding and casts rays through 1280 × 720 pixel centres at yaw 1.52 and pitch 0.08. In columns 300–529 it subtracts all opaque cabin triangles and the entire original glass silhouette. The remaining 67,728 rays missed the old pane. All hit the fitted pane below the closed edge. With the fit alone, 4,494 rays would put the tint in front of trim. The new depth calculation reduced that count to zero. The [run](../records/runs/engines/glass-clearance/headless.log) also checked both layers on each tick of a reversal and a full open/close cycle at both stops.

| Pose | Newly exposed glass pixels | Bounding box, right and bottom exclusive |
| --- | ---: | --- |
| [Closed](../records/runs/engines/glass-clearance/glass-closed.png) | 67,728 | 360, 38, 501, 678 |
| [Lowering after 19 ticks](../records/runs/engines/glass-clearance/glass-half.png) | 21,498 | 393, 423, 492, 678 |
| [Raising after 19 ticks](../records/runs/engines/glass-clearance/glass-raising.png) | 20,543 | 393, 432, 492, 678 |

White pixels are the newly exposed glass only. For the matching cabin rain test use glass-closed.png for Driver and closed, glass-half.png for half, at shop, pier and night. Its original x ≥ 465 bound excludes part of the verified glass. Keep all other checks and exclude only the mask from the out-of-bounds count. Regenerate masks when changing the pose, resolution or car.

## Serial reproduction

Set BASE to the untouched generated project and GODOT to the editor. These commands use a private profile and output folder. Run the Metal step only on the coordinator's isolated lane.

```sh
set -e
W=$(mktemp -d /tmp/GlassClearance.XXXXXXXX)
P="$W/MalibuOne"
cp -cR "$BASE" "$P"
mkdir "$W/views"
sed -i '' "s|^config/custom_user_dir_name=.*|config/custom_user_dir_name=\"$(basename "$W")\"|" "$P/project.godot"
cp godot/malibu/{scenery.gd,window.gdshader,window_edge.gdshaderinc,windshield.gdshader} "$P/"
"$GODOT" --headless --path "$P" --script "$PWD/godot/tests/glass_clearance.gd" -- --capture-trial "$W/views"
"$GODOT" --path "$P" --audio-driver Dummy --rendering-driver metal \
  --script "$PWD/godot/tests/glass_clearance_views.gd" --quit-after 1000 -- --capture-trial "$W/views"
python3 godot/tests/glass_clearance.py "$W/views"
```

The [capture](../godot/tests/glass_clearance_views.gd) uses the normal scene at Moonbucks and the pier at 11:00 and 21:00. At closed, lowering, open, raising and reclosed it holds the scene fixed while switching between the original door geometry with current shaders, no driver layers, fitted tint and fitted tint plus water. The [pixel test](../godot/tests/glass_clearance.py) compares the forward mirror, requires tint and rain on the new glass, checks trim and air left of x = 465 with a one-pixel silhouette allowance for MSAA, and checks the entire open frame. The capture script passed Godot's headless syntax check. Synthetic masks exercised the checker and a 100-pixel pillar spill failed as expected. Actual shader compilation, pixel counts, appearance and render cost still require Metal. No browser, player profile, package or release operation was used here.

## Assembly checkpoint

The [coordinator projection](../records/runs/engines/visual-parity/window-clearance/geometry.log) regenerated all three masks byte for byte on the 02d517f fixture. The native runner now checks the projection on each suite run. Applying the extended rain bounds to the old scene captures still passed. A synthetic 10 × 10 spill on the pillar counted as 100 disallowed pixels for Driver, closed and half, while the verified exposed area alone counted as zero. Both drivers retained the cabin through all eight [headless withdrawal cases](../records/runs/engines/visual-parity/window-clearance/withdraw.log). These checks precede the inward camera change and do not establish the final rendered boundary.

## Isolated Metal check

Ran the [paired frame checks](../records/runs/engines/visual-parity/window-clearance/glass-only.json) on the c9d6259 pane with the previous camera before combining the lean revision. All 20 poses passed. The sampled forward mirror had zero changed pixels, and the tested strip had no tint or rain spill beyond the one-pixel MSAA fringe. The four open-window comparisons had no visible difference. The old [door edge](../records/runs/engines/visual-parity/window-clearance/shop-11-closed-door.webp) left a vertical band beside the pillar. The [fitted pane](../records/runs/engines/visual-parity/window-clearance/shop-11-closed-on.webp) carries rain through that band and clears it at [full opening](../records/runs/engines/visual-parity/window-clearance/shop-11-open-on.webp). Measurements use lossless source frames before WebP encoding.

## Combined window check at 4d6fdc8

Metal checks passed with the revised inward camera boxes and a one-pixel MSAA fringe around the projected new glass only. Independent review confirmed a painted pillar patch still fails. Steep downward exits can expose the collar briefly. The signed Mac comparison passed the rendered drive.
