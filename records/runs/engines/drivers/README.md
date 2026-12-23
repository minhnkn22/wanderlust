# People at the wheel · 24 December 2026

[What changed](../../../../docs/godot-traffic.md#people-at-the-wheel--24-december-2026).

- [drivers.webp](drivers.webp): four of the cars from the next lane, in the game. `godot/tests/road_cars_views.gd -- --capture-trial DIR --drivers` draws them.
- [road.webp](road.webp): the road from the kerb and from the driver's side, without and with them.
- [people.webp](people.webp): the ten people alone, from four sides, by Atum World's `tools/people/person_view.gd`.

## Cost

Mean uncapped frame at 1280 x 720 on the M2 mini with all twelve cars standing within 100 m and in view, one run each of the build before and this one.

| View | Cars alone | With drivers |
| --- | --- | --- |
| Kerb | 19.28 ms | 19.45 ms |
| Way back | 22.56 ms | 22.72 ms |
| Night | 17.03 ms | 16.91 ms |
| Driver's side | 22.09 ms | 22.13 ms |

That is within what two runs differ by. Moving the cars and heads takes 0.50 ms a frame instead of 0.46.

## Checks

- Native suite in four parts. `road_cars` opens the whole game and finds somebody in every car, on the left, whom nobody meets elsewhere in Malibu.
- The fifteen fixed views against those before: twelve differ by 0.05 of 255 or less on average, and the other three by less than 0.5 (moving water, boats, leaves and rain).
- Not checked: how it looks on the MacBook, and cars that pass at speed with a person watching.
