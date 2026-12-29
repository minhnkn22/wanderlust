# Release one: a trip somebody else can play

The owner's word of 29 December 2026, put into work. It goes before [end-to-end.md](end-to-end.md) where the two differ; the build rules there stay.

## Where it has to be the real place

| Real place, measured (geodata, laser, photographs) | Photoreal is enough, it need not match |
| --- | --- |
| Dewey Street, Bubuey's, and the main way from there to the highway | Side streets away from the way, houses seen at a distance |
| The whole coastal drive | What lies behind the first ridge |
| Every attraction stop in the table below | The filling between two stops where the trip still cuts |
| The hotel, Bush Street and several blocks round it | The rest of San Francisco |
| The King City Supercharger | King City beyond the hub |

An ordinary house on a side street gets one good pass and no second one before the release.

## The line: "Next stop"

It works like the main line of Veil of the Mandate and is never called a mission. The sign says **Next stop** and one thing to do. Every stop brings one new thing one can do, taught by doing it. Rules:

1. One stop after another, each with one to four small steps. Nothing is ever failed or locked. Whoever drives past, comes back or goes elsewhere is not told off; free roam is always there and N still rides ahead.
2. One card at a time says which key does what, when it is first of use. It goes when the thing has been done, or by itself. Remembered in the save; can be turned off.
3. Conditions, results and steps are data (`journey.json`) in plain words that are the same for every place. No stop has code of its own.
4. A test plays every step of every stop. It is the most useful thing Veil has.
5. A stop is done when the thing has been done there, and leaves a stamp and a photograph.

| # | Next stop | The thing to do there | New to the hand | State today |
| --- | --- | --- | --- | --- |
| 1 | Dewey Street | Wake, look round, out of the door, into the car | Look, walk, E, F | real, plays |
| 2 | Bubuey's | Drive there by the signs; park; order; sit; eat and sip; take a cup along | Drive, C, G, Q, 3, 4, cup in the holder | real; order plays, eating and sitting missing |
| 3 | California Incline and the Pacific Coast Highway | Window down, arm on the sill, first sight of the sea | J, sound of the sea, 7 photograph | real, plays |
| 4 | Malibu | The beach: walk to the water; the pier; a cold brew | Walking on sand, sitting by the sea | a cut. The native Malibu game has it, very well |
| 5 | Santa Barbara | A table, a drink, a rest | Needs: food, water, rest | a cut |
| 6 | Pismo Beach | Listen to the surf at sunset | Riding ahead to the evening | a cut |
| 7 | Piedras Blancas | The elephant seals; ask Nora | Talking to people | a cut |
| 8 | Ragged Point | The bluff walk; sleep at the lodge | Night, check-in, waking at an hour | a cut |
| 9 | Gorda | Morning light, fuel for body and trip | Lights, wipers in the fog | a cut; the road begins 4 km north of it |
| 10 | King City Supercharger | The battery is low: over the Nacimiento road to the hub, plug in, eat while it charges | E at the post, range, charging | a cut; map data in `src/data/king.json` |
| 11 | Julia Pfeiffer Burns | The fall on the beach | The film camera (Shift 6) | real road, plays |
| 12 | Bixby Bridge | The car before the bridge, photographed | A photograph of one's own car | real, plays |
| 13 | Point Lobos | A walk under the cypresses; ask Lee | — | a cut |
| 14 | Santa Cruz | West Cliff, the last long look at the sea | — | a cut |
| 15 | San Francisco, Fort Point | The bridge at dusk | Lights | real, plays |
| 16 | Golden Gate Hotel | Check in, the key, upstairs, the view | — | real, plays |

King City lies inland on 101. In the trip it is a side way from Highway 1 between Gorda and Julia Pfeiffer Burns: the car says that the charge will not reach Monterey, the way over the hills is a cut, and one comes back to where one left.

## What is missing, in the order it is made

| Lane | Work | Who |
| --- | --- | --- |
| Stops | Steps, cards, the line on the sign, the test that plays it all | Neon |
| Hands | Window, arm, cup, eating, ordering, sitting: moved from `godot/malibu` into Atum World, used in both games | Opus |
| Coast south | Santa Monica to Malibu, then Ragged Point to Gorda, joined to the road that is there | Astra (road), Fable (look) |
| Coast north | Bixby to Point Lobos | the same |
| Single places | Malibu beach and pier from the native game; Piedras Blancas, King City, Pismo, Santa Barbara, Santa Cruz: one real stretch each round the stop, cuts between | by turns |
| City | Several blocks round 775 Bush Street from the survey, by the same tools as Santa Monica | Opus |
| Page | First visit, memory, directions by road | Neon |

## Fit to publish when

- All sixteen stops are places one can stand in, with the thing to do there. No card says "Not built yet".
- The whole line plays from bed to hotel in one go in Chrome on the M2 Air, and from a save at every stop.
- 30 frames a second or better on the sharp screen, no stop over 100 ms while driving, 60 MB before one can play, under 2 GB of memory for the tab and its graphics.
- Safari and Firefox open it or say plainly that they cannot.
- Every source and licence stands in the notices; no private picture, no real brand's sign, no person from a photograph.
- Where it is hosted is the owner's decision; nothing goes public before.
