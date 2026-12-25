# The native game in a browser

The native Malibu needs a real graphics card and does not run in a browser. This plays it on the Mac mini and shows it in a browser on the tailnet, with sound, keys, mouse and fingers.
[Atum World's `tools/play/stream`](https://github.com/anka-ventures-labs/atum-world/blob/main/tools/play/README.md) does all of it. The game knows nothing about it.

| | Address on the tailnet | What it is |
| --- | --- | --- |
| Native | port 8448 of the Mac mini | This. One player, the newest visitor. Others watch |
| Browser game | port 8447 of the Mac mini | The Three.js game, which runs on the phone itself |

## Start it

```sh
export GODOT=/Applications/Godot.app/Contents/MacOS/Godot
node ATUM_WORLD/tools/play/stream/serve.mjs PROJECT --port 8010 --host MACHINE.TAILNET.ts.net --name "Malibu, the native build" --share 75 --idle 90 --home FOLDER_FOR_ITS_SAVES \
  --touch "E:Use,F:In / out,Space:Brake / jump,Shift:Run,C:View,G:Drive for me,T:Next place,L:Next light,Tab:Hide text"
tailscale serve --bg --https=8448 http://127.0.0.1:8010    # tailnet only, never `funnel`
tailscale serve --https=8448 off                            # the end
```

PROJECT is what `node godot/build.mjs` made. On the Mac mini a copy of both stands in `~/Wanderlust-native/play`, with `serve.sh`, and runs under a `dev-server` lease until 31 December 2026.
Copy a new build there, so that work on the next one does not change what somebody plays.

It draws at 1280 by 720 with the 3D at three quarters, 28 to 29 frames a second at rest and 22 to 25 while driving. Until 25 December 2026 it was 23 and 17, for the place was drawn twice every other time (Atum World #55). The app on a MacBook looks sharper. The game starts with the
first visitor and saves and ends 90 seconds after the last. While somebody plays, tests on the graphics card and the game slow each other: `pgrep -f stream-video` tells.

Tried with Chrome on the Mac mini, as a desktop and as a phone that Chrome played. Not tried by us: a real phone, Safari.
