# The first morning

[Opening scene](/?opening) · [Six fixed comparisons](/opening.html)

The three opening shots use the playable neighbourhood, car and avatar. One metre is one world unit. A shot in the room uses the entrance's inward and lateral axes. The rear car view uses the vehicle's own rear and side axes. The case study is Santa Monica. The road, arrival and guest-room layout remain interpretations. The itinerary and restaurant are game data.

## Reproduce

Prepare the local driver mesh as described in the source README. Run the following commands from the repository root with Chromium installed.

```sh
node lab/opening.mjs
MORNING=1 node lab/north.mjs
mkdir -p /tmp/opening
REVIEW=/tmp/opening PROLOGUE=1 MORNING=1 node lab/north.mjs
REVIEW=/tmp/opening VALET=1 node lab/north.mjs
node lab/companionReview.mjs --opening
```

MORNING runs from the guest room with a fresh browser profile. It checks parking, a seated order, a paid ticket, reversing out of the bay and the highway transfer. It also checks the first four stamps, a moving traffic contact, return to the unlocked café with the same balance and displacement of a parked car. The tested drive reached 60 mph, waited at two crossings and made one local avoidance manoeuvre without a recovery teleport. One run cannot cover every traffic seed or hand-driven approach.

The profile test covers create, rename, switch, delete, independent keys and first-player compatibility. The browser flow exercises the annotated keyboard, first checkpoint, a reload, creating another player and starting Autopilot directly from the intro. The parking tests rotate the same fixture three ways. The collision tests use 18 approaches plus two spatial-index checks. The contact response is tuned for free roam. Impacts do not simulate damage. Traffic yields if there is room and solid walls can still block motion. The parked-car test covers a guest courtyard and neighbourhood car proxies. Static scenery outside these systems may still be immovable.

The comparison uses the first studio preview at 1300 by 810, the same identity tabs and portrait button, and the in-world frontage and help sheet at 1200 by 760. The character rig is shared with the prior build. The new heads are derived from free morph targets and textures. Clothing is procedural, eyes are animated, hair is rigid, and poses can still clip at the shoulders or lap. This is a real-time browser prototype.

## Frame and transfer costs

Counters are full presentation samples, including shadow and auxiliary draws in Chromium software WebGL at 1200 by 760. They are not frame-rate estimates. The prologue sample precedes the final hair adjustment. All sampled WebGL error codes were zero.

| Sample | Calls | Triangles |
| --- | ---: | ---: |
| Establishing view | 435 | 1,755,541 |
| Vehicle | 277 | 1,433,662 |
| Room portrait | 257 | 1,320,747 |
| Walk-out prompt | 324 | 1,520,697 |
| Café guest bay | 383 | 1,552,115 |
| Front garden | 311 | 1,286,910 |

The main JavaScript grew from 46,483 to 47,775 kB, or 29,413 to 30,369 kB gzip. The single-file game grew from 47,114,773 to 48,411,156 bytes. The primary costs are the two extra heads and textures, hair mesh and atlas. The comparisons are separate from the game payload. Test on a hardware GPU before claiming a laptop performance target.
