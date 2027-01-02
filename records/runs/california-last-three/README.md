# What the playtest left over

2 January 2027. Playtest `v-9bd7832e079c`, Atum World `265a36eb`.

## Shaders

`tools/story_programs.json.xz` was recorded on top of the old list, in Chrome, at one and at two points per pixel: the starts `mugu`, `coast`, `sunset` and `night`, the ordinary start with both travellers, the café and every scene, each by day, at dusk and by night. 1,502 programs became 1,636. What only the other starts draw before they open was put with `drive` and `coast`, so the ordinary start still waits for no more than it did.

The ordinary start and `?drive=coast` then lacked none of the programs they drew in the first 12 seconds. `?drive=mugu` still met 12 that had not been made ahead.

## The camera under a door

Walked into the café in Chrome, with a picture every quarter of a second: the camera passes through the door behind the traveller and never stands in the beam. `tests/under_doors.gd` walks through the café's door and the three doors of the house on Dewey Street, and shows first that the camera does go into the beam when the places say nothing of it.

## R

850 of the 5,576 lanes round the start lead nowhere. `tests/side_road.gd` leaves the car on eleven of them: after R every one could drive on to the goal. Before, R took the nearest lane, whichever it was.

## The café's picture

No free photo of the café from the street was found on Wikimedia Commons, Openverse, KartaView or Panoramax. Its own pictures are not ours to copy, and its site and its Instagram page do not allow themselves to be shown inside another page. The card therefore shows a cut from NOAA's aerial survey of 28 January 2025, which is in the public domain. The source and the cut are in `web/make/places.py`.

What would allow a closer one: a free key for Mapillary, or a picture from the café with its permission.

## Checks

- All 64 tests of `tests/checks.json`, without a picture, on the Linux computer. `story` needed a longer limit than the first run gave it and passed with 211 checks.
- Atum World's own checks for [#152](https://github.com/anka-ventures-labs/atum-world/pull/152).
- In Chrome on the M2 MacBook Air: choosing the traveller, the room, the café on foot, the guide's card, R and G on three spots of the first highway, the starts `coast` and `mugu`, two minutes of driving at Fort Point, and the last highway before San Francisco at up to 155 mph, where the page used to ask for Fort Point too early. No error in the browser's log.

Not driven again: the whole coast from end to end. The road, its files and the autopilot are those of the [last release](../california-road-goes-on/README.md), except for R.
