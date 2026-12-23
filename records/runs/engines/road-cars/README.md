# Real cars on the road · 23 December 2026

Twelve cars of six kinds in place of one hand-made shape: [what changed](../../../../docs/godot-traffic.md#the-cars--23-december-2026).

- [road.webp](road.webp): the same moment from the kerb before and after, then the driver's side and the way back. `godot/tests/road_cars_views.gd` draws them.
- [cars.webp](cars.webp): the five converted cars alone, by Atum World's car code.

## Sizes against the published ones

| Car | Length | Width | Height |
| --- | --- | --- | --- |
| Volvo S90 | +0.8% | -0.7% | -1.6% |
| Porsche 911 (930) | 0.0% | fitted | fitted |
| Defender 110 | -1.0% | +4.9% | -3.5% |
| VW T1 | -1.3% | fitted | fitted |
| Jeep Wrangler | -2.7% | fitted | +0.2% |

The scale comes from the published wheelbase. "Fitted" means that the author had drawn it too narrow or too low.

## Cost

Mean uncapped frame at 1280 x 720 on the M2 mini, all twelve cars standing within 100 m and in view, against none. This is a jam: driving, one to four are near. Moving their wheels, springs and lamps
takes another 0.5 ms a frame for all twelve, timed on its own.

| View | Before | Now |
| --- | --- | --- |
| Kerb | +0.5 ms | +4.6 ms |
| Way back | +0.4 ms | +3.3 ms |
| Night | +0.5 ms | +3.5 ms |
| Driver's side | +0.4 ms | +4.7 ms |

## Review

Astra (gpt-6.3-astra) read both repositories. It held back the engine for credits without the address of the licence, which also covered the starter's hints and were missing in an exported app. It passed the
game with remarks. Fixed since, each with a test: a loaded save taken for a drive at 2,216 m/s, bodies out of the middle of their room, shared numbers for cars named with words, a tail lens with
both ends in one piece, and model files read without checks.

A second look at the fixes let the engine through and held back the game: the screen names NOTICES.txt for the links, and players could not open the one inside the app. It lies beside the app in the ZIP
now. A save from a moment ago still jolted the cars, a number could be worn twice when one car replaced another, and three kinds of damaged model files were still read. All fixed with tests.

After the fixes the native suite passed in all four parts. Fourteen of the fifteen fixed views differ from those before by less than 0.5 of 255 on average. The fifteenth, Carbon Beach, differs by 1.2, nearly all in the
moving water and the rest in boats and leaves.
