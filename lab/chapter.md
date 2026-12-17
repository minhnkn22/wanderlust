# Wanderlust • Malibu chapter review

At the main URL, start a new local player, name the traveler and save the look. Use G to park at breakfast, eat on the patio and continue onto the highway. Use T → Explore Malibu to plan individual stops. The chapter is optional. The automatic journey continues north if you skip it.

## What changed

* The previous and current studio captures in `lab/chapter` use a 1300 × 810 browser. Framing, lighting and shape all changed. These are composition comparisons. The face editor uses 20 baked MakeHuman targets in 15 groups, plus 4 continuous body adjustments. It keeps the same player meshes in the preview and world. The stills are unretouched browser renders.
* The room, guest bay, automatic order, tip, spare servings, Highway 1 merge and car recovery ran in the morning exercise. The old waiter fed negative phases into ankle placement. The server now uses positive accumulated distance after a half-second turn. In a separate outdoor service run, 116 sampled frames after delivery had a minimum world hip height of 1.155 m. That test also saved, restored and left the café after one order.
* The original road and district remain the navigation authority. New beach access uses the signed tidal map. Swim and board poses are procedural, with a limited nearshore area and no underwater simulation. The cycle uses the pedestrian collision path. The guide routes to playable interpretations of the retail destinations. The hotel, locals and their schedules are fictional.
* A first lagoon pass put generic coastal houses between the landing and the view. The final pass reserves the site, includes a wetland and clears the physical and visual house proxies together.

## Measurements

Fixed 1200 × 760 captures in Chromium with SwiftShader. Counts cover all passes in the capture call. They are diagnostic workload counts. No laptop frame rate is inferred.

| Camera | Draw calls | Triangles |
| --- | ---: | ---: |
| Malibu Pier, cast | 261 | 1,082,418 |
| Surfrider, swimming | 99 | 578,079 |
| Surfrider, board | 98 | 568,831 |
| Cross Creek, bike | 438 | 1,353,421 |
| Lagoon, revised | 262 | 1,175,966 |

The production script is 47,826.62 kB, 30,398.20 kB gzip. Portable HTML is 48,469,190 bytes. The main outstanding costs are initial scene construction and dense district geometry. Higher fidelity hands, cloth simulation, leg and pedal contact, captured swim cycles, scanned locations and laptop GPU profiling remain open.

## Reproduction

Use a clean local test profile. The creator test exercises blank-name rejection, setup, sliders, the stored character name and independent plate, audio toggle and resume. The desktop runs use optional REVIEW directories for captures. Create the directory first.

```sh
LOGIC_ONLY=1 npm test
REVIEW=lab/chapter npm run lab:creator
MORNING=1 PROLOGUE=1 node lab/north.mjs
PATIO=1 node lab/north.mjs
npm run lab:morning
REVIEW=lab/chapter npm run lab:chapter
npm run build
node lab/chapterReview.mjs
```

The comparison gallery opens at /malibu.html after the last command. The gallery is also a self-contained HTML document.
