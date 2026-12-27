# The browser game, reviewed as a whole

Astra read and measured everything on 27 December 2026, after the owner had seen trees across the road. Its verdict was to hold. Each finding was checked in the code before anything was changed.

## Repaired

In the branch feat/browser-lighter. The engine's half is Atum World #87, merged and pinned. All native and engine tests pass, and on a Retina window no shader comes late.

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

## Open, most important first

1. **The picture.** Crowns are darker and let less light through than in the full game. Cars have a weak shadow where they touch the road. The Model Y's ceiling is almost black in Safari's engine. Some walls are plain white, and the pavements are empty.
2. **The start.** 106 MB, then 12 s in which nothing moves. Twelve people are read from five files, some more than once, and people who only sit or stand could come later (23 MB).
3. **Old and new road mixed.** A page that stays open while the road is changed on the server keeps asking by the old names. The parts need names with a version before anybody else plays.
4. **No picture is compared by a test,** and none runs on a bad connection.
5. **Memory** only grows: all 175 pieces of road stay once they have come.
6. The home studio is not among the places that T goes through, and nothing at the start asks where one wants to go.
7. The game still saves with its own code beside `interface/keep.gd` in Atum World. They should be one. What was learned here goes there first: the copy before, the newest first, the length of a file.
