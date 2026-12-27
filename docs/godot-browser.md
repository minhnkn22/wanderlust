# The game in a browser

**Decided by the owner on 27 December 2026:** Wanderlust is given out through the browser and runs on the player's own computer. An app with the full picture is an optional download. Both are one Godot project. Streaming from the owner's Mac stays for showing work.

## Why

The owner played the Bixby road as a stream and it lagged. Between that MacBook and the Mac mini a round trip took 160 to 320 ms by way of a relay in Sydney, and tests on the mini's graphics card had taken away most pictures for a minute and a half. A stream also needs a computer for each player.

## What the first test showed

Godot 4.7.2's official web export, without threads, with its simple renderer (Compatibility, WebGL 2), of the same Malibu that the app is made of. Chrome on the owner's Mac mini, M2 with 8 GB, 1280 x 720, 27 December 2026.

![The first start in Chrome](../records/runs/engines/browser/first-start.webp)

| | Measured |
| --- | --- |
| Start, from the same computer | about 25 s |
| Frame, sitting in the car at the café | 50 ms in the middle, 67 to 100 ms for the slowest of twenty |
| The same with `--economy` | no faster, so it is probably not the graphics card that holds it up but the many things drawn one by one. Not proven |
| Size | 454 MB of game and 40 MB of engine, together about 257 MB packed with gzip |

The car, its mirrors and screen, hands, signs, words on the screen, traffic, road, sky and hills are there. The goal is 33 ms on an M2 MacBook and less than 100 MB before one drives off.

## What is wrong

- **Leaves, hair and car glass** did not compile. Repaired in Atum World's branch feat/browser, not reviewed or merged yet.
- **Three ground shaders** ask for 19 to 22 pictures at once, and a browser gives 16. Hills and yards are white or missing there.
- **Per-instance numbers run out:** WebGL 2 has room for 64 things that have some. This may be why parked cars are black.
- **Paving is too bright, shade too dark.** `scenery.gd` leaves out the landscape, plants, the beach and the café's own light in this renderer.
- Not looked at: sound, saves, touch, Safari, Firefox, Windows, phones, long drives.

## What to do next

1. Repair the grounds, the parked cars and the light.
2. Draw many like things at once, to reach 33 ms.
3. Load the first place first and the rest while one drives.
4. Try it on the MacBook in Chrome and Safari. Look then whether WebGPU, which only unofficial builds of Godot have, is worth it.

`records/workshop/web` has `try.mjs`, which starts the build in Chrome and tells its speed, and `lookc.sh`, which takes pictures in the simple renderer.
