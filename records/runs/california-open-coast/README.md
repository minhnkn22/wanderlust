# The coast without its blank places · 1 January 2027

A first drive at normal speed from the guest room took a picture every kilometre. It covered 252 km before the laptop's disk filled up. Two faults in its pictures had passed every automatic check. A second drive found a third. This release, `v-a87880014391`, corrects all of them. Only the road packets and three of the 1,060 startup resources changed. Scripts, road surface, lanes and the links between sections are the same as in the [Golden Hour build](../california-golden-hour/README.md).

## Vandenberg was a white desert

Between about 240 and 251 km the car crossed chalk-white ground with black strips at the shoulder. The current national photographs leave the military reservation white, and our statewide colours had the same hole in black. Both now come from a public domain USDA flight of May 2012. The renderer chooses vegetation by the colour of the ground, so the scrub came back too. [Method, sources and limits](../../../places/bixby/sources/through/README.md#ground-that-the-current-maps-leave-blank).

![Four places around Vandenberg from two drives at normal speed, before on the left and after on the right](vandenberg.jpg)

The pairs come from the two drives described below, 330 to 370 m apart on the same road and at the same time of day.

A scan of all 206 sections found the gap in eight profiles and eight pictures. Sixteen more pictures had plain white over open sea, which is now transparent. The source check fails on land without colour and rejects every one of the old packets.

## Hillside houses were slabs

The old build drew a house on a steep lot as one box from its roof down to its lowest corner, with windows on every floor. Two-storey Malibu houses became blocks of up to ten floors. They now [step down the slope](../../../places/bixby/sources/through/README.md#houses-on-a-slope). The steps are an estimate.

![Four places in Malibu, before on the left and after on the right](malibu-slopes.jpg)

## A pyramid in the sea

![The sea near San Simeon from two places, before on the left and after on the right](san-simeon.jpg)

A broken cell in the old height atlas stood 205 m out of the water. We checked every cell that stood out against the USGS survey and [replaced 73 of them in six places](../../../places/bixby/sources/through/README.md#broken-readings-in-the-height-grids). The change reaches the ground in six sections by Rincon, Gaviota, San Simeon and Año Nuevo and on a ridge in the simplified Big Sur road. At Rincon it removes a 27 m mound at the edge of the road. The height of the road itself did not change anywhere.

## Release checks

These ran on the M2 Air with Godot 4.7.2 and Chrome. For most of them a browser drive at normal speed shared the machine.

- [Native](release-native.txt): 48 of 49 cases passed on the first run. `saves` ran out of its 150 seconds twice, the second time at a load average of 22.7, without a failed assertion. With a longer limit it passed in 212 seconds. It took between 66 and 142 seconds in earlier releases and hit the limit once before. Its limit is now 300 seconds.
- The car was placed at each metre of the southern and northern approaches in both directions: 1,276,206 poses, all clear. The central and city profiles did not change.
- [Browser](browser-journey.json): 202 assertions in six runs at two pixel densities, no browser errors.
- [Save](save-update.json): a trip saved on the previous build reopened at the same station, 11,999.377 m, and drove on.
- The offline package has 11,171 files with matching checksums. Its 11,113 streamed files match the tested build. It has not been played from the installed folder.

## The whole road at normal speed

The laptop drove the journey in Chrome in real time with the [observer](../../../places/bixby/README.md#playback-evidence), in three parts. Each part used the controls a player has. Parts two and three were started at a given place, so together they cover the road but do not prove one unbroken sitting. The [summary](normal-speed.json) has the positions, times and frames.

| Part | Build | Distance | Time | Result |
| --- | --- | ---: | ---: | --- |
| Guest room, breakfast and the coast to section 068 | `v-4c5e307dfbc1` | 252.0 km | 3 h 38 min | Ended when the laptop's disk was full. No browser error |
| Lompoc to Bixby | `v-2dadb104dd40` | 281.7 km | 4 h 4 min | Reached Bixby, 17% lowest charge. No browser error |
| Sunset at Bixby to the hotel, key, stairs and window | `v-4c5e307dfbc1` | 228.1 km | 3 h 21 min | Reached free roam at 10:10 pm game time. No browser error |

These drives came before the correction of the height cells. The sections it changed were then checked with pictures and the metre-by-metre test.

On the long approaches 98.5% of the three-second samples had a median of 20 ms or less, close to 60 frames a second. Big Sur is heavier. From Esalen to Point Sur 72% of them were slower than that, mostly at 33 ms, which is 30 frames a second. The first minutes at Bixby ran at 33 ms while two parts shared the graphics chip by mistake. Near Fort Point the third part had five minutes with frames of 0.1 to 5.4 seconds. The laptop was overloaded by other work, with a 15-minute load average of 34 soon after. A [second drive over the same 1.8 km](normal-speed.json) did not repeat it. Its median was between 17 and 83 ms and its longest frame after the first seconds was 167 ms, with another browser drive running beside it. The bridge is still the heaviest view on the road.

The disk filled because the laptop is shared. The observer now continues without pictures when that happens.
