# The last light on the coast · 31 December 2026

The route and the first normal-speed browser fixtures are described in [the through-drive log](../california-through/README.md). These tests revisit faults visible from a moving car. All views here come from the game on the M2 Air. A controlled camera can set the time and starting point between shots. The end-to-end tests use the normal clock throughout.

## The shadow before the rock

| Two shadow cascades with the old 20 m depth | One map with 360 m at low sun |
| --- | --- |
| ![A shadow ending on a horizontal line](mugu-shadow-before.jpg) | ![The bluff shades both sides of the split](mugu-shadow-after.jpg) |

On the approach to Point Mugu a dark line kept pace with the car. A test at station 54,425 m on the southern survey reproduced the line at row 406 of the picture. At low sun the bluff casting the shadow is much farther away than the nearby lane receiving it. The two maps disagreed about which part of the road was in shade.

The [first trials](mugu-shadow.json) compared five stations. At 54,425 m, extending the caster depth to 240 m reduced the largest average change in brightness between successive pixel rows of the lane from 72.46 to 1.91 on a scale of 255. Both views took 86 draw calls. A new moving run found that the line had shifted to the direct start instead.

The [wider comparison](mugu-shadow-sweep.json) covers 17 stations from 54,110 to 54,550 m with six settings each. Six views crossed a 35-level threshold on the original settings, four with the first adjustment and none with a single shadow map at 360 m depth. Its worst value was 4.8. The two frames above are from this set at 54,425 m. The foreground reach remains 90 m. The game still uses two splits in town and when the sun is higher. The browser check now samples both the stationary approach and the moving lane. This test measures a horizontal discontinuity, not the accuracy of the full shadow.

## The Marin end of the Golden Gate

| Earlier approach | After following the surveyed turn |
| --- | --- |
| ![Road ending above the bank](north-approach-before.jpg) | ![Approach turns beyond the north tower](north-approach-after.jpg) |

The earlier model ended at 1,900 m along the bridge axis. The [survey and reconstruction](../../../places/bixby/sources/stretches/sf_gate/README.md#marin-approach--31-december-2026) place the other end at 2,046.901 m along that axis and 65.815 m west. The new cross sections follow both carriageways. An offline check reads the exported triangles and markers and checks nine foundations against the hills. The approach is scenery seen from Fort Point. The player's route follows the Presidio into San Francisco.

For the [comparison](fort-point-comparison.json) two browser versions differed only in the bridge packet. Each visit uses the hood camera at four times and places. `frameMs` gives the median, 95th percentile and maximum of 105 animation frame intervals in milliseconds. Order was old, new, new, old. The approach used 419 draws in every run. The sea wall used 252. All 16 visits had a 16.7 ms median interval. The other timings vary under load and give no evidence of an increase in frame rate.

## The last blocks of the city

| At night on Nob Hill | Arrived outside the hotel |
| --- | --- |
| ![Lit rooms above the road](nob-hill.jpg) | ![The same car stopped outside the Golden Gate Hotel](at-the-hotel.jpg) |

The [first short night drive](nob-hill-arrival.json) was a fresh browser session with the earlier shadow blend trial. It went from the Nob Hill survey to the hotel entrance in about 425 m, starting at 9:33 pm. With picture capture on, that run took 123 seconds including 36 seconds before the game was ready. The key sequence was U, G. There was no jump between maps, recovery charge or browser error. The direct start has its own save and journal.

## Low beams and windows

| Earlier web lighting | Dipped beam and illuminated rooms |
| --- | --- |
| ![Highway in Malibu](headlights-before.jpg) | ![Light spreading across the lanes](headlights-after.jpg) |
| ![City road and windows](windows-before.jpg) | ![Windows above the city road](windows-after.jpg) |

The [earlier package and the lighting trial](lighting-comparison.json) ran in the order earlier, trial, trial, earlier. Each visit opened a new browser profile. The car started on the same part of the road each time. On the 260 m moving sample in the city the earlier median draw counts were 139 and 143, compared with 154 and 155. All four median frame intervals were 16.7 ms and the 95th percentiles ranged from 16.7 to 16.8 ms. A wider shadowed spot can illuminate more geometry even when the number of lights stays the same.

The sunset samples in this comparison used the intermediate two-split setting with 240 m depth. The 95th percentile at Mugu rose to 50 and 66.7 ms from 33.4 ms. That run also exposed the shifted shadow boundary. The trials used a shared laptop under varying load. Keep the new single-map measurements separate.

## Checking the final renderer

The [eight new visits](lighting-final.json) ran in the order earlier, revised, revised, earlier at each location on the same MacBook Air. They compared the extracted earlier build `v-d748b44cc8b6` with `v-2e0ce51ce7a7`. Each pair of numbers is in visit order for that build. The observer opened a fresh Chrome profile, checked the same view by daylight and after dark, then drove at least 260 m on Nob Hill or 450 m through the Point Mugu cut. The travelling view at Mugu was at sunset. No browser, script or shader errors were reported.

| Moving view | Median draws | Median interval, ms | 95th percentile, ms | Longest interval, ms |
| --- | ---: | ---: | ---: | ---: |
| Nob Hill, earlier | 138 / 144 | 16.7 / 16.7 | 16.8 / 16.8 | 83.3 / 83.4 |
| Nob Hill, revised | 147 / 141 | 16.7 / 16.7 | 16.8 / 16.8 | 116.6 / 200.0 |
| Mugu, earlier | 107 / 109 | 16.7 / 16.7 | 50.0 / 50.0 | 166.6 / 166.7 |
| Mugu, revised | 104 / 104 | 16.8 / 16.7 | 50.0 / 33.5 | 150.1 / 133.3 |

The city medians held, but three revised city frames exceeded 100 ms. The faster of the two revised Mugu visits still had an occasional long frame. Background work on the shared computer varied. These short runs cannot establish a consistent speed improvement or predict the frame rate on another computer.

Atum World `82b82058` reproduced the regional sheet, bridge model and suspension data byte for byte. The seven retained elevation samples matched the original grid. The [crossings](hand-offs.txt) passed 323 checks including restoring daytime shadows. The [installed package](installed-size.json) added 4,445 bytes to compressed startup and 13,859 bytes to all compressed game files combined. The sole change among the streamed groups was Fort Point. The browser also fetches the current location before play.

The extracted game’s six startup pieces reassembled to the same 90,454,244-byte export tested on the Air. All 1,060 startup resources were checked. Every one of the 11,113 streamed files decoded to its recorded SHA-256 digest, including 206 ground photographs. All 11,170 archive entries matched the independent installation by CRC and size. The runtime comparison against the MacBook test tree covered 417 files, including the engine scripts, shaders, journey settings, bridge, driver and browser fixtures.
