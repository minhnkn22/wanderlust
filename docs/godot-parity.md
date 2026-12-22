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

## Reverse view · local comparison

The [native tailgate view](godot-parking.md) at ab80f37 passed manual selection, pedal control, mirrored projection, both steering directions, map restoration and idle camera checks at the café and pier. A stationary M2 sample showed higher reverse p95 at both locations. Low-light detail and moving performance need further comparison. The windshield application remains separately available.

### Next reverse check

The 20 December checks at 00:30 and 02:00 ICT confirmed the ab80f37 archive digest, extracted signature and 15 standard view records. The retained timings hold the car still. For the next comparison, use the same approach path in daylight and rain at night. Record first activation, frame intervals while backing, guide alignment against a fixed post and map restoration when driving forward. Use an isolated trip and keep both existing profiles untouched.

### Restart recovery

On 20 December at 03:30 ICT the mini had restarted. Reattached the existing external disk image at `/Volumes/My Book/AtumRelease57/build.sparseimage` using `hdiutil attach -nobrowse -noautoopen`. The volume mounted at `/Volumes/AtumRelease57`. In `Wanderlust-Malibu/Native-ab80f37`, the ZIP matched SHA256.txt, strict deep signature verification passed and the metrics contained 15 views. No new GPU run. The temporary Godot editor and /tmp/malibu-env were gone. The editor was subsequently restored as described below. The existing app is self-contained.

The private tailnet proxy on 8447 still targeted 127.0.0.1:4173 but had no listener. A session-scoped launchd job named `local.wanderlust.private-release` now serves the existing dist directory with Python http.server bound to loopback only. No login item or persistent startup configuration was added. Check the listener and volume again after logout or reboot. The private entry, icon, JavaScript and CSS matched local bytes. The origin and browser storage were unchanged.

### Reverse visibility

At 05:00 ICT on 20 December the existing browser entry and three linked assets still matched dist. The 4.7.2 [official editor archive](https://github.com/godotengine/godot-builds/releases/tag/4.7.2-stable) matched the release SHA-256 c58a24e31d720be9d62f60cb5627c4e695fb72f21b0cfe1bc9ccaa9a3b3ba63e. Strict signature verification passed. The binary reported 4.7.2.stable.official.ed1daf0bf. The editor now lives on the same volume as the template. Recreate the temporary shell settings after a reboot with these values.

```sh
export ROOT=/Volumes/AtumRelease57/Wanderlust-Malibu
export GODOT="$ROOT/tools/godot-4.7.2/Godot.app/Contents/MacOS/Godot"
export MAC_TEMPLATE="$ROOT/tools/macos.zip"
export MALIBU_CACHE="$ROOT/next-681828e/scenery"
```

The new comparison must include the browser's side mirror dip and return while the centre mirror stays level. Check the opt-out, both pedal directions, camera changes, pause and navigation restoration alongside the moving and low-light checks above. Keep the same display and mirror refresh budgets. The [combined measurements](godot-parking-motion.md) passed with remaining contrast and frame-pacing gaps.

## Offline cabin music

The [vision](../VISION.md) lets the driver choose music before leaving. Reuse the [browser score](../src/sound.js) and [transport](../src/media.js) for Sunset Keys and Night Drive. The native N key already controls traffic. Use Y for the two originals and Off, with music initially silent. Live streams, personal files and video remain separate gaps.

Check audible stereo output against note timing, switching, stop, transport pause, game pause, mute and volume. Confirm that traffic density, manual driving, assist, mirror tilt, reversing and trip snapshots remain independent. Check the display at Moonbucks and the pier, including night and reverse. Verify that neither navigation nor gear information is obscured. Measure package growth and frame cost. Do not write into either player profile during the checks. An assembled test with real playback must follow any visual rehearsal using a stand-in.
