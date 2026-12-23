# First playtest of the coast · December 2026

The owner played 0.3.1 and listed what broke the illusion. This records what was wrong, what the replacement is based on and how it was checked.

| Seen | Cause | Now based on |
| --- | --- | --- |
| Sky static, no violet sunset | One photograph turned as a dome. Cloud sunlight was cut to nothing at sunset | Two CC0 sky photographs made into decks at 1.7 and 9 km that drift, form and dissolve, lit through the air at their own height |
| Cabin plastic | Trim mirrored the open sky as if there were no roof | Light only through the measured glass, and leather grain |
| Thumbs in the wheel | The grip ignored the rim's thickness | Thumb laid along the rim |
| Boats hover, sitter sinks into the bench | Stand-in shapes, no motion, wrong seat height | Catalina 30 dimensions, benches measured from photographs, hulls that ride the drawn waves |
| Café camera jumps | The view cut between close and wide at every obstacle | A follow boom that eases, feels ahead of a turn and looks along the line to the shoulder eye |
| Steering jerky | Keys drove the drawn wheel directly | Eased keys and wheel |

## Sky

`godot/sky/low.webp` and `high.webp` come from Poly Haven's kloofendal_48d_partly_cloudy_puresky and evening_road_01_puresky (CC0), 8K radiance files with SHA-256 `30ff6bb1…aa71` and `867d7f77…2a9e`, through Atum World's `tools/cloud_deck.py`:

```sh
python tools/cloud_deck.py kloofendal_48d_partly_cloudy_puresky_8k.hdr low.webp --high 0.6
python tools/cloud_deck.py evening_road_01_puresky_8k.hdr high.webp --high 0.95
```

The low deck moves at 34 m/s and the high one at 85. That is about 2.5 times a fresh wind, chosen by eye: an hour of play passes in three minutes, so true speed looked frozen beside the moving shadows.

## Pier deck

The oak scan reflected 6 % of light, evenly grey. Against the white rail in an overcast photograph the real deck reflects about 0.20, 0.12 and 0.08 in red, green and blue. `regions/malibu_waterfront.json` holds that measurement and `waterfront.mjs` applies it.

## Air

Haze took 0.15 % of the light per metre, a leftover that hid the browser game's short view. It is now 0.025 %, a visual range of about 16 km.

## Water

Each pixel was one flat ripple, so the sea looked like gravel up close and streaked at sunset. Ripples smaller than a pixel are now averaged (Cox and Munk's measured slopes, Bruneton's mean Fresnel), the body colour is read from daylight photographs of the pier, foam is torn, and hills hide the sky they stand in front of, in the sea and on wet sand.

## Controls

Coffee, water and snacks were in the game but hidden: 4 only sipped if you already knew, water and snacks needed the bag open and showed nothing, and 1 to 6 jumped across the map. Now the number row uses what you carry, as in the browser game, and Shift with a number jumps.

| Key | Does |
| --- | --- |
| 1, 2, 4 | Eat, drink water, sip coffee. The hand lifts it, seated, driving or walking |
| E | Order, pay, take, buy, sit, talk. A mark shows what is near |
| H | Horn. Hiding the display moved to Tab |
| Q, E driving | Indicators, which cancel after the turn. `\` for hazards |
| 5 | Headlights automatic, on or off |
| 7 | Saves a photo to Pictures/Wanderlust |
| ? | Every key, also shown while paused |

Photos leave the display out, and two in the same second get their own names. A cup of coffee waits on the counter until the hand has put down a snack.

The browser game's surfing, fishing, bicycle, meals and roadbook are not in the native game yet.

## Café camera

A scripted walk turned at 1.0, 1.9 and 3.5 rad/s in ten tight spots of the café, 2,400 frames each. Frames with the eye behind a wall or a pane fell from 27, 13 and 12 to 0, 1 and 2, and the largest single step is 0.25 to 0.33 m. When there is no room behind the player, only their shadow is drawn until there is. Spinning fast in the doorway can still show the post for a frame or two. At the counter, pressing any key used to snap to the close view of the cup. It now eases there after you stop, and cuts only after a jump or a load.

## Older trips

The pier benches moved 1 m, so a trip saved on or beside one could load with the player's standing place inside the new bench, and no key would free them. The game now steps to the nearest open floor.
