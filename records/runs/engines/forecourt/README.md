# Pumps, posts and the cable · 24 December 2026

[What changed](../../../../docs/godot-forecourt.md). Atum World's branch feat/forecourt. Apple M2 mini with 8 GB, 1280 x 720, offscreen.

![Before and after](before-after.webp)
![As a customer sees them](views.webp)

Both by `godot/tests/forecourt_views.gd`, on the build before (93af445) and this one.

## Cost

The mean uncapped frame, each state measured five times in turn: the median, and the range.

| | Before | Now | Now without pumps and posts | Now without the two new lamps |
| --- | --- | --- | --- | --- |
| Arriving, 14:00 | 17.37 (17.34 to 18.51) | 18.64 (18.37 to 19.65) | 17.88 (17.69 to 17.94) | |
| Night, 21:30 | 14.40 (14.39 to 14.43) | 15.94 (15.91 to 16.15) | 15.37 (15.32 to 15.65) | 15.53 (15.47 to 15.68) |

A cable takes about 1.6 ms a frame while it falls, some three seconds, and nothing after. 2.4 MB of meshes and pictures.

## Checks

- Native suite in four parts, on a clean build with new scenery. `forecourt` opens the whole game: every pump and post stands where the game has it, faces the lane, cannot be walked into, and is lit
  as it should be by day and by night. The car charges from ten places and angles, and the cable reaches from the post to the plug without going under the car or into the ground.
  The plug's tip is within 15 mm of where the body is drawn. Two stations stand apart and turned.
- The engine's suite, with new tests for the solved cameras, the seams, the two fixtures and the cable.
- [The fifteen fixed views](views.txt) against those before. Those that differ show the station ([the four that differ most by eye or number](fixed-views.webp)); the café at night differs most, because of
  the canopy's lamps. The rest differ by about 1 of 255 or less on average.
- An independent review of both branches: nothing blocking and eight findings, all fixed, see the [development log](../../../../DEVELOPMENT_LOG.md).
- Not checked: the MacBook, and the packaged app.
