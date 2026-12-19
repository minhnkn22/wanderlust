# Malibu One · Acceptance checks

Compare each candidate to the [first native package](../records/runs/engines/malibu/README.md) at 0eacabf and to the Three.js source. Keep the comparison app, browser release and both sets of saves separate. Give the candidate its own output directory. Do not use the retained app as a build directory.

| Area | Baseline gap | Acceptance evidence |
| --- | --- | --- |
| Surf | Wet edge differs from the browser | Repeat Carbon and pier camera poses, compare motion through a wave cycle and check dry sand and deck surfaces. Record geometry, shading and frame cost. |
| Passing | Fixed lanes | Compare both directions to the production controller, including safe merge and return, takeover, wet braking, traffic reactivation and a saved drive. |
| Coffee | Instant pickup | Verify visible contact during reach, set-down and release. Leave and return after paying. Check both characters and restore at each transaction boundary without a second charge or second drink. |

The three original checks passed the focused checks in the [second native comparison](../records/runs/engines/native-parity/README.md). This leaves the other [documented differences](../godot/README.md) open.

## Driver controls · 19 December

[Boarding](godot-boarding.md), [window contact](godot-window.md) and [windshield rain](godot-wipers.md) are packaged in the latest local comparison at fbb6987. The runtime passed independent review and a packaged launch. Pauses, arm contact, glass refraction and exterior blade animation remain open.

## Reverse view · in progress

Use the browser [tailgate camera](../src/parkingCamera.js) and shared vehicle optics as reference. Check reverse entry from rest, steering in both directions, a visible rear object on the correct side and the return to navigation. Retain speed and gear. Verify at the café and pier, and confirm that driving forward incurs no extra camera draws. Keep earlier native and browser saves independent. Record matched images and render cost before accepting the feature.
