# The browser game, reviewed as a whole

Astra read and measured everything on 27 December 2026, after the owner had seen trees across the road. Its verdict was to hold. Each finding was checked in the code before anything was changed.

## Repaired

The engine's half is Atum World #87, merged and pinned. All native and engine tests pass, and on a Retina window no shader comes late.

| Found | Now |
|---|---|
| Trees pulled across the road, far cars white | [Both mended](godot-browser.md#what-was-wrong-and-why) |
| Going somewhere with Shift and 1 to 6 began a new trip and wrote over the old one | Only the place changes |
| One broken save lost the trip, purchases were saved late | [Kept twice, saved at once](godot-browser.md#trips-and-leaving) |
| People and sound went on behind the curtain | Everything waits |
| A tab out of sight went on driving | Saved, stopped, silent |
| Photographs vanished | They are downloaded |
| Hunger and tiredness did not touch the car that drives by itself | They do |
| 13 MB of music fetched unasked | Only when a track is chosen |
| Found while testing these: "?" and Shift with a number did nothing in a browser | They work |
| Every plant sorted anew in each frame | Only after moving a few metres |
| A road file that cannot be read was asked for in silence | The game says that something is wrong |

## The open list, taken up

The owner asked for all of it on 27 December, with the rings on the road. Branch feat/browser-picture, in Atum World #88.

| It was open | Now |
|---|---|
| Rings on the road toward a low sun, found by the owner | [Gone](godot-browser.md#what-was-wrong-and-why). The same fault had darkened trees, poles and walls |
| Crowns too dark, weak shade under cars | Beside the full game at the owner's pixels, middle tones are 2 to 4 of 100 steps darker, and hardly a field of the eight views differs in colour |
| Black ceiling in the car | It was as black in the full game: a lining that reflected 0.15 % of the light. Now 2.5 %, as black plastic does |
| 106 MB, then 12 s without movement | 89 MB for the game's own file, and about 10 s. The nearest road is there when the game is. By the time one drives, 125 to 141 MB have come |
| Old and new road mixed after an update | Each version has a folder of its own |
| No test on a bad connection | One break while loading had meant no game. Now it goes on where it stopped (`steady.js`), and a test drives over a slow line that is cut every 30 MB |
| No picture is compared by a test | `pictures.py`, eight views. It fails on the page that had the rings |
| All road stays in memory | What lies more than 2.6 km behind is let go and fetched again |
| The studio is not among T's places, nothing asks where to | A list of places at the start and after T, chosen by a number |
| Saving twice over | Atum World's `keep.gd` does it, and reads the older trips |

## The second look

Astra read the finished batch and said hold: three blocking faults, six serious, three small. Each was checked in the code, and all are repaired with a test.

- **A trip could be lost in two rare cases.** If the newest save was damaged, yesterday's by hand came before today's reserve. And a trip that this game cannot go on with was written over after two saves. Now the time inside each save decides, and such a trip is laid aside under a name of its own.
- **After three updates an open page had no road any more.** Versions now stay for 30 days after they were replaced.
- **With the guide open, 2 sent the car to the pier** instead of taking a sip, since the hidden list of places still listened.
- The rest: a file replaced while it was being sent, graphics cards that sample less, a damaged file of car copies, a wrong parcel of people, downloads that nobody waited for, and pictures of an older run that could pass for new ones.

## Still open

1. **Plain walls and empty pavements.** They are the same in the full game: the fronts of the houses across from the beach are invented, and people stand only at the beach, the pier and the crossings. That is work on the place, not on the page.
2. **About 10 s without movement at the start.** Godot sets the world up in one go and a browser gives it one thread.
3. **No glow** in this renderer, so there is less haze around a low sun.
4. **Firefox** shows the right picture but reached only 3 to 15 frames a second on the mini, in a test without a window. Why is not known.
5. **Not tried:** Safari itself (only its engine), Windows, phones and touch.
