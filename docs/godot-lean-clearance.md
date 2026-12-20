# Looking back through the open driver window

20 December 2026 · Native comparison from 73644b4, using the generated 02d517f project. [Original rainy pier](../records/runs/engines/cabin-rain/night-inward-on.webp) and [revised view](../records/runs/engines/lean-clearance/night-inward.webp) use the same car, weather, yaw −2.1 and pitch 0.1.

The first-person head and hair are separate from the Rocketbox shirt. Looking inward from the old outside camera exposed the open collar. The [camera](../godot/malibu/game.gd) now leads the turn with a fore/aft shift, then brings the eye over the shoulder. At the fixture above the eye moves from about (−1.106, 1.468, −0.030) to (−0.893, 1.469, −0.028) in vehicle metres. The outward road view stays at (−1.145, 1.425, 0.132).

The [browser seat turn](../src/cabinSystems.js) still applies at the wheel and on the sill. The native lean departs from the browser's outside offset and crossing dip. It follows a fitted arc through the existing [window poses](../godot/people.mjs) and pivots farther ahead of the collar as the driver looks down. Rearward travel is limited near the headrest. At steep inward pitch the eye comes back inside the opening. This is a shared first-person fit for the two current outfits. The rendered external eyes do not track the camera. The [animation player](../godot/malibu/people.gd), head visibility, limbs, grips, 4 cm near plane, 66° vertical field of view, controls and save format are unchanged.

On F, an inward or downward gaze follows the shoulder back, easing the pitch toward level before the existing exit shot. Freezing that camera while retracting the torso recreated the hole. The neutral outward camera still holds until the arm is in. The temporary look and starting reach live only during gameplay.

## Evidence

[Metal contact sheet](../records/runs/engines/lean-clearance/turns.webp) · Rows are Moonbucks at 11:00 then pier at 21:00, pf then pm at each stop. Columns show outward, turning down, inward, inward/down, then inward F withdrawal after cycling all cameras. All four sequences use rain.

- [Shirt test](../godot/tests/lean_clearance_skin.gd) failed on the original wet inward fixture. It welds coincident positions, identifies the open upper border in the seated mesh, applies the imported skin transforms and tests each point against the actual Godot camera. [Both avatars passed](../records/runs/engines/lean-clearance/skin.log), with 30 and 24 border points. At full lean each ran 121 yaws from −180° through +180°, 51 pitch inputs from −1.25 to +1.25 rad and three steering settings. Across 37,026 poses the largest 3° yaw and 0.05 rad pitch steps were 3.57 and 3.02 cm respectively. Both ends of the yaw wrap matched. At 60 Hz the 70-step inward J and F returns each stayed under 3.82 cm per step.
- [Window test](../records/runs/engines/lean-clearance/window.log) retained wheel and sill contact, saved lean, old saves, sip, re-entry and manual takeover. Mouse dx is subtracted, so the outside guard now checks yaw +2.5 with negative dx. Yaw −2.5 still runs with a separate inward position and direction check. [Neutral exits](../records/runs/engines/lean-clearance/window_exit.log) held the original camera for 35 and 70 frames.
- [Metal replay](../records/runs/engines/lean-clearance/lean_clearance.log) on M2 Forward+, 1280 × 720, 2× MSAA, Dummy audio. The 90-step simultaneous pitch and yaw turns peaked at 1.26 cm per step. The pf outward/inward views submitted 88/1,968 calls at the shop and 232/1,871 at the pier. The new path adds 1,734 bytes to game.gd and no assets, materials or render passes. These are different views of a frozen scene. No frame rate or general performance claim.
- The existing [rain fixture](../godot/tests/cabin_rain.py) failed the old shop inward box by 6,368 pixels because the roof now reaches the top of the frame. All three raw masks spanned (287, 0, 1280, 467), with 25,008, 25,102 and 20,246 changed pixels at shop, pier and night. A scratch copy with inward bounds (280, 0, 1280, 470), B-pillar (795, 310, 828, 418) and front headrest (990, 410, 1275, 585) passed the entire comparison at unchanged tolerances. Each new protected box, existing headliner and lower guard had zero changed pixels. The coordinator owns the fixture update and combined rerun with the separate pane changes.

Coverage is discrete. The sweep covers full lean. Only selected trajectories were tested during withdrawal. Looking steeply down and rearward while still near the seated pose can expose a collar edge. No guarantee of clearance for every triangle, intermediate pose, aspect ratio or future avatar.

## Repeat

Use an isolated generated copy as in [cabin rain](godot-cabin-rain.md#cost-and-reproduction) with a unique custom user directory. Set P, GODOT and OUT to that project, the 4.7.2 editor and an empty output directory. From the repository root run serially.

```sh
cp godot/malibu/game.gd "$P/"
"$GODOT" --path "$P" --headless --audio-driver Dummy \
  --script "$PWD/godot/tests/lean_clearance_skin.gd" -- --capture-trial "$OUT"
for test in lean_clearance window_exit cabin_rain; do
  "$GODOT" --path "$P" --audio-driver Dummy --rendering-driver metal \
    --script "$PWD/godot/tests/$test.gd" --quit-after 4000 -- --capture-trial "$OUT"
done
```

The [save test](../godot/tests/window.gd) requires writes to its per-process window slot. The local headless harness used capture isolation through setup, then enabled saves on that test instance after confirming autosave was disabled and the temporary slot selected. The test removes its slot. No browser, player profile, asset rebuild or package was used.
