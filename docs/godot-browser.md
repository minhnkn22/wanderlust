# The game in a browser

**Decided by the owner on 27 December 2026:** Wanderlust is given out through the browser and runs on the player's own computer. An app with the full picture is an optional download. Both are one Godot project. Streaming from the owner's Mac stays for showing work.

## Why

The owner played the Bixby road as a stream and it lagged. Between that MacBook and the Mac mini a round trip took 160 to 320 ms by way of a relay in Sydney, and tests on the mini's graphics card had taken away most pictures for a minute and a half. A stream also needs a computer for each player.

## Where it stands

![Above the full renderer, below Chrome](../records/runs/engines/browser/full-and-chrome.webp)

Measured on the 8 GB M2 mini in Chrome without a window, 1280 by 720, everything from the same disk.

| | First test | Now |
| --- | --- | --- |
| Frame, sitting in the car at the café | 50 ms | 33 ms in the middle, 95 of 100 within 50 |
| Files that travel before the game begins | 257 MB | 135 MB |
| The rest | | 264 MB, the nearest pieces of road first, while one drives |
| From opening the page to the game, second visit | 25 s | 20 s, then up to 17 s in which nothing moves |

The goal is a steady 33 ms on an M2 MacBook and less than 100 MB before one drives off.

## How it is built

```sh
ATUM=../anka-world GODOT=/path/to/godot python3 godot/browser.py NATIVE_BUILD OUT --template web_nothreads_release.zip
node ../anka-world/tools/play/web/serve.mjs OUT/page
ATUM=../anka-world node godot/tests/browser/try.mjs OUT/page PICTURES
```

It takes a finished native build, so both have the same data. It joins the small pieces, stores them no finer than one can see, turns every shader for the simple renderer, puts the pieces of road and the music beside the page, exports and packs with Brotli. All of these tools are Atum World's. Here is only the list of what belongs together.

## What was wrong, and why

- **Too dark:** the simple renderer takes a shader's colour for a finished one, and ours reckon in light. `simple.gd` turns the shaders.
- **Too bright in the sun:** that renderer adds the sun after the tone curve. The page mends it in the shaders the browser gets (`renderer.js`).
- **Black parked cars:** rows of instances without a colour are read as black there.
- **White hills:** more than 16 pictures in one surface. `stack.gd` puts them into arrays.
- **Slow:** thousands of small pieces, drawn one by one. 3,967 became 706.
- **The nearest piece came last:** Godot reads 64 kB of a download per frame unless told otherwise.

## Still open

- The first visit: 430 shaders have to be made, 50 to 75 s without any movement on the mini.
- `scenery.gd` leaves out the landscape, some plants, the beach and the café's own light in this renderer. No glow, no contact shadows.
- Not looked at: sound, saves, touch, Safari, Firefox, Windows, phones, long drives.
