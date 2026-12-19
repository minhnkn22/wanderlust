# Malibu One · Acceptance checks

Compare each candidate to the [first native package](../records/runs/engines/malibu/README.md) at 0eacabf and to the Three.js source. Keep the comparison app, browser release and both sets of saves separate. Give the candidate its own output directory. Do not use the retained app as a build directory.

| Area | Baseline gap | Acceptance evidence |
| --- | --- | --- |
| Surf | Wet edge differs from the browser | Repeat Carbon and pier camera poses, compare motion through a wave cycle and check dry sand and deck surfaces. Record geometry, shading and frame cost. |
| Passing | Fixed lanes | Compare both directions to the production controller, including safe merge and return, takeover, wet braking, traffic reactivation and a saved drive. |
| Coffee | Instant pickup | Verify visible contact during reach, set-down and release. Leave and return after paying. Check both characters and restore at each transaction boundary without a second charge or second drink. |

The three original checks passed the focused checks in the [second native comparison](../records/runs/engines/native-parity/README.md). This leaves the other [documented differences](../godot/README.md) open.

## Driver controls · 19 December

[Boarding](godot-boarding.md) is in the third comparison. [Window contact](godot-window.md) is packaged pending review. For the next candidate compare the native sweep with src/cabinSystems.js across dry, wet, intermittent and parked states. Check clearance, side glass, lean, coffee, manual takeover, pause and existing saves together. Preserve the browser and previous native app.
