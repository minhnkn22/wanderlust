# People at the wheel · 24 December 2026

[What changed](../../../../docs/godot-traffic.md#people-at-the-wheel--24-december-2026).

- [drivers.webp](drivers.webp): four of the cars from the next lane, in the game. `godot/tests/road_cars_views.gd -- --capture-trial DIR --drivers` draws them.
- [road.webp](road.webp): the road from the kerb and from the driver's side, without and with them.
- [people.webp](people.webp): the ten people alone, from four sides, by Atum World's `tools/people/person_view.gd`.

## Cost

Uncapped frame at 1280 x 720 on the M2 mini with all twelve cars standing in view, every driver in the picture and within the 80 m up to which they are drawn. The people and their seats are switched
on and off within one run. Median of five turns of 40 frames, least and most in brackets, by `godot/tests/road_cars_views.gd`.

| View | With drivers | Nobody in the cars | No cars |
| --- | --- | --- | --- |
| Kerb | 23.97 ms (23.93 to 25.08) | 23.99 ms (23.98 to 24.02) | 18.87 ms |
| Way back | 24.20 ms (24.01 to 24.30) | 24.06 ms (24.00 to 24.50) | 19.56 ms |
| Night | 21.56 ms (21.52 to 22.05) | 21.30 ms (21.24 to 21.92) | 18.03 ms |
| Driver's side | 24.01 ms (23.95 to 24.06) | 24.00 ms (23.99 to 24.24) | 18.89 ms |

So 0.3 ms or less, about what two turns differ by. Three views stand at 24.0 ms whatever is in them, as if something held the frame there, so they may hide a small difference. The night view does not. There
the whole build with drivers, clear glass included, took 21.54 and 21.84 ms in two runs, and the one before 21.27 and 21.33.

An earlier table here had 7 to 9 of the drivers in view and not twelve. The review noticed. Moving the cars and heads takes 0.4 ms a frame, with or without them.

## Checks

- Native suite in four parts. `road_cars` opens the whole game and finds somebody in every car, on the left, whom nobody meets elsewhere in Malibu.
- The fifteen fixed views against those before: twelve differ by 0.05 of 255 or less on average, and the other three by less than 0.5 (moving water, boats, leaves and rain).
- An independent review of the engine's part and this one. What it found is fixed, see the [development log](../../../../DEVELOPMENT_LOG.md).
- The signed package (ZIP sha256 `12fa8b6cdd34f5d2ab433e8b72e79bcb538763c3e0da64b9da24954481d2d32c`) draws the fifteen views as the project does, holds all nine drivers, and has the MIT notice in the NOTICES.txt beside the app.
- Not checked: how it looks on the MacBook, and cars that pass at speed with a person watching.
