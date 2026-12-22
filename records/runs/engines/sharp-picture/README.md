# Sharp picture and MacBook package · 23 December 2026

[Feature notes](../../../../docs/godot-sharp-picture.md).

- before-after.webp: the player's own window on the MacBook Air, previous
  build stretched by the system on the left, this build on the right.
- cost.txt starts with historical medians by mode. Use the final eight
  rows for corrected means. full and full2 are two runs at full
  quality, eco2 is Economy. today is 1280 x 720, points 1280 x 832, the rest
  fill 2560 x 1664 at the share in their name. smooth is MetalFX spatial
  with 4x multisampling.
- seat-parts.txt: what each part of four views costs on the M2 mini, by
  lab/pace.gd. Parts overlap and don't add up. The pier lamp-shadow and
  multisampling estimates are unreliable due to large frame-time spikes.
- seat-trials.txt: mirror and cabin trials, same timer.

An earlier seat-parts.txt and seat-mirrors.webp (commit 24a8773) came from a
timer that sometimes counted two frames as one. They are withdrawn.

After the timer change, engine 6b0871d: clean build, native suite in three
shards, 116 npm checks, 15 standard views in full quality and Economy without
errors, and `anka_pace` on Metal. No packaged build, since nothing a player
runs has changed.

Clean build. Native suite: three shards exit 0. npm test: 116 of 116 checks
that need no browser. The 15 standard views on the mini differ by at most
0.16% from the people build (Carbon Beach, its usual repeat difference).

## Package

Malibu-M3.zip 0.3.1, with the café light, hidden window fix, people and this
work. SHA-256 773847fd739cf8e11a39e5ad91e0774c16668b57bcc4fc4d0c50bf0c80c5698b.
On the MacBook the signed app reports a 2560 x 1440 window, 3D at 0.5 and
MetalFX spatial. It drew the 15 standard views twice in full quality and
twice in Economy, all matching their recorded pixels, with no Metal fence
timeouts. The first of the four logged one unreadable shader cache header.
The launch before it had been killed while writing that throwaway profile's
cache, which is the likely cause. The other three logged no errors.

Installed as ~/Applications/Wanderlust · Malibu M3.app in place of 0.3.0,
which had no save. The M2 app still verifies and its save is untouched.

## Independent review · 23 December

Read the last eight rows of cost.txt for the corrected frame means. The
second numbers labelled p95 there and the p95 column in seat-parts.txt
used index 29 of 30 sorted frames. For a whole view that is the maximum.
For switched parts it is a difference of maxima. Nearest-rank p95 needs
index 28 and cannot be recovered from these summaries. The correction
does not change the means. The original CPU, draw call and triangle
averages also included warm-up and a sample from the preceding setting.
The updated tool collects those counters after each timed draw.

The local engine fix is b845931. Godot 4.7.2 on macOS uses the maximum
backing scale at launch for all screens. Fitting by each screen's scale
could open a half-sized window or quadruple the 3D work on a 1x monitor
beside a 2x one. The engine also avoids duplicate signal connections.
The candidate importer refused the unpublished commit. With the copied
regressions and the old pin, shards 1 and 3 passed and shard 2 stopped at
the tiny-window test. Re-pin and repeat the clean build before shipping.

- Standalone engine tests passed including character maps. Forward+ and
  Compatibility kept the original 1x window. Two Metal runs each produced
  36 draws in 36 steps and 36 node ticks for still, continuous and mixed
  texture churn. The forced-only control drew 72 times both runs.
- With the local addon copied into a disposable copy of the clean build
  and test sources, all three native shards exited 0. In full quality
  and Economy, all 15 views per tier passed pixel and landscape checks.
  These checks do not constitute verification of a published pin.
- The player window on the 1x mini was 1280 x 720, 3D scale 1, mode 0.
  Synthetic 1x, 1.5x and 2x inputs mapped to the same 1280 x 720 canvas,
  centre and relative motion. A manually enlarged MetalFX window was
  height-limited by the display. It could not simulate a Retina panel.
- The two driver runs agreed on 4,414 calls and 6.4 million triangles,
  but mean times of 24.0 and 33.5 ms on this shared machine preclude
  fresh performance conclusions.
- The non-browser npm checks passed 116 of 116. The export preflight
  accepted the staged files. Run `node godot/tests/mac_display.mjs` for
  six positive and negative fixtures. No new export, physical Retina
  test, multi-screen drag, minimize or fullscreen trial in this review.

## Published pin · 23 December

Atum World b845931 is published and pinned. Godot's own source confirms the
finding: `display_server_macos.mm` scales every window size and position by
`screen_get_max_scale()`.

- Clean build with `MAC_EXPORT=1`: the new settings guard passed on the staged
  project, and the export was signed. That zip is a build check only. It was
  not named, versioned or installed.
- Native suite: three shards exit 0, including the tiny-window test. The six
  guard fixtures and 116 of 116 npm checks pass. 9 browser checks are left
  to CI.
- 15 of 15 views in full quality and Economy, no errors or fence timeouts.
- Engine suite exit 0, character maps run separately, `anka_pace` on Metal OK.

Not tested: a real Retina screen beside an ordinary monitor.

## Edges · 23 December

The owner's playtest of 0.3.1 showed stair steps on rails and outlined sea
glitter. Earlier notes here called edges a minor limit. That was wrong. 4x
multisampling and SMAA fix it, [compared here](edges.webp). Engine 6ce0c85.

Clean unsigned build. Native suite in three shards, engine suite, 116 npm
checks and 15 of 15 views in both tiers pass with no errors or fence timeouts.
Not yet seen on the MacBook.
