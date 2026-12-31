# Getting to Big Sur before sunset · 1 January 2027

On the [earlier drive](../california-evening/final-journey.txt) the traveller left Dewey Street at 8:06 am, entered the Bixby survey shortly after 5 pm and took a two-hour break near Santa Cruz. The sky went from low sun to dark during that stop. The most attractive light was easy to miss on a continuous trip.

| At 5:11 pm | At 6:40 pm |
| --- | --- |
| ![Bixby road with the sun higher over the water](early-bixby.jpg) | ![Long gold reflections below the bluff at Bixby](late-bixby.jpg) |

These are controlled comparisons in the browser on the M2 Air. The car stayed at the same position in the previous release while the test set [six times of day](sun-angle-views.json). The new build uses the same sun, sky, surveyed ground, road, vegetation and materials. No change to the speed of the car or sun was needed.

## When to take a break

The [first two experiments](earlier-breaks.txt) shortened an ordinary rest to 90 minutes and asked the driver to start looking for a place at 42% and 52% energy. Both still used Wilder Terrace. These changes to fatigue and sleep rules were discarded.

The car already pulls in to charge at Pismo Dunes. The [itinerary](../../../places/bixby/sources/through/stops.json) now offers a 90-minute rest after a completed assisted charge there. The driver has eight seconds to press G to leave with the full battery. Staying advances the in-game clock and applies the existing energy, food, water and comfort rules for resting in the car. There is no lodging charge. Manual charging and other locations are unchanged. This is an invented stop in the game.

![The full battery and the choice to leave at Pismo](after-charge.jpg)

For the [two browser trials](charge-and-rejoin.json) the test positioned a fresh car 250 metres before the turnout, set its battery to 17% and left the drive to G. The HUD then offered the break at 100% power. Staying advanced the clock by 1.513 hours through rejoining the road. Pressing G advanced it by 0.005 hours through rejoining. Both left the cash balance unchanged and had no browser errors. The guide in this controlled test retains the Malibu start’s unearned stops. [Point Sur](pull-in.txt) exercises a second charger with a 25-minute break, a refusal at the previous stop and traffic behind the car. Both choices passed 31 checks each.

## Two continuous drives

The native tests [recorded the sun’s elevation](light-on-the-road.txt) within 50 m of the approach used by the sunset start. Both advanced ordinary game time through the whole drive. Their controllers ran in an accelerated test with sparse camera updates. The reported hours are game time.

| Start | Bixby approach | Sun elevation | Odometer at the hotel | Sections visited |
| --- | --- | ---: | ---: | ---: |
| Dewey Street, 8:06 am | 6:41 pm | 3.89° | 738.907 km | 206 |
| California Incline, 9:36 am | 6:55 pm | 1.34° | 730.206 km | 206 |

Neither test used a ride-ahead command or roadside rescue. The first also walked 105.94 m, had breakfast, took the hotel key, climbed the stairs and entered free roam. Players who drive manually, linger, detour or leave Pismo early will see different light. The `?drive=sunset` start is available at the approach itself.

## Package and playback

In [`v-4c5e307dfbc1`](installed-size.json) only the two story scripts and the road registration changed out of 1,060 startup resources. The six startup pieces reproduced the 90,455,012-byte exported game pack. All 11,113 streamed resources matched the earlier release. The installer matched all 11,170 ZIP entries by size and CRC. In the [installed copy](installed-hotel.json) a browser drove down Nob Hill, parked at 112 seconds including loading and reached the front desk on foot at 131 seconds. The upstairs window opened the end card at 154 seconds. Enter returned the traveller to free roam at 155 seconds.
