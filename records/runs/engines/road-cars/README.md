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

The scale comes from the published wheelbase. The Volvo's wheelbase, 2.941 m, was taken from memory. "Fitted" means that the author had drawn it too narrow or too low.

## Cost

Mean uncapped frame at 1280 x 720 on the M2 mini, all twelve cars within 100 m and in view, against none. This is a jam: driving, one to four are near.

| View | Before | Now |
| --- | --- | --- |
| Kerb | +0.5 ms | +4.6 ms |
| Way back | +0.4 ms | +3.3 ms |
| Night | +0.5 ms | +3.5 ms |
| Driver's side | +0.4 ms | +4.7 ms |

