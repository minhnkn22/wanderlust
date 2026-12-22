# Sharp picture and MacBook package · 23 December 2026

[Feature notes](../../../../docs/godot-sharp-picture.md).

- before-after.webp: the player's own window on the MacBook Air, previous
  build stretched by the system on the left, this build on the right.
- cost.txt: median milliseconds by mode. full and full2 are two runs at full
  quality, eco2 is Economy. today is 1280 x 720, points 1280 x 832, the rest
  fill 2560 x 1664 at the share in their name. smooth is MetalFX spatial
  with 4x multisampling.
- seat-parts.txt: what each part of three views costs on the M2 mini, by
  lab/pace.gd. Parts overlap and don't add up. On the pier one
  110 ms frame spoils the lamp shadow and msaa rows.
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
Not reviewed by a second model yet.
