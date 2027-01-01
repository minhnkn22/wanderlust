# The coast without its blank places · 1 January 2027

A first drive at normal speed from the guest room took a picture every kilometre. It covered 252 km before the laptop's disk filled up. Two faults in its pictures had passed every automatic check. This release, `v-2dadb104dd40`, corrects both. Only the road packets and two of the 1,060 startup resources changed. Scripts, road surface, heights, lanes and the links between sections are the same as in the [Golden Hour build](../california-golden-hour/README.md).

## Vandenberg was a white desert

Between about 240 and 251 km the car crossed chalk-white ground with black strips at the shoulder. The current national photographs leave the military reservation white, and our statewide colours had the same hole in black. Both now come from a public domain USDA flight of May 2012. The renderer chooses vegetation by the colour of the ground, so the scrub came back too. [Method, sources and limits](../../../places/bixby/sources/through/README.md#ground-that-the-current-maps-leave-blank).

A scan of all 206 sections found the gap in eight profiles and eight pictures. Sixteen more pictures had plain white over open sea, which is now transparent. The source check fails on land without colour and rejects every one of the old packets.

## Hillside houses were slabs

The old build drew a house on a steep lot as one box from its roof down to its lowest corner, with windows on every floor. Two-storey Malibu houses became blocks of up to ten. They now [step down the slope](../../../places/bixby/sources/through/README.md#houses-on-a-slope). The steps are an estimate.

![Four places in Malibu, before on the left and after on the right](malibu-slopes.jpg)

## Release checks

These ran on the M2 Air with Godot 4.7.2 and Chrome. For most of them a browser drive at normal speed shared the machine.

- [Native](release-native.txt): 48 of 49 cases passed on the first run. `saves` ran out of its 150 seconds twice, the second time at a load average of 22.7, without a failed assertion. With a longer limit it passed in 212 seconds. It took between 66 and 142 seconds in earlier releases and hit the limit once before. Its limit is now 300 seconds.
- The car was placed at each metre of the southern and northern approaches in both directions: 1,276,206 poses, all clear. The central and city profiles did not change.
- [Browser](browser-journey.json): 202 assertions in six runs at two pixel densities, no browser errors.
- [Save](save-update.json): a trip saved on the previous build reopened at the same station, 11,999.377 m, and drove on.
- The offline package has 11,171 files with matching checksums. Its 11,113 streamed files match the tested build. It has not been played from the installed folder.
